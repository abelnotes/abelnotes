// The editor's pointer pipeline: pen, touch and mouse down/move/up/cancel,
// palm rejection, barrel buttons, long press, pinch and the live gesture
// notifiers the painter listens to. The screen forwards its Listener here.

import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/core/platform/device_class.dart';
import 'package:abelnotes/core/platform/io.dart' as io;
import 'package:abelnotes/core/platform/touch_platform.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/pen_input_channel.dart'
    if (dart.library.js_interop) 'package:abelnotes/core/services/pen_input_channel_web.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/features/canvas/presentation/canvas_painter_notifiers.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_types.dart';
import 'package:abelnotes/features/canvas/presentation/editor/element_hit_test.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/canvas/presentation/pdf_text_selection.dart';
import 'package:abelnotes/features/canvas/presentation/pen_contact.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

part 'editor_pointer_controller_parts/pen_input.dart';
part 'editor_pointer_controller_parts/barrel.dart';
part 'editor_pointer_controller_parts/gestures.dart';
part 'editor_pointer_controller_parts/pointer_down.dart';
part 'editor_pointer_controller_parts/pointer_move_up.dart';

class EditorPointerController {
  EditorPointerController({
    required this.ref,
    required this.canvasStackKey,
    required this.zoomSnapshot,
    required this.pdfTileVersion,
    required this.isMounted,
    required this.ensurePdfTextSel,
    required this.handleTextTool,
    required this.editMath,
    required this.pickAndInsertImage,
    required this.showContextMenu,
    required this.checkPageDrag,
    required this.commitOrCancelPageDrag,
    required this.clearPageHints,
    required this.commitLassoTransform,
    required this.tryOpenLinkAt,
    required this.maybeHintMouseDraw,
    required this.hintFingerPan,
    this.onStylusSwitch,
  });

  final WidgetRef ref;
  /// Key of the canvas stack, the pointer events' coordinate space.
  final GlobalKey canvasStackKey;
  final Listenable zoomSnapshot;
  final Listenable pdfTileVersion;
  final bool Function() isMounted;
  final PdfTextSelectionController? Function(CanvasState state) ensurePdfTextSel;
  final void Function(Offset localPos, CanvasState state, Size canvasSize) handleTextTool;
  final void Function(MathElement element) editMath;
  final void Function(Offset pagePos) pickAndInsertImage;
  final void Function(Offset globalPos, Offset localPos, CanvasState state, Size canvasSize)
      showContextMenu;
  final void Function(CanvasState state, Size canvasSize, {Offset? panOverride}) checkPageDrag;
  final void Function(CanvasState state, Size canvasSize) commitOrCancelPageDrag;
  final void Function() clearPageHints;
  final void Function() commitLassoTransform;
  final bool Function(CanvasState state, Offset pagePos) tryOpenLinkAt;
  final void Function(List<Offset> marquee) maybeHintMouseDraw;

  /// A finger dragged the page, in the Hand tool or with "stylus only" on
  /// (once per drag).
  final VoidCallback hintFingerPan;

  /// The first stylus flipped fingers from drawing to moving the page.
  final VoidCallback? onStylusSwitch;

  /// Flushes the deferred stylus commit as the editor closes, so a partial
  /// stroke is not lost. Clearing the notifiers happens in [dispose].
  void flushOnDispose() {
    deferredCommitTimer?.cancel();
    deferredCommitTimer = null;
    if (deferredCommitPoints != null) {
      try {
        ref.read(canvasProvider.notifier).commitAndEndStroke(deferredCommitPoints!);
      } catch (_) {
        // Provider may already be disposed; swallow.
      }
      deferredCommitPoints = null;
      deferredCommitAt = null;
      deferredCommitLastScreenPos = null;
    }
  }

  void dispose() {
    activeStroke.dispose();
    lassoPath.dispose();
    lassoTransform.dispose();
    elementTransform.dispose();
    laserStroke.dispose();
    holdRecognizeTimer?.cancel();
    longPressTimer?.cancel();
    mouseHoverCursor.dispose();
    mouseSeen.dispose();
    webPenHoverTimer?.cancel();
    penHoverPos.dispose();
  }

  bool _isTouchPanning = false;

  // Pinch-to-zoom state
  int _activePointers = 0;
  double _baseZoom = 1.0;
  Offset _lastFocalPoint = Offset.zero;

  /// Set while [_lastFocalPoint] holds a pinch's focal point — the midpoint
  /// between two fingers — instead of a single pointer's position. The
  /// single-pointer pan paths must re-anchor before using it as their origin.
  bool _panAnchorFromPinch = false;

