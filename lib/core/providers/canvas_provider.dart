import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/session_health.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/cross_notebook_clipboard_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart'
    show remoteStoreProvider;
import 'package:abelnotes/core/services/sync_baselines.dart';
import 'package:abelnotes/core/services/sync_thrift.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart'
    show
        CanvasRenderEngine,
        ballpointWidthFactor,
        penWidthFactor,
        circleDragBox,
        circleResizeBox,
        scaledShapeResizeBox;
import 'package:abelnotes/features/canvas/data/math_rasterizer.dart';
import 'package:abelnotes/features/canvas/data/text_measure.dart';
import 'package:abelnotes/features/modules/selection_action.dart' show ReadInk;
import 'package:abelnotes/features/canvas/data/thumbnail_simplify.dart';
import 'package:abelnotes/features/pages_tray/domain/page_transfer.dart';
import 'package:abelnotes/features/canvas/data/shape_recognizer.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/shared/utils/rich_paste.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/asset_cache.dart';
import 'package:abelnotes/core/providers/canvas/clipboard_actions.dart';
import 'package:abelnotes/core/providers/canvas/disk_page_thumbs.dart';
import 'package:abelnotes/core/providers/canvas/element_editor.dart';
import 'package:abelnotes/core/providers/canvas/eraser_throttle.dart';
import 'package:abelnotes/core/providers/canvas/notebook_save.dart';
import 'package:abelnotes/core/providers/canvas/page_residency.dart';
import 'package:abelnotes/core/providers/canvas/pages_and_chapters.dart';
import 'package:abelnotes/core/providers/canvas/pdf_sources.dart';
import 'package:abelnotes/core/providers/canvas/selection_actions.dart';
import 'package:abelnotes/core/providers/canvas/sync_pull.dart';
import 'package:abelnotes/core/providers/canvas/sync_push.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/canvas/symbols_library.dart';
import 'package:abelnotes/core/providers/canvas/thumbnails.dart';
import 'package:abelnotes/core/providers/canvas/tool_prefs.dart';
import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/features/canvas/data/element_geometry.dart';
import 'package:abelnotes/features/canvas/data/pdf_text_carry.dart';
import 'package:abelnotes/features/canvas/data/pdf_export.dart'
    show hasFullPageBackground;
import 'package:abelnotes/core/sync/page_merge.dart' as page_merge;
import 'package:abelnotes/core/sync/stroke_ops.dart'
    show StrokeOps, splitPageVersion;
import 'package:abelnotes/core/sync/page_merge.dart' hide placeByLocalOrder;
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_cells.dart';
import 'package:abelnotes/shared/utils/stamp.dart';
// Re-export so all existing import canvas_provider.dart files keep getting
// CanvasState, CanvasTool, PaperType, etc. without any change.
export 'package:abelnotes/core/providers/canvas_state.dart';
export 'package:abelnotes/core/notebook/page_codec.dart';
export 'package:abelnotes/features/canvas/data/pdf_text_carry.dart';

part 'canvas/pull_ops.dart';
part 'canvas/disk_pages.dart';
part 'canvas/stroke_ops.dart';

part 'canvas/open_ops.dart';
part 'canvas/sync_bookkeeping.dart';
part 'canvas/edit_ops.dart';
part 'canvas/element_ops.dart';
part 'canvas/save_ops.dart';

// ═══════════════════════════════════════════════════════════════
//  CANVAS PROVIDER
// ═══════════════════════════════════════════════════════════════

/// Thrown by [CanvasNotifier.openNotebook] when the notebook was written by
/// a newer app version than this build supports. Carries the two versions so
/// the UI layer (notebook_opener) can render a localized message at the
/// point of display — the provider has no BuildContext.
class FormatTooNewException implements Exception {
  final int fileVersion;
  final int supportedVersion;
  const FormatTooNewException(this.fileVersion, this.supportedVersion);

  @override
  String toString() =>
      'FormatTooNewException: notebook format v$fileVersion > supported v$supportedVersion';
}

final canvasProvider =
    StateNotifierProvider<CanvasNotifier, CanvasState?>((ref) {
  return CanvasNotifier(ref);
});

class CanvasNotifier extends StateNotifier<CanvasState?> implements CanvasCore {
  final Ref _ref;
  @override
  Ref get ref => _ref;
  @override
  bool get isDisposed => _disposed;
  late final ToolPrefs _toolPrefs;
  late final SyncSession _sync = SyncSession(isDisposed: () => _disposed);
  late final SymbolsLibrary _symbolsLib = SymbolsLibrary(this);
  late final AssetCache _assets = AssetCache(this);
  late final PdfSources _pdfSources = PdfSources(this, _allReferencedAssetIds);
  late final EraserThrottle _eraser = EraserThrottle(this);
  late final ElementEditor _elements = ElementEditor(this, _assets);
  late final SelectionActions _selection = SelectionActions(this);
  late final ClipboardActions _clip =
      ClipboardActions(this, _assets, _selection.applySelectionTransform);
  late final NotebookSave _save = NotebookSave(
    this,
    writeBlocked: () => _preview || _loadingSnapshotId != null,
    persistUnpushedBase: _persistUnpushedBase,
    encodePages: _encodePagesWithCache,
    chaptersWithMembership: _chaptersWithMembership,
    remoteMetaEtag: () => _sync.remoteMetaEtag,
    persistRemoteMetaEtag: _persistRemoteMetaEtag,
    persistLastPageEtags: _persistLastPageEtags,
    residencyTick: _scheduleResidencyTick,
  );
  late final PagesAndChapters _pages =
      PagesAndChapters(this, _assets, _nextPageFileName, _settleSelection);
  late final Thumbnails _thumbnails = Thumbnails(this, _waitForQuietPointer);
  late final SyncPull _pull = SyncPull(
    this,
    _sync,
    isPullingFromRemote: isPullingFromRemote,
    pullProgress: pullProgress,
    pdfSources: _pdfSources,
    assets: _assets,
    isPreview: () => _preview,
    isLocalOnly: _isLocalOnly,
    acquireSyncLock: _sync.acquireLock,
    releaseSyncLock: _sync.releaseLock,
    persistLastPageEtags: _persistLastPageEtags,
    persistRemoteMetaEtag: _persistRemoteMetaEtag,
    savePulledChangesLocally: _savePulledChangesLocally,
    onRemoteReachable: _push.onRemoteReachable,
    remoteNotebookGone: _push.remoteNotebookGone,
    onRemoteNotebookGone: _push.onRemoteNotebookGone,
    reportReachable: _reportReachable,
    recomputeSyncStatus: _recomputeSyncStatus,
    save: save,
    acceptRemoteChanges: acceptRemoteChanges,
    filenameNum: _filenameNum,
    chapterByPageId: _chapterByPageId,
    pageResidency: () => pageResidency,
    storePulledPage: _storePulledPage,
    removePulledPage: _removePulledPage,
  );
  late final SyncPush _push = SyncPush(
    this,
    _sync,
    save: _save,
    pdfSources: _pdfSources,
    remoteSaveInFlight: remoteSaveInFlight,
    keptLocal: keptLocal,
    isLocalOnly: _isLocalOnly,
    markLocalOnly: (id) => _localOnlyCache[id] = true,
    persistUnpushedBase: _persistUnpushedBase,
    clearUnpushedBase: _clearUnpushedBase,
    persistPendingDeletes: _persistPendingDeletes,
    persistPendingMetaCommit: _persistPendingMetaCommit,
    persistRemoteMetaEtag: _persistRemoteMetaEtag,
    persistLastPageEtags: _persistLastPageEtags,
    reportStorageFull: _reportStorageFull,
    reportReachable: _reportReachable,
    recomputeSyncStatus: _recomputeSyncStatus,
    pullRemoteChanges: () => _pull.pullRemoteChanges(),
    forgetBaseline: _forgetBaseline,
    residencyTick: _scheduleResidencyTick,
  );

