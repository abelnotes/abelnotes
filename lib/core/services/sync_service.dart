import 'dart:async';
import 'dart:convert';
import 'package:abelnotes/core/services/zip_guard.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasNotifier, decodePageBytes, encodePageBytes;
import 'package:abelnotes/features/canvas/data/pdf_sources.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/request_gate.dart';
import 'package:abelnotes/core/services/webdav_batch.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/core/sync/device_id.dart';
import 'package:abelnotes/core/sync/stroke_ops_remote.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/named_folder.dart';

/// A whole notebook as read from its delta folder.
typedef ExplodedNotebook = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  List<Map<String, dynamic>> symbolLibraries,
  // Server version of each page received, from the listing taken before
  // the downloads: never newer than the bytes, so safe as a pull baseline.
  Map<String, String> pageEtags,
});

/// Thrown when the notebook has no local copy and no server is reachable
/// to download it. Typed (instead of a bare `Exception(message)`) so the
/// opener can show a localized message to the user.
class NoLocalCopyOfflineException implements Exception {
  @override
  String toString() =>
      'NoLocalCopyOfflineException: no local copy and not connected to a server';
}

/// Engine di sincronizzazione offline-first.
///
/// Strategia:
/// 1. Ogni modifica va prima in locale (immediata)
/// 2. Le pagine modificate vengono marcate "dirty"
/// 3. Upload solo delle pagine dirty (delta sync)
/// 4. Conflict detection via ETag comparison
/// Files received so far, of how many.
typedef DownloadProgress = void Function(int done, int total);

class SyncService {
  final RemoteStore? _remoteOrNull;
  final Set<String> _explodedDirsReady = {}; // notebook IDs with confirmed folders
  // Delta folders known to hold metadata.json. Separate from the MKCOL cache:
  // an upload that failed after MKCOL left an empty folder that
  // deltaFolderExists called alive, and callers marked the notebook synced.
  final Set<String> _deltaCommitted = {};
  // The shared `_delta/` parent is known to exist on the server.
  bool _deltaRootReady = false;

  SyncService(this._remoteOrNull, [FileService? fileService]);

  /// True when no server is connected (local-only mode): every pure ZIP /
  /// loose-store helper still works, only genuine network calls are blocked.
  bool get isOffline => _remoteOrNull == null;

