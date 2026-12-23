part of '../canvas_provider.dart';

extension CanvasSaveOps on CanvasNotifier {
  /// Zooms by [factor] around the viewport centre (Ctrl + / Ctrl −).
  void zoomBy(double factor) {
    final s = _core.state;
    final vp = _viewportSize;
    if (s == null || vp == null) return;
    final z = (s.zoom * factor).clamp(0.25, 5.0);
    final c = Offset(vp.width / 2, vp.height / 2);
    setZoomAndPan(z, c - (c - s.panOffset) * (z / s.zoom));
  }

  void resetZoom() {
    if (_core.state == null) return;
    if (_core.state!.isScratch) {
      fitToContent();
      return;
    }
    final z = defaultZoom();
    _bumpInteract();
    _core.state = _core.state!.copyWith(zoom: z, panOffset: centeredPanOffset(z));
  }

  /// Double-tap: from the default view (page width, centred) zoom in; from
  /// anywhere else go back to it, which also brings a lost page back.
  void toggleDefaultZoom() {
    final s = _core.state;
    if (s == null) return;
    final z = defaultZoom();
    final home = centeredPanOffset(s.zoom);
    final atDefault =
        (s.zoom - z).abs() < z * 0.05 && (s.panOffset.dx - home.dx).abs() < 8;
    if (s.isScratch || !atDefault) {
      resetZoom();
      return;
    }
    final zoomed = (z * 2).clamp(0.3, 5.0).toDouble();
    _bumpInteract();
    _core.state = s.copyWith(zoom: zoomed, panOffset: centeredPanOffset(zoomed));
  }

  /// Pulls a page that was dragged or zoomed almost out of view back into it.
  /// Moving past an edge is free while a quarter of the page stays visible.
  void settlePan() {
    final s = _core.state;
    final vp = _viewportSize;
    final page = s?.currentPage;
    if (s == null || vp == null || page == null || s.isScratch) return;
    final pan =
        CanvasNotifier.settledPan(vp, Size(page.width, page.height), s.zoom, s.panOffset);
    if (pan != s.panOffset) {
      _bumpInteract();
      _core.state = s.copyWith(panOffset: pan);
    }
  }

  double _zoomFor(PageData? page) {
    final vp = _viewportSize;
    if (vp == null || page == null) return 2.0;
    return CanvasNotifier.fitWidthZoom(vp, Size(page.width, page.height));
  }

  /// Puts the notebook on disk now, e.g. before the OS may kill the app.
  Future<bool> persistLocalNow() =>
      _core.state == null ? Future<bool>.value(false) : _save.persistLocal();

  /// Drains the pending write queue and puts the notebook on disk, so a
  /// reader can see every edit made so far (package export under page
  /// residency reads the store, not the state).
  Future<void> flushLocal() async {
    if (_core.state == null) return;
    await _save.awaitWriteQueue();
    await _save.persistLocal();
  }

  /// The user chose to leave without what could not be saved: closing must
  /// neither write nor upload it.
  void discardUnsavedEdits() {
    if (_core.state == null) return;
    _save.discard();
    _core.state = _core.state!.copyWith(isDirty: false);
  }

