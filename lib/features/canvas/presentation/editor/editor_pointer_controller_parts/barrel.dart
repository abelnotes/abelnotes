part of '../editor_pointer_controller.dart';

extension EditorPointerBarrel on EditorPointerController {
  /// The tool [action] switches to, null for none.
  CanvasTool? _penButtonToolFor(PenButtonAction action) => switch (action) {
        PenButtonAction.lasso => CanvasTool.lasso,
        PenButtonAction.eraser =>
          ref.read(canvasProvider.notifier).lastEraserMode,
        PenButtonAction.hand => CanvasTool.pan,
        PenButtonAction.none => null,
      };

  /// Tool the held pen buttons of [event] switch to (eraser end: always the
  /// eraser; side buttons: as set in Settings), null when none acts.
  CanvasTool? penButtonTool(PointerEvent event) {
    if (isPenEraser(event)) {
      return ref.read(canvasProvider.notifier).lastEraserMode;
    }
    final settings = ref.read(appSettingsProvider);
    if ((event.buttons & kSecondaryStylusButton) != 0) {
      final tool = _penButtonToolFor(settings.penUpperButton);
      if (tool != null) return tool;
    }
    if ((event.buttons & kPrimaryStylusButton) != 0) {
      return _penButtonToolFor(settings.penLowerButton);
    }
    return null;
  }

  /// Called by the WM_POINTER bridge when the user presses or releases
  /// a side button. Press = save the current tool and switch to the
  /// override target; release = restore.
  void onNativeBarrelChange(NativeBarrel button, bool down) {
    if (!isMounted()) return;
    final notif = ref.read(canvasProvider.notifier);
    final state = ref.read(canvasProvider);
    if (state == null) return;

    if (down) {
      // Already in another override → ignore the second press so the
      // restore-tool slot doesn't get clobbered.
      if (activeNativeBarrel != null) return;
      final settings = ref.read(appSettingsProvider);
      final tool = _penButtonToolFor(button == NativeBarrel.upper
          ? settings.penUpperButton
          : settings.penLowerButton);
      if (tool == null) return;
      activeNativeBarrel = button;
      nativeBarrelPreviousTool = state.currentTool;
      notif.setTool(tool);
      HapticFeedback.selectionClick();
    } else {
      // Release only restores if we were actually overriding via
      // THIS button — guards against the C++ defensive-release path
      // firing twice or a transient flap.
      if (activeNativeBarrel != button) return;
      activeNativeBarrel = null;
      // If the lower-barrel lasso override just committed a real
      // selection (polygon caught at least one element), stay in
      // lasso so the user can manipulate it — drag / scale / rotate
      // / duplicate / delete. Restoring the previous tool here would
      // run `setTool(prev)`, whose `clearLasso: tool != lasso`
      // copyWith wipes `lassoSelection` and the marquee visibly
      // disappears the instant the user releases the barrel. We
      // KEEP `nativeBarrelPreviousTool` set in that case — the
      // `_watchForLassoCleared` listener restores the tool when the
      // user eventually deselects (tap outside / clearSelection /
      // anything that nulls `lassoSelection`).
      final live = ref.read(canvasProvider);
      final keepLassoForSelection = live?.currentTool == CanvasTool.lasso &&
          live?.lassoSelection != null;
      if (keepLassoForSelection) return;
      // Race fix: if the pen gesture is still in progress, the lasso / text
      // selection hasn't committed yet (it commits on pointer-up). Reverting
      // now would wipe a selection the user is mid-way through making — the
      // "faccio il cerchio e mollo, non mi prende la selezione" bug. Defer the
      // keep/revert to onPointerUp (see _resolveBarrelRevert).
      if (stylusDown || _pdfTextDragActive) {
        _barrelRevertPending = true;
        return;
      }
      final prev = nativeBarrelPreviousTool;
      nativeBarrelPreviousTool = null;
      if (prev != null) notif.setTool(prev);
    }
  }

  /// Resolve a deferred barrel revert (see [onNativeBarrelChange]). Keeps
  /// lasso mode when elements were selected, otherwise restores the pre-barrel
  /// tool. A PDF text selection persists regardless (it isn't tool-bound).
  void _resolveBarrelRevert() {
    if (!_barrelRevertPending) return;
    _barrelRevertPending = false;
    if (activeNativeBarrel != null) return; // barrel re-pressed; it will own it
    final live = ref.read(canvasProvider);
    if (live?.lassoSelection != null) {
      // Stay in lasso so the marquee is interactive; _watchForLassoCleared
      // restores the previous tool when the user deselects.
      return;
    }
    final prev = nativeBarrelPreviousTool;
    nativeBarrelPreviousTool = null;
    if (prev != null) ref.read(canvasProvider.notifier).setTool(prev);
  }