  /// [downloadExplodedFull], or the package of a notebook nobody edited since
  /// it was uploaded: that one has no delta folder yet.
  Future<ExplodedNotebook> downloadWhole(
      String notebookId, String remotePath,
      {DownloadProgress? onProgress}) async {
    try {
      return await downloadExplodedFull(notebookId, onProgress: onProgress);
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404 ||
          remotePath.isEmpty ||
          await deltaFolderExists(notebookId, fresh: true)) {
        rethrow;
      }
    }
    final c = parsePackage(await _remote.downloadFile(remotePath,
        timeoutSeconds: AppConfig.webdavLargeDownloadTimeoutSeconds));
    if (c.metadata.id != notebookId) {
      throw RemoteStoreException('$remotePath holds another notebook', 404);
    }
    return (
      metadata: c.metadata,
      document: c.document,
      pages: c.pages,
      assets: c.assets,
      symbolLibraries: c.symbolLibraries,
      pageEtags: const <String, String>{},
    );
  }

  /// [downloadExplodedFull], given up as soon as the server is found silent.
  Future<ExplodedNotebook> downloadWhileReachable(String notebookId) =>
      whileReachable(_remoteOrNull, downloadExplodedFull(notebookId));

  /// Network client. Throws [NoRemoteException] in local-only mode. Pure
  /// helpers (createNotebookPackage, extractNotebookContents,
  /// loadLooseStoreFromDisk, parseNotebookMetadata, buildPackageBytes) never
  /// touch this, so they run offline; only real network operations reach it.
  RemoteStore get remote => _remote;
  RemoteStore get _remote => _remoteOrNull ?? (throw NoRemoteException());

  /// Stroke delta chunks of this server (see StrokeOps); unused while off.
  @visibleForTesting
  late final StrokeOpsRemote strokeOps =
      StrokeOpsRemote(_remote, device: DeviceId.loaded);

  // ── Integrity Protection ──

  /// Validates that a byte buffer is a well-formed ZIP with the required
  /// notebook archive entries (metadata.json + document.json).
  /// Throws [CorruptedArchiveException] on failure.
  static void validateNotebookArchive(Uint8List data, {String context = ''}) {
    if (data.length < 22) {
      throw CorruptedArchiveException(
        'Archive too small (${data.length} bytes)${context.isNotEmpty ? ' [$context]' : ''}',
      );
    }
    // Quick check: ZIP magic number
    if (data[0] != 0x50 || data[1] != 0x4B) {
      throw CorruptedArchiveException(
        'Not a ZIP file (bad magic)${context.isNotEmpty ? ' [$context]' : ''}',
      );
    }
    // Full parse to find End of Central Directory
    try {
      final archive = decodeNotebookArchive(data);
      final hasMetadata = archive.findFile(AppConfig.metadataFile) != null;
      final hasDocument = archive.findFile(AppConfig.documentFile) != null;
      if (!hasMetadata || !hasDocument) {
        throw CorruptedArchiveException(
          'Missing required files (metadata=$hasMetadata, document=$hasDocument)'
          '${context.isNotEmpty ? ' [$context]' : ''}',
        );
      }
    } on CorruptedArchiveException {
      rethrow;
    } catch (e) {
      throw CorruptedArchiveException(
        'ZIP parse failed: $e${context.isNotEmpty ? ' [$context]' : ''}',
      );
    }
  }

  /// True for asset types that are already internally compressed (PNG,
  /// JPEG, PDF, ...). Deflating them again inside the .abelnote ZIP is the
  /// dominant CPU cost of every local autosave on image-heavy notebooks
  /// and yields a ~0-3% size gain — such entries are STOREd instead.
  /// Page/metadata JSON keeps normal deflate (it compresses 5-10×).
  static bool isPrecompressedAsset(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return false;
    switch (name.substring(dot + 1).toLowerCase()) {
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
      case 'gif':
      case 'heic':
      case 'heif':
      case 'avif':
      case 'pdf':
      case 'zip':
        return true;
    }
    return false;
  }

  /// Crea un pacchetto .abelnote da metadata, document e pagine.
  ///
  /// [preEncodedPages] è una cache opzionale di `fileName -> jsonBytes`: se la
  /// pagina è presente qui, i suoi byte verranno riusati senza rifare
  /// `jsonEncode`, che per pagine con molti stroke è l'overhead dominante.
  /// Le pagine non presenti nella cache vengono codificate normalmente.
  Uint8List createNotebookPackage({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
    Map<String, Uint8List>? preEncodedPages,
  }) {
    final archive = Archive();

    // metadata.json
    final metadataBytes = utf8.encode(jsonEncode(metadata.toJson()));
    archive.addFile(ArchiveFile(
      AppConfig.metadataFile,
      metadataBytes.length,
      metadataBytes,
    ));

    // document.json
    final documentBytes = utf8.encode(jsonEncode(document.toJson()));
    archive.addFile(ArchiveFile(
      AppConfig.documentFile,
      documentBytes.length,
      documentBytes,
    ));

    // pages/
    for (final entry in pages.entries) {
      final cached = preEncodedPages?[entry.key];
      final pageBytes = cached ?? encodePageBytes(entry.value);
      archive.addFile(ArchiveFile(
        '${AppConfig.pagesDir}/${entry.key}',
        pageBytes.length,
        pageBytes,
      ));
    }

    // assets/
    if (assets != null) {
      for (final entry in assets.entries) {
        archive.addFile(ArchiveFile(
          '${AppConfig.assetsDir}/${entry.key}',
          entry.value.length,
          entry.value,
        )..compress = !isPrecompressedAsset(entry.key));
      }
    }

    // symbols.json
    if (symbolLibraries != null && symbolLibraries.isNotEmpty) {
      final symbolsBytes = utf8.encode(jsonEncode(symbolLibraries));
      archive.addFile(ArchiveFile(
        'symbols.json',
        symbolsBytes.length,
        symbolsBytes,
      ));
    }

    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  /// Parsa un archivio .abelnote scaricato.
  ({NotebookMetadata metadata, DocumentStructure document})
      _parseNotebookArchive(Uint8List data) {
    final archive = decodeNotebookArchive(data);

    // Estrai metadata.json
    final metadataFile = archive.findFile(AppConfig.metadataFile);
    if (metadataFile == null) {
      throw Exception('Invalid .abelnote: missing ${AppConfig.metadataFile}');
    }
    final metadataJson = jsonDecode(
      utf8.decode(metadataFile.content as List<int>),
    );
    final metadata =
        NotebookMetadata.fromJson(metadataJson as Map<String, dynamic>);

    // Estrai document.json
    final documentFile = archive.findFile(AppConfig.documentFile);
    if (documentFile == null) {
      throw Exception('Invalid .abelnote: missing ${AppConfig.documentFile}');
    }
    final documentJson = jsonDecode(
      utf8.decode(documentFile.content as List<int>),
    );
    final document =
        DocumentStructure.fromJson(documentJson as Map<String, dynamic>);

    return (metadata: metadata, document: document);
  }

  /// Public wrapper for parsing .abelnote metadata from raw bytes.
  /// Used by the library to read from local cache.
  ({NotebookMetadata metadata, DocumentStructure document})
      parseNotebookMetadata(Uint8List data) => _parseNotebookArchive(data);

  /// Parse .abelnote metadata off the main thread using compute().
  static Future<NotebookMetadata> parseNotebookMetadataIsolate(Uint8List data) {
    return compute(_parseMetadataInIsolate, data);
  }

  static NotebookMetadata _parseMetadataInIsolate(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final metadataFile = archive.findFile(AppConfig.metadataFile);
    if (metadataFile == null) {
      throw Exception('Missing ${AppConfig.metadataFile}');
    }
    final json = jsonDecode(utf8.decode(metadataFile.content as List<int>));
    return NotebookMetadata.fromJson(json as Map<String, dynamic>);
  }

  /// Lista i notebook .abelnote presenti sul server nella cartella base.
  /// Throws on network/server errors so the UI can show them.
  Future<List<RemoteItem>> listRemoteNotebooks() async =>
      notebooksIn(await listRemoteRoot());

  /// Everything directly under the remote base directory.
  Future<List<RemoteItem>> listRemoteRoot() async {
    // List first: an unconditional MKCOL logs a 405 on the server every sync.
    try {
      return _noteDeltaRoot(await _remote.listDirectory(_remote.basePath));
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    await _remote.ensureBaseDirectory();
    return _noteDeltaRoot(await _remote.listDirectory(_remote.basePath));
  }

  List<RemoteItem> _noteDeltaRoot(List<RemoteItem> root) {
    const name = AppConfig.deltaSyncDir;
    _deltaRootReady = root.any((i) =>
        i.isDirectory &&
        i.name.replaceAll('/', '') == name.replaceAll('/', ''));
    return root;
  }

  /// Accepts both spellings even though uploads still write
  /// storageExtension: a notebook put there by hand, or by a future version
  /// that renames remote files, must not go missing.
  static List<RemoteItem> notebooksIn(Iterable<RemoteItem> root) => root
      .where((item) => !item.isDirectory && AppConfig.isNotebookPath(item.name))
      .toList();

  /// Upload di un notebook completo sul server.
  /// Extract symbol libraries from an .abelnote archive.
  List<Map<String, dynamic>> extractSymbolLibraries(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final symbolsFile = archive.findFile('symbols.json');
    if (symbolsFile == null) return [];
    try {
      final json = jsonDecode(utf8.decode(symbolsFile.content as List<int>));
      return (json as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<String?> uploadNotebook({
    required String remotePath,
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
  }) async {
    final package = createNotebookPackage(
      metadata: metadata,
      document: document,
      pages: pages,
      assets: assets,
      symbolLibraries: symbolLibraries,
    );

    // ── Pre-upload validation ──
    validateNotebookArchive(package, context: 'pre-upload ${metadata.title}');
    debugPrint('[Sync] Validated package for "${metadata.title}": '
        '${package.length} bytes, uploading...');

    final etag = await _remote.uploadFile(remotePath, package);

    // ── Post-upload size verification ──
    try {
      final remoteSize = await _remote.getContentLength(remotePath);
      if (remoteSize != null && remoteSize != package.length) {
        debugPrint('[Sync] WARNING: Upload size mismatch for '
            '"${metadata.title}": local=${package.length}, '
            'remote=$remoteSize — deleting corrupted upload!');
        // Remove the corrupted file so other devices don't download it.
        try {
          await _remote.delete(remotePath);
        } catch (_) {}
        throw CorruptedArchiveException(
          'Upload size mismatch: expected ${package.length} bytes, '
          'server has $remoteSize bytes. Upload corrupted and removed.',
        );
      }
      debugPrint('[Sync] Upload verified for "${metadata.title}": '
          '$remoteSize bytes on server.');
    } catch (e) {
      if (e is CorruptedArchiveException) rethrow;
      // Non-critical: size check failed but upload itself succeeded
      debugPrint('[Sync] Could not verify upload size: $e');
    }

    return etag;
  }

  // ══════════════════════════════════════════════════════════════
  //  DELTA SYNC — exploded per-page storage on server
  // ══════════════════════════════════════════════════════════════

  /// Remote folder for a notebook's exploded files.
  /// Layout:  /HandWriter/.sync/<id>/metadata.json
  ///          /HandWriter/.sync/<id>/document.json
  ///          /HandWriter/.sync/<id>/pages/page_001.json
  ///          /HandWriter/.sync/<id>/assets/images/foo.png
  ///          /HandWriter/.sync/<id>/symbols.json
  String _deltaDir(String notebookId) =>
      '${_remote.basePath}${AppConfig.deltaSyncDir}$notebookId/';

  /// Forgets what this session cached about a notebook's server folder, so
  /// re-uploading it (a restore after a delete elsewhere) recreates it.
  void forgetNotebook(String notebookId) {
    _explodedDirsReady.remove(notebookId);
    _deltaCommitted.remove(notebookId);
    _remote.forgetCached(_deltaDir(notebookId));
    if (StrokeOps.read) strokeOps.forget(notebookId);
    _docGates.remove(notebookId);
  }

  /// Creates the exploded folder structure on the server (idempotent).
  /// Throws if any directory creation fails (except 405 = already exists).
  Future<void> _ensureDeltaDir(String notebookId) async {
    if (_explodedDirsReady.contains(notebookId)) return;
    final dir = _deltaDir(notebookId);
    debugPrint('[Sync] Ensuring delta dir: $dir');

    // MKCOL tolerates 405 (already exists) inside createDirectory().
    // Only catch RemoteStoreException with 405 — propagate real errors.
    // Skipped once the parent is known: each 405 is an error line on the server.
    if (!_deltaRootReady) {
      try {
        await _remote.createDirectory(
            '${_remote.basePath}${AppConfig.deltaSyncDir}');
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 405) rethrow;
      }
      _deltaRootReady = true;
    }
    // These are critical — propagate real errors.
    await _remote.createDirectory(dir);
    await _remote.createDirectory('${dir}pages/');
    await _remote.createDirectory('${dir}assets/');

    _explodedDirsReady.add(notebookId);
  }

  /// Mirrors the notebook's `sources/` folder (source PDFs of imported
  /// pages) with the server. Its files are immutable, so each side just
  /// gets what the other lacks; PDFs travel before the indexes naming them.
  /// A `<id>.gone` marker on either side retires that import everywhere.
  /// Returns whether the local folder changed.
  Future<bool> syncPdfSources(String notebookId, PdfSourceStore local) async {
    final dir = '${_deltaDir(notebookId)}$kPdfSourcesDir/';
    Set<String> remote;
    try {
      remote = {
        for (final i in await _remote.listDirectory(dir))
          if (!i.isDirectory) i.name,
      };
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) rethrow;
      remote = {};
    }
    final mine = await local.list();
    final gone = {
      for (final n in {...mine, ...remote})
        if (n.endsWith(kGoneSuffix)) pdfSourceIdOf(n),
    };
    bool retired(String n) =>
        !n.endsWith(kGoneSuffix) && gone.contains(pdfSourceIdOf(n));
    int pdfFirst(String a, String b) =>
        (a.endsWith('.json') ? 1 : 0) - (b.endsWith('.json') ? 1 : 0);

    var changed = false;
    for (final n in mine.where(retired)) {
      await local.delete(n);
      changed = true;
    }
    for (final n in remote.where(retired)) {
      try {
        await _remote.delete('$dir$n');
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 404) rethrow;
      }
    }

    final up = mine
        .where((n) => !retired(n))
        .toSet()
        .difference(remote)
        .toList()
      ..sort(pdfFirst);
    if (up.isNotEmpty) {
      await _ensureDeltaDir(notebookId);
      try {
        await _remote.createDirectory(dir);
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 405) rethrow;
      }
      for (final name in up) {
        final bytes = await local.read(name);
        if (bytes != null) await _remote.uploadFile('$dir$name', bytes);
      }
    }

    final down = remote
        .difference(mine)
        .where((n) =>
            PdfSourceIndex.isSafeName(n) && !n.endsWith('.tmp') && !retired(n))
        .toList()
      ..sort(pdfFirst);
    for (final name in down) {
      final bytes = name.endsWith(kGoneSuffix)
          ? Uint8List(0)
          : await _remote.downloadFile('$dir$name');
      await local.writeFile(name, bytes);
      changed = true;
    }
    return changed;
  }

  /// Whether [remotePath] is on the server. A backend that can't tell
  /// (WebDAV maps errors to null) reads as absent.
  Future<bool> remoteFileExists(String remotePath) async =>
      (await _remote.getFileInfo(remotePath)) != null;

  /// Upload the full .abelnote ZIP to the server at the given remotePath.
  /// This keeps the ZIP in sync with the delta folder so other devices
  /// that download the .abelnote can see the latest changes.
  Future<String?> uploadNotebookZip(String remotePath, Uint8List package) async {
    return _remote.uploadFile(remotePath, package);
  }

  /// False once the server answered 412 to the very version it holds: it
  /// does not honour If-Match, so page uploads go back to plain PUTs.
  bool _conditionalPagePuts = true;

  /// document.json of a notebook never synced from here: only if absent.
  Future<String?> _createDocument(
      String path, Uint8List bytes, int timeoutSeconds) async {
    try {
      return await _remote.uploadFileConditional(path, bytes,
          ifAbsent: true, timeoutSeconds: timeoutSeconds);
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 412) throw const _PageMovedOnServer();
      rethrow;
    }
  }

  /// PUT that only lands over [base], the server version this edit started
  /// from. Throws [_PageMovedOnServer] when another device wrote since.
  Future<String?> _putPageIfUnchanged(
      String path, Uint8List bytes, String base, int timeoutSeconds) async {
    try {
      return await _remote.uploadFileAtomic(path, bytes,
          ifMatchVersion: base, timeoutSeconds: timeoutSeconds);
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 412) rethrow;
      String? now;
      var absent = false;
      try {
        now = await _remote.getVersion(path);
        absent = now == null;
      } on RemoteStoreException catch (e) {
        absent = e.statusCode == 404;
      } catch (_) {/* unreachable: treat as moved */}
      if (now != null && _sameVersion(now, base)) {
        _conditionalPagePuts = false;
        debugPrint('[Sync] Server ignores If-Match on $path; '
            'page uploads fall back to plain PUT');
        return _remote.uploadFileAtomic(path, bytes,
            timeoutSeconds: timeoutSeconds);
      }
      // Gone while the page list still names it. A device deleting the page
      // removes the file a few seconds before its new list lands; a file
      // still missing after [lostPageGrace] is lost, and merging would never
      // change that: every retry failed the same way, forever.
      if (absent) {
        final since = _absentSince.putIfAbsent(path, DateTime.now);
        if (DateTime.now().difference(since) >= lostPageGrace &&
            await _stillListed(path)) {
          _absentSince.remove(path);
          debugPrint('[Sync] $path lost on the server: restoring it');
          return _remote.uploadFileAtomic(path, bytes,
              timeoutSeconds: timeoutSeconds);
        }
      } else {
        _absentSince.remove(path);
      }
      throw const _PageMovedOnServer();
    }
  }

  /// Chunk baseline fingerprints of [notebookId], to keep for a later session.
  Map<String, ({String version, String print})> opsPrints(String notebookId) =>
      strokeOps.prints(notebookId);

  /// Fingerprints kept by an earlier session (StrokeOpsRemote.offerSeeds).
  void offerOpsSeeds(String notebookId,
          Map<String, ({String version, String print})> prints) =>
      strokeOps.offerSeeds(notebookId, prints);

  /// Readers gate of each notebook as its document.json last read or
  /// written here said it (README.md, "Readers gate").
  final Map<String, ({String? version, int? since})> _docGates = {};

  void _recordDocGate(String notebookId, String? version, List<int> docBytes) =>
      _docGates[notebookId] = (
        version: version?.replaceAll('"', ''),
        since: readersSinceOf(docBytes),
      );

  /// Whether this service may write chunks for [notebookId], as far as it
  /// knows without asking the server; null when it does not know yet.
  bool? chunkWritesOpen(String notebookId) {
    if (!StrokeOps.writing) return false;
    final g = _docGates[notebookId];
    return g == null ? null : readersGateOpen(g.since);
  }

  /// The gate time of the document.json a push over [docBase] replaces:
  /// cached when known for that version, else read from the server.
  Future<int?> _readersSinceFor(
      String notebookId, String dir, String? docBase) async {
    final g = _docGates[notebookId];
    if (g != null &&
        g.version != null &&
        docBase != null &&
        _sameVersion(g.version!, docBase)) {
      return g.since;
    }
    try {
      final bytes = await _remote.downloadFile('${dir}document.json');
      _recordDocGate(notebookId, null, bytes);
      return readersSinceOf(bytes);
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// The chunk for [page] when one may replace the page write (design:
  /// lib/core/sync/README.md, "Push"); null writes the page.
  OpChunk? _chunkFor(String notebookId, String fileName, PageData page,
      String? baseVersion, PageData? baseline) {
    var rec = strokeOps.baseOf(notebookId, fileName);
    if (baseVersion != null &&
        baseline != null &&
        (rec == null || !identical(rec.page, baseline))) {
      strokeOps.trySeed(notebookId, fileName, baseVersion, baseline);
      rec = strokeOps.baseOf(notebookId, fileName);
    }
    if (baseVersion == null ||
        baseline == null ||
        rec == null ||
        !identical(rec.page, baseline) ||
        rec.version != baseVersion) {
      return null;
    }
    if (splitPageVersion(baseVersion).chunks.length >=
        StrokeOps.maxLiveChunks) {
      return null;
    }
    final chunk = diffPage(baseline, page);
    if (chunk == null) return null;
    final snapshot = strokeOps.snapshotBytes(notebookId, fileName);
    final live = strokeOps.chunkBytes(notebookId, fileName, baseVersion);
    if (snapshot >= StrokeOps.compactFromBytes &&
        live + encodeChunk(chunk).length > snapshot) {
      return null;
    }
    return chunk;
  }

  /// Uploads [chunk] for [fileName] over [baseVersion]; returns the page's
  /// new version. Throws [_PageMovedOnServer] when the page is gone.
  Future<String> _putChunk(String notebookId, String dir, String fileName,
      PageData page, OpChunk chunk, String baseVersion, int timeoutSeconds) async {
    final base = splitPageVersion(baseVersion);
    if (chunk.isEmpty && chunk.modifiedAt == strokeOps.baseOf(notebookId, fileName)?.page.modifiedAt) {
      strokeOps.recordBase(notebookId, fileName, baseVersion, page, wrote: true);
      return baseVersion;
    }
    final id = await strokeOps.write(dir, fileName, chunk,
        timeoutSeconds: timeoutSeconds);
    // Deleted on another device meanwhile: the pull must show that.
    var gone = false;
    try {
      gone = await _remote.getVersion('${dir}pages/$fileName') == null &&
          _remote.nullVersionMeansAbsent;
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) rethrow;
      gone = true;
    }
    if (gone) {
      await strokeOps.deleteChunks(notebookId, dir, fileName, [id]);
      throw const _PageMovedOnServer();
    }
    final version = pageVersion(base.snapshot, [...base.chunks, id]);
    strokeOps.recordBase(notebookId, fileName, version, page, wrote: true);
    return version;
  }

  /// First time each page upload found its file gone, see [_putPageIfUnchanged].
  final Map<String, DateTime> _absentSince = {};

  @visibleForTesting
  Duration lostPageGrace = const Duration(seconds: 15);

  /// Whether the server's page list still names the page at [path].
  /// Any doubt answers false, which leaves the merge to decide.
  Future<bool> _stillListed(String path) async {
    final i = path.lastIndexOf('/pages/');
    if (i < 0) return false;
    final fileName = path.substring(i + '/pages/'.length);
    try {
      final raw = await _remote
          .downloadFile('${path.substring(0, i + 1)}${AppConfig.documentFile}');
      final doc = DocumentStructure.fromJson(
          jsonDecode(utf8.decode(raw)) as Map<String, dynamic>);
      return doc.pages.any((e) => e.fileName == fileName);
    } catch (_) {
      return false;
    }
  }

  static bool _sameVersion(String a, String b) {
    String norm(String v) => v.replaceFirst('W/', '').replaceAll('"', '');
    return norm(a) == norm(b);
  }

  /// Delta upload: sends only the changed pages + metadata + document.
  /// Returns metadata.json ETag + the per-page ETags we actually wrote.
  ///
  /// Upload order ensures consistency:
  ///  1. Assets + pages in parallel (data files)
  ///  2. metadata.json LAST (acts as "commit" — other devices detect
  ///     changes via the metadata ETag, so updating it last guarantees
  ///     that all referenced data is already on the server).
  ///
  /// document.json is uploaded in parallel with Phase 1 because the
  /// "published state" is gated on metadata.json only.
  ///
  /// If any data upload fails, metadata is NOT updated → other devices
  /// see the old consistent state rather than a partial one.
  ///
  /// The returned `pageEtags` map contains ETags from THIS upload only.
  /// Callers should merge these into their cached ETag table rather than
  /// replace it — replacing would swallow concurrent uploads from other
  /// devices (the next pull would treat those pages as unchanged and
  /// silently miss remote edits).
  ///
  /// [pageBaseVersions] holds, per page, the server version the edit started
  /// from: that page only lands over it, else [RemotePagesChangedException].
  Future<({
    String? metaEtag,
    Map<String, String> pageEtags,
    List<String> failedPageDeletes,
    List<String> failedAssetDeletes,
    String? docVersion,
  })> syncDelta({
    required String notebookId,
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> dirtyPages,
    Map<String, Uint8List>? preEncodedPages,
    Map<String, Uint8List>? dirtyAssets,
    List<Map<String, dynamic>>? symbolLibraries,
    List<String>? deletedPageFileNames,
    List<String>? deletedAssetFileNames,
    Map<String, String>? pageBaseVersions,
    String? documentBaseVersion,
    Map<String, PageData>? pageBaselines,
    Set<String> compactPages = const {},
    bool createOnly = false,
  }) async {
    try {
      return await _syncDeltaInner(
        notebookId: notebookId,
        metadata: metadata,
        document: document,
        dirtyPages: dirtyPages,
        preEncodedPages: preEncodedPages,
        dirtyAssets: dirtyAssets,
        symbolLibraries: symbolLibraries,
        deletedPageFileNames: deletedPageFileNames,
        deletedAssetFileNames: deletedAssetFileNames,
        pageBaseVersions: pageBaseVersions,
        documentBaseVersion: documentBaseVersion,
        pageBaselines: pageBaselines,
        compactPages: compactPages,
        createOnly: createOnly,
      );
    } catch (e) {
      // A 409/404 mid-upload usually means the delta folder vanished under
      // us (deleted from another device). Drop the "confirmed" cache entry
      // so the next save re-runs MKCOL instead of failing with 409 forever
      // (until app restart, since _explodedDirsReady was never invalidated).
      final cause = e is MetadataCommitFailedException ? e.cause : e;
      if (cause is RemoteStoreException &&
          (cause.statusCode == 409 || cause.statusCode == 404)) {
        _explodedDirsReady.remove(notebookId);
        _deltaCommitted.remove(notebookId);
        _deltaRootReady = false;
      }
      rethrow;
    }
  }

  Future<({
    String? metaEtag,
    Map<String, String> pageEtags,
    List<String> failedPageDeletes,
    List<String> failedAssetDeletes,
    String? docVersion,
  })> _syncDeltaInner({
    required String notebookId,
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> dirtyPages,
    Map<String, Uint8List>? preEncodedPages,
    Map<String, Uint8List>? dirtyAssets,
    List<Map<String, dynamic>>? symbolLibraries,
    List<String>? deletedPageFileNames,
    List<String>? deletedAssetFileNames,
    Map<String, String>? pageBaseVersions,
    String? documentBaseVersion,
    Map<String, PageData>? pageBaselines,
    Set<String> compactPages = const {},
    bool createOnly = false,
  }) async {
    await _ensureDeltaDir(notebookId);
    final dir = _deltaDir(notebookId);

    // ── Phase 0: Delete removed pages from server (fire in parallel) ──
    // Track which deletes actually failed (vs 404 = already-deleted) so
    // the caller can persist them and retry next save. Without this the
    // request was silently lost on flaky networks and the orphan stayed
    // on the server forever.
    final deleteFutures = <Future<void>>[];
    final failedPageDeletes = <String>[];
    final failedAssetDeletes = <String>[];
    if (deletedPageFileNames != null && deletedPageFileNames.isNotEmpty) {
      for (final fileName in deletedPageFileNames) {
        deleteFutures.add(
          _remote.delete('${dir}pages/$fileName').catchError((Object e) {
            if (e is RemoteStoreException && e.statusCode == 404) return;
            failedPageDeletes.add(fileName);
            debugPrint('[Sync] Delete of pages/$fileName failed: $e');
          }),
        );
        if (StrokeOps.read) {
          deleteFutures.add(strokeOps.deleteChunks(notebookId, dir, fileName,
              strokeOps.chunksOf(notebookId, fileName)));
        }
      }
    }
    if (deletedAssetFileNames != null && deletedAssetFileNames.isNotEmpty) {
      for (final assetName in deletedAssetFileNames) {
        deleteFutures.add(
          _remote.delete('${dir}assets/$assetName').catchError((Object e) {
            if (e is RemoteStoreException && e.statusCode == 404) return;
            failedAssetDeletes.add(assetName);
            debugPrint('[Sync] Delete of assets/$assetName failed: $e');
          }),
        );
      }
    }

    // ── Phase 1: Upload raw data (pages + assets + symbols) in parallel ──
    //
    // Previously document.json was uploaded alongside pages in this phase.
    // That was a silent data-loss bug on flaky networks: if one page upload
    // failed, Future.wait threw and metadata.json stayed old — but
    // document.json had ALREADY uploaded successfully. The server was left
    // in a state where document.json referenced the new pages but some of
    // those page files were still the old version. Remote clients pulled
    // metadata's old ETag, skipped the sync, and silently dropped the
    // strokes that lived on the failed pages.
    //
    // Fix: ordered commit — pages/assets first, document.json only if they
    // all succeeded, then metadata.json as the final commit marker.
    const dt = AppConfig.webdavDeltaTimeoutSeconds;
    // Chunk writers mark document.json; any other write drops the mark.
    final docBase = _conditionalPagePuts ? documentBaseVersion : null;
    int? readersSince;
    var chunksOpen = false;
    if (StrokeOps.writing) {
      final seen = await _readersSinceFor(notebookId, dir, docBase);
      final now = DateTime.now().millisecondsSinceEpoch;
      readersSince = seen == null || seen > now ? now : seen;
      chunksOpen = readersGateOpen(seen);
    }
    final parallel =
        await parallelCallsFor(_remote, dirtyPages.length + (dirtyAssets?.length ?? 0));
    final gate = RequestGate(parallel), bigGate = RequestGate(6);
    final pageUploads = <String, Future<String?>>{};
    final dataUploads = <Future<String?>>[];
    final movedPages = <String>[];

    for (final e in dirtyPages.entries) {
      final chunk = chunksOpen && !compactPages.contains(e.key)
          ? _chunkFor(notebookId, e.key, e.value,
              pageBaseVersions?[e.key], pageBaselines?[e.key])
          : null;
      if (chunk != null) {
        final fn = e.key;
        pageUploads[fn] = gate
            .run<String?>(() => _putChunk(notebookId, dir, fn, e.value, chunk,
                pageBaseVersions![fn]!, dt))
            .catchError((Object err, StackTrace st) {
          if (err is! _PageMovedOnServer) Error.throwWithStackTrace(err, st);
          movedPages.add(fn);
          return null;
        });
        continue;
      }
      // compactPageJson() rounds doubles to 3 decimals — cuts the per-
      // page wire payload by ~60% with zero deserializer changes (it
      // already accepts any numeric precision via `as num`). On a
      // Tailscale link this is the biggest single win for sync speed.
      // preEncodedPages (from the save path's per-identity cache) skips
      // re-running that encode on the UI isolate — the save already
      // produced the exact same bytes for the local ZIP build.
      var bytes = preEncodedPages?[e.key] ??
          encodePageBytes(e.value);
      final path = '${dir}pages/${e.key}';
      var base =
          _conditionalPagePuts ? (pageBaseVersions?[e.key]) : null;
      // With stroke chunks, a page write folds the chunks of its base.
      final folded = StrokeOps.read
          ? strokeOps.foldedBy(notebookId, e.key, pageBaseVersions?[e.key])
          : const <ChunkId>{};
      if (StrokeOps.read) {
        bytes = withFoldedOps(bytes, folded);
        if (base != null) base = splitPageVersion(base).snapshot;
      }
      final Future<String?> upload;
      if (base == null && createOnly && _conditionalPagePuts) {
        // Never synced from here: only where no page is yet, else merge first.
        final fn = e.key, b = bytes;
        upload = gate
            .run<String?>(() => _remote.uploadFileAtomic(path, b,
                ifAbsent: true, timeoutSeconds: dt))
            .catchError((Object err, StackTrace st) {
          if (err is! RemoteStoreException || err.statusCode != 412) {
            Error.throwWithStackTrace(err, st);
          }
          movedPages.add(fn);
          return null;
        });
      } else if (base == null) {
        // Atomic even without a precondition: the page overwritten here
        // may be the only good copy anywhere.
        final b = bytes;
        upload = gate.run(
            () => _remote.uploadFileAtomic(path, b, timeoutSeconds: dt));
      } else {
        final fn = e.key, b = bytes, v = base;
        upload = gate
            .run(() => _putPageIfUnchanged(path, b, v, dt))
            .catchError((Object err, StackTrace st) {
          if (err is! _PageMovedOnServer) Error.throwWithStackTrace(err, st);
          movedPages.add(fn);
          return null;
        });
      }
      pageUploads[e.key] = !StrokeOps.read
          ? upload
          : upload.then((etag) async {
              if (etag == null) return etag;
              await strokeOps.deleteChunks(notebookId, dir, e.key, folded);
              strokeOps.wroteSnapshot(notebookId, e.key,
                  etag.replaceAll('"', ''), e.value, folded, bytes.length);
              return etag;
            });
    }

    // Track expected sizes of asset uploads for the batched post-PUT
    // verification step below. Without batching, every asset PUT did its
    // own PROPFIND verify (50 PDF-import assets × 80ms RTT on Tailscale
    // = 4 seconds of serialised verification at the end of the save).
    // skipVerify=true here suppresses the per-PUT PROPFIND; we replace
    // it with one directory-level PROPFIND after Future.wait — same
    // truncation safety in 1 RTT instead of N.
    final expectedAssetSizes = <String, int>{};
    if (dirtyAssets != null && dirtyAssets.isNotEmpty) {
      for (final e in dirtyAssets.entries) {
        expectedAssetSizes[e.key] = e.value.length;
        final small = e.value.length <= WebDavBatch.maxFileBytes;
        dataUploads.add((small ? gate : bigGate).run(() => _remote.uploadFile(
            '${dir}assets/${e.key}', e.value,
            timeoutSeconds: dt, skipVerify: true)));
      }
    }

    if (symbolLibraries != null && symbolLibraries.isNotEmpty) {
      final symBytes = Uint8List.fromList(
        utf8.encode(jsonEncode(symbolLibraries)),
      );
      dataUploads.add(gate.run(() => _remote.uploadFile(
          '${dir}symbols.json', symBytes,
          timeoutSeconds: dt)));
    }

    // Wait for every data file. If any throws, we exit here and document.json
    // / metadata.json are NOT written — the server stays in its previous
    // consistent state.
    await Future.wait([
      ...pageUploads.values,
      ...dataUploads,
      ...deleteFutures,
    ]);

    // Another device rewrote some of these pages: nothing may be committed
    // over them until they are merged.
    if (movedPages.isNotEmpty) {
      final uploaded = <String, String>{};
      for (final entry in pageUploads.entries) {
        final etag = await entry.value;
        if (etag != null && etag.isNotEmpty) {
          uploaded[entry.key] = etag.replaceAll('"', '');
        }
      }
      throw RemotePagesChangedException(
        fileNames: movedPages,
        uploadedEtags: uploaded,
      );
    }

    // ── Phase 1.4: Batched asset-size verification ──
    //
    // Replaces N per-PUT PROPFINDs with one directory listing. On a
    // 50-asset save (PDF re-import) this turns ~4s of serialised RTTs
    // into ~80ms. For each verified-truncated asset we re-upload with
    // criticalVerify (single-PROPFIND fallback) so the safety net is
    // identical to the prior per-asset path. Listing failure (network
    // blip on the PROPFIND) falls back to "trusting the PUT" — same
    // semantics as the per-PUT verify did when its own PROPFIND timed
    // out.
    //
    // Failure handling is split deliberately: a listDirectory hiccup is
    // transient and we fall through (PUTs probably stuck — best effort).
    // But a WebDavSizeMismatchException out of the retry path means we
    // ALREADY confirmed truncation and exhausted retries — that asset's
    // bytes on the server are corrupt and we must NOT proceed to
    // document.json / metadata.json (committing those would advertise
    // broken assets to every other device, exactly the May 2026
    // incident). Rethrow so syncDelta aborts before the commit markers.
    if (expectedAssetSizes.isNotEmpty) {
      Map<String, int>? remoteSizes;
      try {
        final items = await _remote
            .listDirectory('${dir}assets/')
            .timeout(const Duration(seconds: 30));
        remoteSizes = <String, int>{};
        for (final it in items) {
          if (it.contentLength != null) {
            remoteSizes[it.name] = it.contentLength!;
          }
        }
      } catch (e) {
        // ignore: avoid_print
        print('[Sync] Batched asset listDirectory failed '
            '(${expectedAssetSizes.length} assets) — falling back to '
            'per-asset size checks: $e');
      }

      final retriesNeeded = <String>[];
      if (remoteSizes != null) {
        for (final entry in expectedAssetSizes.entries) {
          final remote = remoteSizes[entry.key];
          if (remote == null) {
            // PROPFIND didn't list it (some Nextcloud installations
            // miss freshly-PUT files in the listing for a moment).
            // Treat as "couldn't verify" → retry with single check.
            retriesNeeded.add(entry.key);
          } else if (remote != entry.value) {
            // ignore: avoid_print
            print('[Sync] Asset ${entry.key} TRUNCATED on server: '
                'sent ${entry.value}B, server has ${remote}B — retry');
            retriesNeeded.add(entry.key);
          }
        }
      } else {
        // A single listDirectory blip must NOT skip verification for the
        // WHOLE batch — that was how a truncated asset could slip through to
        // the commit markers (the May 2026 incident). Verify each asset with
        // an individual PROPFIND instead; on a per-asset error, conservatively
        // schedule a criticalVerify re-upload rather than trusting the PUT.
        final sizes = await Future.wait(
          expectedAssetSizes.keys.map((k) async {
            try {
              final sz = await _remote
                  .getContentLength('${dir}assets/$k')
                  .timeout(const Duration(seconds: 15));
              return MapEntry(k, sz);
            } catch (_) {
              return MapEntry(k, null);
            }
          }),
        );
        for (final e in sizes) {
          final expected = expectedAssetSizes[e.key];
          if (e.value == null || e.value != expected) {
            if (e.value != null) {
              // ignore: avoid_print
              print('[Sync] Asset ${e.key} size mismatch on server: '
                  'sent ${expected}B, server has ${e.value}B — retry');
            }
            retriesNeeded.add(e.key);
          }
        }
      }

      if (retriesNeeded.isNotEmpty) {
        // Re-upload only the broken ones with criticalVerify (the
        // strict per-file PROPFIND-with-retries path). A
        // WebDavSizeMismatchException out of here means retries
        // exhausted — propagate, do NOT continue to commit markers.
        await Future.wait(retriesNeeded.map((k) {
          final bytes = dirtyAssets![k]!;
          return _remote.uploadFile('${dir}assets/$k', bytes,
              timeoutSeconds: dt, criticalVerify: true);
        }));
      }
    }

    // ── Phase 1.5: document.json (only after every page/asset succeeded) ──
    final docBytes = Uint8List.fromList(utf8.encode(jsonEncode({
      ...document.toJson(),
      if (readersSince != null) StrokeOps.readersKey: readersSince,
    })));
    // The page list lands only over the version this device last merged:
    // a blind write dropped pages another device had just added.
    final String? docVersion;
    if (docBase == null && !(createOnly && _conditionalPagePuts)) {
      docVersion = await _remote.uploadFile('${dir}document.json', docBytes,
          timeoutSeconds: dt, criticalVerify: true);
    } else {
      try {
        docVersion = docBase == null
            ? await _createDocument('${dir}document.json', docBytes, dt)
            : await _putPageIfUnchanged(
                '${dir}document.json', docBytes, docBase, dt);
      } on _PageMovedOnServer {
        final uploaded = <String, String>{};
        for (final entry in pageUploads.entries) {
          final etag = await entry.value;
          if (etag != null && etag.isNotEmpty) {
            uploaded[entry.key] = etag.replaceAll('"', '');
          }
        }
        _docGates.remove(notebookId);
        throw RemotePagesChangedException(
          fileNames: const [AppConfig.documentFile],
          uploadedEtags: uploaded,
        );
      }
    }
    _recordDocGate(notebookId, docVersion, docBytes);

    // ── Phase 2: Upload metadata.json LAST (commit marker) ──
    // CRITICAL: pages + document are ALREADY committed at this point.
    // If metadata.json fails here, the server is half-committed: other
    // devices fast-path-skip on the unchanged meta-ETag and never see
    // the new pages. We surface the failure with the metadata bytes so
    // the caller can persist them and replay metadata-only until it
    // lands. Prior behaviour swallowed the throw at the outer catch
    // and only retried on the next user save — leaving cross-device
    // sync indefinitely stuck.
    final metaBytes = Uint8List.fromList(
      utf8.encode(jsonEncode(metadata.toJson())),
    );
    String? metaEtag;
    try {
      metaEtag = await _remote.uploadFile('${dir}metadata.json', metaBytes,
          timeoutSeconds: dt, criticalVerify: true);
      _deltaCommitted.add(notebookId);
    } catch (e) {
      throw MetadataCommitFailedException(
        notebookId: notebookId,
        metadataBytes: metaBytes,
        cause: e,
      );
    }

    // Harvest per-page ETags from successful PUT responses.
    final pageEtags = <String, String>{};
    for (final entry in pageUploads.entries) {
      try {
        final etag = await entry.value;
        if (etag != null && etag.isNotEmpty) {
          pageEtags[entry.key] = etag.replaceAll('"', '');
        }
      } catch (_) {
        // Already surfaced via Future.wait above; ignore here.
      }
    }

    debugPrint('[Sync] Delta sync: ${dirtyPages.length} pages, '
        '${dirtyAssets?.length ?? 0} assets → $dir');

    return (
      metaEtag: metaEtag,
      pageEtags: pageEtags,
      failedPageDeletes: failedPageDeletes,
      failedAssetDeletes: failedAssetDeletes,
      docVersion: docVersion?.replaceAll('"', ''),
    );
  }

  /// Replay-only metadata.json upload, used to recover from a
  /// half-committed delta where pages + document.json landed on the
  /// server but [syncDelta]'s final metadata PUT failed
  /// ([MetadataCommitFailedException]). Returns the new ETag on
  /// success, throws on failure (caller keeps retrying). Idempotent:
  /// re-uploading identical bytes is harmless.
  Future<String?> replayMetadataCommit({
    required String notebookId,
    required Uint8List metadataBytes,
  }) async {
    final dir = _deltaDir(notebookId);
    final etag = await _remote.uploadFile(
      '${dir}metadata.json',
      metadataBytes,
      timeoutSeconds: AppConfig.webdavDeltaTimeoutSeconds,
      criticalVerify: true,
    );
    _deltaCommitted.add(notebookId);
    return etag;
  }

  /// Gets ETags for all pages in the exploded folder.
  /// Returns {pageFileName: etag}.
  ///
  /// Throws on network failure instead of returning an empty map. Returning
  /// empty on failure was catastrophic: the pull diff interpreted the zero
  /// result as 'every locally-cached page was deleted from the server' and
  /// wiped the local state (observed in production: 183 pages auto-removed
  /// then restored as BLANK placeholders after a Tailscale hiccup). Callers
  /// that want a tolerant default can catch and interpret themselves.
  Future<Map<String, String>> getRemotePageEtags(String notebookId) async {
    final dir = _deltaDir(notebookId);
    final List<RemoteItem> items;
    OpsListing? ops;
    if (StrokeOps.read) {
      final both = await Future.wait<Object>([
        _remote.listDirectory('${dir}pages/'),
        strokeOps.list(notebookId, dir),
      ]);
      items = both[0] as List<RemoteItem>;
      ops = both[1] as OpsListing;
    } else {
      items = await _remote.listDirectory('${dir}pages/');
    }
    _sweepAbandonedUploads('${dir}pages/', items);
    final etags = {
      for (final item in items)
        if (!item.isDirectory &&
            item.name.endsWith('.json') &&
            item.version != null)
          item.name: item.version!,
    };
    if (ops == null) return etags;
    // Only writers sweep: README.md, "Read on, write off".
    if (StrokeOps.writing) {
      strokeOps.sweepOrphans(notebookId, dir, {
        for (final item in items)
          if (!item.isDirectory && item.name.endsWith('.json')) item.name,
      });
    }
    return strokeOps.versions(etags, ops);
  }

  /// Temporary files of atomic uploads whose client died before the rename.
  /// An hour is far past any upload still in flight.
  void _sweepAbandonedUploads(String folder, List<RemoteItem> items) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 1));
    for (final item in items) {
      final lm = item.lastModified;
      if (item.isDirectory ||
          !item.name.contains(atomicUploadMarker) ||
          lm == null ||
          lm.isAfter(cutoff)) {
        continue;
      }
      unawaited(_remote.delete('$folder${item.name}').catchError((Object _) {}));
    }
  }

  /// Fetch metadata ETag + page ETags in one parallel call.
  /// Saves one full round-trip vs sequential getDeltaMetaEtag + getRemotePageEtags.
  Future<({String? metaEtag, Map<String, String> pageEtags})>
      getRemoteChangeState(String notebookId) async {
    final results = await Future.wait([
      getDeltaMetaEtag(notebookId),
      getRemotePageEtags(notebookId),
    ]);
    return (
      metaEtag: results[0] as String?,
      pageEtags: results[1] as Map<String, String>,
    );
  }

  /// Gets the ETag of the remote metadata.json (cheap change-detection).
  /// Uses HEAD request — faster than PROPFIND.
  Future<String?> getDeltaMetaEtag(String notebookId) async {
    try {
      return await _remote.getVersionFast('${_deltaDir(notebookId)}metadata.json')
          ?? await _remote.getVersion('${_deltaDir(notebookId)}metadata.json');
    } catch (_) {
      return null;
    }
  }

  /// Gets both ETag + Last-Modified of the remote .abelnote in one PROPFIND.
  /// Returns null on any error or if the file doesn't exist.
  Future<({String? etag, DateTime? lastModified})?> getNotebookFileInfo(
      String remotePath) async {
    final info = await _remote.getFileInfo(remotePath);
    if (info == null) return null;
    return (etag: info.version, lastModified: info.lastModified);
  }

  /// Downloads raw bytes from a remote path.
  Future<Uint8List> downloadFile(String remotePath) async {
    return _remote.downloadFile(remotePath);
  }

  /// Downloads a single page from the exploded folder.
  /// With stroke chunks on, the page at [version] (from a listing), else at
  /// what the server holds now.
  Future<PageData> downloadDeltaPage(
    String notebookId,
    String pageFileName, {
    String? version,
  }) async {
    if (StrokeOps.read) {
      final v = version ??
          (await getPageVersions(notebookId, [pageFileName]))[pageFileName];
      if (v == null) {
        throw RemoteStoreException('no such page: $pageFileName', 404);
      }
      return strokeOps.download(
          notebookId, _deltaDir(notebookId), pageFileName, v);
    }
    final data = await _remote.downloadFile(
      '${_deltaDir(notebookId)}pages/$pageFileName',
    );
    return decodePageBytes(data);
  }

  /// Fetches ONLY `.sync/<id>/metadata.json` — a ≤1 KB file containing the
  /// authoritative library-card info (title, pageCount, coverColor, ...).
  /// Much cheaper than [downloadDeltaMeta] (which also pulls the entire
  /// document.json) or [downloadExplodedFull] (which pulls every page).
  ///
  /// Returns null on any error so the caller can fall back to the root
  /// .abelnote metadata without propagating a failure.
  Future<NotebookMetadata?> downloadDeltaMetadataOnly(String notebookId) async {
    try {
      final bytes = await _remote
          .downloadFile('${_deltaDir(notebookId)}metadata.json',
              criticalVerify: true)
          .timeout(const Duration(seconds: 10));
      return NotebookMetadata.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  /// Downloads metadata + document from the exploded folder.
  /// Parallel download — both requests fire simultaneously.
  ///
  /// [criticalVerify] is forced on: a truncated body on either of these
  /// two files aborts the whole delta pull (the FormatException escapes
  /// every per-page handler), which strands `_lastPageEtags` and forces
  /// the same 300-page changeset to replay every cycle until the user
  /// sees their notebook frozen at 0/330. We pay the +1 RTT PROPFIND
  /// when Nextcloud serves chunked (Content-Length absent) so the body
  /// gets validated even when the cheap header check has nothing to
  /// compare against.
  /// [downloadDeltaMeta] plus the page list's server version, read first:
  /// a newer document downloaded after it only costs one extra merge.
  Future<
      ({
        NotebookMetadata metadata,
        DocumentStructure document,
        String? docVersion
      })> downloadDeltaMetaVersioned(String notebookId) async {
    String? version;
    try {
      version = await _remote
          .getVersion('${_deltaDir(notebookId)}${AppConfig.documentFile}');
    } catch (_) {}
    final r = await downloadDeltaMeta(notebookId, docVersion: version);
    return (
      metadata: r.metadata,
      document: r.document,
      docVersion: version?.replaceAll('"', ''),
    );
  }

  Future<({NotebookMetadata metadata, DocumentStructure document})>
      downloadDeltaMeta(String notebookId, {String? docVersion}) async {
    final dir = _deltaDir(notebookId);
    final results = await Future.wait([
      _remote.downloadFile('${dir}metadata.json', criticalVerify: true),
      _remote.downloadFile('${dir}document.json', criticalVerify: true),
    ]);
    _recordDocGate(notebookId, docVersion, results[1]);

    return (
      metadata: NotebookMetadata.fromJson(
        jsonDecode(utf8.decode(results[0])) as Map<String, dynamic>,
      ),
      document: DocumentStructure.fromJson(
        jsonDecode(utf8.decode(results[1])) as Map<String, dynamic>,
      ),
    );
  }

  /// Downloads an asset from the exploded folder.
  Future<Uint8List> downloadDeltaAsset(
    String notebookId,
    String assetPath,
  ) async {
    return _remote.downloadFile(
      '${_deltaDir(notebookId)}assets/$assetPath',
    );
  }

  /// Checks whether the exploded folder exists on the server.
  ///
  /// Returns true if the folder's metadata.json can be HEAD'd, false on a
  /// definite 404 (folder absent). Any OTHER error (timeout, TLS, 5xx) is
  /// RETHROWN so callers can distinguish "server says gone" from "I don't
  /// know". The library's remote-deletion cleanup depends on this
  /// distinction — treating a network blip as "gone" would permanently
  /// wipe the local .abelnote of a notebook that's actually still alive.
  Future<bool> deltaFolderExists(String notebookId,
      {bool fresh = false}) async {
    // Fast path: already confirmed in this session ([fresh] skips it: another
    // device may have deleted the folder since).
    if (!fresh && _deltaCommitted.contains(notebookId)) return true;
    if (fresh) {
      _deltaCommitted.remove(notebookId);
      _explodedDirsReady.remove(notebookId);
    }
    try {
      final version =
          await _remote.getVersion('${_deltaDir(notebookId)}metadata.json');
      // Drive reports a missing file as null; counting that as alive marked
      // never-uploaded notebooks synced and kept ones deleted elsewhere.
      if (version == null && _remote.nullVersionMeansAbsent) return false;
      _deltaCommitted.add(notebookId);
      _explodedDirsReady.add(notebookId);
      return true;
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return false;
      rethrow;
    }
  }

  /// True only on a definite "not there" from the server; any other failure
  /// (network, 5xx, auth) rethrows so callers never mistake it for absence.
  Future<bool> remoteFileAbsent(String remotePath) async {
    try {
      final version = await _remote.getVersion(remotePath);
      return version == null && _remote.nullVersionMeansAbsent;
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return true;
      rethrow;
    }
  }

  /// [remoteFileAbsent] for a notebook root.
  Future<bool> notebookRootAbsent(String remotePath) async =>
      await remoteFileAbsent(remotePath) &&
      // Not renamed yet (see NotebookListNotifier._adoptLegacyRoots).
      await remoteFileAbsent('${AppConfig.notebookStem(remotePath)}'
          '${AppConfig.legacyStorageExtension}');

  /// Whether the notebook root is on the server.
  Future<bool> notebookRootExists(String remotePath) =>
      remoteFileExists(remotePath);

  /// Current server version of each of [fileNames] under pages/, null where
  /// the page is not there. Throws on any failure other than a 404.
  Future<Map<String, String?>> getPageVersions(
      String notebookId, Iterable<String> fileNames) async {
    final dir = '${_deltaDir(notebookId)}pages/';
    final out = <String, String?>{};
    OpsListing? ops;
    await Future.wait([
      ...fileNames.map((fn) async {
        try {
          final v = await _remote.getVersionFast('$dir$fn') ??
              await _remote.getVersion('$dir$fn');
          out[fn] = v?.replaceAll('"', '');
        } on RemoteStoreException catch (e) {
          if (e.statusCode != 404) rethrow;
          out[fn] = null;
        }
      }),
      if (StrokeOps.read)
        strokeOps
            .list(notebookId, _deltaDir(notebookId))
            .then((l) => ops = l),
    ]);
    if (ops != null) {
      for (final fn in out.keys) {
        final v = out[fn];
        if (v != null) out[fn] = pageVersion(v, ops!.byPage[fn] ?? const []);
      }
    }
    return out;
  }

  /// Deletes the notebook's exploded delta folder from the server.
  ///
  /// Must be called when a notebook is deleted: the library's remote-deletion
  /// cleanup keeps any notebook whose delta folder is still alive (see
  /// deltaFolderExists callers), so a leftover `.sync/<id>/` makes the
  /// deleted notebook resurrect on other devices at their next save.
  /// WebDAV DELETE on a collection is recursive; 404 is tolerated.
  Future<void> deleteDeltaFolder(String notebookId) async {
    _explodedDirsReady.remove(notebookId);
    _deltaCommitted.remove(notebookId);
    await _remote.delete(_deltaDir(notebookId));
  }

  /// One-time migration: explodes a .abelnote ZIP into the per-page folder.
  Future<void> migrateToExploded(String notebookId, Uint8List archiveData) async {
    await _ensureDeltaDir(notebookId);
    final dir = _deltaDir(notebookId);
    final archive = decodeNotebookArchive(archiveData);

    // Create asset subdirectories that might be needed
    final subDirs = <String>{};
    for (final file in archive.files) {
      if (file.isFile && file.name.contains('/')) {
        final parent = file.name.substring(0, file.name.lastIndexOf('/'));
        if (parent.startsWith(AppConfig.assetsDir) && parent != AppConfig.assetsDir) {
          subDirs.add(parent);
        }
      }
    }
    for (final sub in subDirs) {
      await _remote.createDirectory('$dir$sub/');
    }

    final files = archive.files.where((f) => f.isFile).toList();
    final gate = RequestGate(await parallelCallsFor(_remote, files.length));
    final bigGate = RequestGate(6);
    final futures = files
        .map((f) => (f.size <= WebDavBatch.maxFileBytes ? gate : bigGate).run(() => _remote.uploadFile(
              '$dir${f.name}',
              Uint8List.fromList(f.content as List<int>),
            )))
        .toList();

    await Future.wait(futures);
    debugPrint('[Sync] Migrated $notebookId to exploded format '
        '(${futures.length} files)');
  }

  /// Downloads a full notebook from the exploded folder structure.
  /// [onProgress] hears of pages and assets, once both are listed.
  Future<ExplodedNotebook> downloadExplodedFull(String notebookId,
      {DownloadProgress? onProgress}) async {
    var done = 0, total = 0, lists = 0;
    void listedMore(int files) {
      total += files;
      lists++;
      if (lists == 2) onProgress?.call(done, total);
    }

    void oneDone() {
      done++;
      if (lists == 2) onProgress?.call(done, total);
    }

    final dir = _deltaDir(notebookId);

    final meta = await downloadDeltaMeta(notebookId);
    final gate = RequestGate(
        await parallelCallsFor(_remote, meta.document.pages.length));
    final assetGate = RequestGate(6);

    // Assets and symbols don't depend on the pages: fetched alongside them,
    // each round trip counts on Drive.
    final assetsDone = _downloadExplodedAssets(
        notebookId, dir, assetGate, listedMore, oneDone);
    final symbolsDone = _downloadExplodedSymbols(dir);

    // Download all pages with per-page retry
    final listed = await Future.wait<Object?>([
      _remote.listDirectory('${dir}pages/'),
      if (StrokeOps.read) strokeOps.list(notebookId, dir),
    ]);
    final pageItems = listed[0] as List<RemoteItem>;
    final ops = StrokeOps.read ? listed[1] as OpsListing : null;
    final versions = ops == null
        ? null
        : strokeOps.versions({
            for (final item in pageItems)
              if (item.version != null) item.name: item.version!,
          }, ops);
    final pages = <String, PageData>{};

    Future<void> downloadPage(String fileName) async {
      const maxPageRetries = 3;
      for (var attempt = 0; attempt < maxPageRetries; attempt++) {
        try {
          final v = versions?[fileName];
          if (v != null) {
            pages[fileName] = await strokeOps.download(notebookId, dir, fileName, v);
            return;
          }
          final data = await _remote.downloadFile('${dir}pages/$fileName');
          pages[fileName] = decodePageBytes(data);
          return;
        } catch (e) {
          if (attempt == maxPageRetries - 1) {
            debugPrint('[Sync] FAILED to download page $fileName '
                'for $notebookId after $maxPageRetries attempts: $e');
            rethrow;
          }
          await Future.delayed(
              Duration(milliseconds: 200 * (attempt + 1)));
        }
      }
    }

    final pageFutures = <Future<void>>[];
    for (final item in pageItems) {
      if (!item.isDirectory && item.name.endsWith('.json')) {
        pageFutures
            .add(gate.run(() => downloadPage(item.name)).then((_) => oneDone()));
      }
    }
    listedMore(pageFutures.length);
    // eagerError:false so all pages attempt even if some fail
    await Future.wait(pageFutures, eagerError: false);

    // Verify we got every page listed in document.pages
    final expectedFileNames = meta.document.pages
        .map((e) => e.fileName)
        .where((f) => f.isNotEmpty)
        .toSet();
    final missingPages = expectedFileNames.difference(pages.keys.toSet());
    if (missingPages.isNotEmpty) {
      debugPrint('[Sync] Retrying ${missingPages.length} missing pages '
          'for $notebookId: $missingPages');
      // Sequential retry for the stragglers
      for (final fileName in missingPages) {
        try {
          await downloadPage(fileName);
        } catch (e) {
          debugPrint('[Sync] Page $fileName still missing after retry: $e');
          // Continue — caller will detect the mismatch
        }
      }
    }

    final assets = await assetsDone;
    final symbols = await symbolsDone;

    return (
      metadata: meta.metadata,
      document: meta.document,
      pages: pages,
      assets: assets,
      symbolLibraries: symbols,
      pageEtags: {
        for (final item in pageItems)
          if (item.version != null && pages.containsKey(item.name))
            item.name: versions?[item.name] ?? item.version!,
      },
    );
  }

  /// Every asset of an exploded notebook; a failed one is logged, not fatal.
  Future<Map<String, Uint8List>> _downloadExplodedAssets(
      String notebookId,
      String dir,
      RequestGate gate,
      void Function(int files) onListed,
      void Function() onDone) async {
    // Download assets. eagerError:false so a single transient WebDAV
    // failure on a flaky network (e.g. Tailscale) doesn't abort the
    // whole batch and leave the rebuilt .abelnote missing assets the
    // server actually has — those would later render with the orange
    // broken-image badge on the iPad even though "Ricarica" appeared
    // to succeed. Per-asset retry mirrors the per-page retry above.
    final assets = <String, Uint8List>{};
    final failedAssets = <String>[];
    try {
      final assetItems = await _remote.listDirectory('${dir}assets/');

      Future<void> downloadAsset(String name) async {
        const maxAssetRetries = 3;
        for (var attempt = 0; attempt < maxAssetRetries; attempt++) {
          try {
            final data = await _remote.downloadFile('${dir}assets/$name');
            assets[name] = data;
            return;
          } catch (e) {
            if (attempt == maxAssetRetries - 1) {
              debugPrint('[Sync] FAILED to download asset $name '
                  'for $notebookId after $maxAssetRetries attempts: $e');
              failedAssets.add(name);
              return;
            }
            await Future.delayed(Duration(milliseconds: 200 * (attempt + 1)));
          }
        }
      }

      final assetFutures = <Future<void>>[];
      for (final item in assetItems) {
        if (!item.isDirectory) {
          assetFutures.add(
              gate.run(() => downloadAsset(item.name)).then((_) => onDone()));
        }
      }
      onListed(assetFutures.length);
      await Future.wait(assetFutures, eagerError: false);
      if (failedAssets.isNotEmpty) {
        debugPrint('[Sync] downloadExplodedFull($notebookId): '
            '${failedAssets.length} asset(s) failed after retries: '
            '$failedAssets');
      }
    } catch (e) {
      debugPrint('[Sync] downloadExplodedFull($notebookId) asset phase '
          'aborted: $e');
    }
    return assets;
  }

  Future<List<Map<String, dynamic>>> _downloadExplodedSymbols(String dir) async {
    try {
      final symData = await _remote.downloadFile('${dir}symbols.json');
      return (jsonDecode(utf8.decode(symData)) as List)
          .cast<Map<String, dynamic>>();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  /// Builds a .abelnote ZIP package from already-decoded parts.
  ///
  /// Used after [downloadExplodedFull] so the caller can persist the freshly
  /// downloaded notebook to local storage (otherwise re-opening would
  /// re-download the whole exploded tree — the "open from server, close,
  /// reopen, re-downloads everything" bug).
  static Uint8List buildPackageBytes({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
  }) {
    final archive = Archive();

    final metaBytes = utf8.encode(jsonEncode(metadata.toJson()));
    archive.addFile(ArchiveFile(AppConfig.metadataFile, metaBytes.length, metaBytes));

    final docBytes = utf8.encode(jsonEncode(document.toJson()));
    archive.addFile(ArchiveFile(AppConfig.documentFile, docBytes.length, docBytes));

    for (final entry in pages.entries) {
      final bytes = encodePageBytes(entry.value);
      archive.addFile(ArchiveFile(
        '${AppConfig.pagesDir}/${entry.key}', bytes.length, bytes,
      ));
    }

    if (assets != null) {
      for (final entry in assets.entries) {
        archive.addFile(ArchiveFile(
          '${AppConfig.assetsDir}/${entry.key}',
          entry.value.length,
          entry.value,
        )..compress = !isPrecompressedAsset(entry.key));
      }
    }

    if (symbolLibraries != null && symbolLibraries.isNotEmpty) {
      final symBytes = utf8.encode(jsonEncode(symbolLibraries));
      archive.addFile(ArchiveFile('symbols.json', symBytes.length, symBytes));
    }

    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  /// Estrae tutte le pagine da un archivio .abelnote raw bytes.
  Map<String, PageData> extractAllPages(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final pages = <String, PageData>{};

    for (final file in archive.files) {
      if (file.name.startsWith('${AppConfig.pagesDir}/') &&
          file.name.endsWith('.json')) {
        final fileName = file.name.split('/').last;
        pages[fileName] = decodePageBytes(file.content as List<int>);
      }
    }

    return pages;
  }

  /// Single-pass extraction of pages + assets + symbol libraries.
  ///
  /// One `ZipDecoder().decodeBytes` walk instead of the three separate
  /// passes that calling [extractAllPages] + [extractAllAssets] +
  /// [extractSymbolLibraries] on the same buffer costs. Use whenever
  /// more than one of those is needed on the same archive.
  NotebookContents extractNotebookContents(Uint8List data) =>
      _extractContentsImpl(data);

  /// Background-isolate version of [extractNotebookContents].
  ///
  /// Replaces the old extractAllPagesIsolated + extractAllAssetsIsolated
  /// pair on the notebook-open path: one isolate spawn and ONE copy of
  /// the multi-MB archive across the isolate boundary instead of two.
  Future<NotebookContents> extractNotebookContentsIsolated(Uint8List data) {
    return compute(_extractContentsImpl, data);
  }

  /// Load + parse a notebook's loose store directly from its on-disk directory
  /// [dir] (see [FileService.notebookStoreDir]), on a BACKGROUND ISOLATE,
  /// WITHOUT ever building or decoding a `.abelnote` ZIP. Returns null when the
  /// directory or its metadata/document are missing, so the caller can fall
  /// back to the legacy file / server-download recovery.
  ///
  /// Why an isolate with *synchronous* reads: reading the ~1700 small loose
  /// files with sequential `await readAsBytes` on the MAIN isolate took ~16 s
  /// on a 735-page / 228 MB notebook — not because the disk is slow (a warm
  /// `cat` of the same files is 0.1 s) but because each of the ~1700 async
  /// round-trips had to wait its turn on the open-time-congested main event
  /// loop. A dedicated isolate's event loop is idle and `readAsBytesSync`
  /// has no round-trips at all, bringing it back to ~1-2 s while never
  /// blocking the UI.
  Future<LooseStoreContents?> loadLooseStoreFromDisk(String dir) {
    return compute(_loadLooseStoreImpl, dir);
  }

  /// Just the page a notebook opens on (see [CanvasNotifier.startPosition])
  /// and the assets it shows, so the editor can appear while
  /// [loadLooseStoreFromDisk] reads the rest. Null when the store or that
  /// page cannot be read: the caller then waits for the full load.
  Future<LooseStoreStart?> loadLooseStoreStart(
      String dir, String? savedChapter, int savedPage) {
    return compute(_loadLooseStoreStartImpl, (dir, savedChapter, savedPage));
  }

  /// Scarica un notebook completo con tutte le pagine.
  /// Validates ZIP integrity before parsing.
  Future<({NotebookMetadata metadata, DocumentStructure document, Map<String, PageData> pages, Map<String, Uint8List> assets, List<Map<String, dynamic>> symbolLibraries})>
      downloadNotebookFull(String remotePath) async {
    final data = await _remote.downloadFile(remotePath);

    // ── Validate before any parsing ──
    validateNotebookArchive(data, context: 'downloadFull $remotePath');

    final result = _parseNotebookArchive(data);
    final pages = extractAllPages(data);
    final assets = extractAllAssets(data);
    final symbols = extractSymbolLibraries(data);
    return (
      metadata: result.metadata,
      document: result.document,
      pages: pages,
      assets: assets,
      symbolLibraries: symbols,
    );
  }

  /// Every part of a notebook package already on disk, e.g. one read for
  /// display only.
  LooseStoreContents parsePackage(Uint8List data) {
    validateNotebookArchive(data, context: 'parsePackage');
    final result = _parseNotebookArchive(data);
    return (
      metadata: result.metadata,
      document: result.document,
      pages: extractAllPages(data),
      assets: extractAllAssets(data),
      symbolLibraries: extractSymbolLibraries(data),
    );
  }

  /// Estrae tutti gli asset binari (immagini) da un archivio .abelnote.
  Map<String, Uint8List> extractAllAssets(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final assets = <String, Uint8List>{};
    for (final file in archive.files) {
      if (file.name.startsWith('${AppConfig.assetsDir}/') && file.isFile) {
        final fileName = file.name.substring('${AppConfig.assetsDir}/'.length);
        if (fileName.isNotEmpty) {
          assets[fileName] = Uint8List.fromList(file.content as List<int>);
        }
      }
    }
    return assets;
  }

  /// Background-isolate version of [buildPackageBytes].
  ///
  /// Serialises the parameters to plain JSON-compatible types (sendable across
  /// isolate boundaries), builds the ZIP on a worker thread, and returns the
  /// raw bytes.  Use this whenever you build a .abelnote off the UI thread.
  static Future<Uint8List> buildPackageBytesIsolated({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
  }) {
    final params = <String, Object?>{
      'metadata': metadata.toJson(),
      'document': document.toJson(),
      'pages': pages.map((k, v) => MapEntry(k, v.toJson())),
      if (assets != null) 'assets': assets,
      if (symbolLibraries != null && symbolLibraries.isNotEmpty)
        'symbols': symbolLibraries,
    };
    return compute(_buildPackageBytesInIsolate, params);
  }

  void dispose() {}
}

/// A network operation was attempted with no server connected. Technical
/// text only: the UI maps this type to its own localized message.
class NoRemoteException implements Exception {
  @override
  String toString() => 'NoRemoteException: no server connected (local-only mode)';
}

/// Exception thrown when a .abelnote archive is detected as corrupted.
class CorruptedArchiveException implements Exception {
  final String message;
  CorruptedArchiveException(this.message);

  @override
  String toString() => 'CorruptedArchiveException: $message';
}

/// Thrown by [SyncService.syncDelta] when pages + document.json have
/// already been committed to the server but metadata.json (the commit
/// marker) failed to upload. The server is half-committed at this
/// moment: cross-device readers fast-path-skip on the unchanged
/// meta-ETag and miss the new pages. Caller MUST persist
/// [metadataBytes] and replay the metadata.json upload until it lands.
class MetadataCommitFailedException implements Exception {
  final String notebookId;
  final Uint8List metadataBytes;
  final Object cause;

  MetadataCommitFailedException({
    required this.notebookId,
    required this.metadataBytes,
    required this.cause,
  });

  @override
  String toString() =>
      'MetadataCommitFailedException(nb=$notebookId, bytes=${metadataBytes.length}, cause=$cause)';
}

/// Thrown by [SyncService.syncDelta] when another device rewrote some of
/// the pages since the version this upload started from. Those pages were
/// left alone and document.json / metadata.json were not written: merge
/// first, then push again. [uploadedEtags] are the pages that did go up.
class RemotePagesChangedException implements Exception {
  final List<String> fileNames;
  final Map<String, String> uploadedEtags;

  RemotePagesChangedException({
    required this.fileNames,
    required this.uploadedEtags,
  });

  @override
  String toString() => 'RemotePagesChangedException($fileNames)';
}

class _PageMovedOnServer implements Exception {
  const _PageMovedOnServer();
}

/// Pages + assets + symbol libraries decoded from a .abelnote archive in a
/// single pass. See [SyncService.extractNotebookContents].
typedef NotebookContents = ({
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  List<Map<String, dynamic>> symbolLibraries,
});

/// Open-ready notebook data parsed straight from a loose store, bypassing the
/// `.abelnote` ZIP entirely. See [SyncService.loadLooseStoreFromDisk].
typedef LooseStoreContents = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  List<Map<String, dynamic>> symbolLibraries,
});

/// The opening page of a loose store, see [SyncService.loadLooseStoreStart].
typedef LooseStoreStart = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  String? chapterId,
  int pageIndex,
});

