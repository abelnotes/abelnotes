import 'dart:async';
import 'dart:convert';
import 'package:abelnotes/core/notebook/page_codec.dart'
    show decodePageBytesInBackground;
import 'package:abelnotes/core/services/zip_guard.dart';
import 'package:abelnotes/core/pdf/pdf_sources.dart' show kPdfSourcesDir;
import 'package:abelnotes/core/platform/io.dart';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:abelnotes/core/platform/app_dirs.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/platform/store_snapshot.dart';
import 'package:abelnotes/core/platform/zip_entry.dart';
import 'package:sqflite/sqflite.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/search/search_index.dart' show SearchIndex;
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/named_folder.dart';
import 'package:abelnotes/core/vault/vault_cells.dart';
import 'package:abelnotes/shared/models/notebook_format.dart' show PageData;
import 'package:abelnotes/shared/utils/stamp.dart';
import 'package:abelnotes/core/services/crash_logger.dart';

/// A committed write to a notebook's store, for listeners such as the search
/// indexer. [all] = the whole store may have changed; [removed] = the
/// notebook is gone from the library (delete or trash).
class StoreWrite {
  final String notebookId;
  final Set<String> changed;
  final Set<String> deleted;
  final bool all;
  final bool removed;
  const StoreWrite(this.notebookId,
      {this.changed = const {},
      this.deleted = const {},
      this.all = false,
      this.removed = false});
}

/// Manages local notebook files and the sync-metadata database.
///
/// Directory layout (inside getApplicationDocumentsDirectory()):
///   AbelNotes/
///     notebooks/
///       <notebookId>.abelnote        ← full ZIP archive
///     snapshots/
///       <notebookId>/
///         <timestamp>.abelnote       ← rolling local backups (last 3, ≥1 h apart)
///     trash/
///       <trashId>.abelnote           ← soft-deleted notebooks
///       <trashId>.meta.json        ← metadata sidecar for restore
///     abelnotes.db                 ← sync metadata
class FileService {
  /// Max rolling backups to keep per notebook.
  static const int _maxSnapshots = 3;

  /// Minimum gap between two backups of one notebook.
  static const Duration _snapshotEvery = Duration(hours: 1);

  late final String _basePath;
  late final String _notebooksDir;
  late final String _snapshotsDir;
  late final String _trashDir;
  late final Database _db;

  /// The sync-metadata database, for the search index table.
  Database get database => _db;

  final _writes = StreamController<StoreWrite>.broadcast();

  /// Emits after each write to a notebook's store has committed.
  Stream<StoreWrite> get writes => _writes.stream;

