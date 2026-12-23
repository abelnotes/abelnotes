part of '../editor_pointer_controller.dart';

extension EditorPointerGestures on EditorPointerController {
  /// Mouse counterpart of the touch/trackpad double-tap zoom toggle (the
  /// scale recognizer deliberately excludes the mouse).
  void mouseDoubleClickZoom(PointerDownEvent e, CanvasState live) {
    if (e.kind != PointerDeviceKind.mouse ||
        e.buttons != kPrimaryMouseButton ||
        (live.currentTool != CanvasTool.pan &&
            live.currentTool != CanvasTool.image)) {
      return;
    }
    final now = DateTime.now();
    final isDouble = now.difference(_lastMouseClickTime).inMilliseconds < 400 &&
        (e.localPosition - _lastMouseClickPos).distance < 30;
    _lastMouseClickTime = isDouble ? DateTime.fromMillisecondsSinceEpoch(0) : now;
    _lastMouseClickPos = e.localPosition;
    if (!isDouble) return;
    ref.read(canvasProvider.notifier).toggleDefaultZoom();
  }

  void _startLongPressTimer(Offset globalPos, Offset localPos, CanvasState state, Size canvasSize) {
    cancelLongPressTimer();
    // Never show context menu while stylus is actively touching the screen
    // (the touch event is almost certainly a palm).
    if (stylusDown) return;
    // A palm rests for seconds while the pen pauses: 8 s after the pen
    // (3 s let the menu pop up mid-sentence). Finger strokes don't count.
    if (DateTime.now().difference(_lastPenActivity).inMilliseconds < 8000) return;
    // Require the touch to be the ONLY active pointer at start. Palm-rest
    // during writing typically registers as a touch alongside the stylus,
    // bringing _activePointers to 2; rejecting now avoids opening the
    // menu on the iPad while the user is mid-stroke.
    if (_activePointers > 1) return;
    _longPressGlobalPos = globalPos;
    _longPressFired = false;
    longPressTimer = Timer(const Duration(milliseconds: 600), () {
      longPressTimer = null;
      // Recheck guards at fire time — a palm could have landed during
      // the 600 ms wait. Don't open the menu if any of those triggered.
      if (stylusDown) return;
      if (_activePointers != 1) return;
      if (DateTime.now().difference(_lastPenActivity).inMilliseconds < 8000) return;
      _longPressFired = true;
      // A lasso held still opens the menu instead of starting a selection.
      if (lassoPath.isActive) lassoPath.clear();
      final latestState = ref.read(canvasProvider);
      if (latestState != null) {
        showContextMenu(globalPos, localPos, latestState, canvasSize);
      }
    });
  }

  /// Cancels a pending long press once the finger moved; true while the
  /// menu it opened is up, so the gesture must do nothing else.
  bool _cancelLongPressOnMove(Offset globalPos) {
    if (longPressTimer != null &&
        (globalPos - _longPressGlobalPos).distance > 10) {
      cancelLongPressTimer();
    }
    return _longPressFired;
  }

  void cancelLongPressTimer() {
    longPressTimer?.cancel();
    longPressTimer = null;
  }

  /// Returns true if this tap is a double-tap (close in position and time to the last tap).
  bool _isDoubleTap(Offset position) {
    final now = DateTime.now();
    final elapsed = now.difference(_lastTapTime).inMilliseconds;
    final dist = (position - _lastTapPos).distance;
    _lastTapTime = now;
    _lastTapPos = position;
    return elapsed < 400 && dist < 30;
  }

  /// True when [pts] cover a negligible area — a click with no real drag.
  /// Used to drop accidental "dots" produced by plain-mouse clicks (see
  /// the suppression in [onPointerUp]).
  bool _isDotStroke(List<StrokePoint> pts) {
    if (pts.length <= 1) return true;
    double minX = pts.first.x, maxX = pts.first.x;
    double minY = pts.first.y, maxY = pts.first.y;
    for (final p in pts) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    return (maxX - minX) < 1.5 && (maxY - minY) < 1.5;
  }

  /// Applies the Hand-tool rule above and returns the state to act on.
  CanvasState _handToolAdjust(PointerEvent event, CanvasState state) {
    if (!isTouchPlatform) return state;
    final notifier = ref.read(canvasProvider.notifier);
    if (event.kind == PointerDeviceKind.touch &&
        _handArmedPen != null &&
        !stylusDown) {
      // A finger after the pen: back to Hand, so it pans again.
      final armed = _handArmedPen;
      _handArmedPen = null;
      if (state.currentTool != armed) return state;
      notifier.setTool(CanvasTool.pan);
      return ref.read(canvasProvider) ?? state;
    }
    if (event.kind == PointerDeviceKind.stylus &&
        state.currentTool == CanvasTool.pan &&
        penButtonTool(event) == null &&
        state.pendingSymbol == null &&
        !state.pendingPaste &&
        !notifier.editBlocked) {
      final tool = _handPenTool ?? _lastWritingTool;
      notifier.setStylusInkTool(tool, CanvasTool.pan);
      _handArmedPen = tool;
      stylusUsedOnHand = true;
      return ref.read(canvasProvider) ?? state;
    }
    return state;
  }