  // Typed view used by the part-file extensions: StateNotifier.state is
  // @protected there, CanvasCore.state is not.
  CanvasCore get _core => this;

  // Pen diagnostics (CrashLogger.verboseEnabled): the last committed stroke,
  // so a state write that drops it is logged with the writer's stack.
  String? _diagStrokeId;
  String? _diagStrokePage;

  /// Pages that left memory but are known to be in the local store (page
  /// residency). Empty while nothing is ever evicted.
  final Set<String> _pagesOnDisk = <String>{};

  /// Page files on disk the document does not list yet: a pull wrote them
  /// before the page list arrived, or the app died in between. Absent from the
  /// document they look deleted; they never are.
  final Set<String> _unlistedOnDisk = <String>{};
  @override
  Set<String> get unlistedOnDisk => _unlistedOnDisk;

  /// How often a pull rewrote each stored page: a load that started before
  /// the last rewrite holds an old copy.
  final Map<String, int> _storeRevision = <String, int>{};

  /// Text-only copies (strokes removed) of the pages that are on disk and not
  /// in memory, keyed by file name, for find in notebook (page residency,
  /// [findStubs]). A page merged into memory or deleted leaves the cache; a
  /// page evicted from memory is cached right away. Replaced (new map
  /// instance) whenever a stub is added or dropped, kept stable between.
  final Map<String, PageData> _findStubs = {};

  /// Unmodifiable snapshot of [_findStubs] handed out by [findStubs]; null
  /// whenever [_findStubs] changes (set null in [_cacheFindStub],
  /// [_dropFindStub] and at the clears), rebuilt on the next [findStubs].
  /// Callers may hold the instance (identity guards in find), so it must
  /// never be the live mutable map.
  Map<String, PageData>? _findStubsSnapshot;

  /// Asset keys of the pages kept on disk (not in memory), keyed by file
  /// name (page residency): the asset GC must know what the pages it cannot
  /// see reference. Same lifecycle as [_findStubs]: written when a page
  /// leaves memory ([_cacheFindStub]), dropped when it is loaded into memory
  /// or deleted ([_dropFindStub]), cleared at open and close. A name without
  /// an entry means "refs unknown": [_allReferencedAssetIds] then returns
  /// null and [_pruneOrphanAssets] refuses to prune until the scan lands.
  final Map<String, Set<String>> _diskAssetRefs = {};

  /// The [_ensureDiskAssetRefs] scan in flight (null when none): a prune
  /// that found refs unknown starts at most one.
  Future<void>? _diskAssetRefScan;

  /// Page residency (README): keep only pages near the viewed one in memory.
  /// Off until every whole-notebook reader streams from disk.
  static bool pageResidency = false;

  /// Loads pages of [notebookId] from the local store; tests replace it.
  @visibleForTesting
  static Future<Map<String, PageData>> Function(
      String notebookId, List<String> fileNames)? debugPageLoader;

  /// Window/pin bookkeeping of the open notebook (README: page residency).
  /// A fresh instance at open and close.
  PageResidency _residency = PageResidency();

  /// The document [_residency.setOrder] was last given (tick step 1).
  DocumentStructure? _residencyOrderDoc;

  /// True while a residency tick is queued: many state writes in one frame
  /// give one tick.
  bool _residencyTickScheduled = false;

  /// File names the store loader already reported as unreadable: logged once.
  final Set<String> _unreadableLogged = <String>{};

  /// Raster thumbnails of the pages on disk and not in memory (page
  /// residency), lazily built on the first [diskThumbs] access. Never holds
  /// a PageData; cleared at open/close, forgotten per page transition.
  DiskPageThumbs? _diskThumbs;

  /// Small rendered images of the on-disk pages, for the Pages grid and the
  /// page strip (see [DiskPageThumbs]). Tiles rebuild on its [version].
  DiskPageThumbs get diskThumbs => _diskThumbs ??= DiskPageThumbs(
        load: (names) async {
          final s = state;
          if (s == null) return const {};
          return _loadPagesFromStore(s.metadata.id, names);
        },
        render: _renderDiskThumb,
      );

  @override
  bool hasPage(String fileName) =>
      (state?.pages.containsKey(fileName) ?? false) ||
      _pagesOnDisk.contains(fileName);

  @override
  Set<String> get pagesOnDisk => Set<String>.unmodifiable(_pagesOnDisk);

  /// ensurePage calls in flight, one per file name: concurrent asks for the
  /// same page share a single store load.
  final Map<String, Future<PageData?>> _pageEnsures =
      <String, Future<PageData?>>{};

  @override
  Future<PageData?> ensurePage(String fileName) {
    final resident = state?.pages[fileName];
    if (resident != null) return Future.value(resident);
    // The async path is taken ONLY for a page that left memory (page
    // residency); never while residency keeps everything in memory.
    if (!_pagesOnDisk.contains(fileName)) return Future.value(null);
    final existing = _pageEnsures[fileName];
    if (existing != null) return existing;
    final future = _loadPageFromStore(fileName);
    _pageEnsures[fileName] = future;
    unawaited(future.whenComplete(() => _pageEnsures.remove(fileName)));
    return future;
  }

  /// A text-only copy of [page] for [_findStubs]: every stroke element
  /// removed, everything [findInNotebook] reads kept (ids, size, PDF text
  /// layer). Never painted, never merged into state.
  static PageData _findStubOf(PageData page) => PageData(
        pageId: page.pageId,
        pageNumber: page.pageNumber,
        width: page.width,
        height: page.height,
        layers: RenderingLayers(
          background: page.layers.background,
          content: [
            for (final e in page.layers.content)
              if (e is! StrokeElement) e,
          ],
        ),
        assetReferences: page.assetReferences,
        createdAt: page.createdAt,
        modifiedAt: page.modifiedAt,
        pdfTextLayer: page.pdfTextLayer,
      );