  // Lasso drag
  bool _isDraggingSelection = false;
  Offset _lastLassoDragPos = Offset.zero;

  // Hold-to-recognize shape (GoodNotes style)
  Timer? holdRecognizeTimer;
  bool _shapeRecognizedDuringHold = false;
  Offset _lastHoldCheckPos = Offset.zero;

  // Stylus barrel button — OneNote-style temporary tool override.
  // Two buttons supported (Wacom EMR / Surface / Galaxy stylus all
  // report the same Flutter button bits):
  //   - kTertiaryButton (0x04, upper barrel) → temporary eraser
  //   - kSecondaryButton (0x02, lower barrel) → temporary lasso
  // Whatever the user was using before the hold is restored on
  // pointer-up / pointer-cancel.
  bool barrelButtonOverride = false;
  CanvasTool? barrelButtonPreviousTool;

  // Override armed but the tip isn't touching: GTK reports a barrel press
  // made while hovering as the pointer-down, before any contact.
  bool _barrelAwaitingContact = false;

  // Hovering pen's tool hint (eraser radius / lasso badge), canvas-local;
  // kept out of CanvasState so autosave/sync don't read it as an erase.
  int? _penHoverPointer;
  final ValueNotifier<Offset?> penHoverPos = ValueNotifier<Offset?>(null);

  // Web: touch-screen pens send a stray hover sample where they lift and
  // never leave, which pinned the hover badge there. See updatePenHover.
  Timer? webPenHoverTimer;
  DateTime? _webPenUpAt;
  PenHoverHint penHoverHint = PenHoverHint.eraser;

  // Hint comes from a held barrel, not the dock tool.
  bool penHoverBarrel = false;
  CanvasTool? penHoverButtonTool;

  // GTK and browsers send a side-button press while hovering as a down.
  static final bool _downMayPrecedeContact = kIsWeb || io.Platform.isLinux;

  // Long-press context menu for touch
  Timer? longPressTimer;
  Offset _longPressGlobalPos = Offset.zero;
  bool _longPressFired = false;

  // Track last stroke activity to suppress long-press menu while drawing
  /// Last pen contact or hover: a finger landing soon after is a palm.
  DateTime _lastPenActivity = DateTime(0);

  // Track whether the stylus is physically touching the screen right now
  bool stylusDown = false;

  // ── Stroke break debug ──
  // Records when the previous stroke finalized (commit / end / cancel).
  // On next stylus DOWN, gap < 200 ms is flagged as a likely break event
  // so the iPad-side log can pinpoint who is tearing strokes mid-pen-down.
  // Helper [_strokeDbg] writes a tagged line to CrashLogger; only DOWN /
  // UP / CANCEL are logged (not MOVE) to keep the log readable.
  DateTime? _strokeEndedAt;
  String _lastStrokeEndReason = 'never';

  // ── Deferred stylus commit (iPad spurious Up→Down protection) ──
  // On stylus PointerUp we hold the points for [_deferStylusMs] ms instead
  // of committing immediately. If a fresh stylus PointerDown arrives in
  // that window close in space (<= [_deferStylusPx] screen px) and time,
  // we resume the same stroke — preventing the visible mid-letter break
  // caused by Apple Pencil sample dropouts / iOS pointer rebatching.
  //
  // Tuning rationale:
  //   * Hardware spurious Up→Down has dist ≈ 0–3 logical px (the pen does
  //     not move during a sample dropout) and gap ≈ a few ms.
  //   * A deliberate new stroke (lift the pen, move, set down) takes the
  //     user 60+ ms even at sketch speed and lands a few px away once the
  //     pen has actually moved.
  //   * The previous 80 ms / 10 px window was generous enough to swallow
  //     short fast taps as "continuation": the new stroke would graft
  //     onto the tail of the previous one and the user saw a phantom
  //     line stretching from the old end-point to where they actually
  //     wrote. Tightened to 50 ms / 4 px — still well above any real
  //     hardware glitch but no longer captures intentional re-strokes.
  static const int _deferStylusMs = 50;
  static const double _deferStylusPx = 4.0;
  Timer? deferredCommitTimer;
  List<StrokePoint>? deferredCommitPoints;
  DateTime? deferredCommitAt;
  Offset? deferredCommitLastScreenPos;

  /// True for the very next pointer-move after a "continuation" decision —
  /// lets us double-check that the new pointer position is actually close
  /// to the tail of the kept-alive stroke. If the user really started a
  /// fresh stroke that just happened to land within the defer window, the
  /// first move will be far away from the kept tail; in that case we
  /// commit the old stroke and start a new one. Without this guard, the
  /// new mark would graft onto the previous stroke, producing the
  /// "phantom line stretching from the old end-point" bug.
  bool _justContinuedFromDefer = false;

