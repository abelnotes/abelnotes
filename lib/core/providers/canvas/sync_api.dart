part of '../canvas_provider.dart';

/// What the screens and the app ask of saving and syncing. The work is done
/// by [SaveFlow], [RemoteMerge], [PullLoop] and [DiskPages].
extension CanvasSyncApi on CanvasNotifier {
  /// Writes the open notebook here, then sends it in the background.
  Future<void> save() => _saveFlow.save();

  /// Waits for every pull, write and upload in flight; the notebook stays open.
  /// Call it BEFORE popping the editor when the library reloads after it.
  /// With [compact], pages with at least [compactFrom] stroke chunks are
  /// written whole first.
  Future<void> flushPendingWork(
          {bool compact = false,
          int compactFrom = 1,
          bool abandonPull = false}) =>
      _saveFlow.flushPendingWork(
          compact: compact, compactFrom: compactFrom, abandonPull: abandonPull);

  void compactIfGateClosed() => _saveFlow.compactIfGateClosed();

  /// Back from a pause that stopped the pulls.
  void restartPullTimerIfNeeded() => _pullLoop.restartIfNeeded();

  void acceptRemoteChanges() => _merge.acceptRemoteChanges();
  void dismissRemoteChanges() => _merge.dismissRemoteChanges();

  /// [resolutions]: fileName -> true keeps the local page, false the remote.
  void resolveConflicts(Map<String, bool> resolutions) =>
      _merge.resolveConflicts(resolutions);
  void dismissConflicts() => _merge.dismissConflicts();

  /// Accept remote changes and navigate to a specific page.
  void acceptAndGoToPage(int pageIndex) {
    acceptRemoteChanges();
    if (_core.state != null &&
        pageIndex >= 0 &&
        pageIndex < _core.state!.document.pages.length) {
      goToPage(pageIndex);
    }
  }

  /// See [DiskPages.forEachPage].
  Future<bool> forEachPage(Iterable<String> fileNames,
          Future<void> Function(String fileName, PageData page) visit,
          {int batch = 8}) =>
      _disk.forEachPage(fileNames, visit, batch: batch);

  /// See [DiskPages.findStubs].
  Future<Map<String, PageData>> findStubs() => _disk.findStubs();

  void forgetUnreadablePage(String fileName) =>
      _disk.forgetUnreadablePage(fileName);

  /// Decoded images of [page]; the caller disposes `temporary` when done.
  Future<({Map<String, ui.Image> images, List<ui.Image> temporary})>
      imagesForPage(PageData page) => _assets.imagesForPage(page);

  /// [path] at full resolution, owned by the caller.
  Future<ui.Image?> fullResolutionImage(String path) =>
      _assets.fullResolution(path);

  Future<void> closeNotebook() async {
    // Snapshot the generation: if another openNotebook() fires while we're
    // draining, the new open bumps [_openGeneration], and the teardown
    // below is skipped — otherwise we'd null out the freshly-populated
    // state and the canvas would be stuck on "Nessun notebook aperto".
    final myGen = _openGeneration;

    // Drain first so pulled pages + metadata actually land on disk before
    // the notifier tears down (the "ci rientro ed è scomparso tutto" bug).
    final closingId = _core.state?.metadata.id;
    await flushPendingWork(compact: true, abandonPull: true);
    // A day of edits gets one restorable copy.
    if (closingId != null && !_save.discardRequested && !_preview) {
      unawaited(_ref
          .read(fileServiceProvider)
          .snapshotIfDue(closingId, every: const Duration(hours: 24)));
    }

    if (_openGeneration != myGen) {
      // A newer open superseded us — the new generation owns `state` now.
      // Do not touch disposal flags or null the state.
      return;
    }

    // Only now tear down — everything that needed state has finished.
    // Dispose GPU textures BEFORE nulling state; otherwise the ui.Image
    // references get dropped without image.dispose() being called, which
    // on Linux leaks GPU handles until the renderer shuts down and
    // segfaults at exit.
    releaseImageCache();
    // Drop the static picture cache so the closed notebook's PageData
    // refs + ~5-10 MB of Skia picture buffers don't linger as zombie
    // memory across notebook switches.
    CanvasRenderEngine.disposeStaticCache();
    _disposed = true;
    _bulkOperationInProgress = false;
    _eraser.discard();
    _sync.isPulling = false;
    _sync.pullDeferred = false;
    _sync.batchDone = 0;
    _sync.batchTotal = 0;
    isPullingFromRemote.value = false;
    _sync.pendingMetaCommitTimer?.cancel();
    _sync.pendingMetaCommitTimer = null;
    _sync.remoteRetryTimer?.cancel();
    _sync.remoteRetryTimer = null;
    remoteSaveInFlight.value = false;
    _sync.forceReleaseLock();
    _sync.dirtyAssetKeys.clear();
    _sync.lastSyncedPages = {};
    _disk.reset();
    _sync.healOnDiskPages.clear();
    _sync.neverSentPages.clear();
    _save.closed();
    _preview = false;
    _mirrorOf = null;
    _endLoadingSnapshot();
    _sync.lastSyncedDocument = null;
    _sync.lastSyncedMetadata = null;
    _sync.ghostEntryStrikes.clear();
    _sync.consecutiveInconsistentPulls = 0;
    _sync.consecutiveInconsistentSince = null;
    _sync.preSaveGuardAborts = 0;
    _sync.preSaveGuardSince = null;
    _assets.resetOnClose();
    _assetsByLength.clear();
    _assetIndexBuilt = false;
    _encoder.clear();
    // Keep _sync.remoteMetaEtag, _sync.lastPageEtags across
    // close/open to avoid re-pulling all pages on re-enter.
    _core.state = null;
  }

  /// For a second window that opens where this one is.
  Future<void> rememberPosition() => _saveLastPosition();

  Future<void> _saveLastPosition() async {
    if (_core.state == null || _preview) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final nbId = _core.state!.metadata.id;
      await prefs.setInt('last_page_$nbId', _core.state!.currentPageIndex);
      if (_core.state!.activeChapterId != null) {
        await prefs.setString('last_chapter_$nbId', _core.state!.activeChapterId!);
      } else {
        await prefs.remove('last_chapter_$nbId');
      }
    } catch (_) {
      // Non-critical — silently ignore
    }
  }

  @visibleForTesting
  void debugEvictPage(String fileName) => _disk.debugEvict(fileName);

  @visibleForTesting
  void debugPruneOrphanAssets() => _orphans.prune();

  @visibleForTesting
  Set<String>? debugAllReferencedAssetIds(
          DocumentStructure document, Map<String, PageData> pages) =>
      _orphans.referencedIds(document, pages);

  /// The compaction queue as the save path leaves it.
  @visibleForTesting
  Set<String> debugCompactQueue() => Set<String>.unmodifiable(_sync.compactNext);

  @visibleForTesting
  Future<bool> debugStorePulledPage(String fileName, PageData page) =>
      _disk.storePulled(fileName, page);
}
