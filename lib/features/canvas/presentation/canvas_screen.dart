import 'dart:async';
import 'package:abelnotes/shared/utils/text_controller_scope.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/core/platform/device_class.dart';
import 'package:abelnotes/core/platform/touch_platform.dart';
import 'package:abelnotes/core/platform/io.dart' as io;
import 'package:abelnotes/features/canvas/presentation/notebook_preview.dart';
import 'package:abelnotes/core/platform/storage_health.dart'
    if (dart.library.js_interop) 'package:abelnotes/core/platform/storage_health_web.dart'
    show isOutOfSpace;
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/desktop_window.dart';
import 'package:abelnotes/core/services/ocr_service.dart';
import 'dart:math';
import 'package:abelnotes/ui/services/pick_files.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/core/providers/canvas/tool_prefs.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/utils/chapter_title.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart'
    show webdavServiceProvider, nextcloudShareServiceProvider;
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/presentation/pdf_sharpener.dart';
import 'package:abelnotes/core/providers/offline_providers.dart'
    show fileServiceProvider;
import 'package:abelnotes/core/providers/cross_notebook_clipboard_provider.dart';
import 'package:abelnotes/core/providers/pending_import_provider.dart';
import 'package:abelnotes/core/providers/preset_colors_provider.dart';
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/core/render/zoom_snapshot.dart';
import 'package:abelnotes/core/pdf/pdf_export.dart';
import 'package:abelnotes/features/canvas/presentation/pdf_text_selection.dart';
import 'package:abelnotes/features/search/notebook_find_bar.dart';
import 'package:abelnotes/features/search/region_route.dart' show RegionKind;
import 'package:abelnotes/core/providers/notebook_provider.dart'
    show syncServiceProvider;
import 'package:abelnotes/features/search/search_providers.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/features/canvas/presentation/remote_changes_banner.dart';
import 'package:abelnotes/features/canvas/presentation/conflict_resolution_screen.dart';
import 'package:abelnotes/features/canvas/presentation/symbol_library_panel.dart';
import 'package:abelnotes/features/canvas/presentation/math_editor_dialog.dart';
import 'package:abelnotes/features/latex/math_text.dart';
import 'package:abelnotes/features/canvas/presentation/text_editor_dialog.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:super_clipboard/super_clipboard.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/apple_pencil_channel.dart';
import 'package:abelnotes/core/services/oplus_pencil_channel.dart';
import 'package:abelnotes/core/services/pen_key_channel.dart';
import 'package:abelnotes/core/services/pen_input_channel.dart'
    if (dart.library.js_interop) 'package:abelnotes/core/services/pen_input_channel_web.dart';
import 'package:abelnotes/core/services/pen_monitor_service.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart' show StrokeOps;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/features/canvas/data/circuit_recognizer/image_circuit.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart';
import 'package:abelnotes/features/scan/presentation/scan_flow.dart';
import 'package:abelnotes/features/modules/module_registry.dart';
import 'package:abelnotes/features/modules/recognize_route.dart';
import 'package:abelnotes/features/modules/selection_action.dart';
import 'package:abelnotes/features/canvas/presentation/multi_finger_tap.dart';
import 'package:abelnotes/features/canvas/presentation/canvas_crop_dialog.dart';
import 'package:abelnotes/features/canvas/presentation/page_manager_sheet.dart';
import 'package:abelnotes/features/pages_tray/application/pages_tray_provider.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';
import 'package:abelnotes/ui/primitives/file_drop_zone.dart';
import 'package:abelnotes/ui/primitives/hw_segmented.dart';
import 'package:abelnotes/ui/primitives/page_size_picker.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:abelnotes/features/canvas/presentation/editor/back_to_content_pill.dart';
import 'package:abelnotes/features/canvas/presentation/editor/clipboard_flow.dart';
import 'package:abelnotes/features/canvas/presentation/editor/recognize_feedback.dart';
import 'package:abelnotes/features/canvas/presentation/editor/dock_controller.dart';
import 'package:abelnotes/features/canvas/presentation/editor/element_hit_test.dart';
import 'package:abelnotes/features/canvas/presentation/editor/element_handles.dart';
import 'package:abelnotes/features/canvas/presentation/editor/lasso_overlay.dart';
import 'package:abelnotes/features/canvas/presentation/editor/selection_action_bar.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_keyboard.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_pointer_controller.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_types.dart';
import 'package:abelnotes/features/canvas/presentation/editor/export_flow.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_widgets.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/canvas/presentation/editor/pdf_import_flow.dart';
import 'package:abelnotes/features/canvas/presentation/editor/find_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/pdf_selection_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/sync_banners.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_paint_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_pointer_surface.dart';
import 'package:abelnotes/features/canvas/presentation/editor/dark_page.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_banners.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_dock.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_page_strip.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_states.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_tool_panel.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_top_bar.dart';
import 'package:abelnotes/features/canvas/presentation/editor/pen_cursor_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/phone_quick_actions.dart';

part 'canvas_screen_parts/presentation.dart';
part 'canvas_screen_parts/pdf.dart';
part 'canvas_screen_parts/hints.dart';
part 'canvas_screen_parts/tools.dart';
part 'canvas_screen_parts/sync_ui.dart';
part 'canvas_screen_parts/find.dart';
part 'canvas_screen_parts/pages.dart';
part 'canvas_screen_parts/insert.dart';
part 'canvas_screen_parts/selection.dart';
part 'canvas_screen_parts/recognize.dart';
part 'canvas_screen_parts/menus.dart';

/// What the editor's route completes with when the user leaves: the save
/// still running. Wrapped so the route completes at the pop, not after it.
class EditorExit {
  const EditorExit(this.save);
  final Future<void> save;
}

/// Which view the editor shows: nothing to edit, a page still loading from
/// the local store (page residency), a missing page, or the page.
enum _EditorView { closed, noPage, loading, page }