  /// Asset keys [page] references: its [PageData.assetReferences] plus the
  /// asset path of every image element. The one rule behind
  /// [_allReferencedAssetIds] and the [_diskAssetRefs] cache (the find stub
  /// keeps both, so a stub gives the same refs as the full page).
  static Set<String> _assetRefsOf(PageData page) {
    final refs = <String>{};
    refs.addAll(page.assetReferences);
    for (final el in page.layers.content) {
      if (el is ImageElement) {
        final p = el.data.assetPath;
        if (p.isNotEmpty) refs.add(p);
      }
    }
    return refs;
  }

  /// Test hook (page residency): fileNames whose straight-to-store pull
  /// write must fail. The pull sees the failure, keeps the old ETag and
  /// retries the page on the next pull.
  @visibleForTesting
  final Set<String> debugStoreWriteFailures = <String>{};

  /// Tests: one pull now, instead of waiting for the next tick (whose
  /// interval grows while idle and can outlast a test's wait under load).
  @visibleForTesting
  Future<void> debugPullNow() => _pull.pullRemoteChanges();

  @visibleForTesting
  SyncSession get debugSync => _sync;

  @override
  set state(CanvasState? value) {
    final prev = state;
    final id = _diagStrokeId;
    if (id != null && value != null && CrashLogger.verboseEnabled) {
      final page = value.pages[_diagStrokePage];
      if (page != null && !page.layers.content.any((e) => e.id == id)) {
        _diagStrokeId = null;
        CrashLogger.append('[StrokeDbg] STROKE-LOST $id '
            'undo=${value.undoStack.length}\n${StackTrace.current}');
      }
    }
    super.state = value;
    // Page residency: navigating or swapping the document is what moves the
    // window; many writes in one frame coalesce into one tick.
    if (pageResidency &&
        value != null &&
        (prev == null ||
            value.currentPageIndex != prev.currentPageIndex ||
            !identical(value.document, prev.document))) {
      _scheduleResidencyTick();
    }
  }

  /// Pause automatic remote pulls. Call [endBulkOperation] when done.
  void beginBulkOperation() => _bulkOperationInProgress = true;

  /// Resume automatic remote pulls after a bulk operation.
  void endBulkOperation() => _bulkOperationInProgress = false;

  Size? _viewportSize;

  /// Bottom strip covered by the dock and page chip (see [setViewportSize]).
  double _bottomReserve = 0;

  bool _disposed = false;

  /// Incremented every time [openNotebook] runs. A deferred [closeNotebook]
  /// compares its starting generation against this — if the user re-opens
  /// a notebook before the previous close's teardown lands, the newer open
  /// would otherwise see its freshly-set state immediately nulled out,
  /// producing a stuck "Nessun notebook aperto" canvas.
  int _openGeneration = 0;

  static const int _maxPreSaveGuardAborts = 3;
  static const Duration _preSaveGuardWindow = Duration(seconds: 10);

  /// Cache of encoded page JSON bytes per fileName. Reused when the current
  /// [PageData] instance is identical to the one that produced the cached
  /// bytes — i.e. the page wasn't mutated since the last save. For big
  /// notebooks where only one page changes per save, this avoids re-encoding
  /// every other page on every write.
  final Map<String, _CachedPageJson> _pageJsonCache = {};

  /// True while a multi-step bulk operation (e.g. PDF import) is in
  /// progress. Pull cycles are suppressed so an intervening network
  /// round-trip cannot re-order document.pages mid-insert and corrupt
  /// chapter assignments or currentPageIndex.
  bool _bulkOperationInProgress = false;

  @override
  bool get bulkOperationInProgress => _bulkOperationInProgress;

  // ── Page filename helpers ────────────────────────────────────────────────