LooseStoreStart? _loadLooseStoreStartImpl((String, String?, int) args) {
  final (dir, savedChapter, savedPage) = args;
  try {
    final metadata = NotebookMetadata.fromJson(jsonDecode(utf8.decode(
            File(p.join(dir, AppConfig.metadataFile)).openBytesSync()))
        as Map<String, dynamic>);
    final document = DocumentStructure.fromJson(jsonDecode(utf8.decode(
            File(p.join(dir, AppConfig.documentFile)).openBytesSync()))
        as Map<String, dynamic>);
    final pos = CanvasNotifier.startPosition(
        metadata, document, savedChapter, savedPage);
    if (pos.pageIndex < 0 || pos.pageIndex >= document.pages.length) {
      return null;
    }
    final fileName = document.pages[pos.pageIndex].fileName;
    final page = _decodePageFiles(
        [p.join(dir, AppConfig.pagesDir, fileName)]).values.single;
    final assets = <String, Uint8List>{};
    final folder = NamedFolder(p.join(dir, AppConfig.assetsDir));
    for (final key in {
      ...page.assetReferences,
      if (page.layers.background.pdfAsset != null)
        page.layers.background.pdfAsset!,
      for (final e in page.layers.content)
        if (e is ImageElement && e.data.assetPath.isNotEmpty) e.data.assetPath,
    }) {
      final f = folder.file(key);
      if (f.existsSync()) _readAsset(f, key, assets);
    }
    return (
      metadata: metadata,
      document: document,
      pages: {fileName: page},
      assets: assets,
      chapterId: pos.chapterId,
      pageIndex: pos.pageIndex,
    );
  } catch (_) {
    return null; // missing or unreadable: the full load decides what to do
  }
}

