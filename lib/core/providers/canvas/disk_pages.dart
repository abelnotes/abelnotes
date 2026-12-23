part of '../canvas_provider.dart';

extension CanvasDiskPages on CanvasNotifier {
  /// Paints [page] into a small raster for [diskThumbs]: the same painter
  /// the grid tiles draw live pages with (simplified, preview strokes), at
  /// [widthPx] device pixels wide. Its image assets come from
  /// [imagesForPage] (store reads included); the temporary decodes are
  /// disposed when done and the PageData is never merged into state. Null
  /// when the page cannot be shown or the notebook changed mid-render.
  Future<ui.Image?> _renderDiskThumb(PageData page, int widthPx) async {
    if (widthPx <= 0 || page.width <= 0 || page.height <= 0) return null;
    final heightPx = max(1, (widthPx * page.height / page.width).round());
    final gen = _openGeneration;
    final id = _core.state?.metadata.id;
    final decoded = await imagesForPage(page);
    if (_disposed ||
        _core.state == null ||
        _core.state!.metadata.id != id ||
        _openGeneration != gen) {
      for (final t in decoded.temporary) {
        t.dispose();
      }
      return null;
    }
    try {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      CanvasRenderEngine(
        pageData: simplifyForPreview(page, widthPx / page.width),
        zoom: 1.0,
        panOffset: Offset.zero,
        imageCache: {..._core.state!.imageCache, ...decoded.images},
        previewStrokes: true,
      ).paint(canvas, Size(widthPx.toDouble(), heightPx.toDouble()));
      final pic = rec.endRecording();
      try {
        return await pic.toImage(widthPx, heightPx);
      } finally {
        pic.dispose();
      }
    } finally {
      for (final t in decoded.temporary) {
        t.dispose();
      }
    }
  }

  /// Pages of [notebookId] from the local store (page residency): the default
  /// loader behind [debugPageLoader]. Unreadable pages are simply not loaded
  /// and logged once.
  Future<Map<String, PageData>> _loadPagesFromStore(
      String notebookId, List<String> fileNames) async {
    final loader = CanvasNotifier.debugPageLoader;
    if (loader != null) return loader(notebookId, fileNames);
    final sync = _ref.read(syncServiceProvider);
    if (sync == null) return const {};
    final fileService = _ref.read(fileServiceProvider);
    try {
      final result = await sync.loadStorePages(
          fileService.notebookStoreDir(notebookId), fileNames);
      for (final fn in result.unreadable) {
        if (_unreadableLogged.add(fn)) {
          unawaited(CrashLogger.append(
              '[Canvas] $notebookId residency: page $fn unreadable, not loaded'));
        }
      }
      return result.pages;
    } catch (e) {
      unawaited(CrashLogger.append(
          '[Canvas] $notebookId residency: store load failed: $e'));
      return const {};
    }
  }

  /// Loads [fileName] from the store and merges it like the load step of
  /// [_residencyTick]. Returns null when the page cannot be shown: no such
  /// page, unreadable copy, or the notebook / open generation changed.
  Future<PageData?> _loadPageFromStore(String fileName) async {
    final gen = _openGeneration;
    final start = _core.state;
    if (_disposed || start == null) return null;
    final id = start.metadata.id;
    // Again when a pull rewrote the page while it was being read.
    for (var attempt = 0; attempt < 4; attempt++) {
      final revisions = Map.of(_storeRevision);
      final loaded = await _loadPagesFromStore(id, [fileName]);
      if (_disposed || _core.state == null) return null;
      if (_core.state!.metadata.id != id || _openGeneration != gen) return null;
      final there = _core.state!.pages[fileName];
      if (there != null) return there;
      if (loaded[fileName] == null) return null;
      await _mergeLoadedPages(_core.state!, loaded, gen, revisions);
      if (_disposed || _core.state == null) return null;
      if (_core.state!.metadata.id != id || _openGeneration != gen) return null;
      final page = _core.state!.pages[fileName];
      if (page != null) return page;
      if (_storeRevision[fileName] == revisions[fileName]) return null;
    }
    return null;
  }