class CanvasScreen extends ConsumerStatefulWidget {
  const CanvasScreen({super.key});

  @override
  ConsumerState<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends ConsumerState<CanvasScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  void _set(VoidCallback fn) => setState(fn);

  late final ClipboardFlow _clipboard = ClipboardFlow(
    context: context,
    ref: ref,
    insertImage: _insertImage,
    visibleCenterPagePos: _visibleCenterPagePos,
    mathPixelRatio: CanvasPaintLayer.mathPixelRatio,
  );

  late final EditorKeyboard _keyboard = EditorKeyboard(
    context: context,
    ref: ref,
    clipboard: _clipboard,
    findHasFocus: () => _findFocus.hasFocus,
    isFindOpen: () => _find.isOpen,
    openFind: _openFind,
    closeFind: _closeFind,
    save: _save,
    pickTool: _pickTool,
    showShortcutHelp: _showShortcutHelp,
    toast: _toast,
    isPresentationMode: () => _presentationMode,
    exitPresentationMode: _exitPresentationMode,
    isPopupOpen: () => _popupOpen || _pagePanelOpen.value,
    closePopup: _closePanels,
  );

  late final PdfImportFlow _pdfImport = PdfImportFlow(
    context: context,
    ref: ref,
    getSharpener: () => _pdfSharpener,
    reloadPdfSources: reloadPdfSources,
  );

  late final ExportFlow _export = ExportFlow(
    context: context,
    ref: ref,
    currentChapterLabel: _currentChapterLabel,
  );

  bool _isSaving = false;
  Future<void>? _saveInFlight;
  bool _closing = false;

  /// Set while a Back is leaving, and for good once it popped: a second
  /// Back would pop the library too (black screen).
  bool _leaving = false;
  bool _popped = false;

  /// One-shot latch for the auto-pop in [build]'s no-notebook fallback, so a
  /// second rebuild while the route is already animating out doesn't queue a
  /// second pop (which would take the library with it).
  bool _autoPopScheduled = false;

  /// File names the loading fallback already asked to load (page residency):
  /// one request per name, so rebuilds don't queue duplicates.
  final Set<String> _residencyLoadRequested = <String>{};

  /// Loads the page being shown. A copy that cannot be read after a few tries
  /// counts as missing: that view fetches it again from the server.
  Future<void> _loadCurrentPage(CanvasNotifier notifier, String fn) async {
    for (var i = 0; i < 3; i++) {
      if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      final page = await notifier.ensurePage(fn);
      if (!mounted) return;
      final s = ref.read(canvasProvider);
      if (page != null || s == null || s.currentPageFileName != fn) {
        _residencyLoadRequested.remove(fn);
        return;
      }
    }
    _residencyLoadRequested.remove(fn);
    notifier.forgetUnreadablePage(fn);
    setState(() {});
  }
  // Drag-left to create new page / drag-right to go to previous page
  final ValueNotifier<PageHint> _pageHint = ValueNotifier(PageHint.none);

  // ── New chrome state (warm-paper redesign) ─────────────────────
  /// The tool panel: shown or not, and where it was asked to open (see below).
  /// A notifier so opening it rebuilds only the panel.
  final ValueNotifier<({bool open, ({Offset tip, Rect area})? at})> _popup =
      ValueNotifier((open: false, at: null));
  bool get _popupOpen => _popup.value.open;

  /// The pages panel over the page chip.
  final ValueNotifier<bool> _pagePanelOpen = ValueNotifier(false);

  void _closePanels() {
    _closePopup();
    _pagePanelOpen.value = false;
  }

  void _closePopup() {
    if (_popup.value.open) _popup.value = (open: false, at: _popup.value.at);
  }

  /// Where the tool panel opens instead of beside the dock: next to the
  /// Pencil's tip after a squeeze, with the canvas area it must stay in,
  /// both in body-stack ([_stackKey]) coordinates. The dock clears it when
  /// it opens the panel itself.

  // On-device handwriting recognition. Resolves to a no-op impl off
  // iOS/macOS, so `_ocr.isSupported` gates the UI entry point.
  final OcrService _ocr = createOcrService();

  // ── Presentation mode ───────────────────────────────────────────
  // Fullscreen, chrome-free view for showing pages to an audience: top bar,
  // floating dock and page strip all hidden. Page navigation still works via
  // the existing arrow-key handling above (unaffected by this flag) and via
  // tap zones on the canvas (see [_buildPresentationTapZones]). The laser
  // tool never leaves a mark, so we switch to it on entry (if the user
  // hasn't already picked it) and restore whatever tool was active before.
  bool _presentationMode = false;
  Future<bool> _fullScreenBefore = Future.value(false);
  CanvasTool? _toolBeforePresentation;

  // ── Movable tool dock ──────────────────────────────────────────
  // Edge and alignment persist in AppSettings.toolDock; drag and fly state
  // live in the controller.
  final GlobalKey _stackKey = GlobalKey();
  late final DockController _dock = DockController(
    vsync: this,
    context: context,
    ref: ref,
    stackKey: _stackKey,
    isMounted: () => mounted,
    cancelLongPress: _ptr.cancelLongPressTimer,
    closePopup: _closePopup,
  );

  late final EditorPointerController _ptr = EditorPointerController(
    ref: ref,
    canvasStackKey: _canvasStackKey,
    zoomSnapshot: _zoomSnapshot,
    pdfTileVersion: _pdfTileVersion,
    isMounted: () => mounted,
    ensurePdfTextSel: _ensurePdfTextSel,
    handleTextTool: _handleTextTool,
    editMath: _editMath,
    pickAndInsertImage: _pickAndInsertImage,
    showContextMenu: _showContextMenu,
    checkPageDrag: _checkPageDrag,
    commitOrCancelPageDrag: _commitOrCancelPageDrag,
    clearPageHints: _clearPageHints,
    commitLassoTransform: _commitLassoTransform,
    tryOpenLinkAt: _tryOpenLinkAt,
    maybeHintMouseDraw: _maybeHintMouseDraw,
    hintFingerPan: _hintFingerPan,
    onStylusSwitch: _onStylusSwitch,
  );

