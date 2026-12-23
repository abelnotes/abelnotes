import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart'
    show syncServiceProvider;
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart'
    show remoteStoreProvider;
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/sync_baselines.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart' show StrokeOps;
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_cells.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// What a restart must still know of the open notebook's sync: the versions
/// this device holds, the merge base of what was never uploaded, the deletes
/// and the metadata commit the server has yet to take.
class SyncRecords {
  SyncRecords(this._core, this._sync, {required bool Function() storeIsBehind})
      : _storeIsBehind = storeIsBehind;

  final CanvasCore _core;
  final SyncSession _sync;

  /// The local store misses a write.
  final bool Function() _storeIsBehind;

  final Map<String, bool> _localOnlyCache = {};

  static String? _opened(String? stored) =>
      stored == null ? null : LocalVault.openText(stored);

  static String _unpushedBaseDocKey(String id) => 'unpushed_base_doc_$id';
  static String _unpushedBaseMetaKey(String id) => 'unpushed_base_meta_$id';
  static String _pendingPageDeletesPrefsKey(String notebookId) =>
      'pending_page_deletes_$notebookId';
  static String _pendingAssetDeletesPrefsKey(String notebookId) =>
      'pending_asset_deletes_$notebookId';
  static String _pendingMetaCommitPrefsKey(String notebookId) =>
      'pending_meta_commit_$notebookId';

  /// Whether the user keeps [notebookId] off the remote. Cached: read on every
  /// save and pull tick, and it changes only through [forgetLocalOnly].
  Future<bool> isLocalOnly(String notebookId) async {
    final cached = _localOnlyCache[notebookId];
    if (cached != null) return cached;
    try {
      final flag =
          await _core.ref.read(fileServiceProvider).isNotebookLocalOnly(notebookId);
      return _localOnlyCache[notebookId] = flag;
    } catch (_) {
      // Unknown: assume it syncs, which is the pre-existing behaviour. The
      // opposite guess would silently stop syncing a notebook.
      return false;
    }
  }

  void markLocalOnly(String id) => _localOnlyCache[id] = true;
  void forgetLocalOnly(String id) => _localOnlyCache.remove(id);