  // Double-tap detection for element selection
  DateTime _lastTapTime = DateTime(0);
  Offset _lastTapPos = Offset.zero;

  // Cached canvas size for pointer-up page-drag commit
  Size lastCanvasSize = Size.zero;

  // ── High-performance active stroke notifier ──
  final activeStroke = ActiveStrokeNotifier();

  // ── High-performance lasso path notifier (avoids Riverpod rebuild per point) ──
  final lassoPath = LassoPathNotifier();

  // ── Laser pointer trail (fades out, never committed) ──
  final laserStroke = LaserStrokeNotifier();

  // ── Live transform of an existing lasso selection (drag/rotate/scale) ──
  // Updated on every pointer-move so the painter repaints without firing
  // a Riverpod state update; committed back to Riverpod once on pan-end.
  final lassoTransform = LassoTransformNotifier();

  // ── Live transform of a single non-lasso element (image / shape / text
  // selected via double-tap). Same purpose as the lasso notifier — bypass
  // Riverpod during the gesture, commit once on pan-end.
  final elementTransform = ElementTransformNotifier();

  late final Listenable repaintNotifier = Listenable.merge([
    zoomSnapshot,
    activeStroke,
    lassoPath,
    lassoTransform,
    elementTransform,
    laserStroke,
    // imageCache changes (asset decode lands, eviction, pull merge)
    // ride the same repaint listenable now — used to be observed via
    // ref.watch(canvasProvider.select(s.imageCache)) which fired the
    // full Riverpod consumer cascade on every PDF-import decode.
    ref.read(canvasProvider.notifier).imageCacheVersion,
    // Math raster fills bump this so the equation appears on the next frame.
    ref.read(canvasProvider.notifier).mathCacheVersion,
    pdfTileVersion,
  ]);

  /// True while a device-aware text-selection drag is in progress (mouse over
  /// text). Gates the move/up handlers so the drag is independent of the tool.
  bool _pdfTextDragActive = false;

  /// True while the mouse is dragging a marquee (the mouse is a pure selection
  /// device — it never draws). Drives [lassoPath] directly.
  bool _mouseSelecting = false;

  /// Which physical input last touched the canvas — null until the first
  /// pointer event. Used only to decide, at the moment of an EXPLICIT tool
  /// pick (dock tap / keyboard shortcut, see [_pickTool]), whether that pick
  /// was meant for the mouse. Kept up to date from [onPointerDown] and the
  /// hover handler so it reflects the device currently in the user's hand,
  /// not just whichever last happened to click.
  bool? get lastPointerWasMouse => mouseSeen.value;
  set lastPointerWasMouse(bool? v) => mouseSeen.value = v;

  /// Notifies when the device in hand changes, so the dock can follow it.
  final ValueNotifier<bool?> mouseSeen = ValueNotifier<bool?>(null);

  /// The iPad app gets every hover as a mouse, the Apple Pencil hovering
  /// above the glass (M2 iPads and later) included, so there a hover says
  /// nothing about the device in the hand and only a click does. Trusting
  /// it flipped the dock to Lasso (the mouse's selection mode) while the
  /// Pencil kept drawing with the pen.
  static final bool hoverKindUnreliable =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Ink tools for which the MOUSE acts as a selection device instead
  /// (text / element / marquee). Pan, lasso, the erasers, and the explicit
  /// shape/laser tools are excluded — they keep their own mouse behaviour, so
  /// the mouse can still draw a shape or point the laser when deliberately
  /// chosen.
  static const Set<CanvasTool> mouseSelectTools = {
    CanvasTool.pen,
    CanvasTool.ballpoint,
    CanvasTool.brush,
    CanvasTool.calligraphy,
    CanvasTool.highlighter,
  };

  DateTime _lastMouseClickTime = DateTime.fromMillisecondsSinceEpoch(0);
  Offset _lastMouseClickPos = Offset.zero;

  /// Cursor shown while a MOUSE hovers the canvas (null ⇒ use the tool's
  /// default — e.g. the pen crosshair). Set device-aware in onPointerHover so
  /// the pen keeps its drawing cursor while the mouse shows the selection one
  /// (arrow, or I-beam over PDF text).
  final ValueNotifier<MouseCursor?> mouseHoverCursor =
      ValueNotifier<MouseCursor?>(null);

  /// `UITouch.maximumPossibleForce` of an Apple Pencil (500/120).
  static const double _applePencilMaxForce = 4.1666666667;