  /// Whether a web pointer position sits on whole logical pixels — Safari's
  /// integer CSS-pixel coordinates (see ActiveStrokeNotifier._integerCoords).
  /// Always false natively, where the platform paths handle precision.
  bool _onIntegerPixels(Offset position) =>
      kIsWeb &&
      position.dx == position.dx.roundToDouble() &&
      position.dy == position.dy.roundToDouble();

  /// Page units spanned by one logical screen pixel at the current zoom —
  /// the quantization scale of Windows' integer-pixel pointer coords. Fed
  /// to [ActiveStrokeNotifier] so its dejitter filter can reason in screen
  /// pixels while operating on page coordinates.
  ///
  /// Returns 0 (filter disabled) when the native sub-pixel stream is
  /// alive: those positions carry the digitizer's real precision, and
  /// smoothing them would only soften genuine detail — the same reason
  /// the Linux float-coordinate path is a passthrough.
  double _pageUnitsPerScreenPx(CanvasState state, Size canvasSize) {
    if (WindowsPenSubpixel.latestFresh() != null) return 0;
    final scale = state.zoom * getRenderScale(state, canvasSize);
    return scale > 0 ? 1.0 / scale : 0;
  }

  /// Moves the page by the pointer's travel since the last call.
  void _panTo(Offset position, Size canvasSize) {
    final delta = position - _lastFocalPoint;
    _lastFocalPoint = position;
    final latest = ref.read(canvasProvider);
    if (latest == null) return;
    final pan = latest.panOffset + delta;
    ref.read(canvasProvider.notifier).setPanOffset(pan);
    checkPageDrag(latest, canvasSize, panOverride: pan);
  }

  /// Re-anchors the pan origin after a pinch, returning true when the caller
  /// must skip this move.
  ///
  /// Two fingers never leave the glass together. When the first one lifts,
  /// [onPointerMove] starts seeing the survivor while [_lastFocalPoint] still
  /// holds the midpoint the pinch left there — so the pan paths read the
  /// difference between the two as user movement and jump by half the finger
  /// spread. Only the pan tool shows it, because it is the only thing that
  /// treats that field as its origin.
  bool _reanchorPanAfterPinch(Offset position) {
    if (!_panAnchorFromPinch) return false;
    _panAnchorFromPinch = false;
    _lastFocalPoint = position;
    return true;
  }

  /// Try to recognize a shape when user holds still during drawing.
  void _tryRecognizeHeldStroke() {
    if (!activeStroke.isActive) return;
    final points = activeStroke.points;
    if (points.length < 5) return;

    final state = ref.read(canvasProvider);
    if (state == null || !state.toolSettings.shapeRecognition) return;

    // Ask provider to try recognition
    ref.read(canvasProvider.notifier).recognizeHeldStroke(List.of(points));

    // Check if it was recognized
    final newState = ref.read(canvasProvider);
    if (newState?.recognizedShape != null) {
      _strokeDbg('HOLD recognized ${newState!.recognizedShape!.shapeType} '
          'pts=${points.length}');
      _shapeRecognizedDuringHold = true;
      activeStroke.clearPoints(); // Hide stroke, keep active flag
    }
  }

  void onScaleStart(ScaleStartDetails details) {
    // Palm rejection: if the stylus is currently drawing, the scale gesture
    // was triggered by the user's wrist landing on the screen — ignore it
    // so the canvas doesn't zoom mid-stroke. On the web the same goes for
    // a hand that lands right after the pen lifted (see _webPalmWindow).
    if (stylusDown || webPenRecentlyActive) return;
    final state = ref.read(canvasProvider);
    if (state == null) return;
    _baseZoom = state.zoom;
    _lastFocalPoint = details.focalPoint;
    _panAnchorFromPinch = true;
  }

  void onScaleUpdate(ScaleUpdateDetails details) {
    // Same palm guard as onScaleStart. Even if onScaleStart was already
    // rejected, Flutter still calls onScaleUpdate during the gesture — we
    // must gate it too, otherwise a palm landing mid-stroke can still move
    // the zoom level via the accumulated scale delta.
    if (stylusDown || webPenRecentlyActive) return;
    // Accept scale gesture if either: 2+ pointers (multi-touch), or scale != 1 (trackpad pinch)
    if (details.pointerCount < 2 && (details.scale - 1).abs() < 0.001) return;

    final notifier = ref.read(canvasProvider.notifier);
    final state = ref.read(canvasProvider);
    if (state == null) return;

    final newZoom = (_baseZoom * details.scale).clamp(0.3, 5.0);

    // Use the CURRENT zoom (not _baseZoom) for pan calculation so the
    // focal-point anchor stays stable across incremental updates.
    final oldZoom = state.zoom;
    final focalPoint = details.localFocalPoint;
    // focalPointDelta makes two-finger gestures scroll the document:
    // trackpad two-finger scroll arrives here as a pan-zoom gesture with
    // scale == 1 (each pan-zoom pointer counts as 2 in pointerCount), and
    // two-finger touch pans while pinching, like every other note app.
    // Without it this handler was zoom-only and trackpad scroll did nothing.
    final newPan = state.panOffset +
        (focalPoint - state.panOffset) * (1 - (newZoom / oldZoom)) +
        details.focalPointDelta;

    notifier.setZoomAndPan(newZoom, newPan);
    _lastFocalPoint = details.focalPoint;
    _panAnchorFromPinch = true;
  }
}