  Future<void> save() async {
    if (_core.state == null || _preview || _loadingSnapshotId != null) return;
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
    if (_ref.read(syncServiceProvider) == null) {
      _thumbnails.refresh(_core.state!, _core.state!.metadata.id);
    }
    if (!_core.state!.isDirty && !hasPendingDeletes) {
      await local;
      return;
    }
    _wakePullFromIdle();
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
    if (CanvasNotifier.pageResidency) await _loadPlanPagesFromDisk(plan);
    final snapshotDirtyAssetKeys = _commitSaveSnapshot(plan);

    // Encode the dirty pages ONCE, up front. Both consumers reuse these
    // bytes: the upload and the local write (cache hit by identity). The
    // encode respects the quiet-pointer gate so it can't kink a stroke.
    final preEncodedDirty =
        await _encodePagesWithCache(plan.changedPages, evictMissing: false);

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
    if (_disposed || start == null) return const {};
    final id = start.metadata.id;
    final gen = _openGeneration;
    final loaded = await _loadPagesFromStore(id, names.toList());
    if (_disposed || _core.state == null) return const {};
    if (_core.state!.metadata.id != id || _openGeneration != gen) return const {};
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
        _sync.compactNext.where(_pagesOnDisk.contains).toList();
    final heal =
        _sync.healOnDiskPages.where(_pagesOnDisk.contains).toList();
    _sync.neverSentPages.removeWhere(
        (fn) => !_pagesOnDisk.contains(fn) || _sync.lastPageEtags.containsKey(fn));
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
        ...CanvasNotifier._assetRefsOf(page),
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
        _healOrphanedPagesInState();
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
          cur.document.pages.where((e) => !hasPage(e.fileName)).toList();
      if (missingData.isNotEmpty) {
        final sample = missingData.take(3).map((e) => e.fileName).join(', ');
        // Abort rate-limit: each abort kicks a pull, and on pathologically
        // broken state that pull can't fix it, repeating forever. After
        // _maxPreSaveGuardAborts aborts inside _preSaveGuardWindow we STOP
        // kicking pulls — the next user-initiated save / pull-timer tick
        // will retry naturally, with no chance of a save↔abort↔pull loop.
        final now = DateTime.now();
        if (_sync.preSaveGuardSince == null ||
            now.difference(_sync.preSaveGuardSince!) > CanvasNotifier._preSaveGuardWindow) {
          _sync.preSaveGuardSince = now;
          _sync.preSaveGuardAborts = 0;
        }
        _sync.preSaveGuardAborts++;
        final triggerPull = _sync.preSaveGuardAborts <= CanvasNotifier._maxPreSaveGuardAborts;
        print('[Canvas] PRE-SAVE GUARD #2: aborting — document has '
            '${missingData.length} entries without page data '
            '($sample${missingData.length > 3 ? "..." : ""})'
            '${triggerPull ? ". Triggering pull to re-hydrate first." : " (rate-limited: ${_sync.preSaveGuardAborts} in ${CanvasNotifier._preSaveGuardWindow.inSeconds}s — not kicking another pull)."}');
        unawaited(CrashLogger.append(
          '[Save] aborted: doc=${cur.document.pages.length} > '
          'pages=${cur.pages.length} (missing: $sample) '
          'guard#${_sync.preSaveGuardAborts} pull=$triggerPull',
        ));
        if (triggerPull) {
          unawaited(_pull.pullRemoteChanges());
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
    // _pruneOrphanAssets is called below, AFTER deletedPages is computed.

    final s = _core.state!;
    final syncService = _ref.read(syncServiceProvider);
    final fileService = _ref.read(fileServiceProvider);
    if (syncService == null) return null;

    // Always derive pageCount from the live document so the DB is never
    // left with a stale count (e.g. after an auto-accept stamped the
    // server's old count onto metadata).
    final updatedMeta = s.metadata.copyWith(
      modifiedAt: stampNow(),
      pageCount: s.document.pages.length,
      chapters: CanvasNotifier._chaptersWithMembership(s.metadata.chapters, s.document),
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
    if (CanvasNotifier.pageResidency) {
      // Page residency: a page kept on disk is not in memory here, but it
      // still owes a whole write. [_saveInner] loads those names from the
      // store right after this plan and folds them into the upload; they
      // STAY queued so a load failure retries on the next save instead of
      // silently dropping the page's chunks. Stale names (neither resident
      // nor on disk) leave the queue, as the clear() did for everything.
      _sync.compactNext.removeWhere(
          (fn) => s.pages.containsKey(fn) || !_pagesOnDisk.contains(fn));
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
    for (final key in {..._sync.lastSyncedPages.keys, ..._pagesOnDisk}) {
      if (!s.pages.containsKey(key) &&
          !docFns.contains(key) &&
          !_unlistedOnDisk.contains(key)) {
        deletedPages.add(key);
      }
    }
    if (deletedPages.isNotEmpty) {
      // The queued local write must still SEE them in _pagesOnDisk to delete
      // the store copies (its diff runs while that write waits on the queue):
      // forget them only once every queued write is done.
      final doomed = deletedPages.toList();
      unawaited(() async {
        await _save.awaitWriteQueue();
        for (final key in doomed) {
          _pagesOnDisk.remove(key);
          _dropFindStub(key);
          _diskThumbs?.forget(key);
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
      _pruneOrphanAssets();
      // Persist the pending queue EAGERLY, not only in the remote-sync
      // success path: if the upload fails (offline) and the app dies
      // before the next successful save, an unpersisted delete is lost
      // and the page resurrects from the server on the next pull.
      unawaited(_persistPendingDeletes(s.metadata.id));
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
    _saveLastPosition();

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

  Future<bool> _isLocalOnly(String notebookId) async {
    final cached = _localOnlyCache[notebookId];
    if (cached != null) return cached;
    try {
      final flag =
          await _ref.read(fileServiceProvider).isNotebookLocalOnly(notebookId);
      return _localOnlyCache[notebookId] = flag;
    } catch (_) {
      // Unknown: assume it syncs, which is the pre-existing behaviour. The
      // opposite guess would silently stop syncing a notebook.
      return false;
    }
  }

  /// Drops the cached answer after the user changes the setting.
  void forgetLocalOnly(String notebookId) {
    _localOnlyCache.remove(notebookId);
    final st = _core.state;
    if (st != null && st.metadata.id == notebookId) {
      unawaited(_isLocalOnly(notebookId).then((v) => keptLocal.value =
          v || (_ref.read(syncServiceProvider)?.isOffline ?? true)));
    }
  }
}