  /// Keeps the last server-confirmed page list and metadata across closing
  /// the notebook. Written once: later failures share the same baseline.
  Future<void> saveUnpushedBase(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final doc = _sync.lastSyncedDocument;
      final meta = _sync.lastSyncedMetadata;
      if (doc != null && !prefs.containsKey(_unpushedBaseDocKey(id))) {
        await prefs.setString(_unpushedBaseDocKey(id),
            LocalVault.sealText(jsonEncode(doc.toJson())));
      }
      if (meta != null && !prefs.containsKey(_unpushedBaseMetaKey(id))) {
        await prefs.setString(_unpushedBaseMetaKey(id),
            LocalVault.sealText(jsonEncode(meta.toJson())));
      }
    } catch (e) {
      _bookkeepingFailed('saving the merge base', e);
    }
  }

  Future<void> clearUnpushedBase(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unpushedBaseDocKey(id));
      await prefs.remove(_unpushedBaseMetaKey(id));
    } catch (e) {
      _bookkeepingFailed('clearing the merge base', e);
    }
    await _sync.clearAttempted(id);
  }

  /// The page list's 3-way merge needs the server's baseline, not the local
  /// copy just loaded: with that as base, a move made offline read as "no
  /// change" and the remote order won.
  Future<void> restoreUnpushedBase(String notebookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final doc = _opened(prefs.getString(_unpushedBaseDocKey(notebookId)));
      final meta = _opened(prefs.getString(_unpushedBaseMetaKey(notebookId)));
      if (doc != null) {
        _sync.lastSyncedDocument =
            DocumentStructure.fromJson(jsonDecode(doc) as Map<String, dynamic>);
      }
      if (meta != null) {
        _sync.lastSyncedMetadata =
            NotebookMetadata.fromJson(jsonDecode(meta) as Map<String, dynamic>);
      }
    } catch (e) {
      _bookkeepingFailed('reading the merge base', e);
    }
  }

  /// Store folder of [notebookId] and the server its baseline is for.
  Future<({String dir, String? identity})> _baselineTarget(
      String notebookId) async {
    try {
      final dir = _core.ref.read(fileServiceProvider).notebookStoreDir(notebookId);
      final remote = _core.ref.read(remoteStoreProvider);
      return (dir: dir, identity: await SyncBaselines.identityOf(remote));
    } catch (_) {
      return (dir: '', identity: null); // no store or disposed: prefs only
    }
  }

  Future<void> forgetBaseline(String notebookId) async {
    final t = await _baselineTarget(notebookId);
    await SyncBaselines.forget(t.dir, notebookId, t.identity);
  }

  /// Restore [_sync.lastPageEtags] from disk. This MUST reflect the ETags of the
  /// page content we actually have locally — i.e. only ETags that were
  /// successfully downloaded or uploaded. Never pre-populate from live
  /// server state on open: the server may have moved while we were closed,
  /// and pre-filling with current server ETags would silently make the
  /// first pull think 'nothing changed' even though our local .abelnote is
  /// stale (the 'iPad wrote page_164 while PC was offline → PC opens but
  /// pull is no-op → local stays stale forever' bug).
  ///
  /// Also primes [_sync.remoteMetaEtag]. Both come from [SyncBaselines]:
  /// the store's shared file, else this install's prefs.
  Future<void> loadBaseline(String notebookId) async {
    try {
      final t = await _baselineTarget(notebookId);
      final base = await SyncBaselines.read(t.dir, notebookId, t.identity);

      // Last-saved meta ETag lets the first pull skip cheaply when the
      // server hasn't moved. Kept if already in memory (same notebook).
      if (_sync.remoteMetaEtag == null && base.metaEtag != null) {
        _sync.remoteMetaEtag = base.metaEtag;
      }

      // Empty on a fresh install with no shared baseline: the first pull
      // then treats every page as potentially changed and downloads it.
      _sync.lastPageEtags = base.pageEtags;
      final sync = _core.ref.read(syncServiceProvider);
      if (StrokeOps.writing && sync != null && !sync.isOffline) {
        sync.offerOpsSeeds(notebookId,
            await SyncBaselines.readOpsPrints(t.dir, notebookId, t.identity));
      }
      unawaited(CrashLogger.append('[Pull] baseline: '
          '${base.pageEtags.length} page versions, '
          'meta ${base.metaEtag != null ? "known" : "unknown"}'));

      // NOTE: we intentionally do NOT seed _sync.lastPageEtags from the server's
      // current state when prefs is empty. Seeding from live server state
      // is UNSAFE: if another device (iPad) has uploaded new page content
      // but the ordered commit didn't finish (metadata.json still stale),
      // the server's page ETags are newer than what our local .abelnote
      // reflects — caching them as-is lies to the pull diff ('cached ==
      // server, nothing to download') and the iPad edits stay invisible
      // forever. Silent data loss.
      //
      // Acceptable cost: first post-upgrade open re-downloads every page
      // once. After that, the persisted cache kicks in and cross-device
      // sync works with 2 s latency. Correctness > bandwidth.

      debugPrint(
          '[Canvas] Initialized ${_sync.lastPageEtags.length} page ETags '
          '(persisted meta etag: ${_sync.remoteMetaEtag != null})');
    } catch (e) {
      debugPrint('[Canvas] Could not init page ETags: $e');
    }
  }

  /// Pages deleted here that the server may still list, as last saved.
  Future<List<String>> pendingPageDeletes(String notebookId) async =>
      (await SharedPreferences.getInstance())
          .getStringList(_pendingPageDeletesPrefsKey(notebookId)) ??
      const [];

  /// [commitWaits] runs when the server still has to take a metadata commit.
  Future<void> loadPending(String notebookId,
      {required void Function() commitWaits}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = prefs.getStringList(_pendingPageDeletesPrefsKey(notebookId));
      final a = openNames(
          prefs.getStringList(_pendingAssetDeletesPrefsKey(notebookId)) ??
              const []);
      _sync.pendingPageDeletes
        ..clear()
        ..addAll(p ?? const []);
      _sync.pendingAssetDeletes
        ..clear()
        ..addAll(a);
      if (_sync.pendingPageDeletes.isNotEmpty ||
          _sync.pendingAssetDeletes.isNotEmpty) {
        debugPrint('[Canvas] Loaded pending deletes: '
            '${_sync.pendingPageDeletes.length} pages, '
            '${_sync.pendingAssetDeletes.length} assets');
      }
      // Pending metadata commit: a previous run may have left the server
      // half-committed (pages + document landed but metadata.json
      // upload failed). Pick up where we left off — retry every minute
      // until it lands. Other devices' meta-ETag won't advance until
      // this commits, so cross-device sync is stuck without it.
      final metaB64 =
          _opened(prefs.getString(_pendingMetaCommitPrefsKey(notebookId)));
      if (metaB64 != null && metaB64.isNotEmpty) {
        try {
          _sync.pendingMetaCommitBytes = base64Decode(metaB64);
          debugPrint('[Canvas] Loaded pending metadata commit: '
              '${_sync.pendingMetaCommitBytes!.length} bytes');
          commitWaits();
        } catch (_) {
          await prefs.remove(_pendingMetaCommitPrefsKey(notebookId));
        }
      }
    } catch (e) {
      _bookkeepingFailed('reading pending deletes', e);
    }
  }

  Future<void> savePendingDeletes(String notebookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_pendingPageDeletesPrefsKey(notebookId),
          _sync.pendingPageDeletes.toList());
      await prefs.setStringList(_pendingAssetDeletesPrefsKey(notebookId),
          sealNames(_sync.pendingAssetDeletes));
    } catch (e) {
      _bookkeepingFailed('saving pending deletes', e);
    }
  }

  Future<void> savePendingMetaCommit(
      String notebookId, Uint8List? bytes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (bytes == null) {
        await prefs.remove(_pendingMetaCommitPrefsKey(notebookId));
      } else {
        await prefs.setString(_pendingMetaCommitPrefsKey(notebookId),
            LocalVault.sealText(base64Encode(bytes)));
      }
    } catch (e) {
      _bookkeepingFailed('saving the pending metadata commit', e);
    }
  }

  /// Persist [_sync.lastPageEtags] to disk. Called after every pull/save cycle
  /// that updates the map so a cold restart resumes with the ETag state
  /// that matches our local .abelnote content.
  Future<void> savePageEtags(String notebookId) async {
    // The disk misses a write: versions it does not hold must not be recorded
    // as here. The write that catches up records them.
    if (_storeIsBehind()) return;
    final t = await _baselineTarget(notebookId);
    final sync = _core.ref.read(syncServiceProvider);
    await SyncBaselines.write(t.dir, notebookId, t.identity,
        pageEtags: Map.of(_sync.lastPageEtags),
        opsPrints: StrokeOps.writing && sync != null && !sync.isOffline
            ? sync.opsPrints(notebookId)
            : null);
  }

  /// Persist the current [_sync.remoteMetaEtag] so next app launch can skip the
  /// redundant first pull when nothing changed on the server.
  ///
  /// Also mirrors the ETag into the SQLite notebooks row. Without that, the
  /// library's background sync (which reads the etag from the DB) sees a
  /// stale value for any notebook that was pulled WITHOUT a save() cycle —
  /// and then re-downloads every page of every notebook on the next BgSync
  /// tick, burning Tailscale bandwidth and delaying the real sync of the
  /// notebook the user currently has open ("0 new, 109 refresh" x every
  /// notebook in the library).
  Future<void> saveMetaEtag(String notebookId) async {
    final etag = _sync.remoteMetaEtag;
    if (etag == null || etag.isEmpty || _storeIsBehind()) return;
    final t = await _baselineTarget(notebookId);
    await SyncBaselines.write(t.dir, notebookId, t.identity, metaEtag: etag);
    // Mirror into the DB so BgSync's ETag comparison sees the current value.
    try {
      final fileService = _core.ref.read(fileServiceProvider);
      final doc = _core.state?.document;
      if (doc == null || _sync.allPagesSent(doc)) {
        await fileService.markNotebookSynced(notebookId, etag);
      }
    } catch (e) {
      debugPrint('[Canvas] Could not mirror meta ETag to DB: $e');
    }
  }

  /// The notes are safe, but the next sync may repeat or miss a step. Only
  /// the type goes in the log: a parse error quotes titles.
  void _bookkeepingFailed(String what, Object e) =>
      unawaited(CrashLogger.append('[Sync] $what FAILED: ${e.runtimeType}'));
}