  /// The local copy of [fileName] cannot be read: no longer listed as on disk,
  /// so the page counts as missing and the next pull downloads it.
  void forgetUnreadablePage(String fileName) {
    if (_core.state?.pages.containsKey(fileName) ?? true) return;
    _pagesOnDisk.remove(fileName);
    unawaited(CrashLogger.append('[Canvas] page $fileName unreadable, now missing'));
  }

  /// Visits the pages named by [fileNames] in that order, reading from disk
  /// the ones not in memory, a few at a time, WITHOUT keeping them resident
  /// (page residency): the loaded batch is handed to [visit] and never merged
  /// into state. Names with no data (unreadable, deleted) are skipped.
  /// Whole-notebook readers (export) stream through this so at most one
  /// batch of [PageData] is alive at a time. Bails out (stops visiting) when
  /// the notebook id or the open generation changes mid-way: false then.
  Future<bool> forEachPage(Iterable<String> fileNames,
      Future<void> Function(String fileName, PageData page) visit,
      {int batch = 8}) async {
    final start = _core.state;
    if (_disposed || start == null) return false;
    final id = start.metadata.id;
    final gen = _openGeneration;
    var pending = <String>[];
    for (final fn in fileNames) {
      if (_disposed || _core.state == null) return false;
      if (_core.state!.metadata.id != id || _openGeneration != gen) return false;
      final resident = _core.state!.pages[fn];
      if (resident != null) {
        await visit(fn, resident);
        continue;
      }
      pending.add(fn);
      if (pending.length >= batch) {
        if (!await _forEachBatch(pending, visit, id, gen)) return false;
        pending = <String>[];
      }
    }
    return pending.isEmpty || await _forEachBatch(pending, visit, id, gen);
  }

  /// One [forEachPage] batch: loads [names] from the store and visits the
  /// ones that came back (a name that became resident meanwhile is visited
  /// too). False when the notifier is disposed or the notebook / open
  /// generation changed while loading: the caller must stop visiting.
  Future<bool> _forEachBatch(
      List<String> names,
      Future<void> Function(String fileName, PageData page) visit,
      String id,
      int gen) async {
    final loaded = await _loadPagesFromStore(id, names);
    if (_disposed || _core.state == null) return false;
    if (_core.state!.metadata.id != id || _openGeneration != gen) return false;
    for (final fn in names) {
      final page = loaded[fn] ?? _core.state!.pages[fn];
      if (page == null) continue;
      await visit(fn, page);
    }
    return true;
  }

  /// Text-only copies (strokes removed) of the pages that are on disk and not
  /// in memory, for find in notebook (page residency). Built once per page
  /// and cached by file name ([_findStubs]); a page loaded into memory or
  /// deleted leaves the cache, an evicted page is cached right away. Empty
  /// when [pageResidency] is off. Find searches over {...stubs, ...state.pages}
  /// (resident pages win), so the stubs only need what [findInNotebook]
  /// reads: text and math elements and the PDF text layer, never strokes.
  Future<Map<String, PageData>> findStubs() async {
    if (!CanvasNotifier.pageResidency) return const {};
    final start = _core.state;
    if (_disposed || start == null) return const {};
    final missing =
        _pagesOnDisk.where((fn) => !_findStubs.containsKey(fn)).toList();
    if (missing.isNotEmpty) {
      await forEachPage(missing, (fn, page) async {
        // A page merged into memory mid-load keeps its real copy.
        if (!_pagesOnDisk.contains(fn)) return;
        _cacheFindStub(fn, page);
      });
    }
    // Unmodifiable snapshot: the same instance while nothing changed (the
    // callers' identity guards save work), a new one after any change.
    return _findStubsSnapshot ??= Map.unmodifiable(Map.of(_findStubs));
  }

  void _cacheFindStub(String fileName, PageData page) {
    _findStubsSnapshot = null;
    _findStubs[fileName] = CanvasNotifier._findStubOf(page);
    // Page residency: every stub is a page on disk, so its asset refs are
    // known here too (the asset GC reads them from [_diskAssetRefs]).
    if (CanvasNotifier.pageResidency) _diskAssetRefs[fileName] = CanvasNotifier._assetRefsOf(page);
  }

