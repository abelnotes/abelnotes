import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:abelnotes/core/notebook/page_transfer.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/disk_pages.dart';
import 'package:abelnotes/core/providers/canvas/notebook_save.dart';
import 'package:abelnotes/core/providers/canvas/orphan_assets.dart';
import 'package:abelnotes/core/providers/canvas/page_encoder.dart';
import 'package:abelnotes/core/providers/canvas/page_list_repair.dart';
import 'package:abelnotes/core/providers/canvas/sync_push.dart';
import 'package:abelnotes/core/providers/canvas/sync_records.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/canvas/thumbnails.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart'
    show syncServiceProvider;
import 'package:abelnotes/core/providers/offline_providers.dart'
    show fileServiceProvider;
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart'
    show StrokeOps, splitPageVersion;
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/shared/utils/stamp.dart';

/// A save from start to end: local write, integrity checks, what goes up, and
/// draining all of it before the notebook closes.
class SaveFlow {
  SaveFlow(
    this._core,
    this._sync,
    this._records,
    this._save,
    this._push,
    this._disk,
    this._encoder,
    this._orphans,
    this._repair,
    this._thumbnails, {
    required bool Function() writeBlocked,
    required void Function() wakePull,
    required Future<void> Function() pullNow,
    required Future<void> Function() rememberPosition,
  })  : _writeBlocked = writeBlocked,
        _wakePull = wakePull,
        _pullNow = pullNow,
        _rememberPosition = rememberPosition;

  final CanvasCore _core;
  final SyncSession _sync;
  final SyncRecords _records;
  final NotebookSave _save;
  final SyncPush _push;
  final DiskPages _disk;
  final PageEncoder _encoder;
  final OrphanAssets _orphans;
  final PageListRepair _repair;
  final Thumbnails _thumbnails;

  /// True for a preview or a snapshot being shown: nothing is written.
  final bool Function() _writeBlocked;
  final void Function() _wakePull;
  final Future<void> Function() _pullNow;
  final Future<void> Function() _rememberPosition;

  static const int _maxPreSaveGuardAborts = 3;
  static const Duration _preSaveGuardWindow = Duration(seconds: 10);

  Future<void> save() async {
    if (_core.state == null || _writeBlocked()) return;
    // Run even when not dirty if a delete queue is pending: a delete-only
    // save that failed remotely leaves isDirty false, and without this the
    // queued DELETEs would wait for an unrelated edit to be retried.
    final hasPendingDeletes = _sync.pendingPageDeletes.isNotEmpty ||
        _sync.pendingAssetDeletes.isNotEmpty;
    // Disk first, without the sync lock: an upload or a pull can hold that
    // for minutes, and a crash meanwhile lost every edit made since.
    final local = _save.persistLocal();
    if (_save.discardRequested) return;
    // With no sync the local write is the whole save, and the remote path
    // below (which refreshes the library thumbnail) never runs.
    if (_core.ref.read(syncServiceProvider) == null) {
      _thumbnails.refresh(_core.state!, _core.state!.metadata.id);
    }
    if (!_core.state!.isDirty && !hasPendingDeletes) {
      await local;
      return;
    }
    _wakePull();
    final lease = await _sync.acquireLease();
    if (lease == null || _core.state == null) return;
    bool lockTransferred = false;
    try {
      lockTransferred = await _saveInner(lease);
    } finally {
      if (!lockTransferred) lease.release();
    }
  }