  // Cached Listenable.merge for the CustomPaint.repaintNotifier — avoids
  // rebuilding the composite on every parent rebuild (each new merge re-
  // subscribes to both underlying notifiers, which is non-trivial work on
  // the hot draw path).
  // Web only: raster stand-in while zooming, repaints crisp once it settles.
  final ZoomSnapshot _zoomSnapshot = ZoomSnapshot();
  // ── Sharp zoom of imported PDF pages (see pdf_sharpener.dart) ──
  PdfSharpener? _pdfSharpener;
  final ValueNotifier<int> _pdfTileVersion = ValueNotifier(0);
  late final ViewportSettler _pdfSettler = ViewportSettler(_showPdfViewport);
  ProviderSubscription<Object?>? _pdfNotebookSub;
  ProviderSubscription<Object?>? _pdfViewportSub;
  // Kept so dispose can detach without ref, which may already be unusable.
  CanvasNotifier? _pdfListenNotifier;

  // ── Auto-save (debounced) ──
  //
  // We save after a short idle window (no new edits) so rapid strokes batch
  // into a single disk write. A second "max delay" timer guarantees we never
  // defer more than _autoSaveMaxDelay even if the user keeps drawing.
  //
  // Idle window tuned down from 4 s to 1.2 s so small-stroke edits reach
  // the server in ~2-3 s end-to-end on Tailscale instead of the old 6-8 s.
  // The hot-path save() is now non-blocking (remote delta fires first,
  // local ZIP rebuild runs in the background), so firing it more often
  // no longer pauses the UI.
  Timer? _autoSaveDebounce;
  Timer? _autoSaveMaxWait;
  bool _wasDirty = false;

  /// Saves in a row that left the notebook dirty, for the retry backoff.
  int _stuckSaves = 0;

  /// The notice shown while local writes fail, closed once one succeeds.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _localErrorBar;
  ValueNotifier<Object?>? _localErrorSource;
  static const _autoSaveIdle = Duration(milliseconds: 1200);
  static const _autoSaveMaxDelay = Duration(seconds: 15);

  // Key for the canvas Stack to convert coordinates properly
  final _canvasStackKey = GlobalKey();

  // ── PDF text selection ──
  // Selection controller for the current page's invisible PDF text layer.
  // Rebuilt whenever the page's layer identity changes; null when the page
  // has no extracted text. Lives in page-logical coords so zoom/pan don't
  // invalidate a selection.
  PdfTextSelectionController? _pdfTextSelController;
  ScaffoldMessengerState? _hintMessenger;
  PdfTextLayer? _pdfTextSelLayer;
  bool _mouseDrawHintShown = false;

  bool _stylusOnlyHintShown = false;

  /// A finger just tapped a tool in the dock: its next drag means to use it.
  bool _fingerPickedTool = false;

  // ── One-time Recognize hint (rules in RecognizeHintRule) ──
  int _sessionStrokes = 0;
  final Stopwatch _openWatch = Stopwatch()..start();
  Timer? _recognizeHintTimer;
  int _recognizeHintRetries = 0;
  ProviderSubscription<int>? _strokeSub;

  // ── Keyboard shortcuts ──
  final _focusNode = FocusNode();

  // ── Find in notebook ──
  final _find = NotebookFindController();
  final _findText = TextEditingController();
  final _findFocus = FocusNode();
  bool _pendingFindTaken = false;

  @override
  void initState() {
    super.initState();
    _mirrorSub = AppWindows.saved.listen(_onOtherWindowSaved);
    AppWindows.beforeClose = _saveForWindowClose;
    webTouchDevice.addListener(_onWebTouchDeviceChanged);
    PaintingBinding.instance.systemFonts.addListener(_onSystemFonts);
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter
        .addGlobalRoute(_ptr.onGlobalPointerEvent);
    _startAutoSave();
    _localErrorSource = ref.read(canvasProvider.notifier).localSaveError
      ..addListener(_onLocalSaveError);
    _watchForPendingImport();
    // Hook the Windows-side pen-button bridge. No-op on other
    // platforms. See PenInputChannel for why this exists.
    _watchForLassoCleared();
    _watchPdfSources();
    PenInputChannel.register(
      onBarrel: (down) => _ptr.onNativeBarrelChange(NativeBarrel.lower, down),
      onInverted: (down) => _ptr.onNativeBarrelChange(NativeBarrel.upper, down),
      onBarrelPen: _ptr.onBarrelPen,
    );
    OplusPencilChannel.register(_onOplusDoubleTap);
    PenKeyChannel.register(_onPenGesture);
    // iPad app only: the Apple Pencil's double-tap and squeeze.
    _watchToolChanges();
    ApplePencilChannel.register(
      onDoubleTap: _onPencilDoubleTap,
      onSqueeze: _runPencilAction,
    );
    // Linux-only: receive stylus pressure the GTK embedder drops. No-op
    // elsewhere. See LinuxPenPressure / _ptr.penPressure.
    LinuxPenPressure.register(onProximityOut: _ptr.clearPenHover);
    // Let the provider's save-prep pause while a stroke is mid-flight.
    // The ActiveStrokeNotifier is screen-local (it bypasses Riverpod for
    // perf), so the provider can't see pen-down state without this probe.
    // Cleared in dispose() before the notifier itself is disposed.
    ref.read(canvasProvider.notifier).strokeActiveProbe =
        () => _ptr.activeStroke.isActive;
    // A tray action can ask for this notebook's Pages: the library set the
    // request before opening us, or the tray pill sets it while we are open.
    _trayNavSub =
        ref.listenManual<TrayNavRequest?>(pagesTrayNavProvider, (_, next) {
      if (next != null) _onTrayNav(next);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final req = ref.read(pagesTrayNavProvider);
      if (req != null && mounted) _onTrayNav(req);
    });
    // The speed-width rule is app-wide (main sets it too): make sure it is in
    // place before the first page paints.
    CanvasRenderEngine.speedWidth = ref.read(appSettingsProvider).speedWidth;
    // A library search hit opened this notebook: show its words once the
    // notebook and its pages are there.
    _pendingFindSub = ref.listenManual<Object?>(
        pendingFindProvider, (_, __) => _takePendingFind());
    // The first edit of a session counts toward the library's backup nudge.
    _contentSub = ref.listenManual<int>(
        canvasProvider.select((s) => s?.undoStack.length ?? 0), (prev, next) {
      if (_sessionCounted || next <= (prev ?? 0)) return;
      _sessionCounted = true;
      ref.read(appSettingsProvider.notifier).noteContentSession();
    });
    _strokeSub = ref.listenManual<int>(
        canvasProvider.select((s) => s?.undoStack.length ?? 0), (prev, next) {
      if (next > (prev ?? 0)) _onContentGrew();
    });
    _pendingFindNotebookSub = ref.listenManual<String?>(
        canvasProvider.select((s) => s?.metadata.id),
        (_, __) => _takePendingFind());
    WidgetsBinding.instance.addPostFrameCallback((_) => _takePendingFind());
  }