  void _dropFindStub(String fileName) {
    // The refs go BEFORE the early return: a page can have a disk-refs
    // entry without a find stub (filled by [_ensureDiskAssetRefs]).
    _diskAssetRefs.remove(fileName);
    if (_findStubs.remove(fileName) != null) _findStubsSnapshot = null;
  }

  /// Page residency: fills [_diskAssetRefs] for every page kept on disk,
  /// reading them from the local store a batch at a time WITHOUT keeping
  /// them resident. True only when, at the end, every name in
  /// [_pagesOnDisk] has an entry AND the notebook id and the open
  /// generation never changed: an unreadable page leaves a gap and no
  /// prune may trust the refs while one is missing.
  Future<bool> _ensureDiskAssetRefs() async {
    final start = _core.state;
    if (_disposed || start == null) return false;
    final id = start.metadata.id;
    final gen = _openGeneration;
    final missing =
        _pagesOnDisk.where((fn) => !_diskAssetRefs.containsKey(fn)).toList();
    if (missing.isNotEmpty) {
      await forEachPage(missing, (fn, page) async {
        if (_openGeneration != gen) return;
        // A page merged into memory mid-load keeps its real copy.
        if (!_pagesOnDisk.contains(fn)) return;
        _diskAssetRefs[fn] = CanvasNotifier._assetRefsOf(page);
      });
    }
    if (_disposed || _core.state == null) return false;
    if (_core.state!.metadata.id != id || _openGeneration != gen) return false;
    return _pagesOnDisk.every((fn) => _diskAssetRefs.containsKey(fn));
  }

  /// Decoded images for [page]'s image assets, reading the local store when
  /// the bytes are not in memory (page residency export). See
  /// [AssetCache.imagesForPage]; the caller disposes `temporary` when done.
  Future<({Map<String, ui.Image> images, List<ui.Image> temporary})>
      imagesForPage(PageData page) => _assets.imagesForPage(page);

  /// [path] at full resolution, owned by the caller; see
  /// [AssetCache.fullResolution].
  Future<ui.Image?> fullResolutionImage(String path) =>
      _assets.fullResolution(path);

  /// The one place residency pages enter memory (tick step 2, [ensurePage]):
  /// [loaded] pages the document knows and memory lacks are merged with their
  /// missing assets in ONE state write, then the sync/save
  /// baselines, [_pagesOnDisk] and the residency bookkeeping catch up.
  /// Returns the merged pages; bails without writing when the notifier is
  /// disposed or the notebook / open generation changed mid-load. A page that
  /// became resident meanwhile, or that a pull rewrote since [revisions] was
  /// taken (before the read), is left alone: this copy is the older one.
  Future<Map<String, PageData>> _mergeLoadedPages(
      CanvasState st, Map<String, PageData> loaded, int gen,
      Map<String, int> revisions) async {
    final id = st.metadata.id;
    final docFns = st.document.pages.map((e) => e.fileName).toSet();
    final merged = <String, PageData>{};
    for (final e in loaded.entries) {
      if (st.pages.containsKey(e.key) || !docFns.contains(e.key)) continue;
      merged[e.key] = e.value;
    }
    if (merged.isEmpty) return const {};
    final fileService = _ref.read(fileServiceProvider);
    final assetKeys = <String>{};
    for (final page in merged.values) {
      assetKeys.addAll(page.assetReferences);
      final bg = page.layers.background.pdfAsset;
      if (bg != null) assetKeys.add(bg);
      for (final el in page.layers.content) {
        if (el is ImageElement && el.data.assetPath.isNotEmpty) {
          assetKeys.add(el.data.assetPath);
        }
      }
    }
    final newAssets = <String, Uint8List>{};
    for (final key in assetKeys) {
      if (st.assetBytes.containsKey(key)) continue;
      final bytes = await fileService.readStoreAsset(id, key);
      if (bytes != null) newAssets[key] = bytes;
    }
    if (_disposed || _core.state == null) return const {};
    if (_core.state!.metadata.id != id || _openGeneration != gen) return const {};
    final st2 = _core.state!;
    merged.removeWhere((fn, _) =>
        st2.pages.containsKey(fn) || _storeRevision[fn] != revisions[fn]);
    if (merged.isEmpty) return const {};
    for (final k in newAssets.keys) {
      _save.storedAssets.add(k);
    }
    // One write for every page that came from storage.
    _core.state = st2.copyWith(
      pages: {...st2.pages, ...merged},
      assetBytes: newAssets.isEmpty
          ? st2.assetBytes
          : {...st2.assetBytes, ...newAssets},
    );
    for (final e in merged.entries) {
      _sync.lastSyncedPages[e.key] = e.value;
      _save.storedPages[e.key] = e.value;
      _pagesOnDisk.remove(e.key);
      _dropFindStub(e.key);
      _diskThumbs?.forget(e.key);
      _residency.loaded(e.key, pagePointCount(e.value));
    }
    // Their pictures: without this they stayed placeholders until the next
    // page turn decoded the window.
    _assets.ensureForCurrentWindow();
    return merged;
  }