  /// Performs local save synchronously, then hands the sync lock to a
  /// background task that uploads to the server.
  ///
  /// Returns `true` if the background task has taken ownership of the
  /// sync lock (caller must NOT release it). Returns `false` if the
  /// caller must release the lock itself (nothing scheduled).
  Future<bool> _saveInner(SyncLockLease lease) async {
    final plan = _prepareSave();
    if (plan == null) return false;
    // Page residency: pages kept on disk that this save must carry
    // (compaction or corrupt heal) are loaded from the store here — the
    // plan itself is built synchronously — and uploaded whole WITHOUT
    // joining state.pages or becoming resident.
    if (DiskPages.enabled) await _loadPlanPagesFromDisk(plan);
    final snapshotDirtyAssetKeys = _commitSaveSnapshot(plan);

    // Encode the dirty pages ONCE, up front. Both consumers reuse these
    // bytes: the upload and the local write (cache hit by identity). The
    // encode respects the quiet-pointer gate so it can't kink a stroke.
    final preEncodedDirty =
        await _encoder.encode(plan.changedPages, evictMissing: false);

    // The upload starts before the local write: small edits reach the
    // server in seconds instead of waiting for the disk.
    final remoteSyncFuture = _push.startRemoteSync(plan, preEncodedDirty);
    final localSaveFuture = _writeLocally(plan);
    _push.trackRemoteSave(
        plan, snapshotDirtyAssetKeys, remoteSyncFuture, localSaveFuture, lease);
    return true;
  }

  /// Loads [names] from the local store for the upload this save carries
  /// (page residency): pages kept on disk are read whole WITHOUT joining
  /// state.pages and WITHOUT becoming resident — they left memory on
  /// purpose and this read only pushes them. Returns the loaded pages,
  /// empty when the notifier is disposed or the notebook / open generation
  /// changed mid-load (the caller keeps the names queued).
  Future<Map<String, PageData>> _loadForUpload(Iterable<String> names) async {
    final start = _core.state;
    if (_core.isDisposed || start == null) return const {};
    final id = start.metadata.id;
    final gen = _core.openGeneration;
    final loaded = await _disk.loadFromStore(id, names.toList());
    if (_core.isDisposed || _core.state == null) return const {};
    if (_core.state!.metadata.id != id || _core.openGeneration != gen) return const {};
    return loaded;
  }

  /// Page residency: folds into [plan] the pages kept on disk that this
  /// save must carry: compaction pages (queued in [_sync.compactNext],
  /// written whole folding their stroke chunks) and corrupt-heal pages
  /// (queued in [_sync.healOnDiskPages], re-uploaded from the store copy
  /// after a pull found the server version unreadable). A name whose load
  /// comes back empty STAYS queued for the next save; loaded pages join
  /// the upload only — never state.pages, the residency maps or the
  /// dirty-detection baselines (the push baselines that assume residency
  /// simply omit them).
  Future<void> _loadPlanPagesFromDisk(SavePlan plan) async {
    final compact =
        _sync.compactNext.where(_disk.onDisk.contains).toList();
    final heal =
        _sync.healOnDiskPages.where(_disk.onDisk.contains).toList();
    _sync.neverSentPages.removeWhere(
        (fn) => !_disk.onDisk.contains(fn) || _sync.lastPageEtags.containsKey(fn));
    // A few at a time: a copied book can hold a thousand. The next pull finds
    // the rest still missing on the server and asks for another save.
    final never = _sync.neverSentPages.take(40).toList();
    if (compact.isEmpty && heal.isEmpty && never.isEmpty) return;
    final loaded = await _loadForUpload({...compact, ...heal, ...never});
    final id = plan.s.metadata.id;
    for (final fn in never) {
      final page = loaded[fn];
      if (page == null) continue;
      _sync.neverSentPages.remove(fn);
      plan.changedPages[fn] = page;
      for (final key in {
        ...DiskPages.assetRefsOf(page),
        if (page.layers.background.pdfAsset case final bg?) bg,
      }) {
        if (_sync.uploadedAssetKeys.contains(key)) continue;
        if (plan.changedAssets.containsKey(key)) continue;
        final bytes = await plan.fileService.readStoreAsset(id, key);
        if (bytes != null) plan.changedAssets[key] = bytes;
      }
    }
    for (final fn in compact) {
      final page = loaded[fn];
      if (page == null) continue;
      _sync.compactNext.remove(fn);
      plan.compactPages.add(fn);
      plan.changedPages[fn] = page;
    }
    for (final fn in heal) {
      final page = loaded[fn];
      if (page == null) continue;
      _sync.healOnDiskPages.remove(fn);
      plan.changedPages[fn] = page;
    }
  }