  void _emit(StoreWrite w) {
    if (!_writes.isClosed) _writes.add(w);
  }

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Per-notebook save serialisation. Two concurrent writers (e.g. save()
  /// and RemoteMerge.savePulledLocally()) must not race on the same .abelnote
  /// path or the later rename can truncate the earlier ZIP mid-flush.
  final Map<String, Future<void>> _saveLocks = {};

  /// Counter used to guarantee a unique tmp filename per-invocation so two
  /// concurrent writers on the same notebook never stomp each other's tmp
  /// file (each then rename-atomically into the real path, serialised via
  /// [_saveLocks]).
  int _tmpCounter = 0;

  // ── Initialization ──

  Future<void> init() async {
    if (_initialized) return;

    final appDir = await getApplicationDocumentsDirectory();
    _basePath = p.join(appDir.path, AppConfig.appDirName);
    _notebooksDir = p.join(_basePath, 'notebooks');
    _snapshotsDir = p.join(_basePath, 'snapshots');
    _trashDir = p.join(_basePath, 'trash');

    await Directory(_notebooksDir).create(recursive: true);
    await Directory(_snapshotsDir).create(recursive: true);
    await Directory(_trashDir).create(recursive: true);

    _db = await openDatabase(
      p.join(_basePath, AppConfig.dbName),
      version: AppConfig.dbVersion,
      onCreate: _createTables,
      onUpgrade: _upgradeTables,
      onConfigure: _shareWithOtherWindows,
    );
    // To a second window, what the first is just writing looks interrupted.
    if (await AppWindows.isLeader()) {
      await _migrateRemotePathPrefix();
      await _migrateStorageExtension();
      await _zoneSavedDates();
      await _recoverInterruptedSwaps();
      unawaited(sweepStaleTemps());
    }

    _initialized = true;
    debugPrint('[FileService] Initialized at $_basePath');
  }

  /// On desktop each window has a connection of its own: one waits for the
  /// other's write instead of failing. Android's plugin shares a single one.
  static Future<void> _shareWithOtherWindows(Database db) async {
    if (kIsWeb || !Platform.isLinux) return;
    await db.rawQuery('PRAGMA busy_timeout = 5000');
  }

  /// Moves what an older build stored as `.ncnote` to [AppConfig.storageExtension]:
  /// files in the store, trash and snapshots, and the remote paths in the
  /// index (library sync renames the server copies). When both spellings
  /// exist an older build ran in between, and the newer file wins.
  Future<void> _migrateStorageExtension() async {
    const legacy = AppConfig.legacyStorageExtension;
    const next = AppConfig.storageExtension;
    final stale = <File>[];
    for (final dir in [_notebooksDir, _trashDir, _snapshotsDir]) {
      await for (final e in Directory(dir).list(recursive: true)) {
        if (e is File && e.path.endsWith(legacy)) stale.add(e);
      }
    }
    for (final old in stale) {
      final target = File(AppConfig.toStorageName(old.path));
      try {
        if (await target.exists() &&
            !(await old.lastModified()).isAfter(await target.lastModified())) {
          await old.delete();
        } else {
          // Windows refuses to rename onto an existing file.
          if (await target.exists()) await target.delete();
          await old.rename(target.path);
        }
      } catch (e) {
        debugPrint('[FileService] Could not rename ${old.path}: $e');
      }
    }
    await _db.rawUpdate(
      'UPDATE notebooks SET remote_path = '
      'substr(remote_path, 1, length(remote_path) - ?) || ? '
      'WHERE remote_path LIKE ?',
      [legacy.length, next, '%$legacy'],
    );
  }

  /// Rows of older builds hold local time without a zone; SQL sorts them as
  /// text, so they are brought to UTC like the new ones.
  Future<void> _zoneSavedDates() async {
    final rows = await _db.query('notebooks',
        columns: ['id', 'local_modified_at'],
        where: "local_modified_at NOT LIKE '%Z'");
    if (rows.isEmpty) return;
    final batch = _db.batch();
    for (final r in rows) {
      final at = DateTime.tryParse(r['local_modified_at'] as String);
      if (at == null) continue;
      batch.update('notebooks',
          {'local_modified_at': at.toUtc().toIso8601String()},
          where: 'id = ?', whereArgs: [r['id']]);
    }
    await batch.commit(noResult: true);
  }

  /// One-time fixup for the HandWriter → AbelNotes rename: notebooks
  /// registered under the old build have `remote_path` stored with the old
  /// '/HandWriter/' prefix baked in (it's computed once at registration
  /// time, not re-derived from [AppConfig.defaultRemotePath] on every
  /// sync). Idempotent — after the first run no row matches the old prefix
  /// so this is a cheap no-op on every later launch. The server-side folder
  /// still has to be renamed by hand to match; this only fixes the local
  /// index.
  Future<void> _migrateRemotePathPrefix() async {
    const old = AppConfig.legacyRemotePath;
    const next = AppConfig.defaultRemotePath;
    if (old == next) return;
    await _db.rawUpdate(
      "UPDATE notebooks SET remote_path = ? || substr(remote_path, ?) "
      "WHERE remote_path LIKE ?",
      [next, old.length + 1, '$old%'],
    );
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE notebooks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        remote_path TEXT NOT NULL,
        etag TEXT,
        local_modified_at TEXT NOT NULL,
        remote_modified_at TEXT,
        sync_status TEXT NOT NULL DEFAULT 'synced',
        file_size INTEGER,
        cover_color INTEGER,
        cover_style TEXT,
        paper_type TEXT,
        page_count INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        local_only INTEGER NOT NULL DEFAULT 0,
        download_skipped INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE dirty_pages (
        notebook_id TEXT NOT NULL,
        page_id TEXT NOT NULL,
        modified_at TEXT NOT NULL,
        PRIMARY KEY (notebook_id, page_id),
        FOREIGN KEY (notebook_id) REFERENCES notebooks(id) ON DELETE CASCADE
      )
    ''');
    await SearchIndex.createTable(db);
  }

  Future<void> _upgradeTables(Database db, int oldVersion, int newVersion) async {
    // Each step checks the column first: an older build reopening this
    // database sets the version back without dropping columns, and the
    // next upgrade must not fail on one that is already there.
    if (oldVersion < 2) {
      // Notebooks the user chose to keep off the remote. Defaults to 0 so
      // every existing notebook keeps syncing exactly as it did — an opt-out
      // that silently opted people out would be the worst of both worlds.
      await _addColumnIfMissing(
          db, 'local_only', 'INTEGER NOT NULL DEFAULT 0');
    }
    if (oldVersion < 3) {
      // Notebooks that live on the remote but that this device was told not
      // to keep. Per-device, so it is never uploaded anywhere.
      await _addColumnIfMissing(
          db, 'download_skipped', 'INTEGER NOT NULL DEFAULT 0');
    }
    if (oldVersion < 4) {
      // Null reads as the default style; rows fill in on their next sync.
      await _addColumnIfMissing(db, 'cover_style', 'TEXT');
    }
    if (oldVersion < 5) {
      // Rebuilt from the stores by the search indexer, so nothing to carry.
      await SearchIndex.createTable(db);
    }
    if (oldVersion < 7) {
      // Handwriting columns: the table is rebuilt from the stores anyway.
      await db.execute('DROP TABLE IF EXISTS page_text');
      await SearchIndex.createTable(db);
    }
  }

  Future<void> _addColumnIfMissing(
      Database db, String column, String definition) async {
    final cols = await db.rawQuery('PRAGMA table_info(notebooks)');
    if (cols.any((c) => c['name'] == column)) return;
    await db.execute('ALTER TABLE notebooks ADD COLUMN $column $definition');
  }

  // ── Local File I/O ──

  /// Runs [body] holding [notebookId]'s lock, after every earlier holder.
  Future<T> _locked<T>(String notebookId, Future<T> Function() body) async {
    final prev = _saveLocks[notebookId];
    final completer = Completer<void>();
    _saveLocks[notebookId] = completer.future;
    try {
      if (prev != null) {
        try { await prev; } catch (_) {}
      }
      return await body();
    } finally {
      completer.complete();
      if (identical(_saveLocks[notebookId], completer.future)) {
        _saveLocks.remove(notebookId);
      }
    }
  }

  /// Runs [body] while nobody writes the notebook [path] belongs to, for the
  /// vault's conversion. Other files are not guarded by a lock.
  Future<T> guardPath<T>(String path, Future<T> Function() body) {
    if (!p.isWithin(_notebooksDir, path)) return body();
    final first = p.split(p.relative(path, from: _notebooksDir)).first;
    return _locked(AppConfig.notebookStem(first), body);
  }

  /// Where this app keeps content of its own, for the vault's conversion.
  List<String> get vaultRoots => [
        _notebooksDir,
        _snapshotsDir,
        _trashDir,
        globalSymbolsPath,
        p.join(_basePath, AppConfig.thumbnailsDir),
      ];

  static final _swapLeftover = RegExp(r'^(.+)\.[0-9a-z-]+\.(tmpdir|olddir)$');

  /// A crash in the middle of [_explodeZipUnlocked]'s swap leaves the old
  /// store parked beside a missing one: put it back. Half-written new stores
  /// are dropped.
  Future<void> _recoverInterruptedSwaps() async {
    try {
      await for (final e in Directory(_notebooksDir).list()) {
        if (e is! Directory) continue;
        final m = _swapLeftover.firstMatch(p.basename(e.path));
        if (m == null) continue;
        final live = Directory(p.join(_notebooksDir, m.group(1)!));
        if (m.group(2) == 'olddir' && !await live.exists()) {
          await e.rename(live.path);
          debugPrint('[FileService] Recovered store ${m.group(1)} '
              'from an interrupted swap');
        } else {
          await e.delete(recursive: true);
        }
      }
    } catch (e) {
      debugPrint('[FileService] Swap recovery failed: $e');
    }
  }

  // `<name>.<micros>-<seq>[-<rand>].tmp` from the atomic writers below.
  static final _tmpLeftover = RegExp(r'\.\d+-[0-9a-z]+(-[0-9a-z]+)?\.tmp$');

  /// Drops tmp files a crash left between write and rename. Only ones older
  /// than [olderThan], so a write in flight elsewhere is never touched.
  @visibleForTesting
  Future<void> sweepStaleTemps(
      {Duration olderThan = const Duration(minutes: 10)}) async {
    final cutoff = DateTime.now().subtract(olderThan);
    Future<void> sweep(Directory dir) async {
      if (!await dir.exists()) return;
      await for (final e in dir.list()) {
        if (e is! File || !_tmpLeftover.hasMatch(p.basename(e.path))) continue;
        try {
          if ((await e.lastModified()).isBefore(cutoff)) await e.delete();
        } catch (_) {}
      }
    }

    try {
      await sweep(Directory(_basePath));
      await sweep(Directory(_trashDir));
      final root = Directory(_notebooksDir);
      await sweep(root);
      await for (final e in root.list()) {
        if (e is! Directory) continue;
        await sweep(e);
        for (final sub in const ['pages', 'assets', kPdfSourcesDir]) {
          await sweep(Directory(p.join(e.path, sub)));
        }
      }
    } catch (e) {
      debugPrint('[FileService] Temp sweep failed: $e');
    }
  }

  /// Returns the local filesystem path for a notebook.
  String localPath(String notebookId) =>
      p.join(_notebooksDir, '$notebookId${AppConfig.storageExtension}');

  /// Saves a raw .abelnote archive to local storage.
  ///
  /// Before overwriting the existing file, snapshots the previous version
  /// to `snapshots/<id>/<timestamp>.abelnote` keeping only the latest [_maxSnapshots].
  Future<void> saveNotebookFile(String notebookId, Uint8List data) =>
      // Serialised with every other writer of this notebook, so a later
      // rename never lands over an in-flight one.
      _locked(notebookId, () async {
        await _snapshotIfDueUnlocked(notebookId);
        await _writeNotebookAtomic(notebookId, data);
        // Keep the loose store (the read source of truth) in step with this
        // FULL write: server download, import, duplicate, pulled changes.
        try {
          await _explodeZipUnlocked(notebookId, data);
        } catch (e) {
          debugPrint('[FileService] Loose-store sync after full write '
              'failed for $notebookId: $e');
          // A stale store would shadow the file just written.
          await deleteLooseStore(notebookId);
        }
        _emit(StoreWrite(notebookId, all: true));
      });

  Future<void> _writeNotebookAtomic(String notebookId, Uint8List data) async {
    final path = localPath(notebookId);

    // Unique tmp path per call — belt-and-braces alongside _saveLocks so a
    // crash mid-save never leaves a stale "$path.tmp" that a subsequent save
    // would silently overwrite.
    final ts = DateTime.now().microsecondsSinceEpoch;
    final seq = (++_tmpCounter).toRadixString(36);
    final rand = math.Random().nextInt(1 << 31).toRadixString(36);
    final tmpPath = '$path.$ts-$seq-$rand.tmp';
    final tmpFile = File(tmpPath);
    try {
      await tmpFile.sealBytes(data, flush: true);
      await tmpFile.rename(path);
      debugPrint('[FileService] Saved $notebookId (${data.length} bytes)');
    } catch (e) {
      // Clean the tmp file on any failure so we don't leak scratch files.
      try { if (await tmpFile.exists()) await tmpFile.delete(); } catch (_) {}
      rethrow;
    }
  }

  /// Backs up the notebook as it is now (the loose store when there is one,
  /// the legacy file otherwise) unless the newest backup is younger than
  /// [every]. Never throws: a failed backup must not block a save.
  Future<void> snapshotIfDue(String notebookId,
          {Duration every = _snapshotEvery}) =>
      _locked(notebookId,
          () => _snapshotIfDueUnlocked(notebookId, every: every));

  Future<void> _snapshotIfDueUnlocked(String notebookId,
      {Duration every = _snapshotEvery}) async {
    if (kIsWeb) return;
    try {
      final existing = await listSnapshots(notebookId);
      if (existing.isNotEmpty &&
          DateTime.now().difference(existing.first.$1) < every) {
        return;
      }
      final store = notebookStoreDir(notebookId);
      final legacy = File(localPath(notebookId));
      final hasStore = await Directory(store).exists();
      if (!hasStore && !await legacy.exists()) return;

      final dir = Directory(p.join(_snapshotsDir, notebookId));
      await dir.create(recursive: true);
      // A backup cut short (app killed mid-zip) leaves only its tmp file.
      await for (final e in dir.list()) {
        if (e is File && e.path.endsWith('.tmp')) {
          try { await e.delete(); } catch (_) {}
        }
      }
      // Microsecond + counter stamp so two backups never collide.
      final micro = DateTime.now().microsecondsSinceEpoch;
      final seq = (++_tmpCounter).toRadixString(36);
      final dest = p.join(dir.path, '${micro}_$seq${AppConfig.storageExtension}');
      final tmp = '$dest.tmp';
      if (hasStore) {
        await compute(zipStoreToFile, [store, tmp]);
      } else {
        await legacy.copy(tmp);
      }
      await File(tmp).rename(dest);

      final snapshots = await dir
          .list()
          .where((e) => e is File && e.path.endsWith(AppConfig.storageExtension))
          .toList();
      snapshots.sort((a, b) => b.path.compareTo(a.path)); // stamps sort lexically
      for (var i = _maxSnapshots; i < snapshots.length; i++) {
        try { await snapshots[i].delete(); } catch (_) {}
      }
    } catch (e) {
      debugPrint('[FileService] Snapshot failed for $notebookId: $e');
    }
  }

  /// Lists available snapshots for a notebook, newest first.
  /// Each entry is (timestamp, absolute path).
  Future<List<(DateTime, String)>> listSnapshots(String notebookId) async {
    final dir = Directory(p.join(_snapshotsDir, notebookId));
    if (!await dir.exists()) return const [];
    final out = <(DateTime, String)>[];
    await for (final entry in dir.list()) {
      if (entry is! File || !entry.path.endsWith(AppConfig.storageExtension)) continue;
      final name = p.basenameWithoutExtension(entry.path);
      // Accept both legacy "1700000000000" (ms) and new "1700000000000000_3q"
      // (µs + counter) naming so existing snapshots remain listable.
      final stampPart = name.split('_').first;
      final stampInt = int.tryParse(stampPart);
      if (stampInt == null) continue;
      final ms = stampInt > 100000000000000 // µs if beyond year ~5138 in ms
          ? stampInt ~/ 1000
          : stampInt;
      out.add((DateTime.fromMillisecondsSinceEpoch(ms), entry.path));
    }
    out.sort((a, b) => b.$1.compareTo(a.$1));
    return out;
  }

  /// Restores a snapshot as the current notebook file.
  Future<void> restoreSnapshot(String notebookId, String snapshotPath) async {
    final src = File(snapshotPath);
    if (!await src.exists()) throw StateError('Snapshot not found: $snapshotPath');
    final data = await src.openBytes();
    await saveNotebookFile(notebookId, data); // will also snapshot the current version
  }

  /// Reads a raw .abelnote archive from local storage.
  ///
  /// Prefers the incremental loose store (a directory of per-page / per-asset
  /// files) when present — assembling the `.abelnote` ZIP on demand — and falls
  /// back to the legacy monolithic `<id>.abelnote` file otherwise. Returns null
  /// if neither exists. Every existing consumer (sync upload, search, rename,
  /// export, trash) keeps getting a full ZIP and needs no change; only the
  /// hot-path *save* writes the loose store directly via
  /// [saveNotebookIncremental], so a one-page edit no longer rewrites the whole
  /// notebook.
  Future<Uint8List?> readNotebookFile(String notebookId) =>
      // Locked: assembling while a save swaps the store would read a mix.
      _locked(notebookId, () => _readNotebookFileUnlocked(notebookId));

  Future<Uint8List?> _readNotebookFileUnlocked(String notebookId) async {
    if (await hasLooseStore(notebookId)) {
      final zip = await assembleZipFromLooseStore(notebookId);
      if (zip != null) return zip;
      // Loose store unreadable for some reason — fall through to legacy file.
    }
    final file = File(localPath(notebookId));
    if (!await file.exists()) return null;
    return file.openBytes();
  }

  // ══════════════════════════════════════════════════════════════════════
  //  Incremental "loose store"
  //
  //  Local working copy of a notebook as a DIRECTORY mirroring the .abelnote
  //  ZIP layout (and the server's `.sync/<id>/` delta layout):
  //
  //    notebooks/<id>/
  //      metadata.json
  //      document.json
  //      pages/<fileName>          (e.g. page_001.json)
  //      assets/<assetId>
  //      symbols.json              (optional)
  //
  //  A one-page edit writes ONE small page file instead of rebuilding +
  //  re-snapshotting the entire (here ~232 MB) ZIP. The `.abelnote` ZIP becomes
  //  a derived/interchange artifact, assembled on demand for the consumers
  //  that still want a single blob. The legacy `<id>.abelnote` file is the
  //  fallback for notebooks not yet migrated and is exploded into the loose
  //  store lazily on first access.
  // ══════════════════════════════════════════════════════════════════════

  /// Directory backing the incremental loose store for [notebookId].
  /// Distinct from [localPath] (which ends in `.abelnote`), so the two coexist.
  String notebookStoreDir(String notebookId) =>
      p.join(_notebooksDir, notebookId);

  /// One asset's bytes from the notebook's loose store, null if absent.
  Future<Uint8List?> readStoreAsset(String notebookId, String assetId) async {
    if (assetId.contains('/') || assetId.contains('..')) return null;
    final f =
        NamedFolder(p.join(notebookStoreDir(notebookId), AppConfig.assetsDir))
            .file(assetId);
    try {
      return await f.exists() ? await f.openBytes() : null;
    } catch (_) {
      return null;
    }
  }

  /// Parent of every loose store.
  String get notebooksDir => _notebooksDir;

  /// The device-wide symbol library, shared by every notebook.
  ///
  /// Symbols used to live only inside each notebook's loose store, so one
  /// saved in notebook A simply did not exist in notebook B. This file is the
  /// library of record; the per-notebook `symbols.json` stays written as the
  /// carrier that takes symbols to the server and into exported `.abelnote`
  /// files, and is merged back in on open.
  String get globalSymbolsPath => p.join(_basePath, 'symbols.json');

  /// Raw bytes of the shared library, or null when none has been written yet
  /// (fresh install, or a user who has never saved a symbol).
  Future<Uint8List?> readGlobalSymbols() async {
    try {
      final f = File(globalSymbolsPath);
      if (!await f.exists()) return null;
      return await f.openBytes();
    } catch (e) {
      debugPrint('[FileService] global symbols read failed: $e');
      return null;
    }
  }

  /// Atomic so a crash mid-write can never leave a truncated library — the
  /// user's whole symbol collection is in this one file.
  Future<void> writeGlobalSymbols(List<int> data) =>
      _writeStoreFileAtomic(globalSymbolsPath, data);

  /// True when the incremental loose store exists for [notebookId].
  Future<bool> hasLooseStore(String notebookId) =>
      Directory(notebookStoreDir(notebookId)).exists();

  /// Atomic single-file write inside the loose store (tmp + rename), so a
  /// crash mid-write never leaves a half-written page/asset on disk.
  Future<void> _writeStoreFileAtomic(String path, List<int> data) async {
    final parent = Directory(p.dirname(path));
    if (!await parent.exists()) await parent.create(recursive: true);
    final ts = DateTime.now().microsecondsSinceEpoch;
    final seq = (++_tmpCounter).toRadixString(36);
    final tmp = File('$path.$ts-$seq.tmp');
    try {
      await tmp.sealBytes(data, flush: true);
      await tmp.rename(path);
    } catch (e) {
      try { if (await tmp.exists()) await tmp.delete(); } catch (_) {}
      rethrow;
    }
  }

  Future<void> _deleteStoreFile(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {/* best effort */}
  }

  /// Write ONLY the changed parts of a notebook to the loose store, creating
  /// it if missing. All byte buffers are pre-encoded by the caller (the page
  /// JSON encode already happens on the main isolate behind the notifier's
  /// quiet-pointer gate). Serialised per-notebook via [_saveLocks] so it can't
  /// race [saveNotebookFile] / [explodeZipToLooseStore] on the same notebook.
  Future<void> saveNotebookIncremental(
    String notebookId, {
    Uint8List? metadataJson,
    Uint8List? documentJson,
    Map<String, Uint8List> changedPages = const {},
    Map<String, Uint8List> changedAssets = const {},
    List<String> deletedPages = const [],
    List<String> deletedAssets = const [],
    Uint8List? symbolsJson,
    bool removeSymbols = false,
  }) async {
    final prev = _saveLocks[notebookId];
    final completer = Completer<void>();
    _saveLocks[notebookId] = completer.future;
    try {
      if (prev != null) {
        try { await prev; } catch (_) {}
      }
      final dir = notebookStoreDir(notebookId);
      final pagesDir = p.join(dir, AppConfig.pagesDir);
      final assets = NamedFolder(p.join(dir, AppConfig.assetsDir));

      if (metadataJson != null) {
        await _writeStoreFileAtomic(p.join(dir, AppConfig.metadataFile), metadataJson);
      }
      // Pages and assets BEFORE document.json: a crash in between leaves at
      // worst an orphan page file (the heal re-adds it), while the reverse
      // order would leave document.json referencing files that don't exist
      // yet. Deletions stay after the document write for the same reason:
      // the document must stop referencing a file before it disappears.
      for (final e in changedPages.entries) {
        await _writeStoreFileAtomic(p.join(pagesDir, e.key), e.value);
      }
      for (final e in changedAssets.entries) {
        await _writeStoreFileAtomic(assets.target(e.key).path, e.value);
        await assets.dropOther(e.key);
      }
      if (documentJson != null) {
        await _writeStoreFileAtomic(p.join(dir, AppConfig.documentFile), documentJson);
      }
      for (final fn in deletedPages) {
        await _deleteStoreFile(p.join(pagesDir, fn));
      }
      for (final aid in deletedAssets) {
        try {
          await assets.delete(aid);
        } catch (_) {/* best effort */}
      }
      if (removeSymbols) {
        await _deleteStoreFile(p.join(dir, 'symbols.json'));
      } else if (symbolsJson != null) {
        await _writeStoreFileAtomic(p.join(dir, 'symbols.json'), symbolsJson);
      }
      _emit(StoreWrite(notebookId,
          changed: changedPages.keys.toSet(),
          deleted: deletedPages.toSet(),
          all: documentJson != null || metadataJson != null));
    } finally {
      completer.complete();
      if (identical(_saveLocks[notebookId], completer.future)) {
        _saveLocks.remove(notebookId);
      }
    }
  }

  /// Keeps [bases], pages as the server last had them, beside the store.
  Future<void> savePageBases(String notebookId, Map<String, Uint8List> bases) =>
      _locked(notebookId, () async {
        final dir = notebookStoreDir(notebookId);
        if (!await Directory(dir).exists()) return;
        for (final e in bases.entries) {
          await _writeStoreFileAtomic(
              p.join(dir, AppConfig.pageBasesDir, e.key), e.value);
        }
      });

  /// The kept base of each of [names]; one missing or unreadable is left out.
  Future<Map<String, PageData>> pageBasesOf(
      String notebookId, Iterable<String> names) async {
    final dir = p.join(notebookStoreDir(notebookId), AppConfig.pageBasesDir);
    final out = <String, PageData>{};
    for (final fn in names) {
      final f = File(p.join(dir, fn));
      try {
        if (!await f.exists()) continue;
        out[fn] = await decodePageBytesInBackground(await f.openBytes());
      } catch (e) {
        unawaited(CrashLogger.append(
            '[Store] $notebookId: base of $fn unreadable: ${e.runtimeType}'));
      }
    }
    return out;
  }

  /// [names] null = all of them.
  Future<void> _dropPageBases(String notebookId, [Iterable<String>? names]) async {
    final dir = Directory(
        p.join(notebookStoreDir(notebookId), AppConfig.pageBasesDir));
    try {
      if (!await dir.exists()) return;
      if (names == null) {
        await dir.delete(recursive: true);
      } else {
        for (final fn in names) {
          await _deleteStoreFile(p.join(dir.path, fn));
        }
      }
    } catch (_) {/* an old base only merges more carefully */}
  }

  /// Assemble the `.abelnote` ZIP from the loose store on demand. Returns null if
  /// no loose store exists. Assets are STORED (not re-deflated) — they're
  /// already-compressed (PNG/JPEG/PDF) and this is an occasional, off-hot-path
  /// call (sync upload, search, export), so speed beats the ~0-3% size gain.
  Future<Uint8List?> assembleZipFromLooseStore(String notebookId) async {
    final dir = notebookStoreDir(notebookId);
    if (!await Directory(dir).exists()) return null;
    // Entries are listed first and read one at a time into a single
    // pre-sized output: peak memory is about one zip, not the old
    // archive + encoded + copy (three zips) for a big notebook.
    // Imported files carry their folder: the vault may rename them (seal or
    // open) between listing and reading, and they are found again by name.
    final entries = <(String, String, bool, (NamedFolder, String)?)>[];

    Future<void> addFile(String archiveName, String absPath,
        {bool compress = true, (NamedFolder, String)? named}) async {
      // A named file missing here was renamed since the listing: the read
      // below finds it by name.
      if (named == null && !await File(absPath).exists()) return;
      entries.add((archiveName, absPath, compress, named));
    }

    await addFile(AppConfig.metadataFile, p.join(dir, AppConfig.metadataFile));
    await addFile(AppConfig.documentFile, p.join(dir, AppConfig.documentFile));

    // Pages + assets: walk recursively and preserve the path relative to the
    // store root (normalised to forward slashes). Asset ids are flat today,
    // but extractAllAssets keys by the full sub-path after `assets/`, so this
    // stays correct even if a nested key ever appears.
    String archiveName(String absPath) =>
        p.split(p.relative(absPath, from: dir)).join('/');
    final pagesDir = Directory(p.join(dir, AppConfig.pagesDir));
    if (await pagesDir.exists()) {
      await for (final e in pagesDir.list(recursive: true)) {
        if (e is File && !e.path.endsWith('.tmp')) {
          await addFile(archiveName(e.path), e.path);
        }
      }
    }
    Future<void> addNamed(String folder) async {
      final named = NamedFolder(p.join(dir, folder));
      for (final MapEntry(key: name, value: f) in named.listSync().entries) {
        await addFile('$folder/$name', f.path,
            compress: false, named: (named, name));
      }
    }

    await addNamed(AppConfig.assetsDir);
    final symbols = File(p.join(dir, 'symbols.json'));
    if (await symbols.exists()) {
      await addFile('symbols.json', symbols.path);
    }
    await addNamed(kPdfSourcesDir);

    var total = 0;
    for (final (_, path, _, _) in entries) {
      try {
        total += await File(path).length();
      } on FileSystemException {
        // Renamed or gone since listing: the size is only a first guess.
      }
    }
    // Stored size plus headers; deflated pages only make it smaller.
    final out = OutputStream(size: total + entries.length * 200 + 4096);
    final encoder = ZipEncoder()..startEncode(out);
    Future<ArchiveFile?> pack((String, String, bool, (NamedFolder, String)?) e) async {
      final (name, path, compress, named) = e;
      var f = File(path);
      if (!await f.exists() && named != null) f = named.$1.file(named.$2);
      if (!await f.exists()) return null; // gone since listing (save swap)
      final Uint8List bytes;
      try {
        bytes = await f.openBytes();
      } on FileSystemException {
        return null; // removed between the check and the read
      }
      return packedEntry(name, bytes, compress: compress);
    }

    // Pages a few at a time, assets (which can be large) one by one.
    for (var i = 0; i < entries.length;) {
      var end = i + 1;
      while (end < entries.length && end - i < 6 &&
          entries[i].$3 && entries[end].$3) {
        end++;
      }
      for (final f in await Future.wait(entries.sublist(i, end).map(pack))) {
        if (f != null) encoder.addFile(f);
      }
      i = end;
    }
    encoder.endEncode();
    return out.getBytes() as Uint8List; // a view of the buffer, no copy
  }

  /// Explode a full `.abelnote` ZIP into the loose store (migration + the rare
  /// full-write paths: server download, import, rename/cover/paper rebuild,
  /// duplicate). Writes into a tmp dir then renames into place so a partially
  /// exploded store is never observed as "present".
  Future<void> explodeZipToLooseStore(
      String notebookId, Uint8List zipBytes) async {
    _storeSizes.remove(notebookId);
    final prev = _saveLocks[notebookId];
    final completer = Completer<void>();
    _saveLocks[notebookId] = completer.future;
    try {
      if (prev != null) {
        try { await prev; } catch (_) {}
      }
      await _explodeZipUnlocked(notebookId, zipBytes);
      _emit(StoreWrite(notebookId, all: true));
    } finally {
      completer.complete();
      if (identical(_saveLocks[notebookId], completer.future)) {
        _saveLocks.remove(notebookId);
      }
    }
  }

  /// Explode worker — the CALLER must already hold this notebook's [_saveLocks]
  /// entry (used both by [explodeZipToLooseStore] and inline by
  /// [saveNotebookFile], which holds the lock for its legacy write).
  Future<void> _explodeZipUnlocked(
      String notebookId, Uint8List zipBytes) async {
    final dir = notebookStoreDir(notebookId);
    final ts = DateTime.now().microsecondsSinceEpoch;
    final seq = (++_tmpCounter).toRadixString(36);
    final tmpDir = '$dir.$ts-$seq.tmpdir';
    final oldDir = '$dir.$ts-$seq.olddir';
    try {
      final archive = decodeNotebookArchive(zipBytes);
      for (final f in archive.files) {
        if (!f.isFile) continue;
        // Baselines describe this disk only: never taken from a package.
        if (f.name == AppConfig.syncBaselineFile) continue;
        // Zip-slip guard: skip entries with absolute paths or `..` segments
        // that would escape the tmp dir (malicious/corrupt .abelnote).
        final entryPath = p.normalize(p.join(tmpDir, f.name));
        if (p.isAbsolute(f.name) || !p.isWithin(tmpDir, entryPath)) continue;
        final out = File(p.join(
            tmpDir,
            NamedFolder.converted(
                p.relative(entryPath, from: tmpDir), LocalVault.sealing)));
        final parent = Directory(p.dirname(out.path));
        if (!await parent.exists()) await parent.create(recursive: true);
        // Flushed: after a power cut the swap below must not expose a store
        // of empty files in place of the old one.
        await out.sealBytes(await unpackedEntry(f), flush: true);
      }
      await _swapInStoreUnlocked(dir, tmpDir, oldDir);
    } catch (e) {
      await _undoSwapUnlocked(dir, tmpDir, oldDir);
      rethrow;
    }
  }

  /// Moves the store built in [tmpDir] in place of [dir], keeping the source
  /// PDFs and pull baselines of the old one. A crash in between leaves
  /// `.olddir`, which init puts back.
  Future<void> _swapInStoreUnlocked(
      String dir, String tmpDir, String oldDir) async {
    // Source PDFs outlive packages that don't carry them (older builds,
    // packages rebuilt from memory): keep the ones already on disk.
    final kept = NamedFolder(p.join(dir, kPdfSourcesDir)).listSync();
    final into = NamedFolder(p.join(tmpDir, kPdfSourcesDir));
    for (final MapEntry(key: name, value: f) in kept.entries) {
      if (await into.file(name).exists()) continue;
      await Directory(into.path).create(recursive: true);
      // As it stands, name included: the vault turns both over later.
      await f.copy(p.join(into.path, p.basename(f.path)));
    }
    // Rebuilds keep the pull baselines, as prefs did before they moved here.
    final baseline = File(p.join(dir, AppConfig.syncBaselineFile));
    if (await baseline.exists()) {
      await Directory(tmpDir).create(recursive: true);
      await baseline.copy(p.join(tmpDir, AppConfig.syncBaselineFile));
    }
    // Swap: park the old store, move the new one in, then drop the old.
    // A crash in between leaves `.olddir`, which init puts back.
    final existing = Directory(dir);
    final hadStore = await existing.exists();
    if (hadStore) await existing.rename(oldDir);
    await Directory(tmpDir).rename(dir);
    if (hadStore) {
      try { await Directory(oldDir).delete(recursive: true); } catch (_) {}
    }
  }

  Future<void> _undoSwapUnlocked(
      String dir, String tmpDir, String oldDir) async {
    try {
      if (!await Directory(dir).exists() && await Directory(oldDir).exists()) {
        await Directory(oldDir).rename(dir);
      }
    } catch (e) {
      // The parked store is put back at the next start.
      unawaited(CrashLogger.append(
          '[Store] undoing a swap FAILED: ${e.runtimeType}'));
    }
    try {
      final t = Directory(tmpDir);
      if (await t.exists()) await t.delete(recursive: true);
    } catch (_) {}
  }

  /// Builds a notebook's loose store file by file, for downloads too big to
  /// hold in memory: pages and assets go to a side folder as they arrive,
  /// [StoreBuild.finish] swaps it in whole. Until then the old store (if
  /// any) stays readable; a crash leaves only the side folder, dropped at
  /// the next start.
  StoreBuild beginStoreBuild(String notebookId) {
    final dir = notebookStoreDir(notebookId);
    final tag = '${DateTime.now().microsecondsSinceEpoch}-'
        '${(++_tmpCounter).toRadixString(36)}';
    return StoreBuild._(this, notebookId, dir, '$dir.$tag.tmpdir',
        '$dir.$tag.olddir');
  }

  /// Rewrites only metadata.json of the loose store through [patch], under
  /// the notebook's lock. Library edits (title, cover, tags) go through here
  /// instead of rebuilding the notebook from a copy read earlier, which
  /// undid any page saved in between. Returns the new metadata, or null when
  /// this device holds no copy.
  Future<Map<String, dynamic>?> patchStoredMetadata(String notebookId,
      Map<String, dynamic> Function(Map<String, dynamic> meta) patch) async {
    if (!await ensureLooseStore(notebookId)) return null;
    return _locked(notebookId, () async {
      final f = File(
          p.join(notebookStoreDir(notebookId), AppConfig.metadataFile));
      if (!await f.exists()) return null;
      final meta = (jsonDecode(await f.openString()) as Map)
          .cast<String, dynamic>();
      final next = patch(meta);
      await _writeStoreFileAtomic(f.path, utf8.encode(jsonEncode(next)));
      _emit(StoreWrite(notebookId, all: true));
      return next;
    });
  }

  /// Best-effort total byte size of the loose store, for the DB `file_size`
  /// column (previously the package length). Sums file lengths; 0 if no store.
  /// Recounted at most once a minute per notebook: a save would otherwise
  /// stat every file of the store, and only the trash screen shows the size.
  Future<int> looseStoreSize(String notebookId) async {
    final d = Directory(notebookStoreDir(notebookId));
    if (!await d.exists()) {
      _storeSizes.remove(notebookId);
      return 0;
    }
    final known = _storeSizes[notebookId];
    if (known != null &&
        DateTime.now().difference(known.at) < const Duration(minutes: 1)) {
      return known.bytes;
    }
    var total = 0;
    try {
      await for (final e in d.list(recursive: true)) {
        if (e is File && !e.path.endsWith('.tmp')) {
          total += await e.length();
        }
      }
    } catch (_) {/* best effort */}
    _storeSizes[notebookId] = (bytes: total, at: DateTime.now());
    return total;
  }

  final Map<String, ({int bytes, DateTime at})> _storeSizes = {};

  /// Ensure the loose store exists for [notebookId], lazily exploding the
  /// legacy `<id>.abelnote` into it on first access. Returns true if a loose
  /// store is available afterwards. No-op (returns true) if it already exists.
  Future<bool> ensureLooseStore(String notebookId) async {
    if (await hasLooseStore(notebookId)) return true;
    final legacy = File(localPath(notebookId));
    if (!await legacy.exists()) return false;
    try {
      final bytes = await legacy.openBytes();
      await explodeZipToLooseStore(notebookId, bytes);
      debugPrint('[FileService] Migrated $notebookId to loose store');
      return true;
    } catch (e) {
      debugPrint('[FileService] Loose-store migration failed for $notebookId: $e');
      return false;
    }
  }

  /// Delete the loose store directory for [notebookId] (best effort).
  Future<void> deleteLooseStore(String notebookId) async {
    _storeSizes.remove(notebookId);
    try {
      final d = Directory(notebookStoreDir(notebookId));
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {/* best effort */}
  }

  /// Checks whether a notebook is cached locally (loose store OR legacy file).
  Future<bool> hasLocalCopy(String notebookId) async {
    if (await hasLooseStore(notebookId)) return true;
    return File(localPath(notebookId)).exists();
  }

  /// Deletes a notebook's local data — both the loose store and the legacy file.
  Future<void> deleteNotebookFile(String notebookId) async {
    await deleteLooseStore(notebookId);
    final file = File(localPath(notebookId));
    if (await file.exists()) {
      await file.delete();
    }
  }

  // ── Sync Metadata DB ──

  /// Upserts notebook metadata in the local DB.
  ///
  /// The per-device flags ([local_only], [download_skipped]) are carried over
  /// from the existing row rather than taken as parameters. The upsert is a
  /// REPLACE, so every caller that forgot to pass them would silently reset
  /// them — and for `local_only` that means a notebook the user took off the
  /// cloud starts uploading again after one save.
  Future<void> upsertNotebookMeta({
    required String id,
    required String title,
    required String remotePath,
    String? etag,
    required DateTime localModifiedAt,
    DateTime? remoteModifiedAt,
    String syncStatus = 'synced',
    int? fileSize,
    int? coverColor,
    String? coverStyle,
    String? paperType,
    int pageCount = 0,
    DateTime? createdAt,
  }) async {
    final existing = await _db.query(
      'notebooks',
      columns: ['local_only', 'download_skipped', 'cover_style'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final flags = existing.isEmpty ? const <String, Object?>{} : existing.first;
    await _db.insert(
      'notebooks',
      {
        'id': id,
        'local_only': (flags['local_only'] as int?) ?? 0,
        'download_skipped': (flags['download_skipped'] as int?) ?? 0,
        'title': sealCell(title),
        'remote_path': sealCell(remotePath),
        'etag': etag,
        'local_modified_at': localModifiedAt.toUtc().toIso8601String(),
        'remote_modified_at': remoteModifiedAt?.toUtc().toIso8601String(),
        'sync_status': syncStatus,
        'file_size': fileSize,
        'cover_color': coverColor,
        // Callers without the metadata at hand pass null: keep the stored one.
        'cover_style': coverStyle ?? flags['cover_style'],
        'paper_type': paperType,
        'page_count': pageCount,
        'created_at': (createdAt ?? localModifiedAt).toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Updates only what a library card shows. Sync state is left as stored:
  /// a refresh working from an older snapshot of the row must not put back a
  /// status or etag that an upload settled in the meantime.
  Future<void> refreshNotebookCard({
    required String id,
    required String title,
    required DateTime localModifiedAt,
    required int? coverColor,
    String? coverStyle,
    required String? paperType,
    required int pageCount,
    DateTime? createdAt,
  }) async {
    await _db.update(
      'notebooks',
      {
        'title': sealCell(title),
        'local_modified_at': localModifiedAt.toUtc().toIso8601String(),
        'cover_color': coverColor,
        if (coverStyle != null) 'cover_style': coverStyle,
        'paper_type': paperType,
        'page_count': pageCount,
        if (createdAt != null) 'created_at': createdAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Rows as callers expect them, whatever form title and path are kept in.
  static List<Map<String, dynamic>> _openRows(List<Map<String, dynamic>> rows) =>
      [
        for (final r in rows)
          r['title'] is String && r['remote_path'] is String
              ? r
              : {
                  ...r,
                  'title': openCell(r['title']),
                  'remote_path': openCell(r['remote_path']),
                }
      ];

  /// Returns all locally-tracked notebook metadata rows.
  Future<List<Map<String, dynamic>>> getAllNotebookMeta() async {
    return _openRows(
        await _db.query('notebooks', orderBy: 'local_modified_at DESC'));
  }

  /// Returns metadata for a single notebook, or null.
  Future<Map<String, dynamic>?> getNotebookMeta(String id) async {
    final rows = await _db.query('notebooks', where: 'id = ?', whereArgs: [id]);
    return rows.isNotEmpty ? _openRows(rows).first : null;
  }

  /// Marks a notebook as dirty (needs sync).
  Future<void> markNotebookDirty(String notebookId) async {
    await _db.update(
      'notebooks',
      {'sync_status': 'modified', 'local_modified_at': stampNow().toIso8601String()},
      where: 'id = ?',
      whereArgs: [notebookId],
    );
  }

  /// Marks a notebook as synced with a new etag.
  Future<void> markNotebookSynced(String notebookId, String? etag) async {
    // A pull or a retry also lands here; while pages are recorded as never
    // pushed, the notebook is not synced whatever the server's state.
    final unpushed = (await dirtyPagesOf(notebookId)).isNotEmpty;
    await _db.update(
      'notebooks',
      {
        if (!unpushed) 'sync_status': 'synced',
        'etag': etag,
        'remote_modified_at': stampNow().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [notebookId],
    );
  }

  /// Invalidates the cached ETag on every notebook so the next sync cycle
  /// must re-fetch metadata + pages from the server. Used by the
  /// "Pulisci cache sync" recovery path when the local state is stuck
  /// (e.g. a partial pull left state.pages with fewer entries than
  /// document, and the fast-path HEAD keeps saying "nothing changed").
  /// Doesn't touch the .abelnote files themselves — only the sync bookkeeping.
  Future<int> invalidateAllEtags() async {
    return _db.update(
      'notebooks',
      {'etag': null},
      where: '1 = 1',
    );
  }

  /// Drops every notebook's claim on a remote server: `synced` → `modified`
  /// and the ETag cleared. Called on disconnect.
  ///
  /// The rows carry `remote_path` + `etag` but nothing that says WHICH server
  /// they came from. Left as `synced` after a disconnect, the next server the
  /// user connects — a different account, a different host, or the same
  /// account with a different base directory — reports "these notebooks are
  /// not on the server", and the library's remote-deletion cleanup HARD
  /// deletes them (DB row, loose store, .abelnote and snapshots, no trash).
  /// `modified` is the honest state after a disconnect: local content that no
  /// server owns. The cleanup skips those rows, and the pending-upload retry
  /// bootstraps them onto whatever server comes next (or just re-marks them
  /// synced when the delta folder is already there).
  ///
  /// Rows for notebooks this device does not hold are dropped instead. There
  /// is nothing local to keep: the content was only ever on the server the
  /// user just disconnected. Marking them `modified` like the rest would
  /// leave a card that cannot be opened (the new server has never heard of
  /// it) and that the deletion cleanup never removes, because it skips
  /// anything that isn't `synced`.
  Future<int> markAllNotebooksLocal() async {
    await _db.delete('notebooks', where: 'download_skipped != 0');
    return _db.update(
      'notebooks',
      {'sync_status': 'modified', 'etag': null, 'remote_modified_at': null},
      where: 'sync_status = ?',
      whereArgs: ['synced'],
    );
  }

  /// Marks a notebook as staying on this device, or lets it sync again.
  ///
  /// Local-only notebooks are skipped by every upload path AND by the
  /// library's remote-deletion cleanup: absent from the remote is their
  /// normal state, not evidence that the user deleted them elsewhere.
  Future<void> setNotebookLocalOnly(String id, bool localOnly) async {
    await _db.update(
      'notebooks',
      {'local_only': localOnly ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Points [id] at the server name it now has (renamed elsewhere).
  Future<void> setNotebookRemotePath(String id, String remotePath) async {
    await _db.update(
      'notebooks',
      {'remote_path': sealCell(remotePath)},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Whether [id] is kept on this device only.
  Future<bool> isNotebookLocalOnly(String id) async {
    final rows = await _db.query(
      'notebooks',
      columns: ['local_only'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    return (rows.first['local_only'] as int? ?? 0) == 1;
  }

  /// Marks a notebook as one this device should not download, or clears it.
  ///
  /// Per-device and never uploaded: the notebook stays on the remote and on
  /// the devices that do want it. Setting the flag does not delete anything —
  /// [evictLocalCopy] does that.
  ///
  /// [pending] marks a card this device has simply not fetched yet (first
  /// sync on a new device): unlike a user's opt-out, the background prefetch
  /// may bring it down.
  Future<void> setNotebookDownloadSkipped(String id, bool skipped,
      {bool pending = false}) async {
    await _db.update(
      'notebooks',
      {'download_skipped': !skipped ? 0 : (pending ? downloadPending : 1)},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Whether [id] is one this device was told not to download.
  Future<bool> isNotebookDownloadSkipped(String id) async {
    final rows = await _db.query(
      'notebooks',
      columns: ['download_skipped'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    return (rows.first['download_skipped'] as int? ?? 0) != 0;
  }

  /// `download_skipped` value of a card not fetched yet, as opposed to 1 (the
  /// user asked this device not to keep it).
  static const int downloadPending = 2;

  /// Notebooks waiting for their first download, most recently edited first.
  Future<List<({String id, String remotePath})>> pendingDownloads() async {
    final rows = await _db.query(
      'notebooks',
      columns: ['id', 'remote_path'],
      where: 'download_skipped = ?',
      whereArgs: [downloadPending],
      orderBy: 'local_modified_at DESC',
    );
    return [
      for (final r in rows)
        (id: r['id'] as String, remotePath: openCell(r['remote_path']) ?? ''),
    ];
  }

  /// Frees the local content of a notebook, keeping its library row.
  ///
  /// The opposite of [deleteNotebook]: the row survives so the card stays in
  /// the library and the user can get the notebook back by opening it, which
  /// downloads it from the remote. Refuses when the remote does not have
  /// everything: a notebook with unsynced changes, or one the user keeps off
  /// the cloud, has nowhere to come back from and evicting it would be a
  /// silent delete. Returns the bytes freed.
  Future<int> evictLocalCopy(String notebookId) async {
    final meta = await getNotebookMeta(notebookId);
    if (meta == null) return 0;
    if ((meta['local_only'] as int? ?? 0) == 1) {
      throw StateError('Refusing to evict a local-only notebook: the remote '
          'has no copy to restore from');
    }
    if ((meta['sync_status'] as String? ?? '') != 'synced') {
      throw StateError('Refusing to evict a notebook with unsynced changes');
    }
    final dirty = await _db.query(
      'dirty_pages',
      where: 'notebook_id = ?',
      whereArgs: [notebookId],
      limit: 1,
    );
    if (dirty.isNotEmpty) {
      throw StateError('Refusing to evict a notebook with dirty pages');
    }

    // Same lock every other writer takes: without it an in-flight autosave
    // recreates the loose store right after we delete it, leaving a partial
    // store that shadows a notebook we have just declared absent.
    final prev = _saveLocks[notebookId];
    final completer = Completer<void>();
    _saveLocks[notebookId] = completer.future;
    try {
      if (prev != null) {
        try { await prev; } catch (_) {}
      }
      final freed = await localFootprintBytes(notebookId);
      await deleteNotebookFile(notebookId);
      // Snapshots are local history of a notebook that is no longer here.
      try {
        final dir = Directory(p.join(_snapshotsDir, notebookId));
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (_) {}
      await _db.update(
        'notebooks',
        {'download_skipped': 1, 'file_size': null},
        where: 'id = ?',
        whereArgs: [notebookId],
      );
      return freed;
    } finally {
      completer.complete();
      if (identical(_saveLocks[notebookId], completer.future)) {
        _saveLocks.remove(notebookId);
      }
    }
  }

  /// Bytes a notebook occupies on this device: loose store, legacy file and
  /// snapshots together. Best effort — used to tell the user what evicting
  /// it frees.
  Future<int> localFootprintBytes(String notebookId) async {
    var total = 0;
    Future<void> addDir(Directory d) async {
      if (!await d.exists()) return;
      await for (final e in d.list(recursive: true, followLinks: false)) {
        if (e is File) {
          try { total += await e.length(); } catch (_) {}
        }
      }
    }
    await addDir(Directory(notebookStoreDir(notebookId)));
    await addDir(Directory(p.join(_snapshotsDir, notebookId)));
    final legacy = File(localPath(notebookId));
    if (await legacy.exists()) {
      try { total += await legacy.length(); } catch (_) {}
    }
    return total;
  }

  /// Returns all notebook IDs that need syncing.
  Future<List<Map<String, dynamic>>> getDirtyNotebooks() async {
    return _openRows(await _db.query(
      'notebooks',
      // local_only rows are never "pending upload": there is nowhere they
      // are meant to go.
      where: 'sync_status != ? AND local_only = 0',
      whereArgs: ['synced'],
    ));
  }

  /// Tracks a dirty page for a notebook.
  Future<void> addDirtyPage(String notebookId, String pageId) async {
    await _db.insert(
      'dirty_pages',
      {
        'notebook_id': notebookId,
        'page_id': pageId,
        'modified_at': stampNow().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Records pages (and `asset:<id>` entries) whose upload failed, so they
  /// survive closing the notebook and are pushed when it is next opened.
  Future<void> addDirtyPages(String notebookId, Iterable<String> keys) async {
    final now = stampNow().toIso8601String();
    final batch = _db.batch();
    for (final k in keys) {
      batch.insert(
        'dirty_pages',
        {
          'notebook_id': notebookId,
          'page_id': sealDirtyKey(k),
          'modified_at': now
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<Set<String>> dirtyPagesOf(String notebookId) async {
    final rows = await _db.query('dirty_pages',
        columns: ['page_id'],
        where: 'notebook_id = ?',
        whereArgs: [notebookId]);
    return {for (final r in rows) openDirtyKey(r['page_id'] as String)};
  }

  /// Clears all dirty pages for a notebook (after successful sync).
  /// Clears only [keys]: ones recorded meanwhile stay pending.
  Future<void> clearDirtyPagesOf(String notebookId, Set<String> keys) async {
    for (final k in keys) {
      await _db.delete(
        'dirty_pages',
        where: 'notebook_id = ? AND page_id IN (?, ?)',
        whereArgs: [notebookId, k, sealDirtyKey(k)],
      );
    }
    await _dropPageBases(notebookId,
        keys.where((k) => k.endsWith('.json') && !k.contains(':')));
  }

  Future<void> clearDirtyPages(String notebookId) async {
    await _db.delete(
      'dirty_pages',
      where: 'notebook_id = ?',
      whereArgs: [notebookId],
    );
    await _dropPageBases(notebookId);
  }

  /// Deletes a notebook from the DB and local file.
  Future<void> deleteNotebook(String notebookId) async {
    await _db.delete('notebooks', where: 'id = ?', whereArgs: [notebookId]);
    await _db.delete('dirty_pages', where: 'notebook_id = ?', whereArgs: [notebookId]);
    await deleteNotebookFile(notebookId);
    // Also clean up any rolling snapshots for this notebook.
    try {
      final dir = Directory(p.join(_snapshotsDir, notebookId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
    _emit(StoreWrite(notebookId, removed: true));
  }

  // ── Trash (soft-delete with restore) ──

  /// Moves a notebook into the trash, preserving its metadata row for restore.
  ///
  /// Returns the opaque trash id that can be passed to [restoreFromTrash].
  /// Does NOT delete remote files — caller is responsible for deciding what
  /// to sync.
  Future<String?> moveNotebookToTrash(String notebookId) async {
    // Serialised via _saveLocks like every other writer: without the lock an
    // in-flight autosave could recreate the loose store between our snapshot
    // and deleteLooseStore, leaving an orphaned partial store that shadows
    // the .abelnote at the next restore (readNotebookFile prefers the store).
    final prev = _saveLocks[notebookId];
    final completer = Completer<void>();
    _saveLocks[notebookId] = completer.future;
    try {
      if (prev != null) {
        try { await prev; } catch (_) {}
      }
      // Capture the CURRENT content as a single .abelnote. readNotebookFile
      // resolves the live loose store first (the source of truth), falling back
      // to the legacy file — so trashing a notebook edited since migration
      // preserves the latest content, not a stale pre-migration ZIP.
      final bytes = await _readNotebookFileUnlocked(notebookId);
      if (bytes == null) {
        // Nothing to preserve; still purge any stray store + DB below.
        await deleteLooseStore(notebookId);
        await _db.delete('notebooks', where: 'id = ?', whereArgs: [notebookId]);
        await _db.delete('dirty_pages', where: 'notebook_id = ?', whereArgs: [notebookId]);
        _emit(StoreWrite(notebookId, removed: true));
        return null;
      }

      final meta = await getNotebookMeta(notebookId);
      final stamp = DateTime.now().millisecondsSinceEpoch.toString();
      final trashId = '${notebookId}_$stamp';
      final destFile = File(p.join(_trashDir, '$trashId${AppConfig.storageExtension}'));
      final metaFile = File(p.join(_trashDir, '$trashId.meta.json'));

      // Atomic writes, meta BEFORE data: a crash between the two leaves a
      // meta without its .abelnote, which listTrash skips gracefully (and the
      // live notebook hasn't been deleted yet). The old order left an
      // invisible orphan .abelnote the UI could never restore or clean up.
      await _writeStoreFileAtomic(
          metaFile.path,
          utf8.encode(jsonEncode({
            'originalId': notebookId,
            'deletedAt': stampNow().toIso8601String(),
            'meta': meta,
          })));
      await _writeStoreFileAtomic(destFile.path, bytes);
      // Remove both representations of the live notebook.
      await deleteLooseStore(notebookId);
      final legacy = File(localPath(notebookId));
      if (await legacy.exists()) await legacy.delete();

      // Purge DB so library stops showing it.
      await _db.delete('notebooks', where: 'id = ?', whereArgs: [notebookId]);
      await _db.delete('dirty_pages', where: 'notebook_id = ?', whereArgs: [notebookId]);
      _emit(StoreWrite(notebookId, removed: true));
      return trashId;
    } finally {
      completer.complete();
      if (identical(_saveLocks[notebookId], completer.future)) {
        _saveLocks.remove(notebookId);
      }
    }
  }

  /// Lists items currently in the trash, newest first.
  Future<List<TrashEntry>> listTrash() async {
    final dir = Directory(_trashDir);
    if (!await dir.exists()) return const [];
    final out = <TrashEntry>[];
    await for (final entry in dir.list()) {
      if (entry is! File || !entry.path.endsWith('.meta.json')) continue;
      try {
        final json = jsonDecode(await entry.openString()) as Map<String, dynamic>;
        final trashId = p.basenameWithoutExtension(entry.path).replaceAll('.meta', '');
        final data = File(p.join(_trashDir, '$trashId${AppConfig.storageExtension}'));
        if (!await data.exists()) continue;
        out.add(TrashEntry(
          trashId: trashId,
          originalId: json['originalId'] as String? ?? trashId,
          deletedAt: DateTime.tryParse(json['deletedAt'] as String? ?? '') ?? DateTime.now(),
          meta: (json['meta'] as Map?)?.cast<String, dynamic>(),
        ));
      } catch (e) {
        unawaited(CrashLogger.append('[Trash] ${p.basename(entry.path)} '
            'FAILED to read: ${e.runtimeType}'));
      }
    }
    out.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return out;
  }

  /// Restores a trashed notebook. Returns the restored metadata row, or null
  /// if the trash entry is missing.
  Future<Map<String, dynamic>?> restoreFromTrash(String trashId) async {
    final dataFile = File(p.join(_trashDir, '$trashId${AppConfig.storageExtension}'));
    final metaFile = File(p.join(_trashDir, '$trashId.meta.json'));
    if (!await dataFile.exists() || !await metaFile.exists()) return null;

    final json = jsonDecode(await metaFile.openString()) as Map<String, dynamic>;
    final originalId = json['originalId'] as String;
    final meta = (json['meta'] as Map?)?.cast<String, dynamic>();

    final bytes = await dataFile.openBytes();
    // Under the per-notebook lock: purge any leftover loose store BEFORE
    // writing the legacy file. readNotebookFile always prefers the store, so
    // an orphaned/partial store (e.g. from a pre-lock trash race) would
    // shadow the restored content. Store-delete-first is safe: the trash
    // files are only removed at the end, so a crash in between loses nothing.
    final prev = _saveLocks[originalId];
    final completer = Completer<void>();
    _saveLocks[originalId] = completer.future;
    try {
      if (prev != null) {
        try { await prev; } catch (_) {}
      }
      await deleteLooseStore(originalId);
      // Restore the .abelnote file (atomically — a crash mid-write must not
      // leave a truncated live file that bricks the next open).
      await _writeNotebookAtomic(originalId, bytes);
      _emit(StoreWrite(originalId, all: true));
    } finally {
      completer.complete();
      if (identical(_saveLocks[originalId], completer.future)) {
        _saveLocks.remove(originalId);
      }
    }

    // Restore DB row with a `modified` sync status so it re-syncs to remote.
    if (meta != null) {
      await upsertNotebookMeta(
        id: meta['id'] as String,
        title: meta['title'] as String? ?? 'Restored',
        remotePath: meta['remote_path'] as String? ?? '',
        etag: meta['etag'] as String?,
        localModifiedAt: DateTime.tryParse(meta['local_modified_at'] as String? ?? '') ?? DateTime.now(),
        remoteModifiedAt: meta['remote_modified_at'] != null
            ? DateTime.tryParse(meta['remote_modified_at'] as String)
            : null,
        syncStatus: 'modified', // needs re-upload; remote copy was deleted
        fileSize: meta['file_size'] as int?,
        coverColor: meta['cover_color'] as int?,
        coverStyle: meta['cover_style'] as String?,
        paperType: meta['paper_type'] as String?,
        pageCount: meta['page_count'] as int? ?? 0,
        createdAt: DateTime.tryParse(meta['created_at'] as String? ?? '') ?? DateTime.now(),
      );
    }

    await dataFile.delete();
    await metaFile.delete();
    return meta;
  }

  /// Permanently deletes a single trash entry.
  Future<void> purgeTrashEntry(String trashId) async {
    final dataFile = File(p.join(_trashDir, '$trashId${AppConfig.storageExtension}'));
    final metaFile = File(p.join(_trashDir, '$trashId.meta.json'));
    if (await dataFile.exists()) await dataFile.delete();
    if (await metaFile.exists()) await metaFile.delete();
  }

  /// Permanently deletes all trash entries.
  Future<void> emptyTrash() async {
    final dir = Directory(_trashDir);
    if (!await dir.exists()) return;
    await for (final entry in dir.list()) {
      try {
        await entry.delete(recursive: true);
      } catch (e) {
        unawaited(CrashLogger.append('[Trash] ${p.basename(entry.path)} '
            'FAILED to delete: ${e.runtimeType}'));
      }
    }
  }

  /// Closes the database. Call on app shutdown.
  Future<void> dispose() async {
    await _writes.close();
    await _db.close();
  }
}

/// Represents one item currently in the trash.
class TrashEntry {
  final String trashId;
  final String originalId;
  final DateTime deletedAt;
  final Map<String, dynamic>? meta;

  const TrashEntry({
    required this.trashId,
    required this.originalId,
    required this.deletedAt,
    required this.meta,
  });

  String get title => meta?['title'] as String? ?? '';
  int get coverColor => meta?['cover_color'] as int? ?? 0xFF1565C0;
}


/// A loose store being written from a download; see
/// [FileService.beginStoreBuild].
class StoreBuild {
  StoreBuild._(this._fs, this.notebookId, this._dir, this._tmpDir, this._oldDir);

  final FileService _fs;
  final String notebookId;
  final String _dir, _tmpDir, _oldDir;
  int _bytes = 0;
  bool _closed = false;

  /// Bytes written so far.
  int get bytes => _bytes;

  Future<void> _put(String relative, List<int> data) async {
    if (_closed) throw StateError('store build of $notebookId is closed');
    final out = File(p.join(
        _tmpDir, NamedFolder.converted(relative, LocalVault.sealing)));
    final parent = Directory(p.dirname(out.path));
    if (!await parent.exists()) await parent.create(recursive: true);
    // Flushed: the swap must never expose a store of empty files.
    await out.sealBytes(data, flush: true);
    _bytes += data.length;
  }

  Future<void> addPage(String fileName, List<int> bytes) =>
      _put('${AppConfig.pagesDir}/$fileName', bytes);

  Future<void> addAsset(String name, List<int> bytes) =>
      _put('${AppConfig.assetsDir}/$name', bytes);

  /// Writes metadata, document and symbols, then swaps the store in under
  /// the notebook's lock.
  Future<void> finish({
    required List<int> metadataJson,
    required List<int> documentJson,
    List<int>? symbolsJson,
  }) async {
    await _put(AppConfig.metadataFile, metadataJson);
    await _put(AppConfig.documentFile, documentJson);
    if (symbolsJson != null) await _put('symbols.json', symbolsJson);
    _closed = true;
    await _fs._locked(notebookId, () async {
      try {
        await _fs._swapInStoreUnlocked(_dir, _tmpDir, _oldDir);
      } catch (e) {
        await _fs._undoSwapUnlocked(_dir, _tmpDir, _oldDir);
        rethrow;
      }
      _fs._emit(StoreWrite(notebookId, all: true));
    });
  }

  /// Drops what was written; the old store stays as it was.
  Future<void> abort() async {
    _closed = true;
    try {
      final t = Directory(_tmpDir);
      if (await t.exists()) await t.delete(recursive: true);
    } catch (_) {}
  }
}