  /// Called by the WM_POINTER bridge while a side button is held and
  /// the pen tip is in contact (or had been on the most recent frame).
  /// Drives the lasso path directly because Gaomon driverless
  /// suppresses Flutter's PointerEvents for the duration of the
  /// barrel press — the canvas Listener never sees the gesture, so
  /// the regular onPointerDown/Move/Up flow can't update the path.
  ///
  /// [clientPos] is in Flutter logical pixels relative to the
  /// renderer's child window — same coordinate space Flutter treats
  /// as "global". We convert to canvas-local via `canvasStackKey`'s
  /// RenderBox, then to page coords via `toPageCoords`.
  void onBarrelPen(String phase, Offset clientPos, double pressure) {
    if (!isMounted()) return;
    // Modern Flutter Windows embedders (3.4x) deliver the pen through the
    // normal pointer pipeline (kind=stylus, WM_POINTER) even while a side
    // button is held — the "Gaomon driverless suppresses PointerEvents"
    // behaviour this synthesis was written for no longer applies there.
    // When a real stylus pointer is down, the regular
    // onPointerDown/Move/Up flow owns the gesture: letting the bridge
    // drive it in parallel double-feeds the lasso path with points from a
    // second coordinate transform and commits it early, so the stylus
    // PointerUp then found an empty path and wiped the fresh selection.
    // The bridge only drives when Flutter is receiving nothing.
    if (stylusDown) return;
    final box = canvasStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final localPos = box.globalToLocal(clientPos);
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final pagePos = toPageCoords(localPos, state, lastCanvasSize);

    final notif = ref.read(canvasProvider.notifier);
    final p = pressure > 0 ? pressure : 0.5;
    switch (phase) {
      case 'down':
        _bridgePenTool = state.currentTool;
        if (_bridgePenTool == CanvasTool.lasso) {
          notif.clearLassoPath();
          lassoPath.start(pagePos);
        } else if (_bridgePenTool == CanvasTool.eraserStandard ||
            _bridgePenTool == CanvasTool.eraserStroke) {
          notif.startStroke(pagePos, p);
        } else if (_bridgePenTool == CanvasTool.pan) {
          _lastFocalPoint = clientPos;
        }
        break;
      case 'move':
        if (_bridgePenTool == CanvasTool.lasso && lassoPath.isActive) {
          lassoPath.addPoint(pagePos);
        } else if (_bridgePenTool == CanvasTool.eraserStandard ||
            _bridgePenTool == CanvasTool.eraserStroke) {
          notif.continueStroke(pagePos, p);
        } else if (_bridgePenTool == CanvasTool.pan) {
          _panTo(clientPos, lastCanvasSize);
        }
        break;
      case 'up':
        if (_bridgePenTool == CanvasTool.lasso && lassoPath.isActive) {
          final pts = List<Offset>.from(lassoPath.points);
          lassoPath.clear();
          notif.commitLassoPath(pts);
        } else if (_bridgePenTool == CanvasTool.eraserStandard ||
            _bridgePenTool == CanvasTool.eraserStroke) {
          notif.endStroke();
        } else if (_bridgePenTool == CanvasTool.pan) {
          commitOrCancelPageDrag(state, lastCanvasSize);
        }
        _bridgePenTool = null;
        break;
    }
  }

  /// A side button pressed after the tip landed: ends what the tip was doing,
  /// then begins the barrel's gesture here as if it had been held from the
  /// start. The stylus commit is flushed so the next down is no continuation.
  void _restartStrokeForBarrel(PointerEvent event, CanvasState state, Size canvasSize) {
    onPointerUp(event);
    flushDeferredCommit();
    onPointerDown(event, ref.read(canvasProvider) ?? state, canvasSize);
  }

  /// Starts the barrel tool's gesture at the tip's contact point.
  void _beginBarrelGesture(Offset pagePos, Offset globalPos) {
    final n = ref.read(canvasProvider.notifier);
    final live = ref.read(canvasProvider);
    if (live?.currentTool == CanvasTool.pan) {
      _lastFocalPoint = globalPos;
      return;
    }
    if (live?.currentTool == CanvasTool.lasso) {
      if (live?.lassoSelection != null) n.clearSelection();
      lassoPath.start(pagePos);
    } else {
      n.startStroke(pagePos, 0.5);
    }
  }

  /// Ends a barrel override: commits the eraser or lasso gesture and gives
  /// back the pre-barrel tool (kept while a lasso selection is up).
  void _finishBarrel(String reason) {
    barrelButtonOverride = false;
    _barrelAwaitingContact = false;
    clearPenHover();
    final notif = ref.read(canvasProvider.notifier);
    final prevTool = barrelButtonPreviousTool;
    final curTool = ref.read(canvasProvider)?.currentTool;
    // Tool-specific cleanup before restoring.
    if (curTool == CanvasTool.eraserStandard ||
        curTool == CanvasTool.eraserStroke) {
      notif.endStroke();
    } else if (curTool == CanvasTool.lasso && lassoPath.isActive) {
      final pts = List<Offset>.from(lassoPath.points);
      lassoPath.clear();
      notif.commitLassoPath(pts);
    } else if (curTool == CanvasTool.pan) {
      _endBarrelPan();
    }
    _markStrokeEnded(reason);
    // If the lasso caught a selection, STAY in lasso so the marquee is
    // interactive (move / scale / rotate / delete). Restoring the previous
    // tool now would run setTool(prev) → clearLasso → WIPE the just-made
    // selection — the "faccio il cerchio e mollo, non mi prende la selezione,
    // torna con la penna" bug. Keep barrelButtonPreviousTool so
    // _watchForLassoCleared restores it once the user deselects.
    if (ref.read(canvasProvider)?.lassoSelection != null) return;
    barrelButtonPreviousTool = null;
    if (prevTool != null) notif.setTool(prevTool);
  }

  /// The tip lifted with the barrel still held: commit, keep the override.
  void _endBarrelGesture() {
    final n = ref.read(canvasProvider.notifier);
    final tool = ref.read(canvasProvider)?.currentTool;
    if (tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke) {
      n.endStroke();
    } else if (tool == CanvasTool.lasso && lassoPath.isActive) {
      final pts = List<Offset>.from(lassoPath.points);
      lassoPath.clear();
      n.commitLassoPath(pts);
    } else if (tool == CanvasTool.pan) {
      _endBarrelPan();
    }
  }

  /// Turns the page if the drag went far enough, as the Hand tool does.
  void _endBarrelPan() {
    final live = ref.read(canvasProvider);
    if (live != null) commitOrCancelPageDrag(live, lastCanvasSize);
  }
}