  /// Stage 1: the integrity guards, then which pages, assets and deletions
  /// this save carries. Null when there is nothing to save or push.
  SavePlan? _prepareSave() {
    if (_core.state == null || !_core.state!.isDirty) return null;

    // ── Pre-flight integrity guard ──
    //
    // If `state.pages` holds page data for a fileName that
    // `state.document` doesn't reference, uploading the document as-is
    // would propagate the inconsistency to the server and cause every
    // other device pulling next to lose those pages from the navigator.
    // Repair in-state FIRST (heal preserves chapterId via
    // metadata.chapters[].pageIds), then save the consistent state.
    //
    // This is the brake that breaks the corruption cycle even when an
    // older client version is still running on another machine — the
    // save path on THIS device refuses to publish a document that is
    // demonstrably less complete than the local pages map.
    {
      final cur = _core.state!;
      final docFns = cur.document.pages.map((p) => p.fileName).toSet();
      final missing =
          cur.pages.keys.where((fn) => !docFns.contains(fn)).toList();
      if (missing.isNotEmpty) {
        print('[Canvas] PRE-SAVE GUARD: state.pages has ${missing.length} '
            'fileNames not in state.document — running heal before upload');
        _repair.inState();
      }
    }

    // ── Pre-save integrity guard #2 ──
    //
    // Reject the save if the document references pages whose data isn't in
    // memory (state.pages). A previous partial pull can leave us with
    // `document.pages.length > state.pages.length`; if save() ships that
    // state, syncDelta writes a document.json listing pages whose bytes
    // we'd upload with old content (or not at all), silently corrupting
    // every other device's view. Abort and let the next pull re-hydrate
    // instead.
    {
      final cur = _core.state!;
      // On disk counts too: an evicted page is not missing data.
      final missingData =
          cur.document.pages.where((e) => !_core.hasPage(e.fileName)).toList();
      if (missingData.isNotEmpty) {
        final sample = missingData.take(3).map((e) => e.fileName).join(', ');
        // Abort rate-limit: each abort kicks a pull, and on pathologically
        // broken state that pull can't fix it, repeating forever. After
        // _maxPreSaveGuardAborts aborts inside _preSaveGuardWindow we STOP
        // kicking pulls — the next user-initiated save / pull-timer tick
        // will retry naturally, with no chance of a save↔abort↔pull loop.
        final now = DateTime.now();
        if (_sync.preSaveGuardSince == null ||
            now.difference(_sync.preSaveGuardSince!) > _preSaveGuardWindow) {
          _sync.preSaveGuardSince = now;
          _sync.preSaveGuardAborts = 0;
        }
        _sync.preSaveGuardAborts++;
        final triggerPull = _sync.preSaveGuardAborts <= _maxPreSaveGuardAborts;
        print('[Canvas] PRE-SAVE GUARD #2: aborting — document has '
            '${missingData.length} entries without page data '
            '($sample${missingData.length > 3 ? "..." : ""})'
            '${triggerPull ? ". Triggering pull to re-hydrate first." : " (rate-limited: ${_sync.preSaveGuardAborts} in ${_preSaveGuardWindow.inSeconds}s — not kicking another pull)."}');
        unawaited(CrashLogger.append(
          '[Save] aborted: doc=${cur.document.pages.length} > '
          'pages=${cur.pages.length} (missing: $sample) '
          'guard#${_sync.preSaveGuardAborts} pull=$triggerPull',
        ));
        if (triggerPull) {
          unawaited(_pullNow());
        }
        return null;
      }
    }

    // ── Compact orphan assets only when pages were deleted this save ──
    // Running prune on every save is unsafe: during pull/cross-device
    // races, transient state can mark assets as orphan that another
    // device still uses → mass DELETE + cross-device ping-pong. Gating
    // it to "this save deleted at least one page" matches the actual
    // user intent (re-import / page deletion) without firing spuriously.
    // _orphans.prune is called below, AFTER deletedPages is computed.

    final s = _core.state!;
    final syncService = _core.ref.read(syncServiceProvider);
    final fileService = _core.ref.read(fileServiceProvider);
    if (syncService == null) return null;

    // Always derive pageCount from the live document so the DB is never
    // left with a stale count (e.g. after an auto-accept stamped the
    // server's old count onto metadata).
    final updatedMeta = s.metadata.copyWith(
      modifiedAt: stampNow(),
      pageCount: s.document.pages.length,
      chapters: chaptersWithMembership(s.metadata.chapters, s.document),
    );

    // ── Detect which pages actually changed (identity comparison) ──
    final changedPages = <String, PageData>{};

    for (final entry in s.pages.entries) {
      if (!identical(entry.value, _sync.lastSyncedPages[entry.key])) {
        changedPages[entry.key] = entry.value;
      }
    }
    // Also detect new pages (added since last sync)
    for (final key in s.pages.keys) {
      if (!_sync.lastSyncedPages.containsKey(key)) {
        changedPages[key] = s.pages[key]!;
      }
    }
    // Pages to write whole on close, folding their stroke chunks; all pages
    // with chunks once the readers gate closed (README.md, "Readers gate").
    if (StrokeOps.writing &&
        syncService.chunkWritesOpen(s.metadata.id) == false) {
      _sync.compactNext.addAll(_pagesWithChunks());
    }
    final compactPages = {
      for (final fn in _sync.compactNext)
        if (s.pages.containsKey(fn)) fn,
    };
    if (DiskPages.enabled) {
      // Page residency: a page kept on disk is not in memory here, but it
      // still owes a whole write. [_saveInner] loads those names from the
      // store right after this plan and folds them into the upload; they
      // STAY queued so a load failure retries on the next save instead of
      // silently dropping the page's chunks. Stale names (neither resident
      // nor on disk) leave the queue, as the clear() did for everything.
      _sync.compactNext.removeWhere(
          (fn) => s.pages.containsKey(fn) || !_disk.onDisk.contains(fn));
    } else {
      _sync.compactNext.clear();
    }
    for (final fn in compactPages) {
      changedPages[fn] = s.pages[fn]!;
    }

    // Detect changed assets
    final changedAssets = <String, Uint8List>{};
    for (final key in _sync.dirtyAssetKeys) {
      if (s.assetBytes.containsKey(key)) {
        changedAssets[key] = s.assetBytes[key]!;
      }
    }

    // Detect deleted pages (existed in last sync but no longer in current state)
    // An evicted page (on disk, not in memory) is not deleted: the document
    // still lists it, so only a fileName in neither place counts.
    final docFns = s.document.pages.map((p) => p.fileName).toSet();
    final deletedPages = <String>[];
    // An evicted page (page residency) is a candidate too: its baselines
    // forgot it, but it still sits in the store and must be deleted there.
    for (final key in {..._sync.lastSyncedPages.keys, ..._disk.onDisk}) {
      if (!s.pages.containsKey(key) &&
          !docFns.contains(key) &&
          !_disk.unlisted.contains(key)) {
        deletedPages.add(key);
      }
    }
    if (deletedPages.isNotEmpty) {
      // The queued local write must still SEE them in _disk.onDisk to delete
      // the store copies (its diff runs while that write waits on the queue):
      // forget them only once every queued write is done.
      final doomed = deletedPages.toList();
      unawaited(() async {
        await _save.awaitWriteQueue();
        for (final key in doomed) {
          _disk.forget(key);
        }
      }());
    }
    // Stage into the persistent pending queue so a thrown remote sync
    // doesn't lose the deletion request — _remoteSync merges these and
    // clears them on confirmed success.
    _sync.pendingPageDeletes.addAll(deletedPages);

    // Drop pending DELETEs that conflict with what we're about to PUT.
    // Without this guard, Phase 0 of syncDelta (DELETE) fires in
    // parallel with Phase 1 (PUT) — a stale pending delete for
    // page_010.json could race the new page_010.json PUT and leave the
    // server without the just-uploaded content. _nextPageFileName
    // reuses numeric suffixes after deletion, so this collision is
    // realistic when the user re-imports a PDF after deleting the prior.
    if (changedPages.isNotEmpty) {
      _sync.pendingPageDeletes
          .removeWhere((fn) => changedPages.containsKey(fn));
    }
    if (changedAssets.isNotEmpty) {
      _sync.pendingAssetDeletes
          .removeWhere((id) => changedAssets.containsKey(id));
    }

    // Now it's safe to compact orphan assets: we have a stable view of
    // which pages were just deleted, and we only run prune at all when
    // the user actually removed something this save (avoids racing pull).
    if (deletedPages.isNotEmpty) {
      _orphans.prune();
      // Persist the pending queue EAGERLY, not only in the remote-sync
      // success path: if the upload fails (offline) and the app dies
      // before the next successful save, an unpersisted delete is lost
      // and the page resurrects from the server on the next pull.
      unawaited(_records.savePendingDeletes(s.metadata.id));
    }

    debugPrint('[Canvas] Dirty: ${changedPages.length} pages, '
        '${changedAssets.length} assets, ${deletedPages.length} deleted');

    return SavePlan(
      s: s,
      syncService: syncService,
      fileService: fileService,
      updatedMeta: updatedMeta,
      changedPages: changedPages,
      changedAssets: changedAssets,
      deletedPages: deletedPages,
      compactPages: compactPages,
    );
  }