  ProviderSubscription<int>? _contentSub;
  bool _sessionCounted = false;
  ProviderSubscription<Object?>? _pendingFindSub;
  ProviderSubscription<Object?>? _pendingFindNotebookSub;

  /// Applied once, on the first build that has a loaded notebook —
  /// `setTool` is a no-op while the canvas state is still null.
  bool _startupToolApplied = false;

  /// Two fingers tapping undo, three redo (Settings → Finger tap to undo).
  late final MultiFingerTapDetector _fingerTaps =
      MultiFingerTapDetector(onTap: _onFingerTap);

  /// What the last finger tap did, shown briefly at the top of the canvas so
  /// an undo nobody meant (a palm) doesn't go unnoticed.
  final ValueNotifier<EditorFlash> _tapFlash =
      ValueNotifier((icon: 'undo', label: '', visible: false));
  Timer? _tapFlashTimer;

  /// The tool before the latest tool change, and the latest one that wasn't
  /// an eraser: where the Pencil's double-tap goes back to.
  CanvasTool? _previousTool;
  CanvasTool? _lastNonEraserTool;

  /// The same on Hand, where the pen's tools alternate with panning.
  CanvasTool? _lastPenTool;
  CanvasTool? _previousPenTool;

  static bool _isEraser(CanvasTool t) =>
      t == CanvasTool.eraserStandard || t == CanvasTool.eraserStroke;

  /// Restore the previous tool when a barrel-driven lasso selection
  /// is cleared. The barrel-release path intentionally keeps the user
  /// in lasso mode while `lassoSelection != null` so the marquee is
  /// interactive (drag / scale / duplicate). When the user finally
  /// deselects — by tapping outside the marquee, by `clearSelection`,
  /// by undo, by any path that nulls `lassoSelection` — we want the
  /// tool to fall back to whatever they were using before the barrel
  /// press (typically the pen), instead of leaving them stuck in lasso.
  ///
  /// The guard `_ptr.activeNativeBarrel == null` ensures we only fire in
  /// the "post-release, selection visible" state: a barrel still held
  /// means the user is mid-gesture and the normal release path will
  /// own the restoration when they let go.
  // Manual provider subscriptions created in initState. listenManual does
  // NOT auto-dispose with the widget (unlike ref.listen in build), so we
  // hold the handles and close them in dispose() — otherwise each opened
  // notebook leaks three permanent listeners.
  ProviderSubscription<Object?>? _lassoClearedSub;
  ProviderSubscription<Object?>? _pendingImportSub;
  ProviderSubscription<Object?>? _autoSaveSub;
  ProviderSubscription<Object?>? _toolChangeSub;
  ProviderSubscription<Object?>? _trayNavSub;

  StreamSubscription<String>? _mirrorSub;
  Timer? _mirrorReload;