  /// Page residency (README): a pull brought a page this device does not
  /// keep in memory (evicted, or new outside the window). The received
  /// PageData — stroke chunks already folded by the download — is written
  /// straight to the store, never into memory. Durability comes first: the
  /// baselines, [_pagesOnDisk] and the caches update only AFTER the store
  /// write landed, so compaction / corrupt heal never upload a store copy
  /// that does not match [SyncSession.lastPageEtags]. Returns false when
  /// the write did not land; the pull then keeps the old ETag and retries.
  Future<bool> _storePulledPage(String fileName, PageData page) async {
    final st = _core.state;
    if (st == null || _disposed) return false;
    final id = st.metadata.id;
    if (debugStoreWriteFailures.contains(fileName)) {
      throw StateError('debug: store write for $fileName failed');
    }
    final encoded =
        await _encodePagesWithCache({fileName: page}, evictMissing: false);
    final bytes = encoded[fileName];
    if (bytes == null) return false;
    final fileService = _ref.read(fileServiceProvider);
    // Page-file-only write: metadataJson/documentJson stay null, so the
    // store document.json is not touched here (the merge persists it).
    await fileService.saveNotebookIncremental(id, changedPages: {fileName: bytes});
    _storeRevision[fileName] = (_storeRevision[fileName] ?? 0) + 1;
    if (_disposed || _core.state == null || _core.state!.metadata.id != id) return false;
    // The page may have become resident while it downloaded (the user went
    // to it, the tick loaded the old store copy). Clean: show the remote
    // version. Edited meanwhile: keep the user's copy and report failure,
    // so the ETag stays old and the next pull 3-way merges it; recording the
    // new ETag here would let the next save overwrite the remote edit.
    final resident = _core.state!.pages[fileName];
    if (resident != null) {
      final base = _sync.lastSyncedPages[fileName];
      if (base == null || !identical(resident, base) && resident != base) {
        return false;
      }
      _core.state = _core.state!.copyWith(pages: {..._core.state!.pages, fileName: page});
      _residency.loaded(fileName, pagePointCount(page));
    }
    // Both baselines: the tick evicts only when both match, and the dirty
    // pin fires when either differs — same pair [_mergeLoadedPages] sets.
    _sync.lastSyncedPages[fileName] = page;
    _save.storedPages[fileName] = page;
    if (resident == null) _pagesOnDisk.add(fileName);
    if (!_core.state!.document.pages.any((e) => e.fileName == fileName)) {
      _unlistedOnDisk.add(fileName);
    }
    // Stub + asset refs of the NEW version: an asset only the new version
    // references must never look orphaned to the prune.
    _dropFindStub(fileName);
    _cacheFindStub(fileName, page);
    _diskThumbs?.forget(fileName);
    return true;
  }

  /// Page residency (README): the server deleted a page kept on disk.
  /// Store copy and the three caches go; the merge prunes the document
  /// entry like the resident path. Best effort on the store write: the
  /// caches always clear, a leftover file is retried by the next pull
  /// (the ETag of a deleted page is gone, so it never comes back).
  Future<void> _removePulledPage(String fileName) async {
    final st = _core.state;
    if (st == null || _disposed) return;
    final id = st.metadata.id;
    final fileService = _ref.read(fileServiceProvider);
    try {
      await fileService.saveNotebookIncremental(id, deletedPages: [fileName]);
    } catch (e) {
      print('[Canvas] Pulled delete: store removal failed for $fileName: $e');
      unawaited(CrashLogger.append('[Pull] store delete failed: $e'));
    }
    if (_core.state?.metadata.id == id) {
      _save.storedPages.remove(fileName);
      // Loaded meanwhile: the merge compares it with its baseline to tell
      // whether the user wrote on it.
      if (!_core.state!.pages.containsKey(fileName)) {
        _sync.lastSyncedPages.remove(fileName);
      }
    }
    _storeRevision[fileName] = (_storeRevision[fileName] ?? 0) + 1;
    _pagesOnDisk.remove(fileName);
    _unlistedOnDisk.remove(fileName);
    _dropFindStub(fileName);
    _diskThumbs?.forget(fileName);
  }