  /// Stage 2: the state moves on at once so the UI unblocks, and the dirty
  /// asset keys of this save are captured (cleared only if the upload lands).
  Set<String> _commitSaveSnapshot(SavePlan plan) {
    final s = plan.s;
    final updatedMeta = plan.updatedMeta;
    // Update state IMMEDIATELY so the UI unblocks on this microtask.
    //    The remote delta sync and the local ZIP write run in parallel in
    //    the background while we return control to the caller.
    if (_core.state != null) {
      final changedDuringSave = !identical(_core.state!.pages, s.pages);
      _core.state = _core.state!.copyWith(
        metadata: updatedMeta,
        isDirty: changedDuringSave,
      );
    }
    _rememberPosition();

    // Capture a snapshot of the dirty assets so we can clear them only if
    // the remote commit succeeds. Doing this optimistically lost dirty
    // state when the upload failed halfway through the ordered commit.
    return Set<String>.of(_sync.dirtyAssetKeys);
  }

  /// Stage 3, local: queues the write of everything the store lacks.
  Future<bool> _writeLocally(SavePlan plan) {
    final s = plan.s;
    final updatedMeta = plan.updatedMeta;
    // Persist locally: everything the store lacks, this snapshot
    //    included. Queued after any earlier local write, not behind the
    //    upload; the ETag persist below waits for it.
    final localSaveFuture = _save.persistLocal();

    _thumbnails.refresh(s, updatedMeta.id);

    return localSaveFuture;
  }