/// A damaged asset is left out, so it is fetched again like a missing one.
void _readAsset(File f, String key, Map<String, Uint8List> into) {
  try {
    into[key] = f.openBytesSync();
  } on LocalVaultDamagedException catch (_) {}
}

/// Isolate entry point for [SyncService.loadLooseStoreFromDisk]. Reads every
/// loose-store file SYNCHRONOUSLY (no event-loop round-trips); pages are
/// parsed across a few isolates when the device has the cores. Returns null
/// if the store or its metadata/document are missing.
Future<LooseStoreContents?> _loadLooseStoreImpl(String dir) async {
  if (!Directory(dir).existsSync()) return null;

  final metaFile = File(p.join(dir, AppConfig.metadataFile));
  final docFile = File(p.join(dir, AppConfig.documentFile));
  if (!metaFile.existsSync() || !docFile.existsSync()) return null;

  // Any undecodable file (truncated/0-byte json from a crash mid-write)
  // makes the whole store unusable — return null instead of throwing so
  // the opener falls through to its designed recovery path (legacy .abelnote
  // → server download). Throwing here used to skip that recovery entirely
  // and brick the notebook behind an "Impossibile aprire" snackbar.
  final NotebookMetadata metadata;
  final DocumentStructure document;
  try {
    metadata = NotebookMetadata.fromJson(
        jsonDecode(utf8.decode(metaFile.openBytesSync()))
            as Map<String, dynamic>);
    document = DocumentStructure.fromJson(
        jsonDecode(utf8.decode(docFile.openBytesSync()))
            as Map<String, dynamic>);
  } on LocalVaultLockedException {
    rethrow; // fine, only not readable now: nothing to recover from
  } catch (_) {
    return null;
  }

  // Pages: flat `pages/page_xxx.json`, keyed by file name (matches
  // extractAllPages' `file.name.split('/').last`).
  final pagesDir = Directory(p.join(dir, AppConfig.pagesDir));
  final pagePaths = pagesDir.existsSync()
      ? [
          for (final e in pagesDir.listSync(recursive: true))
            if (e is File && e.path.endsWith('.json')) e.path,
        ]
      : const <String>[];
  final Map<String, PageData> pages;
  try {
    pages = await _decodePageFilesParallel(pagePaths);
  } on LocalVaultLockedException {
    rethrow;
  } catch (_) {
    return null; // corrupt page → full fallback, see note above
  }

  // Assets: keyed by the sub-path after `assets/` (matches extractAllAssets),
  // normalised to forward slashes so nested keys stay stable.
  final assets = <String, Uint8List>{};
  final stored = NamedFolder(p.join(dir, AppConfig.assetsDir)).listSync();
  for (final MapEntry(key: name, value: f) in stored.entries) {
    _readAsset(f, name, assets);
  }

  var symbols = <Map<String, dynamic>>[];
  final symFile = File(p.join(dir, 'symbols.json'));
  if (symFile.existsSync()) {
    // Same tolerance as extractSymbolLibraries: malformed symbols must not
    // abort the open — fall back to an empty library.
    try {
      symbols = (jsonDecode(utf8.decode(symFile.openBytesSync())) as List)
          .cast<Map<String, dynamic>>();
    } catch (_) {}
  }

  return (
    metadata: metadata,
    document: document,
    pages: pages,
    assets: assets,
    symbolLibraries: symbols,
  );
}