  /// Active native-barrel override — `null` when neither side button
  /// is held. Distinct from `barrelButtonOverride` (which is the
  /// pointer-event-side override for Wacom-class stylus pens that DO
  /// report buttons through Flutter's normal pipeline).
  NativeBarrel? activeNativeBarrel;
  CanvasTool? nativeBarrelPreviousTool;

  /// Pointer IDs of synth middle-mouse events the Gaomon driver injects
  /// in parallel with the real stylus stream when barrel-held + tip-
  /// contact. Tracked so the matching move/up/cancel can be dropped
  /// without touching `_activePointers` — otherwise the parallel synth
  /// pointer pushes the counter to 2 and the multi-touch guard in
  /// `onPointerMove` drops every lasso point.
  final Set<int> _suppressedSynthBarrelPointers = <int>{};

  /// Pointer IDs of palm touches that landed while the stylus was drawing.
  /// They are ignored on DOWN — and must NOT stay counted in
  /// `_activePointers` either: a counted palm froze the stylus stroke
  /// (the `>= 2` guard in `onPointerMove` dropped every pen move) and
  /// suppressed the pen-up commit, losing all ink drawn after the wrist
  /// touched the screen. Tracked so their UP/CANCEL skips the decrement.
  final Set<int> ignoredPalmPointers = <int>{};

  // ── Web palm rejection ──
  //
  // Natively iPadOS drops a resting palm by itself while the Pencil is in
  // use. Safari doesn't: the palm reaches the page as ordinary touches. The
  // case above (palm lands while the pen is down) was already covered, but
  // a palm landing just BEFORE the pen made the pen the second pointer,
  // which reads as a two-finger pinch: the stroke in progress was cancelled
  // and the pen drew nothing until the hand lifted — strokes "vanishing"
  // whenever the user wrote quickly. On the web the pen therefore always
  // wins, and a touch right after pen activity is a palm.

  /// Touch pointers currently down and counted (web only).
  final Set<int> _webTouchPointers = <int>{};

  /// Last stylus down/move/up (web only).
  DateTime? _lastStylusAt;

  /// How long after the pen was last on the glass a touch is still a palm.
  static const Duration _webPalmWindow = Duration(milliseconds: 800);

  /// Tool the current bridge-driven pen gesture is driving. Set on
  /// `onBarrelPen("down", …)` from the live state and used through
  /// `"up"` so the commit doesn't depend on `activeNativeBarrel`
  /// still being non-null at that moment (the C++ bridge fires "up"
  /// before any matching barrel-release transition, so this normally
  /// holds — but if the user releases the barrel BEFORE lifting the
  /// tip the bridge tears the gesture down first, and the captured
  /// tool here lets us still commit the partial path).
  CanvasTool? _bridgePenTool;

  /// True after the barrel was released mid-gesture; onPointerUp resolves the
  /// keep-or-revert once the lasso / text selection has actually committed.
  bool _barrelRevertPending = false;

  // [StrokeDbg] logging is gated by [CrashLogger.verboseEnabled] (default
  // false). Set that flag to true to re-enable [Pull], [Mem], [StrokeDbg]
  // and [Retry] tags all at once when investigating an issue.
  void _strokeDbg(String msg) {
    CrashLogger.append('[StrokeDbg] $msg');
  }

  void _markStrokeEnded(String reason) {
    _strokeEndedAt = DateTime.now();
    _lastStrokeEndReason = reason;
  }

  /// Flush a deferred stylus commit immediately (timer fired, or another
  /// code path needs the stroke to be persisted right now). Commits to
  /// provider state THEN clears the live notifier so the rendered stroke
  /// transitions seamlessly from "live (notifier)" to "committed (state
  /// strokes)" inside the same frame — no flicker.
  void flushDeferredCommit() {
    final pts = deferredCommitPoints;
    if (pts == null) return;
    deferredCommitPoints = null;
    deferredCommitAt = null;
    deferredCommitLastScreenPos = null;
    deferredCommitTimer?.cancel();
    deferredCommitTimer = null;
    // Clear the live notifier BEFORE the commit so the painter, which
    // pulls from the notifier when it has points, doesn't keep drawing
    // the old stroke as "live" alongside the freshly-committed one.
    // Forgetting this clear was the cause of the "phantom segment from
    // a previous stroke when I start drawing again" bug — if the next
    // pointer event arrived as a MOVE rather than a fresh DOWN (iPad
    // sometimes resumes from a hovering pen this way), the move would
    // append to the still-active notifier and the user saw a line from
    // the old end-point stretching to where they really wrote.
    activeStroke.clear();
    _justContinuedFromDefer = false;
    ref.read(canvasProvider.notifier).commitAndEndStroke(pts);
    activeStroke.clear();
    _markStrokeEnded('pointerUp.commit');
  }