  /// Drain every in-flight pull / pulled-save / remote-save so the .abelnote +
  /// SQLite metadata are up to date on disk.  Keeps `state` alive so the UI
  /// doesn't flash the "Nessun notebook aperto" fallback while the caller is
  /// still animating a pop.
  ///
  /// **Call this BEFORE `Navigator.pop()`** if the caller relies on reloading
  /// library metadata after the pop — otherwise the library's `.then()` fires
  /// as soon as the pop begins and reads a stale SQLite row (the bug where a
  /// notebook syncs 31 pages on open but the library card stays at "1 pagina"
  /// after exit because the pulled-save hadn't reached SQLite yet).
  /// With [compact], pages with at least [compactFrom] stroke chunks are
  /// written whole first, so releases that read only snapshots see every
  /// stroke (closing: every page with chunks; going to the background: busy ones).
  Future<void> flushPendingWork(
      {bool compact = false,
      int compactFrom = 1,
      bool abandonPull = false}) async {
    _thumbnails.flush();
    _sync.pullLoopOn = false;
    _sync.pullTimer?.cancel();
    _sync.pullTimer = null;
    if (abandonPull) _sync.pullAbandoned = true;
    _rememberPosition();

    final pendingPull = _sync.pendingPullFuture;
    if (pendingPull != null) {
      try {
        await pendingPull;
      } catch (_) {}
    }
    _sync.pendingPullFuture = null;

    final pendingSave = _sync.pendingPulledLocalSave;
    if (pendingSave != null) {
      try {
        await pendingSave;
      } catch (_) {}
    }
    _sync.pendingPulledLocalSave = null;

    if (compact &&
        StrokeOps.writing &&
        !_save.discardRequested &&
        _core.state != null) {
      // An upload still running may add a chunk: count after it.
      final inFlight = _sync.pendingRemoteSave;
      if (inFlight != null) {
        try {
          await inFlight;
        } catch (_) {}
      }
      final withChunks = [
        for (final e in _sync.lastPageEtags.entries)
          if (splitPageVersion(e.value).chunks.length >= compactFrom) e.key,
      ];
      if (withChunks.isNotEmpty && _core.state != null) {
        _sync.compactNext.addAll(withChunks);
        _core.state = _core.state!.copyWith(isDirty: true);
      }
    }

    // Edits since the last autosave go up as well, not only to disk:
    // leaving no longer waits for a "save before leaving?" answer.
    if (!_save.discardRequested && (_core.state?.isDirty ?? false)) {
      try {
        await save();
      } catch (_) {}
    }

    // Await any in-flight remote sync (launched fire-and-forget by save())
    // — without this, exiting during an upload can leave a half-committed
    // delta folder on the server (pages written, metadata.json stale),
    // which another device will then see as a conflict.
    final pendingRemoteSave = _sync.pendingRemoteSave;
    if (pendingRemoteSave != null) {
      try {
        await pendingRemoteSave;
      } catch (_) {}
    }
    _sync.pendingRemoteSave = null;

    // Await in-flight local ZIP rebuild (from save()'s background task).
    // Otherwise exit-after-stroke can leave the .abelnote without the very
    // last stroke, and a cold reopen would show pre-stroke content until
    // the next pull brings it back from the server.
    await _save.awaitPendingWrite();

    // Last word to the disk: whatever the state holds and the store lacks,
    // then every queued local write.
    if (!_save.discardRequested && _core.state != null) {
      try {
        await _save.persistLocal();
      } catch (_) {}
    }
    await _save.awaitWriteQueue();
  }

