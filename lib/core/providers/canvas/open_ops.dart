part of '../canvas_provider.dart';

extension CanvasOpenOps on CanvasNotifier {
  /// Keeps the last server-confirmed page list and metadata across closing
  /// the notebook. Written once: later failures share the same baseline.
  Future<void> _persistUnpushedBase(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final doc = _sync.lastSyncedDocument;
      final meta = _sync.lastSyncedMetadata;
      if (doc != null && !prefs.containsKey(CanvasNotifier._unpushedBaseDocKey(id))) {
        await prefs.setString(CanvasNotifier._unpushedBaseDocKey(id),
            LocalVault.sealText(jsonEncode(doc.toJson())));
      }
      if (meta != null && !prefs.containsKey(CanvasNotifier._unpushedBaseMetaKey(id))) {
        await prefs.setString(CanvasNotifier._unpushedBaseMetaKey(id),
            LocalVault.sealText(jsonEncode(meta.toJson())));
      }
    } catch (e) {
      _bookkeepingFailed('saving the merge base', e);
    }
  }

  Future<void> _clearUnpushedBase(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(CanvasNotifier._unpushedBaseDocKey(id));
      await prefs.remove(CanvasNotifier._unpushedBaseMetaKey(id));
    } catch (e) {
      _bookkeepingFailed('clearing the merge base', e);
    }
    await _sync.clearAttempted(id);
  }

  /// Pages and assets a previous session failed to upload: dropped from the
  /// baseline so the next save pushes them, and a save is scheduled.
  Future<void> _restoreUnpushed(
      String notebookId, Map<String, PageData> pages) async {
    await _sync.restoreAttempted(notebookId);
    final Set<String> keys;
    try {
      keys = await _ref.read(fileServiceProvider).dirtyPagesOf(notebookId);
    } catch (_) {
      return;
    }
    if (keys.isEmpty) return;
    // The page list's 3-way merge needs the server's baseline, not the local
    // copy just loaded: with that as base, a move made offline read as "no
    // change" and the remote order won.
    try {
      final prefs = await SharedPreferences.getInstance();
      final doc = CanvasNotifier._opened(prefs.getString(CanvasNotifier._unpushedBaseDocKey(notebookId)));
      final meta = CanvasNotifier._opened(prefs.getString(CanvasNotifier._unpushedBaseMetaKey(notebookId)));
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
    final pageKeys = keys.where((k) => !k.startsWith('asset:')).toSet();
    // Baseline for those pages: the page emptied. The server's real
    // baseline is unknown, and an empty one makes a page that another
    // device also edited merge as a union instead of being overwritten.
    _sync.lastSyncedPages = {
      for (final e in pages.entries)
        e.key: pageKeys.contains(e.key)
            ? e.value.copyWith(
                layers: RenderingLayers(
                    background: e.value.layers.background, content: const []))
            : e.value,
    };
    for (final k in keys) {
      if (k.startsWith('asset:')) _sync.dirtyAssetKeys.add(k.substring(6));
    }
    unawaited(CrashLogger.append(
        '[Canvas] $notebookId reopening with ${keys.length} unpushed items'));
    // The editor autosaves on the transition to dirty; state does not exist
    // yet here, so flip it once the notebook is on screen.
    unawaited(Future<void>.delayed(const Duration(seconds: 2), () {
      if (_disposed) return; // closed within the 2 s
      final st = _core.state;
      // Kept on this device or offline: nothing can go up, a save would only
      // rewrite the files and bump the modified time on every open.
      if (keptLocal.value) return;
      if (st != null && st.metadata.id == notebookId && !st.isDirty) {
        _core.state = st.copyWith(isDirty: true);
      }
    }));
  }

  void setViewportSize(Size size, {double bottomReserve = 0}) {
    _bottomReserve = bottomReserve;
    final wasNull = _viewportSize == null;
    final old = _viewportSize;
    _viewportSize = size;
    if (!wasNull && old != size && _core.state != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_core.state != null && _viewportSize == size)
          _refitPanToViewport(old!, size);
      });
    }
    if (wasNull && _core.state != null && _fitPending) {
      _fitPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_core.state == null || _core.state!.isScratch) return;
        final z = defaultZoom();
        _core.state = _core.state!.copyWith(zoom: z, panOffset: centeredPanOffset(z));
      });
      return;
    }
    if (wasNull && _core.state != null) {
      // Scratch: an infinite canvas has no fit-scaling, so centre the big
      // page's middle on the viewport. Ordinary pages: only re-centre when
      // zoom != 1.0 (the A4 fit already centres at zoom 1).
      final needsCenter = _core.state!.isScratch || _core.state!.zoom != 1.0;
      if (needsCenter) {
        // Defer state update to avoid modifying state during build phase
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_core.state != null) {
            _core.state = _core.state!.copyWith(
              panOffset: _core.state!.isScratch
                  ? _scratchCenterPan(_core.state!.zoom)
                  : centeredPanOffset(_core.state!.zoom),
            );
          }
        });
      }
    }
  }

  /// Keeps the page where the user left it relative to the viewport centre
  /// after a window resize (a stale pan left the page off-screen).
  void _refitPanToViewport(Size from, Size to) {
    final s = _core.state!;
    final page = s.currentPage;
    if (page == null) return;
    Offset centered(Size vp) => s.isScratch
        ? Offset(vp.width / 2 - AppConfig.scratchPageSize * s.zoom / 2,
            vp.height / 2 - AppConfig.scratchPageSize * s.zoom / 2)
        : CanvasNotifier.centeredPanIn(vp, s.zoom, Size(page.width, page.height),
            bottomReserve: _bottomReserve);
    double base(Size vp) =>
        s.isScratch ? 1.0 : min(vp.width / page.width, vp.height / page.height);
    // Still showing the page width fitted: keep it fitted (rotation).
    if (!s.isScratch) {
      final size = Size(page.width, page.height);
      if ((s.zoom - CanvasNotifier.fitWidthZoom(from, size)).abs() < 0.02) {
        final z = CanvasNotifier.fitWidthZoom(to, size);
        _core.state = s.copyWith(zoom: z,
            panOffset: CanvasNotifier.centeredPanIn(to, z, size,
                bottomReserve: _bottomReserve));
        return;
      }
    }
    final ratio = base(to) / base(from);
    final delta = s.panOffset - centered(from);
    _core.state = s.copyWith(panOffset: centered(to) + delta * ratio);
  }

  /// Pan that puts the centre of the big scratch page at the viewport centre.
  /// Scratch mode uses a fixed 1:1 render scale (no fit-to-page), so
  /// `screen = page * zoom + pan` — solving for the page centre gives this.
  Offset _scratchCenterPan(double zoom) {
    final vp = _viewportSize;
    if (vp == null) return Offset.zero;
    const s = AppConfig.scratchPageSize;
    return Offset(vp.width / 2 - s * zoom / 2, vp.height / 2 - s * zoom / 2);
  }

  bool isLoadingSnapshotOf(String notebookId) =>
      _loadingSnapshotId == notebookId && _core.state?.metadata.id == notebookId;

  /// Shows a notebook's opening page at once, read-only, while the rest of it
  /// loads; [openNotebook] with the whole notebook then takes over as usual.
  /// Nothing is saved, synced or repaired before that: those steps need
  /// every page in memory.
  Future<void> showLoadingSnapshot({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    required Map<String, Uint8List> assets,
    required String? chapterId,
    required int pageIndex,
    required String remotePath,
  }) async {
    if (metadata.formatVersion > AppConfig.formatVersion) {
      throw FormatTooNewException(
          metadata.formatVersion, AppConfig.formatVersion);
    }
    _openGeneration++;
    _preview = false;
    await _toolPrefs.loaded;
    final isScratch = metadata.paperType == AppConfig.infinitePaperType;
    final snapPage = PagesAndChapters.pageAt(document, pages, pageIndex);
    final zoom = isScratch ? 1.0 : _zoomFor(snapPage);
    _fitPending = !isScratch && _viewportSize == null;
    _loadingSnapshotId = metadata.id;
    pagesLoading.value = true;
    _disposed = false;
    _core.state = CanvasState(
      toolSettings: _toolPrefs.startupPen(),
      metadata: metadata,
      document: document,
      pages: Map.of(pages),
      remotePath: remotePath,
      assetBytes: Map.of(assets),
      activeChapterId: chapterId,
      currentPageIndex: pageIndex,
      zoom: zoom,
      panOffset: _viewportSize == null
          ? Offset.zero
          : isScratch
              ? _scratchCenterPan(zoom)
              : centeredPanOffset(
                  zoom, PagesAndChapters.pageAt(document, pages, pageIndex)),
      currentTool: CanvasTool.pen,
    );
    for (final id in _assets.refsForPage(pageIndex, document, pages)) {
      final bytes = assets[id];
      if (bytes != null) unawaited(_assets.decodeAndCache(id, bytes));
    }
  }

  void _endLoadingSnapshot() {
    _loadingSnapshotId = null;
    if (pagesLoading.value) pagesLoading.value = false;
  }

  /// Opens [metadata]/[document]/[pages]. With page residency on, [pagesOnDisk]
  /// names the pages the local store holds that are NOT in [pages]: only the
  /// window around the viewed page is loaded (README: page residency). When
  /// the flag is off the set is ignored completely.
  Future<void> openNotebook({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    required String remotePath,
    Map<String, Uint8List>? assets,
    List<SymbolLibrary>? symbolLibraries,
    bool preview = false,
    Set<String> pagesOnDisk = const {},
  }) async {
    _preview = preview;
    _pagesOnDisk.clear();
    _unlistedOnDisk.clear();
    _storeRevision.clear();
    _diskThumbs?.clear();
    _findStubsSnapshot = null;
    _findStubs.clear();
    _diskAssetRefs.clear();
    _residency = PageResidency();
    _residencyOrderDoc = null;
    _unreadableLogged.clear();
    // Refuse notebooks written by a NEWER format than this build supports.
    // Freezed fromJson silently defaults unknown fields, so opening (and
    // then saving) a newer-format notebook would strip data the newer app
    // wrote — with WebDAV multi-device sync, mixed app versions are normal
    // operation, not an edge case. Better a clear error than silent loss.
    _pdfSources.resetOnOpen();
    if (metadata.formatVersion > AppConfig.formatVersion) {
      throw FormatTooNewException(
          metadata.formatVersion, AppConfig.formatVersion);
    }
    // Bump the generation so any deferred teardown from a previous close
    // bails out instead of nulling the state we're about to populate.
    _openGeneration++;
    // Safety net: a stuck bulk flag would block remote pulls for the session.
    _bulkOperationInProgress = false;
    // Await so that state is set before the caller pushes CanvasScreen.
    // Without this, CanvasScreen briefly shows "Nessun notebook aperto"
    // (the null-state fallback) while SharedPreferences loads.
    await _restoreLastPosition(
        metadata, document, pages, remotePath, assets, symbolLibraries,
        pagesOnDisk: CanvasNotifier.pageResidency ? pagesOnDisk : const {});
    _endLoadingSnapshot();
    // Page residency: the pages the store holds that are not in memory leave
    // the window bookkeeping to the tick. Flag off: pagesOnDisk is ignored.
    if (CanvasNotifier.pageResidency) {
      final st = _core.state;
      if (st != null) {
        _pagesOnDisk.addAll(pagesOnDisk.difference(st.pages.keys.toSet()));
        _residency.setOrder(st.document.pages.map((e) => e.fileName).toList());
        _residency.view(st.currentPageIndex);
        for (final e in st.pages.entries) {
          _residency.loaded(e.key, pagePointCount(e.value));
        }
        await _healUnlistedOnDisk();
        await _residencyTick();
      }
    }
  }

  Future<void> _restoreLastPosition(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    String remotePath,
    Map<String, Uint8List>? assets,
    List<SymbolLibrary>? symbolLibraries, {
    Set<String> pagesOnDisk = const {},
  }) async {
    String? savedChapter;
    var savedPage = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      savedChapter = prefs.getString('last_chapter_${metadata.id}');
      savedPage = prefs.getInt('last_page_${metadata.id}') ?? 0;
    } catch (_) {
      // SharedPreferences failed — fall back to first chapter with pages
    }
    final start = CanvasNotifier.startPosition(metadata, document, savedChapter, savedPage);
    final restoredChapterId = start.chapterId;
    final startPageIndex = start.pageIndex;

    // Scratch (infinite canvas) opens at 1:1 with the big page centred;
    // ordinary notebooks open with the page width filling the screen.
    final isScratch = metadata.paperType == AppConfig.infinitePaperType;
    final startPage = PagesAndChapters.pageAt(document, pages, startPageIndex);

    // Pick an initial panOffset that centers the page if the viewport
    // size is already known. Previously we relied on setViewportSize to
    // do this — but that only fires on FIRST layout; re-opening a
    // notebook with a known viewport left panOffset at (0,0) which
    // made the page render off-center (user saw it "shifted left").
    Offset initialPan(
            double zoom, DocumentStructure doc, Map<String, PageData> pages) =>
        _viewportSize == null
            ? Offset.zero
            : isScratch
                ? _scratchCenterPan(zoom)
                : centeredPanOffset(
                    zoom, PagesAndChapters.pageAt(doc, pages, startPageIndex));

    // ── Self-healing: repair duplicate fileNames before first render ──
    // Two sessions running simultaneously can independently generate the
    // same sequential fileName (e.g. page_068.json) for different pages.
    // Detect and rename any such duplicates so every PageEntry has a
    // unique key into the pages map.
    final repaired = CanvasNotifier._repairDuplicateFileNames(document, pages);

    // Fold whatever symbols this notebook carries into the device-wide
    // library. That covers the collection a user had before the library was
    // shared, and a symbol made on another device that arrived inside this
    // notebook. Awaited: the symbol panel must never open on a library that
    // is still loading.
    // A preview stays out of the device-wide library: it shows its own.
    final mergedSymbols =
        await _symbolsLib.mergeOnOpen(symbolLibraries, preview: _preview);
    await _toolPrefs.loaded;

    // Images the opening page already decoded stay, so they do not blink.
    final carriedImages =
        _loadingSnapshotId == metadata.id && _core.state?.metadata.id == metadata.id
            ? _core.state!.imageCache
            : const <String, ui.Image>{};
    // Replacing the opening-page snapshot keeps its view and tool: the editor
    // already fitted the page and armed the startup tool on it, and the
    // viewport may have been measured while the awaits above ran.
    final snap =
        _loadingSnapshotId == metadata.id && _core.state?.metadata.id == metadata.id
            ? _core.state
            : null;
    final initialZoom = snap?.zoom ?? (isScratch ? 1.0 : _zoomFor(startPage));
    if (snap == null) _fitPending = !isScratch && _viewportSize == null;
    _core.state = CanvasState(
      imageCache: carriedImages,
      // Starting on the const defaults, a switch away from the pen recorded
      // black 1.5 as the pen's memory and wiped the user's last pen.
      toolSettings: snap?.toolSettings ?? _toolPrefs.startupPen(),
      metadata: metadata,
      document: repaired.document,
      pages: Map.of(repaired.pages),
      remotePath: remotePath,
      assetBytes: assets != null ? Map.of(assets) : const {},
      symbolLibraries: mergedSymbols?.libraries ?? symbolLibraries ?? const [],
      activeChapterId: restoredChapterId,
      currentPageIndex: startPageIndex,
      zoom: initialZoom,
      panOffset: snap?.panOffset ??
          initialPan(initialZoom, repaired.document, repaired.pages),
      currentTool:
          snap?.currentTool ?? (_preview ? CanvasTool.pan : CanvasTool.pen),
    );

    // Catch up with the other devices in the background. Deliberately not
    // awaited and deliberately NOT marking the notebook dirty: opening a
    // notebook must neither wait on the network nor schedule a save.
    if (!_preview) _symbolsLib.reconcileInBackground();

    // Initialize delta sync tracking
    _disposed = false;
    _sync.consecutiveSyncFailures = 0;
    _sync.consecutiveFailedPulls = 0;
    _sync.absentRemoteAssets.clear();
    _sync.pullUnreachable = false;
    hasSyncFailure.value = false;
    remoteSaveInFlight.value = false;
    keptLocal.value = _preview ||
        (_ref.read(syncServiceProvider)?.isOffline ?? true) ||
        await _isLocalOnly(metadata.id);
    // Hold the same ref — _sync.lastSyncedPages is a dirty-detection sidetable
    // (we only ever read identity via `identical(s.pages[k], _sync.lastSyncedPages[k])`),
    // and `pages` itself is treated as immutable: every edit replaces it
    // with a fresh map. So Map.of(...) was a defensive copy with no benefit.
    _sync.lastSyncedPages = repaired.pages;
    // The repair may have renamed pages: then the disk copy is behind.
    _save.openedWith(
      pages: Map.of(repaired.pages),
      assets: {...?assets?.keys},
      doc: identical(repaired.document, document) ? repaired.document : null,
      meta: metadata,
      symbols: _core.state?.symbolLibraries,
    );
    _sync.serverMovedStreak = 0;
    // Seed the 3-way-merge baselines from the just-loaded on-disk state.
    _sync.lastSyncedDocument = repaired.document;
    _sync.remoteDocVersion = null;
    _sync.pendingDocVersion = null;
    _sync.lastSyncedMetadata = metadata;
    _sync.ghostEntryStrikes.clear();
    _sync.consecutiveInconsistentPulls = 0;
    _sync.consecutiveInconsistentSince = null;
    _sync.preSaveGuardAborts = 0;
    _sync.preSaveGuardSince = null;
    _assets.resetOnOpen(metadata.id);
    _assetsByLength.clear();
    _assetIndexBuilt = false;
    _pageJsonCache.clear();
    _sync.dirtyAssetKeys.clear();
    // Page residency: unpushed pages sitting on disk load back into memory
    // BEFORE the baseline is built, so they behave as they do in memory.
    var pagesForRestore = repaired.pages;
    if (CanvasNotifier.pageResidency && !_preview) {
      pagesForRestore = await _loadUnpushedOnDiskPages(
          metadata.id, repaired.pages, pagesOnDisk);
    }
    if (!_preview) await _restoreUnpushed(metadata.id, pagesForRestore);
    // If the cached ETags belong to a different notebook, flush them so
    // notebook-A's diff never bleeds into notebook-B's first pull.
    if (_sync.etagNotebookId != metadata.id) {
      _sync.remoteMetaEtag = null;
      _sync.listedFolderVersion = null;
      _sync.lastPageEtags = {};
      _sync.pageFailureCount.clear();
      _sync.pageFailureCooldownUntil.clear();
      _sync.knownCorruptEtags.clear();
      _sync.etagNotebookId = metadata.id;
    }

    // ── Heal local document if it has fewer entries than pages map ──
    //
    // Triggered when a previous sync cycle cemented a corrupted
    // `state.document` with N fewer entries than `state.pages` has actual
    // page data (the "server document.json has 1 entry but pages/ has
    // 109" scenario where the pull-save-pull cycle self-perpetuates the
    // corruption).  Must run SYNCHRONOUSLY before the pull timer so the
    // open renders with the full page list, not just the corrupt subset.
    _healOrphanedPagesInState();

    // Pre-populate page ETags so the first pull doesn't see every page as
    // "changed" (empty cache vs all remote ETags → false positives).
    if (!_preview) {
      _sync.baselineLoad = _initPageEtags(metadata.id);
      _loadPendingDeletes(metadata.id);
      _startPullTimer();
    }

    // If there's a cross-notebook clipboard pending, apply it to this canvas
    // so the user can paste immediately after switching notebooks.
    final crossClip =
        _preview ? null : _ref.read(crossNotebookClipboardProvider);
    if (crossClip != null) {
      _core.state = _core.state?.copyWith(
        clipboard: crossClip,
        pendingPaste: true,
      );
      // Consume — don't carry over to a third notebook accidentally
      _ref.read(crossNotebookClipboardProvider.notifier).state = null;
    }

    // Decode asset images into the render cache.
    //
    // IMPORTANT: do NOT launch all decodes concurrently.  On iPad, firing
    // ui.instantiateImageCodec() for every image in one microtask burst can
    // cause the process to be OOM-killed before a single frame is drawn.
    //
    // Strategy (all platforms — desktop included since the 400-page
    // memory fix): decode only assets referenced by a **window** around
    // the current page (current ± AssetCache.assetWindow; wider on desktop). The
    // rest are decoded lazily when the user navigates near them (see
    // [_ensureAssetsForCurrentWindow]) and far-away textures are
    // LRU-evicted past the platform cache cap.
    if (assets != null && assets.isNotEmpty) {
      final initialRefs = _assets.refsForPage(
          startPageIndex, repaired.document, repaired.pages);
      // Phase 1: kick off decodes for the initial page. Missing-bytes
      // assets get routed through ensureAssetDecodedForThumbnail which
      // triggers a lazy fetch — so an incomplete .abelnote heals itself
      // on open without the user having to navigate away and back.
      for (final assetId in initialRefs) {
        if (carriedImages.containsKey(assetId)) continue;
        final bytes = assets[assetId];
        if (bytes != null) {
          unawaited(_assets.decodeAndCache(assetId, bytes));
        } else {
          ensureAssetDecodedForThumbnail(assetId);
        }
      }
      // Phase 2: decode only the ±AssetCache.assetWindow page window — on EVERY
      // platform. Desktop used to decode everything here, which on a
      // 400-page scan-heavy notebook meant minutes of background decode
      // churn and gigabytes of pinned textures. Distant pages now decode
      // on navigation via _ensureAssetsForCurrentWindow (same path
      // mobile has exercised since the iPad OOM fixes).
      final windowRefs = _assets.refsForWindow(
        startPageIndex,
        AssetCache.assetWindow,
        repaired.document,
        repaired.pages,
      )..removeAll(initialRefs);
      final windowAssets = <String, Uint8List>{};
      for (final r in windowRefs) {
        final b = assets[r];
        if (b != null) windowAssets[r] = b;
      }
      unawaited(_assets.decodeThrottled(windowAssets, skip: const {}));
    }
    _assets.logMemoryStats('openNotebook');

    // Background self-heal: re-pull any locally-truncated assets from the
    // server (where the clean copy lives in the notebook itself). Deferred so
    // it doesn't compete with the initial open/pull, and a no-op for healthy
    // notebooks. Recovers corrupt assets on pages the user never opens, which
    // the view-driven lazy heal would otherwise miss.
    final healGen = _openGeneration;
    Future.delayed(const Duration(seconds: 4), () {
      if (_disposed || _openGeneration != healGen) return;
      _assets.recoverTruncatedFromServer();
    });
  }
  /// Returns the set of asset keys referenced by ANY page in the document,
  /// or null when page residency is on and some page the document lists is
  /// neither in [pages] nor in [_diskAssetRefs]: the refs of that page are
  /// unknown, so its assets would look orphaned and nothing may be deleted
  /// on this answer (the caller fills the gap and asks again).
  /// Used to detect orphan entries in `assetBytes`/`imageCache` left behind
  /// after the pages that referenced them were deleted (e.g. when the user
  /// re-imports a PDF after dropping the prior pages — the new pages get
  /// fresh asset IDs and the old bytes would otherwise sit in storage and
  /// keep showing up in corrupt-asset logs forever).
  /// Flag off: never null — pages missing from memory are skipped exactly
  /// as before residency.
  Set<String>? _allReferencedAssetIds(
      DocumentStructure doc, Map<String, PageData> pages) {
    final refs = <String>{};
    for (final entry in doc.pages) {
      final page = pages[entry.fileName];
      if (page != null) {
        refs.addAll(CanvasNotifier._assetRefsOf(page));
        continue;
      }
      if (!CanvasNotifier.pageResidency) continue;
      final cached = _diskAssetRefs[entry.fileName];
      if (cached == null) return null;
      refs.addAll(cached);
    }
    return refs;
  }

  /// Removes asset entries no longer referenced by any page from
  /// `state.assetBytes`, `state.imageCache`, and the local corrupt-id set.
  /// Stages orphan IDs into [_sync.pendingAssetDeletes] so the next save —
  /// even if this one's remote upload throws — will retry the server-side
  /// delete. Symbol assets (assetPath prefixed with `symbol_`) are kept as
  /// they live in `imageCache` only and are never stored in `assetBytes`
  /// to begin with — the difference here naturally excludes them.
  void _pruneOrphanAssets() {
    final s = _core.state;
    if (s == null) return;
    final referenced = _allReferencedAssetIds(s.document, s.pages);
    // Page residency: null refs mean some page on disk has no cached asset
    // refs. Fill them from the store (at most one scan in flight) and prune
    // again when it lands; until then nothing is deleted. Flag off never
    // yields null, so this branch is residency-only.
    if (referenced == null) {
      if (_diskAssetRefScan != null || _disposed) return;
      final id = s.metadata.id;
      final gen = _openGeneration;
      _diskAssetRefScan = () async {
        final ok = await _ensureDiskAssetRefs();
        _diskAssetRefScan = null;
        if (!ok) return;
        final st = _core.state;
        if (st == null || _disposed) return;
        if (st.metadata.id != id || _openGeneration != gen) return;
        _pruneOrphanAssets();
      }();
      return;
    }
    final orphans = <String>[];
    for (final key in s.assetBytes.keys) {
      if (!referenced.contains(key)) orphans.add(key);
    }
    // Also catch imageCache entries with no assetBytes backing AND no page
    // reference — these come from symbol elements that get deleted; we
    // don't return them as server deletes (no server-side asset file
    // exists for symbols), just dispose locally.
    final cacheOnlyOrphans = <String>[];
    for (final key in s.imageCache.keys) {
      if (!referenced.contains(key) && !s.assetBytes.containsKey(key)) {
        cacheOnlyOrphans.add(key);
      }
    }
    if (orphans.isEmpty && cacheOnlyOrphans.isEmpty) return;

    final newAssets = Map<String, Uint8List>.from(s.assetBytes);
    final newCache = Map<String, ui.Image>.from(s.imageCache);
    for (final id in orphans) {
      newAssets.remove(id);
      newCache.remove(id)?.dispose();
      _assets.forgetOrphan(id);
      _sync.dirtyAssetKeys.remove(id);
    }
    for (final id in cacheOnlyOrphans) {
      newCache.remove(id)?.dispose();
      _assets.forgetCacheOnlyOrphan(id);
    }
    _core.state = s.copyWith(
      assetBytes: newAssets,
      imageCache: newCache,
    );
    imageCacheVersion.value++;
    // Stage server-side deletes for orphans we're CONFIDENT exist on the
    // server (we successfully uploaded them at least once in this session
    // or pulled them from remote). Local-only orphans (created but never
    // synced) skip the queue — issuing a DELETE for an asset the server
    // never had can race a concurrent upload from another device that
    // happens to use the same id, or just spin in a 404 retry.
    final serverConfirmed =
        orphans.where(_sync.uploadedAssetKeys.contains).toList();
    _sync.pendingAssetDeletes.addAll(serverConfirmed);
    // Drop the no-longer-tracked orphan ids from the uploaded set so it
    // doesn't grow unbounded over a long session.
    for (final id in orphans) {
      _sync.uploadedAssetKeys.remove(id);
    }
    print('[Canvas] Pruned ${orphans.length} orphan assets '
        '(${serverConfirmed.length} queued for server delete, '
        '${cacheOnlyOrphans.length} cache-only) — freeing storage');
  }

  /// Suspend until no pen stroke / eraser drag is in flight, polling at
  /// 50 ms. Hard cap so lifecycle-driven saves (close, background) can
  /// never deadlock behind a stuck probe.
  Future<void> _waitForQuietPointer() async {
    var waitedMs = 0;
    const capMs = 3000;
    while (waitedMs < capMs &&
        ((strokeActiveProbe?.call() ?? false) ||
            _core.state?.eraserCursorPos != null)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      waitedMs += 50;
    }
  }
}