  bool get webPenRecentlyActive =>
      kIsWeb &&
      _lastStylusAt != null &&
      DateTime.now().difference(_lastStylusAt!) < _webPalmWindow;

  static bool isPenEvent(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus ||
      e.kind == PointerDeviceKind.invertedStylus;

  Offset toPageCoords(Offset localPos, CanvasState state, Size canvasSize) {
    return PageViewTransform.of(state, canvasSize).toPage(localPos);
  }

  Offset toScreenCoords(Offset pagePos, CanvasState state, Size canvasSize) {
    return PageViewTransform.of(state, canvasSize).toScreen(pagePos);
  }

  double getRenderScale(CanvasState state, Size canvasSize) {
    return PageViewTransform.of(state, canvasSize).renderScale;
  }

  /// Offset that centres the fitted page inside the viewport. Zero for
  /// scratch mode (the big page isn't fit-centred; panOffset positions it).
  /// MUST stay in lock-step with [CanvasRenderEngine.paint]'s centerOffset.
  Offset getCenterOffset(CanvasState state, Size canvasSize) {
    return PageViewTransform.of(state, canvasSize).center;
  }

  bool _isDrawLikeTool(CanvasTool tool) {
    return tool == CanvasTool.pen ||
        tool == CanvasTool.ballpoint ||
        tool == CanvasTool.brush ||
        tool == CanvasTool.calligraphy ||
        tool == CanvasTool.highlighter ||
        tool == CanvasTool.eraserStandard ||
        tool == CanvasTool.eraserStroke ||
        tool == CanvasTool.lasso ||
        tool == CanvasTool.shape ||
        tool == CanvasTool.laser;
  }

  /// A pen touched or hovered over this editor since it opened.
  bool get penUsedHere => _lastPenActivity != DateTime(0);

  /// The pen is on the glass or was a moment ago: a finger now is a palm.
  bool get penRecentlyActive =>
      stylusDown ||
      DateTime.now().difference(_lastPenActivity) < const Duration(seconds: 1);

  // Hides the hover preview when the pen leaves proximity or the canvas
  // without a MouseRegion exit (e.g. over the dock).
  void onGlobalPointerEvent(PointerEvent event) {
    if (event.pointer != _penHoverPointer) return;
    if (event is PointerRemovedEvent) {
      clearPenHover();
      return;
    }
    if (!_isPenHoverSample(event)) return;
    final box = canvasStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached ||
        !(Offset.zero & box.size).contains(box.globalToLocal(event.position))) {
      clearPenHover();
    }
  }

  // Hand tool on a phone/tablet: the stylus writes with the last pen while a
  // finger keeps navigating. The pen stays armed until a finger lands again.
  CanvasTool _lastWritingTool = CanvasTool.pen;
  CanvasTool? _handArmedPen;

  /// The pen's tool on Hand when a pen gesture picked it (say, the eraser).
  CanvasTool? _handPenTool;
  Offset? _handDownPos;
  bool _pinched = false;

  /// The stylus has written on the Hand tool: the finger hint is moot.
  bool stylusUsedOnHand = false;

  static bool isWritingTool(CanvasTool t) =>
      t == CanvasTool.pen ||
      t == CanvasTool.ballpoint ||
      t == CanvasTool.brush ||
      t == CanvasTool.calligraphy ||
      t == CanvasTool.highlighter;

  /// An explicit tool pick (dock or shortcut): it ends the Hand-mode pen.
  void notePickedTool(CanvasTool tool) {
    _handArmedPen = null;
    _handPenTool = null;
    if (isWritingTool(tool)) _lastWritingTool = tool;
  }

  /// On Hand the pen has a tool of its own while a finger pans.
  bool penOnHand(CanvasState state) =>
      isTouchPlatform && state.shownTool == CanvasTool.pan;

  CanvasTool get lastWritingTool => _lastWritingTool;

  /// What the pen does when it next lands.
  CanvasTool penTool(CanvasState state) =>
      penOnHand(state) ? _handPenTool ?? _lastWritingTool : state.currentTool;

  /// A pen gesture's tool change: on Hand only the pen changes tool.
  void setPenTool(CanvasTool tool, CanvasState state) {
    final notifier = ref.read(canvasProvider.notifier);
    if (!penOnHand(state) || tool == CanvasTool.pan) {
      notifier.setTool(tool);
      return;
    }
    _handPenTool = tool;
    _handArmedPen = tool;
    notifier.setStylusInkTool(tool, CanvasTool.pan);
  }

  static bool isEraserTool(CanvasTool tool) =>
      tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke;
}