  /// Pages whose last known server version has stroke chunks.
  List<String> _pagesWithChunks() => [
        for (final e in _sync.lastPageEtags.entries)
          if (splitPageVersion(e.value).chunks.isNotEmpty) e.key,
      ];

  /// After a pull: the readers gate closed while chunks are live, so the
  /// next save writes those pages whole.
  void compactIfGateClosed() {
    final s = _core.state;
    if (s == null || _core.isDisposed || !StrokeOps.writing) return;
    final sync = _core.ref.read(syncServiceProvider);
    if (sync == null || sync.chunkWritesOpen(s.metadata.id) != false) return;
    final docFns = s.document.pages.map((e) => e.fileName).toSet();
    final pages = <String>[];
    for (final fn in _pagesWithChunks()) {
      if (s.pages.containsKey(fn)) {
        pages.add(fn);
        continue;
      }
      // Page residency: a page kept on disk is compacted too — the save
      // loads it from the store and writes it whole. It must still be in
      // the document: a stale etag for a deleted page must not resurrect.
      if (DiskPages.enabled && _disk.onDisk.contains(fn) && docFns.contains(fn)) {
        pages.add(fn);
      }
    }
    if (pages.isEmpty || _sync.compactNext.containsAll(pages)) return;
    _sync.compactNext.addAll(pages);
    if (!s.isDirty) _core.state = s.copyWith(isDirty: true);
    unawaited(save().catchError((Object e) {
      debugPrint('[Canvas] compaction save failed: $e');
    }));
  }
}