/// Pages keyed by file name. Native: split over up to 4 isolates (parsing
/// is most of an open). Web has one thread: yields now and then so the
/// screen keeps drawing.
Future<Map<String, PageData>> _decodePageFilesParallel(
    List<String> paths) async {
  final workers =
      kIsWeb ? 1 : (Platform.numberOfProcessors - 1).clamp(1, 4).toInt();
  if (workers == 1 || paths.length < 8) {
    if (!kIsWeb) return _decodePageFiles(paths);
    final pages = <String, PageData>{};
    final sw = Stopwatch()..start();
    for (final path in paths) {
      pages.addAll(_decodePageFiles([path]));
      if (sw.elapsedMilliseconds > 12) {
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
    return pages;
  }
  // Interleaved so each share gets a mix of light and dense pages.
  final shares = [
    for (var i = 0; i < workers; i++)
      [for (var j = i; j < paths.length; j += workers) paths[j]],
  ];
  final others = [for (final s in shares.skip(1)) compute(_decodePageFiles, s)];
  try {
    final pages = _decodePageFiles(shares.first);
    for (final m in await Future.wait(others)) {
      pages.addAll(m);
    }
    return pages;
  } catch (_) {
    for (final f in others) {
      f.ignore();
    }
    rethrow;
  }
}

Map<String, PageData> _decodePageFiles(List<String> paths) => {
      for (final path in paths)
        p.basename(path): decodePageBytes(File(path).openBytesSync()),
    };

/// Shared implementation for [SyncService.extractNotebookContents] and its
/// isolate variant — top level so [compute] can take it directly.
NotebookContents _extractContentsImpl(Uint8List data) {
  final archive = decodeNotebookArchive(data);
  final pages = <String, PageData>{};
  final assets = <String, Uint8List>{};
  var symbols = <Map<String, dynamic>>[];
  const pagesPrefix = '${AppConfig.pagesDir}/';
  const assetsPrefix = '${AppConfig.assetsDir}/';
  for (final file in archive.files) {
    if (!file.isFile) continue;
    final name = file.name;
    if (name.startsWith(pagesPrefix) && name.endsWith('.json')) {
      // Skip undecodable pages instead of aborting the whole extraction:
      // one truncated page.json used to brick the entire notebook. A
      // partially-opened notebook is recoverable (ghost-entry repair,
      // server pull); an unopenable one is not. If ALL pages are corrupt,
      // the opener's `pages.isEmpty` check still falls back to a full
      // server download.
      try {
        pages[name.split('/').last] =
            decodePageBytes(file.content as List<int>);
      } catch (_) {}
    } else if (name.startsWith(assetsPrefix)) {
      final assetName = name.substring(assetsPrefix.length);
      if (assetName.isNotEmpty) {
        assets[assetName] = Uint8List.fromList(file.content as List<int>);
      }
    } else if (name == 'symbols.json') {
      // Same tolerance as extractSymbolLibraries: malformed symbols must
      // not abort the open — fall back to an empty library.
      try {
        final json = jsonDecode(utf8.decode(file.content as List<int>));
        symbols = (json as List).cast<Map<String, dynamic>>();
      } catch (_) {}
    }
  }
  return (pages: pages, assets: assets, symbolLibraries: symbols);
}

/// Top-level entry point for [SyncService.buildPackageBytesIsolated].
///
/// Accepts plain JSON-compatible types so the data can cross the isolate
/// boundary via SendPort. All Freezed models are pre-serialised by the
/// calling side and reconstructed here before building the archive.
Uint8List _buildPackageBytesInIsolate(Map<String, Object?> params) {
  final metadataJson = params['metadata'] as Map<String, dynamic>;
  final documentJson = params['document'] as Map<String, dynamic>;
  final pagesRaw    = params['pages']    as Map<String, dynamic>;
  final assetsRaw   = params['assets']   as Map<String, Uint8List>?;
  final symbolsRaw  = params['symbols']  as List<dynamic>?;

  final pages = pagesRaw.map(
    (k, v) => MapEntry(k, PageData.fromJson(v as Map<String, dynamic>)),
  );
  final symbols = symbolsRaw
      ?.map((e) => e as Map<String, dynamic>)
      .toList();

  return SyncService.buildPackageBytes(
    metadata: NotebookMetadata.fromJson(metadataJson),
    document: DocumentStructure.fromJson(documentJson),
    pages: pages,
    assets: assetsRaw,
    symbolLibraries: symbols,
  );
}