  @override
  void dispose() {
    _mirrorSub?.cancel();
    if (AppWindows.beforeClose == _saveForWindowClose) {
      AppWindows.beforeClose = null;
    }
    _mirrorReload?.cancel();
    _zoomSnapshot.dispose();
    _tapFlashTimer?.cancel();
    _tapFlash.dispose();
    webTouchDevice.removeListener(_onWebTouchDeviceChanged);
    PaintingBinding.instance.systemFonts.removeListener(_onSystemFonts);
    _dock.dispose();
    _pageHint.dispose();
    _popup.dispose();
    _pagePanelOpen.dispose();
    _hintMessenger?.hideCurrentSnackBar();
    WidgetsBinding.instance.removeObserver(this);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _ptr.onGlobalPointerEvent,
    );
    PenInputChannel.unregister();
    OplusPencilChannel.unregister(_onOplusDoubleTap);
    PenKeyChannel.unregister(_onPenGesture);
    ApplePencilChannel.unregister(_onPencilDoubleTap);
    LinuxPenPressure.unregister();
    // Flush a pending deferred stylus commit so a partial stroke isn't lost on close.
    _ptr.flushOnDispose();
    // Detach the probe BEFORE disposing the notifier it closes over —
    // an in-flight save polls it from the provider side.
    try {
      ref.read(canvasProvider.notifier).strokeActiveProbe = null;
    } catch (_) {}
    _ptr.dispose();
    _autoSaveDebounce?.cancel();
    _autoSaveMaxWait?.cancel();
    _localErrorSource?.removeListener(_onLocalSaveError);
    // Close the manual provider subscriptions opened in initState.
    _lassoClearedSub?.close();
    _pdfNotebookSub?.close();
    _pdfViewportSub?.close();
    final pdfNotifier = _pdfListenNotifier;
    if (pdfNotifier != null) {
      try {
        pdfNotifier.imageCacheVersion.removeListener(_pdfSettler.poke);
        pdfNotifier.pdfSourcesVersion.removeListener(reloadPdfSources);
      } catch (_) {}
    }
    _pdfSettler.dispose();
    _pdfSharpener?.dispose();
    _pdfTileVersion.dispose();
    _pendingImportSub?.close();
    _autoSaveSub?.close();
    _toolChangeSub?.close();
    _trayNavSub?.close();
    _pendingFindSub?.close();
    _pendingFindNotebookSub?.close();
    _contentSub?.close();
    _strokeSub?.close();
    _recognizeHintTimer?.cancel();
    _fingerTaps.dispose();
    _recognizing.dispose();
    _ocr.dispose();
    _focusNode.dispose();
    try {
      _findWaitsOn?.removeListener(_onPagesLoadedForFind);
      _findIndexRevision?.removeListener(_onFindIndexChanged);
    } catch (_) {}
    _find.dispose();
    _findText.dispose();
    _findFocus.dispose();
    _pdfTextSelController?.dispose();
    // Bring the status and navigation bars back (edgeToEdge alone left them hidden).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values);
    // Deliberately NOT calling DesktopWindow.setFullScreen(false) here: by
    // the time dispose() runs the native GTK window may already be
    // mid-teardown (e.g. closing the app while presenting). The PopScope
    // handler exits presentation mode (and un-fullscreens) first, while the
    // window is still fully alive, so normal navigation never reaches this
    // dispose still fullscreen. If the whole app is quitting, GTK tears the
    // window down regardless of its fullscreen flag — nothing to fix here.
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _zoomSnapshot.clear();
    if (state == AppLifecycleState.resumed) _zoomSnapshot.refresh();
    // `inactive` fires VERY frequently on desktop (every window focus change,
    // dock click, alt-tab). Treating it like a pause killed the pull timer
    // for the entire duration the user was looking at another window and
    // never restarted it — strokes from the iPad became invisible on PC
    // until the user re-opened the notebook. Only treat `paused` and
    // `detached` as real teardown triggers; flush nothing on `inactive`.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      // App is being backgrounded / screen locked / process about to die.
      // Skip if we're already tearing down (via _onWillPop → closeNotebook)
      // to avoid two concurrent save paths fighting over the .abelnote.
      if (_closing) return;

      // Commit any stroke still inside the 50 ms pen-up defer window FIRST.
      // commitAndEndStroke mutates provider state synchronously, so after
      // this the stroke is in `state` and `isDirty` is true. Without it, a
      // stroke finished microseconds before the app was backgrounded never
      // reached state → isDirty was false → the save below skipped it and
      // the last stroke was lost on a screen-lock/app-switch right after
      // lifting the pen.
      _ptr.flushDeferredCommit();
      _bakeSelection();

      // Disk first and unconditionally: a save already running may be
      // waiting on the network, and the OS can kill us any moment now.
      unawaited(ref.read(canvasProvider.notifier).persistLocalNow());
      final canvas = ref.read(canvasProvider);
      if (canvas != null && canvas.isDirty && !_isSaving) {
        _save(silent: true);
      }

      // Flush any in-flight pull-save / remote-sync (and the save just
      // queued above) so pages downloaded by the pull timer — and the last
      // stroke — actually land on disk before the OS kills us. Without this,
      // closing right after a pull lost the downloaded pages ("chiudo riapro
      // e la sync ricomincia").
      unawaited(ref.read(canvasProvider.notifier).flushPendingWork(
          compact: true, compactFrom: StrokeOps.pauseCompactFrom));