  /// Schedules one residency tick, coalescing many state writes in one frame.
  void _scheduleResidencyTick() {
    if (_residencyTickScheduled || !CanvasNotifier.pageResidency) return;
    _residencyTickScheduled = true;
    scheduleMicrotask(() {
      _residencyTickScheduled = false;
      unawaited(_residencyTick());
    });
  }

  /// One residency tick (README: page residency): order + view, pins, load
  /// the window from disk, drop what left it. Bails out when the notifier is
  /// disposed, the state is null, or the notebook / open generation changed
  /// while it waited on the store.
  Future<void> _residencyTick() async {
    if (!CanvasNotifier.pageResidency) return;
    final gen = _openGeneration;
    final start = _core.state;
    if (_disposed || start == null) return;
    final id = start.metadata.id;
    // 1. Order and view.
    if (!identical(start.document, _residencyOrderDoc)) {
      _residency.setOrder(start.document.pages.map((e) => e.fileName).toList());
      _residencyOrderDoc = start.document;
    }
    _residency.view(start.currentPageIndex);
    _updateResidencyPins(start);

    // 2. Load: the window pages that are still on disk.
    final want = _residency.toLoad().where(_pagesOnDisk.contains).toList();
    if (want.isNotEmpty) {
      final revisions = Map.of(_storeRevision);
      final loaded = await _loadPagesFromStore(id, want);
      if (_disposed || _core.state == null) return;
      if (_core.state!.metadata.id != id || _openGeneration != gen) return;
      await _mergeLoadedPages(_core.state!, loaded, gen, revisions);
    }

    // 3. Drop: resident pages that left the window, are not pinned and match
    // both dirty-detection baselines (nothing to push or write).
    final s = _core.state;
    if (_disposed || s == null) return;
    if (s.metadata.id != id || _openGeneration != gen) return;
    final toRemove = <String>[];
    for (final fn in _residency.toDrop()) {
      final page = s.pages[fn];
      if (page == null || _residency.isPinned(fn)) continue;
      if (!identical(page, _sync.lastSyncedPages[fn]) ||
          !identical(page, _save.storedPages[fn])) {
        continue;
      }
      toRemove.add(fn);
    }
    if (toRemove.isEmpty) return;
    final pages = Map.of(s.pages);
    for (final fn in toRemove) {
      pages.remove(fn);
    }
    // Storage-side drop: the pages stay in the document, only memory lets go.
    _core.state = s.copyWith(pages: pages);
    for (final fn in toRemove) {
      // The stub is cheap right here (the page is still in memory), so the
      // find cache stays complete without a disk read later.
      _cacheFindStub(fn, s.pages[fn]!);
      _sync.lastSyncedPages.remove(fn);
      _save.storedPages.remove(fn);
      _pagesOnDisk.add(fn);
      // The disk thumbnail must not keep showing a copy older than the
      // memory copy just evicted; the next tile build requests it again.
      _diskThumbs?.forget(fn);
      _residency.dropped(fn);
    }
  }