  /// Returns a safe, non-colliding fileName for a **new** page.
  ///
  /// Uses `max(existing numeric suffix) + 1` rather than
  /// `document.pages.length + 1`.  The two values diverge whenever pages
  /// are reordered, deleted, or merged from multiple sessions — which is
  /// exactly when the simple `length + 1` scheme re-uses an already-taken
  /// number and causes the "chapter mixing / duplicate page" bug.
  /// `page_NNN.json`, or `page_NNN_xxxx.json` for pages created here: two
  /// devices adding a page before syncing used to mint the same name, and
  /// the merge then fused the two different pages into one.
  static final _pageFileRe = RegExp(r'page_(\d+)(?:_[a-z0-9]+)?\.json');
  static final _rand = Random.secure();
  static String _mintPageFileName(int number) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final tag =
        List.generate(4, (_) => chars[_rand.nextInt(chars.length)]).join();
    return 'page_${number.toString().padLeft(3, '0')}_$tag.json';
  }

  String _nextPageFileName(CanvasState s) {
    int maxNum = s.document.pages.length; // safe lower bound
    for (final p in s.document.pages) {
      final m = _pageFileRe.firstMatch(p.fileName);
      if (m != null) {
        final n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maxNum) maxNum = n;
      }
    }
    return _mintPageFileName(maxNum + 1);
  }

  /// Scans [doc].pages for duplicate fileNames and renames every second-or-
  /// later occurrence to a fresh, unique name.  The corresponding [PageData]
  /// is copied to the new key so content is preserved.
  ///
  /// Called at notebook-open and after every remote-pull merge so that
  /// collisions introduced by concurrent sessions are healed before the user
  /// ever navigates to the affected pages.
  static ({DocumentStructure document, Map<String, PageData> pages})
      _repairDuplicateFileNames(
          DocumentStructure doc, Map<String, PageData> pages) {
    // Compute the current max numeric suffix so we can mint fresh names.
    int maxNum = 0;
    for (final p in doc.pages) {
      final m = _pageFileRe.firstMatch(p.fileName);
      if (m != null) {
        final n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maxNum) maxNum = n;
      }
    }

    final seen = <String>{};
    final repairedEntries = <PageEntry>[];
    final repairedPages = Map<String, PageData>.from(pages);
    bool anyFixed = false;

    for (final entry in doc.pages) {
      if (seen.contains(entry.fileName)) {
        // Duplicate: assign a new non-colliding fileName.
        maxNum++;
        final newFileName = _mintPageFileName(maxNum);
        // Copy the PageData under the new key so the content is not lost.
        final originalData = repairedPages[entry.fileName];
        if (originalData != null) {
          repairedPages[newFileName] = originalData;
        }
        repairedEntries.add(entry.copyWith(fileName: newFileName));
        anyFixed = true;
        print('[Canvas] _repairDuplicateFileNames: '
            '${entry.fileName} → $newFileName (pageId ${entry.pageId})');
      } else {
        seen.add(entry.fileName);
        repairedEntries.add(entry);
      }
    }

    if (!anyFixed) return (document: doc, pages: pages);

    return (
      document: doc.copyWith(pages: repairedEntries),
      pages: repairedPages,
    );
  }

  @visibleForTesting
  static PageData unionPageElementsForTest(
          {required PageData local, required PageData remote}) =>
      unionPageElements(local: local, remote: remote);

  /// Ends every open step before a merge changes the pages under it, so
  /// undo takes back only local work (see lib/core/sync/README.md, "Undo").
  @visibleForTesting
  static List<UndoEntry> sealForMergeForTest(
          List<UndoEntry> stack, Map<String, PageData> beforeMerge) =>
      _sealForMerge(stack, beforeMerge);

  static List<UndoEntry> _sealForMerge(
      List<UndoEntry> stack, Map<String, PageData> beforeMerge) {
    sealHistory(stack, beforeMerge, byMerge: true);
    return stack;
  }

  @visibleForTesting
  static List<PageEntry> placeByLocalOrder(List<PageEntry> base,
          List<PageEntry> extras, List<PageEntry> localOrder) =>
      page_merge.placeByLocalOrder(base, extras, localOrder);

  @visibleForTesting
  static PageData? mergePageElementsForTest(
          {required PageData base,
          required PageData local,
          required PageData remote}) =>
      mergePageElements(base: base, local: local, remote: remote);

  /// True while a background pull from the server is fetching data for
  /// the currently-open notebook. The UI watches this to show a subtle
  /// "Sincronizzazione…" banner so the user knows why the notebook might
  /// be about to change.
  final ValueNotifier<bool> isPullingFromRemote = ValueNotifier<bool>(false);

  /// Live progress of the current pull: `(done, total)`. `total == 0` means
  /// "indeterminate" (no count yet).  Wired to the sync pill so the user
  /// sees actual progress during a long first-time hydration instead of a
  /// generic spinner that looks like the app has hung.
  final ValueNotifier<({int done, int total})> pullProgress =
      ValueNotifier<({int done, int total})>((done: 0, total: 0));

  /// Bumped whenever [CanvasState.imageCache] changes (decode lands, eviction,
  /// pull merge); the painter repaints on it instead of watching Riverpod.
  ValueNotifier<int> get imageCacheVersion => _assets.imageCacheVersion;

  /// Typeset-math rasters (derived, never in CanvasState), read by the painter.
  Map<String, MathRaster> get mathCache => _assets.mathCache;

  /// Bumped when [mathCache]/[failedMathKeys] changes.
  ValueNotifier<int> get mathCacheVersion => _assets.mathCacheVersion;

  /// Cache keys whose rasterize permanently failed; drawn as a source fallback.
  Set<String> get failedMathKeys => _assets.failedMathKeys;

  void requestMathRaster(String latex, int colorArgb, double fontSize,
          bool displayMode, double pixelRatio) =>
      _assets.requestMathRaster(
          latex, colorArgb, fontSize, displayMode, pixelRatio);

  /// Rasterize a math element to its intrinsic logical size, null on failure.
  Future<Size?> measureMath(
    String latex, {
    required int colorArgb,
    required double fontSize,
    required bool displayMode,
    double pixelRatio = 3.0,
  }) =>
      _assets.measureMath(latex,
          colorArgb: colorArgb,
          fontSize: fontSize,
          displayMode: displayMode,
          pixelRatio: pixelRatio);

  /// Asset ids classified as corrupt (decode failed), for UI placeholders.
  Set<String> get corruptAssetIds => _assets.corruptAssetIds;

  /// Asset ids being fetched from the server right now (loading placeholder).
  Set<String> get loadingAssetIds => _assets.loadingAssetIds;

  /// Decode every image of the current page, fire-and-forget (PDF import end).
  void ensureCurrentPageImagesDecoded() =>
      _assets.ensureCurrentPageImagesDecoded();

  /// Page manager hook: decode the asset behind a thumbnail on demand.
  void ensureAssetDecodedForThumbnail(String assetId) =>
      _assets.ensureAssetDecodedForThumbnail(assetId);

  /// Dispose every GPU-backed image texture (called on `detached`).
  void releaseImageCache() => _assets.releaseImageCache();

  /// Bumped when source PDFs of imported pages arrive from the server.
  ValueNotifier<int> get pdfSourcesVersion => _pdfSources.version;

  /// A PDF import wrote a source PDF: the next sync takes it to the server.
  void notePdfSourcesChanged() => _pdfSources.noteChanged();

  /// Last eraser sub-mode the user explicitly picked. Tapping the
  /// toolbar's eraser button restores THIS instead of always falling
  /// back to eraserStroke — fixes the bug where eraser-area → pen →
  /// eraser would reset back to eraser-stroke.
  CanvasTool get lastEraserMode => _toolPrefs.lastEraserMode;

  /// Radius [tool] erases with once switched to, e.g. by the pen's button.
  double eraserRadiusFor(CanvasTool tool) {
    final s = state;
    if (s == null) return eraserSizeToRadius(EraserSize.medium);
    if (s.currentTool == tool) return s.toolSettings.eraserRadius;
    return _toolPrefs.settingsFor(tool, s.toolSettings).eraserRadius;
  }

  CanvasNotifier(this._ref) : super(null) {
    // Restore per-tool preferences from SharedPreferences ASAP so the
    // very first tool the user touches already shows the previous
    // session's width/color/eraser size.
    _toolPrefs = ToolPrefs(this);
    // A new client (re-login after a password change, reconnect) ends the
    // failure streak: push what is waiting instead of sleeping out the backoff.
    _ref.listen(remoteStoreProvider, (prev, next) {
      if (next == null || _disposed || state == null) return;
      _sync.consecutiveSyncFailures = 0;
      _sync.consecutiveFailedPulls = 0;
      _sync.pullUnreachable = false;
      _recomputeSyncStatus();
      _push.retryUnpushed();
    });
  }
  static String? _opened(String? stored) =>
      stored == null ? null : LocalVault.openText(stored);

  static String _unpushedBaseDocKey(String id) => 'unpushed_base_doc_$id';
  static String _unpushedBaseMetaKey(String id) => 'unpushed_base_meta_$id';

  /// Pan for [page] (default: the current one) at [zoom]: centred across,
  /// and down the screen centred when it fits, else top edge at the top.
  @override
  Offset centeredPanOffset(double zoom, [PageData? page]) {
    final vp = _viewportSize;
    if (vp == null) return Offset.zero;
    final p = page ?? state?.currentPage;
    return centeredPanIn(vp, zoom, p == null ? null : Size(p.width, p.height),
        bottomReserve: _bottomReserve);
  }

  // screen = (page * fit + fitCentre) * zoom + pan; a zero vertical pan
  // scaled the fit's centring too, leaving a band above short pages.
  @visibleForTesting
  static Offset centeredPanIn(Size vp, double zoom, Size? page,
      {double bottomReserve = 0}) {
    final dx = vp.width * (1 - zoom) / 2;
    if (page == null || page.width <= 0 || page.height <= 0) {
      return Offset(dx, 0);
    }
    final fit = min(vp.width / page.width, vp.height / page.height);
    final fitTop = (vp.height - page.height * fit) / 2;
    final top =
        max(0.0, (vp.height - bottomReserve - page.height * fit * zoom) / 2);
    return Offset(dx, top - fitTop * zoom);
  }

  /// Notebook whose opening page is on screen while the rest of it loads
  /// (see [showLoadingSnapshot]), or null.
  String? _loadingSnapshotId;

  /// True while the editor shows only the opening page: input waits for the
  /// whole notebook.
  final ValueNotifier<bool> pagesLoading = ValueNotifier<bool>(false);

  /// Chapter and page a notebook opens on: the saved position when it still
  /// fits the document, else the first chapter that has pages.
  static ({String? chapterId, int pageIndex}) startPosition(
    NotebookMetadata metadata,
    DocumentStructure document,
    String? savedChapter,
    int savedPage,
  ) {
    // Validate saved chapter still exists AND has at least one page that
    // matches its id in document.pages. If metadata.chapters[].pageIds is
    // stale (references a pageId no longer present in any page_*.json),
    // restoring activeChapterId to that chapter would leave the user
    // stuck on "— / 0" with all other pages hidden by the chapter filter.
    bool hasPagesIn(String cid) =>
        document.pages.any((p) => p.chapterId == cid);
    if (savedChapter != null &&
        metadata.chapters.any((c) => c.id == savedChapter) &&
        hasPagesIn(savedChapter)) {
      // Validate saved page index is within range AND belongs to this chapter.
      // After a pull/merge the document may be reordered, so savedPage might
      // now point to a page in a different chapter → shows "—/N" in the nav.
      if (savedPage >= 0 &&
          savedPage < document.pages.length &&
          document.pages[savedPage].chapterId == savedChapter) {
        return (chapterId: savedChapter, pageIndex: savedPage);
      }
      // Page out of range or in wrong chapter: find first page of the chapter
      final idx = document.pages.indexWhere((p) => p.chapterId == savedChapter);
      return (chapterId: savedChapter, pageIndex: idx >= 0 ? idx : 0);
    }
    // No valid saved chapter — default to the first chapter that
    // actually has pages, or to null (all-pages view) if none qualifies.
    final firstWithPages = metadata.chapters
        .map((c) => c.id)
        .firstWhere(hasPagesIn, orElse: () => '');
    if (firstWithPages.isEmpty) return (chapterId: null, pageIndex: 0);
    final idx = document.pages.indexWhere((p) => p.chapterId == firstWithPages);
    return (chapterId: firstWithPages, pageIndex: idx >= 0 ? idx : 0);
  }

  /// Set by the canvas screen: returns true while a pen stroke is
  /// mid-flight (the screen-local ActiveStrokeNotifier, which bypasses
  /// Riverpod, is the only component that knows). Save's heavy prep
  /// (page JSON encode) polls this via [_waitForQuietPointer] so its
  /// main-thread chunks never land while the user has the pen on the
  /// page — that was the "scatto" that dropped pointer samples and kinked
  /// the stroke being written.
  bool Function()? strokeActiveProbe;

  /// Extract the numeric suffix from a `page_NNN.json` filename so we can
  /// sort pages by creation order — much more reliable than the
  /// `pageNumber` field stored inside each PageData JSON, which past bugs
  /// have been observed to leave duplicated or out-of-range.
  static int _filenameNum(String fn) {
    final m = _pageFileRe.firstMatch(fn);
    return m != null ? (int.tryParse(m.group(1)!) ?? 99999) : 99999;
  }

  /// Chapter membership lists rebuilt from the authoritative
  /// PageEntry.chapterId (addPage & co. only set the entry, so the lists
  /// written to metadata.json went stale).
  static List<Chapter> _chaptersWithMembership(
      List<Chapter> chapters, DocumentStructure doc) {
    final byChapter = <String, List<String>>{};
    for (final e in doc.pages) {
      final cid = e.chapterId;
      if (cid != null) (byChapter[cid] ??= []).add(e.pageId);
    }
    return [
      for (final c in chapters)
        c.copyWith(pageIds: byChapter[c.id] ?? const <String>[]),
    ];
  }

  @visibleForTesting
  static List<Chapter> chaptersWithMembershipForTest(
          List<Chapter> chapters, DocumentStructure doc) =>
      _chaptersWithMembership(chapters, doc);

  @visibleForTesting
  static ({NotebookMetadata metadata, DocumentStructure document})
      merge3WayForTest({
    required NotebookMetadata? baseMeta,
    required NotebookMetadata localMeta,
    required NotebookMetadata remoteMeta,
    required DocumentStructure? baseDoc,
    required DocumentStructure localDoc,
    required DocumentStructure remoteDoc,
    required Set<String> survivingFileNames,
  }) =>
          merge3Way(
              baseMeta: baseMeta,
              localMeta: localMeta,
              remoteMeta: remoteMeta,
              baseDoc: baseDoc,
              localDoc: localDoc,
              remoteDoc: remoteDoc,
              survivingFileNames: survivingFileNames);

  /// Build a `pageId → chapterId` map from the canonical chapter list in
  /// metadata.  This is what lets the heal pass restore the user's
  /// chapter assignments instead of dropping every orphan into "no
  /// chapter" (the bug that caused the navigator to show "- / -" on
  /// 100+ pages after a botched repair).
  static Map<String, String> _chapterByPageId(NotebookMetadata meta) {
    final out = <String, String>{};
    for (final ch in meta.chapters) {
      for (final pid in ch.pageIds) {
        out[pid] = ch.id;
      }
    }
    return out;
  }

  /// Web builds up to 0.38.1 could read WebDAV pages back from the service
  /// worker cache (same-origin proxy): stale content stored under fresh
  /// ETags. Forgetting every pull baseline once makes the next open
  /// download each page again; unpushed local edits go through the merge.
  /// Baseline files need no reset: only builds that ran this write them.
  static Future<void> forgetWebPullBaselinesOnce() async {
    if (!kIsWeb) return;
    const done = 'web_pull_baselines_reset_v1';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(done) ?? false) return;
      for (final k in prefs.getKeys().toList()) {
        if (k.startsWith('page_etags_') || k.startsWith('delta_meta_etag_')) {
          await prefs.remove(k);
        }
      }
      await prefs.setBool(done, true);
      unawaited(CrashLogger.append('[Web] pull baselines reset once'));
    } catch (_) {}
  }

  /// Pull baseline for a notebook just downloaded whole: without it the
  /// editor's first pull fetched every page a second time.
  static Future<void> seedPageEtags(String storeDir, String notebookId,
      String? identity, Map<String, String> etags) async {
    if (etags.isEmpty) return;
    await SyncBaselines.write(storeDir, notebookId, identity, pageEtags: etags);
  }

  /// True when the most recent remote sync attempt(s) have failed
  /// OR there's a pending metadata-commit retry. Surfaced to the UI
  /// so the top-bar pill can show OFFLINE instead of the misleading
  /// "isDirty ? pending : ok" binary that hid 20-minute Tailscale
  /// flaps under a green cloud icon. The UI combines this with
  /// state.isDirty and state.pendingConflicts to pick the final
  /// HwSyncState (conflict > offline > pending > ok).
  final ValueNotifier<bool> hasSyncFailure = ValueNotifier<bool>(false);

  /// An upload is running: isDirty is cleared before it starts, so without
  /// this the pill read "synced" for the whole upload.
  final ValueNotifier<bool> remoteSaveInFlight = ValueNotifier<bool>(false);

  /// The open notebook never syncs: kept on this device, or no server.
  final ValueNotifier<bool> keptLocal = ValueNotifier<bool>(false);

  static String _pendingPageDeletesPrefsKey(String notebookId) =>
      'pending_page_deletes_$notebookId';
  static String _pendingAssetDeletesPrefsKey(String notebookId) =>
      'pending_asset_deletes_$notebookId';
  static String _pendingMetaCommitPrefsKey(String notebookId) =>
      'pending_meta_commit_$notebookId';

  static const _widthSteps = [
    0.5, 0.75, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0, 12.0, 16.0,
    20.0, //
  ];
  static const _eraserSteps = [
    1.0,
    2.0,
    4.0,
    6.0,
    8.0,
    12.0,
    16.0,
    20.0,
    30.0,
    40.0
  ];

  // ── Paper type ──

  /// Paper sheet scope for this session: true applies to every ruled page.
  bool paperAllPages = true;

  /// Undo group ids: an all-pages paper change is one step across pages.
  int _undoGroupSeq = 0;

  static PageData _withPaperType(PageData page, PaperType type) =>
      carryPdfTextLayer(
          page,
          PageData(
            pageId: page.pageId,
            pageNumber: page.pageNumber,
            width: page.width,
            height: page.height,
            layers: RenderingLayers(
              background: BackgroundLayer(
                type: paperTypeToString(type),
                color: page.layers.background.color,
                lineSpacing: paperTypeLineSpacing(type),
                lineColor: page.layers.background.lineColor,
              ),
              content: page.layers.content,
            ),
            assetReferences: page.assetReferences,
            createdAt: page.createdAt,
            modifiedAt: stampNow(),
          ));

  static PageData _withLineSpacing(PageData page, double spacing) =>
      page.copyWith(
        layers: page.layers.copyWith(
          background: page.layers.background.copyWith(lineSpacing: spacing),
        ),
        modifiedAt: stampNow(),
      );

  /// True when [page]'s background is ruled paper, not a PDF or image.
  static bool isRuledPaperPage(PageData page) =>
      page.layers.background.pdfAsset == null && !hasFullPageBackground(page);

  /// The document's page list also records each page's size: keep it in
  /// step when a resize is made, undone or redone.
  static DocumentStructure _withEntrySize(
      DocumentStructure doc, String fileName, PageData page) {
    if (!doc.pages.any((e) =>
        e.fileName == fileName &&
        (e.width != page.width || e.height != page.height))) {
      return doc;
    }
    return doc.copyWith(pages: [
      for (final e in doc.pages)
        e.fileName == fileName
            ? e.copyWith(width: page.width, height: page.height)
            : e,
    ]);
  }

  // Shape and pen position at hold-to-recognize time, for resizeRecognizedShape.
  ShapeData? _heldShapeBase;
  Offset? _heldShapeGrip;

  /// Strokes committed since launch; the review prompt diffs it per session.
  int strokesCommitted = 0;

  /// Whether [selectedInk] would find anything, without building it.
  bool get selectionHasInk => _selection.selectionHasInk;

  // ── Undo / Redo ──

  /// Index of the newest entry of [stack] that belongs to [fileName].
  static int _lastEntryFor(List<UndoEntry> stack, String fileName) {
    for (var i = stack.length - 1; i >= 0; i--) {
      if (stack[i].pageFileName == fileName) return i;
    }
    return -1;
  }

  /// Moves the step at [idx] of [from] onto [to]. A grouped step takes every
  /// page whose latest entry is in the group; pages edited since keep theirs.
  static ({
    Map<String, PageData> pages,
    List<UndoEntry> from,
    List<UndoEntry> to
  }) _stepHistory(
      CanvasState s, List<UndoEntry> from, List<UndoEntry> to, int idx) {
    final entry = from[idx];
    final picked = <int>[idx];
    final group = entry.group;
    if (group != null) {
      final latest = <String>{entry.pageFileName};
      for (var i = from.length - 1; i >= 0; i--) {
        final e = from[i];
        if (!latest.add(e.pageFileName)) continue;
        if (e.group == group) picked.add(i);
      }
    }
    picked.sort();
    final pages = Map<String, PageData>.from(s.pages);
    final newTo = [...to];
    for (final i in picked) {
      final e = from[i];
      final current = s.pages[e.pageFileName];
      if (current == null) continue; // page gone: nothing to take back
      pages[e.pageFileName] = e.revert(current);
      newTo.add(e.inverse());
    }
    final pickedSet = picked.toSet();
    final newFrom = [
      for (var i = 0; i < from.length; i++)
        if (!pickedSet.contains(i)) from[i],
    ];
    return (pages: pages, from: newFrom, to: newTo);
  }

  bool get canUndo =>
      state != null &&
      state!.document.pages.isNotEmpty &&
      _lastEntryFor(state!.undoStack, state!.currentPageFileName) >= 0;
  bool get canRedo =>
      state != null &&
      state!.document.pages.isNotEmpty &&
      _lastEntryFor(state!.redoStack, state!.currentPageFileName) >= 0;

  // ── Page management ──

  // ── Zoom & Pan ──

  /// Last laid-out canvas viewport size (see [setViewportSize]) — needed by
  /// the UI to reason about what's on screen (back-to-content pill).
  Size? get viewportSize => _viewportSize;

  // Memo for [currentPageContentBounds]: the pill visibility check runs on
  // every pan frame, and a big imported page can carry thousands of strokes
  // (tens of thousands of points) — recomputing the union each frame would
  // dwarf the paint cost. PageData is immutable, so identity is a safe key.
  PageData? _contentBoundsPage;
  Rect? _contentBoundsCache;

  // ── Text ──

  // ── Helpers ──

  /// Push an undo entry. Cap depth at 30 (was 50) — for a typical
  /// 200-stroke page that drops the upper-bound resident memory of
  /// the undo stack from ~25 MB to ~15 MB without practically reducing
  /// reachable history (very few people use undo more than ~20 steps
  /// back on a single page). Combined with the chrome's switch from
  /// undoStack/redoStack refs to canUndo/canRedo booleans (perf_state
  /// 2.8) the per-stroke chrome rebuild churn is also gone.
  static const int _undoStackCap = 30;
  @override
  List<UndoEntry> pushUndo(CanvasState s, String fileName, PageData page) {
    final source = s.undoStack;
    // The previous step of this page ended where this one begins.
    sealHistory(source, {...s.pages, fileName: page});
    // Build the new list at the right capacity: drop the oldest if we'd
    // exceed the cap, otherwise just append. Using sublist + add avoids
    // the O(N) removeAt(0) the previous code paid on every push past
    // 50 entries.
    if (source.length < _undoStackCap) {
      return [...source, UndoEntry(fileName, page)];
    }
    return _trimUndo([...source, UndoEntry(fileName, page)]);
  }

  /// [stack] capped at [_undoStackCap] steps; a grouped step counts once.
  static List<UndoEntry> _trimUndo(List<UndoEntry> stack) {
    var steps = 0;
    final seen = <int>{};
    for (var i = stack.length - 1; i >= 0; i--) {
      final g = stack[i].group;
      if (g == null || seen.add(g)) steps++;
      // stack[i] opens the oldest step past the cap: keep what follows it.
      if (steps > _undoStackCap) return stack.sublist(i + 1);
    }
    return stack;
  }

  @override
  int nextZIndex(PageData page) {
    int maxZ = -1;
    for (final e in page.layers.content) {
      final z = e.zIndex;
      if (z > maxZ) maxZ = z;
    }
    return maxZ + 1;
  }

  @override
  PageData pageWithNewElement(PageData page, ContentElement element) {
    return pageWithContent(page, [...page.layers.content, element]);
  }

  /// [page] with [content] (and optionally [assetReferences]) swapped in,
  /// its PDF text layer carried over.
  @override
  PageData pageWithContent(PageData page, List<ContentElement> content,
      {List<String>? assetReferences}) {
    return carryPdfTextLayer(
        page,
        PageData(
          pageId: page.pageId,
          pageNumber: page.pageNumber,
          width: page.width,
          height: page.height,
          layers: RenderingLayers(
              background: page.layers.background, content: content),
          assetReferences: assetReferences ?? page.assetReferences,
          createdAt: page.createdAt,
          modifiedAt: stampNow(),
        ));
  }

  /// The one way to write an edited page back: [after] replaces [fileName]
  /// and the notebook turns dirty. With [history] (default) redo is dropped
  /// and, when [undoOf] is given, that page is pushed as one undo step;
  /// `history: false` leaves undo and redo alone (drag follow-ups).
  /// [alsoState] adds the caller's other fields to the same state write.
  @override
  void commitPageEdit(CanvasState s, String fileName, PageData after,
      {PageData? undoOf,
      bool history = true,
      CanvasState Function(CanvasState)? alsoState}) {
    final updatedPages = Map<String, PageData>.from(s.pages);
    updatedPages[fileName] = after;
    final next = history
        ? s.copyWith(
            pages: updatedPages,
            undoStack: undoOf == null
                ? _continueStep(s, fileName)
                : pushUndo(s, fileName, undoOf),
            redoStack: [],
            isDirty: true)
        : s.copyWith(
            pages: updatedPages,
            undoStack: _continueStep(s, fileName),
            isDirty: true);
    state = alsoState == null ? next : alsoState(next);
  }

  /// A gesture follow-up after a merge sealed its step: the step goes on.
  static List<UndoEntry> _continueStep(CanvasState s, String fileName) {
    final i = _lastEntryFor(s.undoStack, fileName);
    final now = s.pages[fileName];
    if (i >= 0 && now != null) s.undoStack[i].continueFrom(now);
    return s.undoStack;
  }

  // ── Element selection & transform ──

  // ── Image insertion ──

  /// Content-dedup index: byte-length → assetIds that have that length. Lets
  /// [addImageElement] reuse an existing identical-bytes asset instead of
  /// minting a fresh UUID for the same image. Without this, PDF (re-)import
  /// and page-duplicate store the same page render under a new asset id every
  /// time — observed bloating a real notebook by 62 duplicate groups (~19 MB,
  /// ~10%). Bucketing on length keeps the dedup check to a handful of exact
  /// byte-compares (no hashing, no extra dependency). Built lazily, reset on
  /// notebook open/close.
  final Map<int, List<String>> _assetsByLength = {};
  @override
  Map<int, List<String>> get assetsByLength => _assetsByLength;
  bool _assetIndexBuilt = false;

  /// Returns the id of an existing asset whose bytes are identical to [bytes],
  /// or null if none. Lazily indexes the current asset set on first use.
  @override
  String? findIdenticalAsset(Uint8List bytes, Map<String, Uint8List> assets) {
    if (!_assetIndexBuilt) {
      _assetsByLength.clear();
      assets.forEach((id, b) => (_assetsByLength[b.length] ??= []).add(id));
      _assetIndexBuilt = true;
    }
    final candidates = _assetsByLength[bytes.length];
    if (candidates == null) return null;
    for (final id in candidates) {
      final b = assets[id];
      if (b != null && AssetCache.bytesEqual(b, bytes)) return id;
    }
    return null;
  }

  // ── Clipboard operations ──

  // ── Reusable Symbols & Libraries (see SymbolsLibrary) ──

  // ── Page management ──

  /// Asks the server about the pages this device has no data for and starts
  /// downloading the ones it still has. [goneFromServer] lists only pages a
  /// complete server listing confirms absent; unreachable means unknown.
  /// [noServer]: the notebook never syncs, so nothing else holds the pages.
  Future<({bool reachable, bool noServer, Set<String> goneFromServer})>
      checkMissingPages() async {
    const unknown =
        (reachable: false, noServer: false, goneFromServer: <String>{});
    final s = state;
    if (s == null) return unknown;
    // On-disk pages are not missing: they are just not loaded.
    final missing = {
      for (final e in s.document.pages)
        if (!hasPage(e.fileName)) e.fileName,
    };
    final syncService = _ref.read(syncServiceProvider);
    final id = s.metadata.id;
    if (syncService == null ||
        syncService.isOffline ||
        await _isLocalOnly(id)) {
      return (reachable: false, noServer: true, goneFromServer: missing);
    }
    try {
      final remote = await syncService.getRemoteChangeState(id);
      if (remote.metaEtag == null) return unknown;
      // A listing smaller than what this device holds is not trustworthy.
      if (remote.pageEtags.length < s.document.pages.length - missing.length) {
        return unknown;
      }
      final gone = {
        for (final fn in missing)
          if (!remote.pageEtags.containsKey(fn)) fn,
      };
      unawaited(CrashLogger.append(
        '[MissingPages] ${missing.length} without local data, '
        '${gone.length} absent on the server',
      ));
      if (gone.length < missing.length) unawaited(_pull.pullRemoteChanges());
      return (reachable: true, noServer: false, goneFromServer: gone);
    } catch (e) {
      unawaited(CrashLogger.append('[MissingPages] server check failed: $e'));
      return unknown;
    }
  }

  void deletePage(int index) => _pages.deletePage(index);

  // ── Clear page ──

  // ── Select all elements ──

  // ── Reset zoom ──

  /// [pan] moved so that the page stays on screen (see [settlePan]).
  @visibleForTesting
  static Offset settledPan(Size vp, Size page, double zoom, Offset pan,
      {double margin = 16}) {
    final fit = min(vp.width / page.width, vp.height / page.height);
    double axis(double view, double fitted, double p) {
      final size = fitted * zoom;
      final origin = (view - fitted) / 2 * zoom; // page edge at pan 0
      final edge = origin + p;
      final shown = min(edge + size, view) - max(edge, 0.0);
      if (shown >= min(size, view) / 4) return p;
      // A page that fills the width (within its margins) just centres.
      final bounded = size <= view + 0.5
          ? (view - size <= margin * 2 + 1
              ? (view - size) / 2
              : edge.clamp(0.0, view - size))
          : edge.clamp(view - size - margin, margin);
      return bounded - origin;
    }

    return Offset(
      axis(vp.width, page.width * fit, pan.dx),
      axis(vp.height, page.height * fit, pan.dy),
    );
  }

  /// Zoom that makes [page]'s width fill the viewport, with a small margin.
  /// Zoom 1 is the whole page in view, so this is above 1 only when the
  /// viewport is wider than the page's shape.
  static double fitWidthZoom(Size vp, Size page, {double margin = 16}) {
    if (page.width <= 0 || page.height <= 0 || vp.isEmpty) return 2.0;
    final fit = min(vp.width / page.width, vp.height / page.height);
    final target = (vp.width - margin * 2) / page.width;
    return (target / fit).clamp(0.3, 5.0).toDouble();
  }

  @override
  double defaultZoom([PageData? page]) =>
      state?.isScratch == true ? 2.0 : _zoomFor(page ?? state?.currentPage);

  /// True until the first layout, for a notebook opened before the viewport
  /// size was known: it then gets its width-fit zoom.
  bool _fitPending = false;

  /// Writes the open notebook to its loose store and returns true once the
  /// store holds it; false if the write failed. The upload runs on its own
  /// afterwards.
  Future<bool> saveLocally() async {
    if (state == null) return false;
    final ok = await _save.persistLocal();
    unawaited(save());
    return ok;
  }

  /// The last local write's error, or null once one succeeds.
  ValueNotifier<Object?> get localSaveError => _save.localSaveError;

  bool _preview = false;

  /// A notebook file opened from outside, shown read-only: nothing of it is
  /// written anywhere, synced, or merged into the library.
  bool get isPreview => _preview;

  /// Local edits are off (a notebook preview).
  bool get editBlocked => _preview;

  /// True while a pull, retry or commit-retry timer is armed.
  @visibleForTesting
  bool get hasSyncTimers => _sync.hasTimers;

  /// Whether the open notebook is one the user keeps off the remote.
  ///
  /// Cached per notebook: it is read on every save and every pull tick, and
  /// it only changes when the user flips it, which goes through
  /// [forgetLocalOnly].
  final Map<String, bool> _localOnlyCache = {};

  // ══════════════════════════════════════════════════════════════
  //  PULL TIMER — receive remote changes from other devices
  // ══════════════════════════════════════════════════════════════

  /// Random source for per-device pull-interval jitter.
  final _pullJitterRng = Random();

  @override
  void dispose() {
    _sync.pullLoopOn = false;
    _sync.pullTimer?.cancel();
    _sync.pullTimer = null;
    _sync.pendingMetaCommitTimer?.cancel();
    _sync.pendingMetaCommitTimer = null;
    _sync.remoteRetryTimer?.cancel();
    _sync.remoteRetryTimer = null;
    _eraser.discard();
    _disposed = true;
    _sync.forceReleaseLock(); // a save or pull waiting on it must not hang
    _toolPrefs.dispose();
    _thumbnails.dispose();
    _assets.dispose();
    _diskThumbs?.dispose();
    // Dispose the ValueNotifier instances so any still-subscribed listeners
    // (e.g. the sync pill widget) get cleaned up instead of leaking their
    // attached callbacks on hot-restart / provider container teardown.
    try {
      isPullingFromRemote.dispose();
    } catch (_) {}
    try {
      pullProgress.dispose();
    } catch (_) {}
    try {
      hasSyncFailure.dispose();
    } catch (_) {}
    try {
      pagesLoading.dispose();
    } catch (_) {}
    super.dispose();
  }

  /// After this many consecutive noop pulls the cap stretches to
  /// [_deepIdleMaxInterval], or [_deepIdleThriftyInterval] on metered
  /// data / battery saver. Local activity resets it ([_wakePullFromIdle]).

  /// Set to a "pan/zoom is happening RIGHT NOW" timestamp by the canvas
  /// screen on every pointer-move during pan/zoom. While this stamp is
  /// recent, [_schedulePullTick] skips the network call so the HEAD's
  /// response-handling microtask never lands mid-drag and never causes
  /// a frame-time spike. The stamp is bumped from setPanOffset and
  /// setZoom-and-pan paths, and naturally goes stale within ~150 ms of
  /// the last move event so polling resumes seamlessly when the user
  /// stops moving.
  DateTime _lastInteractAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _interactGuard = Duration(milliseconds: 150);
  bool get _isInteractingRecent =>
      DateTime.now().difference(_lastInteractAt) < _interactGuard;
  // _isSyncing tracked by _sync.lock mutex

  // ══════════════════════════════════════════════════════════════
  //  ACCEPT / DISMISS REMOTE CHANGES
  // ══════════════════════════════════════════════════════════════

  /// Track an asset as dirty when added/modified (e.g. image paste/add).
  @override
  void markAssetDirty(String assetKey) {
    _sync.dirtyAssetKeys.add(assetKey);
    _save.dirtyAssetKeys.add(assetKey);
  }

  static const int _encodeYieldBatch = 3;
}

/// Tiny record tying cached encoded bytes to the exact [PageData] instance
/// they were produced from. Identity check (`identical`) is enough because
/// [PageData] is a freezed/immutable model.
class _CachedPageJson {
  final PageData page;
  final Uint8List bytes;
  const _CachedPageJson(this.page, this.bytes);
}