      // Detached = Flutter engine is shutting down. Release GPU textures
      // NOW so the Linux desktop build doesn't segfault at exit while
      // native ui.Image handles are still in the imageCache.
      if (state == AppLifecycleState.detached) {
        try {
          ref.read(canvasProvider.notifier).releaseImageCache();
        } catch (_) {}
      }
      return;
    }

    // Resume: if we're back in the foreground and a notebook is open but
    // the pull timer got killed by a previous teardown, restart it so
    // cross-device updates arrive promptly again. Also wake up the
    // WebDAV client — iOS backgrounds stranded NSURLSession handles after
    // a screen lock or app-switch and subsequent calls return null even
    // though the network itself is healthy.
    if (state == AppLifecycleState.resumed) {
      if (_closing) return;
      try {
        ref.read(webdavServiceProvider)?.wakeUp();
      } catch (_) {}
      final canvas = ref.read(canvasProvider);
      if (canvas != null) {
        ref.read(canvasProvider.notifier).restartPullTimerIfNeeded();
      }
    }
  }

  // ── Find in notebook ──

  /// Top of the find bar in canvas coordinates (below a top-edge dock).
  /// Below a dock parked on the top edge.
  double get _findBarTop =>
      ref.read(appSettingsProvider).toolDock.edge == 'top' ? 76 : 12;
  static const double _findBarHeight = 48;

  ValueNotifier<int>? _findIndexRevision;

  ValueNotifier<bool>? _findWaitsOn;

  // ── Coordinate conversion ──

  /// Matches http(s):// URLs and bare www. links inside text content.
  static final RegExp _urlPattern = RegExp(
    r'((https?://)|(www\.))[^\s]+',
    caseSensitive: false,
  );

  Locale? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Typed text follows the app locale (Japanese forms): redraw on a switch.
    final locale = Localizations.localeOf(context);
    if (_locale != null && locale != _locale) CanvasRenderEngine.fontsChanged();
    _locale = locale;
  }

  bool get _isMobilePlatform => isTouchPlatform;

  // ── BUILD ──

  @override
  Widget build(BuildContext context) {
    // Only which view to show is watched here; each part of the chrome and the
    // page watches its own fields, so a tool change or a stroke skips this.
    final view = ref.watch(canvasProvider.select((s) {
      if (s == null) return _EditorView.closed;
      if (s.currentPage != null) return _EditorView.page;
      // Page residency: a page that left memory but is known to exist is
      // loading, never missing.
      if (s.document.pages.isNotEmpty &&
          ref.read(canvasProvider.notifier).hasPage(s.currentPageFileName)) {
        return _EditorView.loading;
      }
      return _EditorView.noPage;
    }));
    // After the select-based subscription decides we should rebuild,
    // pull the full state synchronously for the build body's many
    // canvasState.X reads. ref.read does NOT subscribe.
    final canvasState = ref.read(canvasProvider);
    if (canvasState != null && !_startupToolApplied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyStartupTool();
      });
    }

    // Auto-open conflict resolution when conflicts detected
    ref.listen<int>(
      canvasProvider.select((s) => s?.pendingConflicts.length ?? 0),
      (prev, next) {
        if (next > 0 && (prev == null || prev == 0)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConflictResolutionScreen(),
                ),
              );
            }
          });
        }
      },
    );

    // Page residency: the residency tick drops pages while find is open;
    // a new pages map refreshes the find stubs (cheap: cached in the
    // notifier).
    ref.listen<CanvasState?>(canvasProvider, (prev, next) {
      if (_find.isOpen && !identical(next?.pages, prev?.pages)) {
        _refreshFindStubs();
      }
    });

    // Any internal copy/cut (keyboard, context menu, floating bar, single
    // element) OR a cross-notebook clipboard arriving on notebook-open sets
    // `clipboard`. Snapshot the system clipboard's image/text identity as
    // "seen" so a following Ctrl+V / right-click paste prefers THIS fresh
    // in-app copy instead of resurrecting a stale leftover image/text that
    // still sits on the OS clipboard. Previously only the two Ctrl+C branches
    // did this, so cut and every non-keyboard copy pasted old content.
    ref.listen(
      canvasProvider.select((s) => s?.clipboard),
      (prev, next) {
        if (next != null && !identical(prev, next)) {
          unawaited(_clipboard.markSystemImageSeen());
        }
      },
    );

    if (canvasState == null) {
      // A null canvasProvider means the notebook is closed, so this editor has
      // nothing left to edit: leave rather than sit here. `_closing` is the
      // crucial exclusion: on the ordinary way out, _onWillPop has ALREADY
      // popped this route and closeNotebook() nulls the state a moment later,
      // so these frames are the exit animation. Popping again would take the
      // library down with us.
      if (!_closing && !_autoPopScheduled) {
        _autoPopScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // Second belt: only the route the user is actually looking at may
          // pop itself. A route already mid-pop is no longer `isCurrent`.
          if (ModalRoute.of(context)?.isCurrent != true) return;
          final navigator = Navigator.of(context);
          if (navigator.canPop()) navigator.pop();
        });
      }
      return NoNotebookView(closing: _closing);
    }
    final currentPage = canvasState.currentPage;
    if (currentPage == null) {
      if (view == _EditorView.loading) {
        // Page residency: the current page left memory and is loading from
        // the local store. Ask for it once (post-frame, so the frame that
        // shows the spinner is not blocked), then a neutral spinner — never
        // the "missing page" recovery screen.
        final fn = canvasState.currentPageFileName;
        final notifier = ref.read(canvasProvider.notifier);
        if (_residencyLoadRequested.add(fn)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_loadCurrentPage(notifier, fn));
          });
        }
        return Scaffold(
          backgroundColor: HwThemeScope.of(context).paper0,
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return MissingPageState(onBack: () => _onWillPop());
    }

    final palette = HwThemeScope.of(context);
    final notifier = ref.read(canvasProvider.notifier);
    final toolDock = ref.watch(appSettingsProvider.select((s) => s.toolDock));
    final barFits = DockController.barFits(context);
    final phone = isPhoneLayout(context);
    // No page bar under the page any more: the dock sits near the edge.
    _dock.bottomInset = DockController.handleInset;
    final dockPosition = toolDock.edge == 'bar'
        ? (barFits ? DockPosition.bar : DockPosition.top)
        : DockController.edgePosition(toolDock.edge);
    final dockInBar = dockPosition == DockPosition.bar;
    // The page chip shares the bottom edge with the dock: above it where the
    // dock could reach the left corner (phone width, or docked to the left).
    final chipOverDock = dockPosition == DockPosition.bottom &&
        (phone || MediaQuery.sizeOf(context).width < 600 || toolDock.align < 0.3);
    final chipBottom = chipOverDock
        ? DockController.handleInset + 62
        : DockController.handleInset + 6;
    // Notices sit above whatever is docked at the bottom edge.
    final noticeBottom = _presentationMode
        ? 0.0
        : phone || chipOverDock
            ? chipBottom + 46
            : dockPosition == DockPosition.bottom
                ? DockController.handleInset + 62
                : 0.0;

    _pageBottomReserve = phone ? noticeBottom : 0;
    final safe = MediaQuery.paddingOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // Exit presentation (and its OS-level fullscreen) first, while the
        // window is still fully alive, not mid-teardown; a second back action
        // actually leaves once we're back to windowed.
        if (_presentationMode) {
          _exitPresentationMode();
          return;
        }
        // An open panel takes the first Back, as a sheet would.
        if (_popupOpen || _pagePanelOpen.value) {
          _closePanels();
          return;
        }
        final navigator = Navigator.of(context);
        final shouldPop = await _onWillPop();
        if (shouldPop && mounted) navigator.pop();
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _keyboard.handle,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemBarsFor(palette, bottom: palette.paper0),
          child: Scaffold(
            backgroundColor: palette.paper1,
            // An empty bar the body runs under: it only lifts the snackbars.
            extendBody: true,
            bottomNavigationBar:
                IgnorePointer(child: SizedBox(height: noticeBottom + safe.bottom)),
            // System bars stay visible while writing (immersive only when
            // presenting): their strips take the top bar's paper.
            body: ColoredBox(
              color: palette.paper0,
              // SafeArea by hand: it would count the empty bar above as unsafe.
              child: Padding(
                padding: safe,
                child: Builder(builder: (context) => MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  removeTop: true,
                  removeRight: true,
                  removeBottom: true,
                child: LayoutBuilder(builder: (context, constraints) {
                  _onBodyLayout(constraints.biggest);
                  EditorDock buildDock(Key? key, DockPosition position) =>
                      EditorDock(
                        key: key,
                        position: position,
                        dock: _dock,
                        ptr: _ptr,
                        onToolChanged: _onDockToolChanged,
                        onActiveTap: _onDockActiveTap,
                        onQuickPenTap: _applyQuickPen,
                        onQuickPenSecondary: _showQuickPenMenu,
                      );
                  final dockWidget = buildDock(_dock.key, dockPosition);
                  // While dragged out of the bar, the real dock stays mounted there
                  // (it owns the drag gesture) and this copy follows the pointer.
                  final dockGhost = dockInBar
                      ? IgnorePointer(
                          child: buildDock(null, DockPosition.floating))
                      : null;
                  return Stack(
                    key: _stackKey,
                    children: [
                      Column(
                        children: [
                          if (!_presentationMode)
                            EditorTopBar(
                              center: dockInBar && !notifier.editBlocked
                                  ? ValueListenableBuilder<bool>(
                                      valueListenable: _dock.dragging,
                                      child: dockWidget,
                                      builder: (_, dragging, dock) => Opacity(
                                          opacity: dragging ? 0 : 1,
                                          child: dock),
                                    )
                                  : null,
                              isMobilePlatform: _isMobilePlatform,
                              onBack: () => _onWillPop(),
                              onPagesTap: () => _showPageManager(_live),
                              onImportFileTap: () => _pickAndInsertImage(
                                  _visibleCenterPagePos(_live)),
                              onMoreTap: () => _showMoreSheet(_live),
                              onInsertTap: () => _showInsertSheet(_live),
                              onFindTap: _openFind,
                              onPickTool: _pickTool,
                            ),
                          if (notifier.isPreview)
                            NotebookPreviewBar(onChoice: _leavePreview),
                          Expanded(
                            child: Row(children: [
                              if (!_presentationMode)
                                EditorPageRail(
                                  find: _find,
                                  chapterLabel: _currentChapterLabel,
                                  chapterShortLabel: _currentChapterTitle,
                                  onChapterTap: _showChapterMenu,
                                  onPageSecondary: _showPageStripContextMenu,
                                  onAllPagesTap: () => _showPageManager(_live),
                                  palmActive: () => _ptr.penRecentlyActive,
                                ),
                              Expanded(
                                // Any touch on the page (tap or stroke) closes the tool
                                // popup so it never covers what the user is writing.
                                child: Listener(
                                  behavior: HitTestBehavior.translucent,
                                  onPointerDown: (_) {
                                    _closePopup();
                                  },
                                  child: _buildCanvas(canvasState, currentPage),
                                ),
                              ),
                            ]),
                          ),
                        ],
                      ),
                      // Movable tool dock: while dragging it follows the finger at a
                      // free offset, otherwise it sits docked against its persisted
                      // edge. Hidden in presentation mode.
                      if (_presentationMode || notifier.editBlocked)
                        const SizedBox.shrink()
                      else
                        ValueListenableBuilder<Offset?>(
                          valueListenable: _dock.drag,
                          child: dockWidget,
                          builder: (_, drag, dock) => drag != null
                              ? Positioned(
                                  left: drag.dx,
                                  top: drag.dy,
                                  child: _dock
                                      .boundedWhileDragging(dockGhost ?? dock!))
                              : dockInBar
                                  // Lives in the top bar (its `center`).
                                  ? const SizedBox.shrink()
                                  : _dock.dockedPositioned(
                                      dockPosition, toolDock.align, dock!),
                        ),
                      if (!_presentationMode)
                        Positioned.fill(
                          child: EditorPageChip(
                            find: _find,
                            chapterLabel: _currentChapterLabel,
                            chapterShortLabel: _currentChapterTitle,
                            onChapterTap: _showChapterMenu,
                            onPageSecondary: _showPageStripContextMenu,
                            onAllPagesTap: () => _showPageManager(_live),
                            palmActive: () => _ptr.penRecentlyActive,
                            bottom: chipBottom,
                            panelOpen: _pagePanelOpen,
                          ),
                        ),
                      if (_presentationMode)
                        PresentationOverlay(onExit: _exitPresentationMode),
                      if (!_presentationMode && !notifier.editBlocked)
                        EditorToolPanel(
                          dock: _dock,
                          dockPosition: dockPosition,
                          align: toolDock.align,
                          area: _dock.area,
                          popup: _popup,
                          onClose: _closePopup,
                        ),
                      const RemoteChangesBanner(),
                      BackToContentPill(bottom: noticeBottom),
                      PullProgressPill(
                        isPulling: notifier.isPullingFromRemote,
                        progress: notifier.pullProgress,
                      ),
                      PagesLoadingBar(loading: notifier.pagesLoading),
                    ],
                  );
                }),
                )),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The page area got its size: the pointer pipeline and the notebook (which
  /// centres and refits the page) take it from here.
  void _onCanvasLayout(Size size) {
    _ptr.lastCanvasSize = size;
    ref.read(canvasProvider.notifier)
        .setViewportSize(size, bottomReserve: _pageBottomReserve);
  }

  /// The editor area, for the dock's edge-snap zones and drag clamping.
  void _onBodyLayout(Size size) => _dock.area = size;

  /// The live state; the editor only builds with a notebook open.
  CanvasState get _live => ref.read(canvasProvider)!;

  /// Height at the bottom that the dock and the page chip cover on a phone;
  /// a page shorter than the screen is centred above it.
  double _pageBottomReserve = 0;

  Widget _buildCanvas(CanvasState canvasState, PageData currentPage) {
    final darkPage = ref.watch(appSettingsProvider.select((s) => s.darkPage));
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
        _onCanvasLayout(canvasSize);

        return FileDropZone(
          hint: AppLocalizations.of(context).csDropHint,
          onDrop: _onFilesDropped,
          child: CanvasCursorRegion(
            hoverCursor: _ptr.mouseHoverCursor,
            onExit: _ptr.clearPenHover,
            child: Stack(
              key: _canvasStackKey,
              // The canvas area, always: never sized by an overlay child.
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: CanvasPointerSurface(
                    ptr: _ptr,
                    fingerTaps: _fingerTaps,
                    showContextMenu: _showContextMenu,
                    ensurePdfTextSel: _ensurePdfTextSel,
                    canvasSize: canvasSize,
                    fallback: canvasState,
                    child: DarkPage(
                      on: darkPage,
                      desk: true,
                      child: CanvasPaintLayer(
                        ptr: _ptr,
                        zoomSnapshot: _zoomSnapshot,
                        pdfSharpener: () => _pdfSharpener,
                        pdfTileVersion: _pdfTileVersion,
                        canvasSize: canvasSize,
                        fallback: canvasState,
                        fallbackPage: currentPage,
                      ),
                    ),
                  ),
                ),
                PenCursorLayer(ptr: _ptr, canvasSize: canvasSize),
                // Handles of the selected element and of the lasso selection.
                Positioned.fill(
                  child: ElementHandles(
                    fallback: canvasState,
                    canvasSize: canvasSize,
                    transform: _ptr.elementTransform,
                    onCrop: _showCropDialog,
                    onEditComment: _showCommentDialog,
                    onEditMath: _editMath,
                    onCopyMath: _copyMath,
                    onTidyCircuit: _tidyImageCircuit,
                    onConvertToInk: _convertImageToInk,
                    copyImageToSystemClipboard:
                        _clipboard.copyImageElementToSystemClipboard,
                    toast: _toast,
                  ),
                ),
                Positioned.fill(
                  child: LassoOverlay(
                    fallback: canvasState,
                    canvasSize: canvasSize,
                    transform: _ptr.lassoTransform,
                    canvasStackKey: _canvasStackKey,
                    onCommit: _commitLassoTransform,
                    actionBar: (live) => SelectionActionBar(
                      state: live,
                      canvasSize: canvasSize,
                      transform: _ptr.lassoTransform,
                      dockRect: _dockRectInCanvas,
                      copyImageToSystemClipboard:
                          _clipboard.copyImageElementToSystemClipboard,
                      paste: () => _clipboard.pasteFromClipboard(),
                      toast: _toast,
                      strokeWidthOf: _selectionCurrentWidth,
                      onColor: _showSelectionColorPicker,
                      onWidth: _showSelectionWidthPicker,
                      onMore: _showSelectionMoreMenu,
                      onRecognize: _recognizeSelection,
                      recognizing: _recognizing,
                    ),
                  ),
                ),
                PdfSelectionOverlay(
                  selectionFor: _ensurePdfTextSel,
                  fallback: canvasState,
                  canvasSize: canvasSize,
                  onCopy: _copyPdfTextToClipboard,
                ),
                // Find in notebook: match highlights, then the bar over them.
                Positioned.fill(
                  child: FindHighlightsLayer(
                    find: _find,
                    fallback: canvasState,
                    canvasSize: canvasSize,
                  ),
                ),
                FindBarOverlay(
                  find: _find,
                  text: _findText,
                  focus: _findFocus,
                  canvasSize: canvasSize,
                  top: _findBarTop,
                  onChanged: _onFindChanged,
                  onNext: () => _findStep(1),
                  onPrevious: () => _findStep(-1),
                  onClose: _closeFind,
                  // Back to the page: keys are shortcuts again and the
                  // on-screen keyboard goes away; the bar stays.
                  onTapOutside: () {
                    if (_findFocus.hasFocus) _focusNode.requestFocus();
                  },
                ),
                const ShapeRecognizedBanner(),
                TapFlashPill(flash: _tapFlash),
                const PendingSymbolHint(),
                const PendingPasteHint(),
                PageDragHint(hint: _pageHint),
              ],
            ),
          ),
        );
      },
    );
  }

  static bool _isRecognizer(SelectionAction a) => isRecognizerAction(a);

  /// Recognize is running: the selection bar's button spins meanwhile.
  final ValueNotifier<bool> _recognizing = ValueNotifier(false);

  /// The busy line of a running recognizer, until [_endBusy] or a toast.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _busySnack;

  /// What goes onto the page. The long-press menu and the phone's Insert
  /// sheet both list these, so the two never drift apart.
  List<({String id, IconData icon, String label, String? keys})> _insertEntries(
      CanvasState state) {
    if (ref.read(canvasProvider.notifier).editBlocked) return const [];
    final l10n = AppLocalizations.of(context);
    return [
      (
        id: 'paste',
        icon: Icons.paste_rounded,
        label: l10n.csPaste,
        keys: 'Ctrl+V'
      ),
      // One picker for images AND PDFs.
      (
        id: 'insert_file',
        icon: Icons.attach_file_rounded,
        label: l10n.csImportFile,
        keys: null
      ),
      (
        id: 'insert_scan',
        icon: Icons.document_scanner_outlined,
        label: l10n.scanNotes,
        keys: null
      ),
      (
        id: 'insert_text',
        icon: Icons.text_fields_rounded,
        label: l10n.csInsertText,
        keys: null
      ),
      (
        id: 'symbols',
        icon: Icons.star_rounded,
        label: state.symbols.isEmpty
            ? l10n.chromeSymbols
            : l10n.csInsertSymbolCount(state.symbols.length),
        keys: null,
      ),
    ];
  }

}