  /// Pins recomputed every tick for RESIDENT pages only: 'dirty' (not yet
  /// saved or pushed), 'undo' (an undo/redo step touches it) and 'conflict'
  /// (a pending conflict names it).
  void _updateResidencyPins(CanvasState s) {
    final undo = <String>{
      for (final e in s.undoStack) e.pageFileName,
      for (final e in s.redoStack) e.pageFileName,
    };
    final conflicts = <String>{
      for (final c in s.pendingConflicts) c.fileName,
      if (s.pendingRemoteChanges != null)
        for (final c in s.pendingRemoteChanges!.changedPages) c.fileName,
    };
    for (final fn in _residency.resident.toList()) {
      final page = s.pages[fn];
      final dirty = page != null &&
          (!identical(page, _sync.lastSyncedPages[fn]) ||
              !identical(page, _save.storedPages[fn]));
      if (dirty) {
        _residency.pin(fn, 'dirty');
      } else {
        _residency.unpin(fn, 'dirty');
      }
      if (undo.contains(fn)) {
        _residency.pin(fn, 'undo');
      } else {
        _residency.unpin(fn, 'undo');
      }
      if (conflicts.contains(fn)) {
        _residency.pin(fn, 'conflict');
      } else {
        _residency.unpin(fn, 'conflict');
      }
    }
  }

  /// Page residency: persisted dirty page keys that live on disk are loaded
  /// back into memory BEFORE [_restoreUnpushed] builds its baseline, so a
  /// page edited offline behaves exactly as it does when it stayed in memory.
  Future<Map<String, PageData>> _loadUnpushedOnDiskPages(String notebookId,
      Map<String, PageData> pages, Set<String> onDisk) async {
    final Set<String> keys;
    try {
      keys = await _ref.read(fileServiceProvider).dirtyPagesOf(notebookId);
    } catch (_) {
      return pages;
    }
    final want = keys
        .where((k) => !k.startsWith('asset:') && onDisk.contains(k))
        .toList();
    if (want.isEmpty) return pages;
    final loaded = await _loadPagesFromStore(notebookId, want);
    if (_disposed || _core.state == null || _core.state!.metadata.id != notebookId) {
      return pages;
    }
    final merged = <String, PageData>{};
    for (final e in loaded.entries) {
      if (!_core.state!.pages.containsKey(e.key)) merged[e.key] = e.value;
    }
    if (merged.isEmpty) return pages;
    final s = _core.state!;
    _core.state = s.copyWith(pages: {...s.pages, ...merged});
    for (final e in merged.entries) {
      _sync.lastSyncedPages[e.key] = e.value;
      _save.storedPages[e.key] = e.value;
      _pagesOnDisk.remove(e.key);
      _dropFindStub(e.key);
      _diskThumbs?.forget(e.key);
      _residency.loaded(e.key, pagePointCount(e.value));
    }
    return {...pages, ...merged};
  }

  /// Test hook for page residency: [fileName] leaves memory but stays on
  /// disk. The dirty-detection baselines forget it too, so later saves look
  /// like a real eviction. Never marks the notebook dirty.
  @visibleForTesting
  void debugEvictPage(String fileName) {
    final s = _core.state;
    if (s == null || !s.pages.containsKey(fileName)) return;
    _cacheFindStub(fileName, s.pages[fileName]!);
    _diskThumbs?.forget(fileName);
    _pagesOnDisk.add(fileName);
    final pages = Map<String, PageData>.from(s.pages)..remove(fileName);
    _core.state = s.copyWith(pages: pages);
    _sync.lastSyncedPages.remove(fileName);
    _save.storedPages.remove(fileName);
  }

  /// Test hook: the orphan asset sweep exactly as the delete-save path runs
  /// it. With page residency on and some page on disk without cached asset
  /// refs this starts the disk scan instead of pruning right away.
  @visibleForTesting
  void debugPruneOrphanAssets() => _pruneOrphanAssets();

  /// Test hook: the asset-refs answer the orphan sweep and the PDF source
  /// retire share. Null while a page kept on disk has refs nobody cached
  /// (page residency); never null with the flag off.
  @visibleForTesting
  Set<String>? debugAllReferencedAssetIds(
          DocumentStructure document, Map<String, PageData> pages) =>
      _allReferencedAssetIds(document, pages);

  /// Test hook: the compaction queue as the save path leaves it — the pages
  /// on disk a save was asked to carry but could not load stay queued.
  @visibleForTesting
  Set<String> debugCompactQueue() => Set<String>.unmodifiable(_sync.compactNext);

  /// Test hook (page residency): the pull's straight-to-store write.
  @visibleForTesting
  Future<bool> debugStorePulledPage(String fileName, PageData page) =>
      _storePulledPage(fileName, page);
}
