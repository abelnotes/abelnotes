part of '../editor_pointer_controller.dart';

extension EditorPointerPointerMoveUp on EditorPointerController {
  void onPointerMove(PointerMoveEvent event, CanvasState state, Size canvasSize) {
    if (_suppressedSynthBarrelPointers.contains(event.pointer)) return;
    // Palm resting next to the stylus: its own moves must not draw/pan.
    if (ignoredPalmPointers.contains(event.pointer)) return;
    if (kIsWeb && EditorPointerController.isPenEvent(event)) _lastStylusAt = DateTime.now();
    if (EditorPointerController.isPenEvent(event)) _lastPenActivity = DateTime.now();
    if (_activePointers >= 2) return;

    final isPen = event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    final contact = penTipTouches(event.buttons,
        downMayPrecedeContact: EditorPointerController._downMayPrecedeContact);
    if (isPen && barrelButtonOverride) {
      // Released in the air without an up (KDE Wayland): the pen is back now,
      // not at the next touch.
      if (!contact &&
          event.kind == PointerDeviceKind.stylus &&
          (event.buttons & (kPrimaryStylusButton | kSecondaryStylusButton)) == 0) {
        _finishBarrel('pointerMove.barrelReleased');
        return;
      }
      // While a barrel is held the tip can land and lift without a new
      // pointer-down (GTK): only erase/select while it touches.
      if (contact == _barrelAwaitingContact) {
        _barrelAwaitingContact = !contact;
        if (contact) {
          _beginBarrelGesture(
              toPageCoords(event.localPosition, state, canvasSize),
              event.position);
        } else {
          _endBarrelGesture();
        }
        return;
      }
      if (_barrelAwaitingContact) return;
    } else if (isPen &&
        contact &&
        penButtonTool(event) != null) {
      _restartStrokeForBarrel(event, state, canvasSize);
      return;
    }

    // ── PDF text selection drag (device-aware; started in onPointerDown) ──
    if (_pdfTextDragActive) {
      ensurePdfTextSel(state)
          ?.update(toPageCoords(event.localPosition, state, canvasSize));
      return;
    }
    // ── Mouse marquee drag (mouse = selection device) ──
    if (_mouseSelecting) {
      lassoPath
          .addPoint(toPageCoords(event.localPosition, state, canvasSize));
      return;
    }

    if (_isTouchPanning) {
      if (_reanchorPanAfterPinch(event.position)) return;
      if (_cancelLongPressOnMove(event.position)) return;
      _hintFingerPan(event);
      _panTo(event.position, canvasSize);
      return;
    }

    final tool = state.currentTool;

    // Shape adjustment mode: drag adjusts the recognized shape
    if (state.isAdjustingRecognized && state.recognizedShape != null) {
      final pagePos = toPageCoords(event.localPosition, state, canvasSize);
      ref.read(canvasProvider.notifier).adjustRecognizedShape(pagePos);
      return;
    }

    if (tool == CanvasTool.pan) {
      if (_reanchorPanAfterPinch(event.position)) return;
      if (_cancelLongPressOnMove(event.position)) return;
      _hintFingerPan(event);
      _panTo(event.position, canvasSize);
      return;
    }

    // The finger left over from a pinch moves the page or nothing.
    if (_pinched && !isPen) return;

    if (_isDraggingSelection) {
      final pagePos = toPageCoords(event.localPosition, state, canvasSize);
      final delta = pagePos - _lastLassoDragPos;
      _lastLassoDragPos = pagePos;
      // Update local notifier (no Riverpod). Painter listens via
      // repaintNotifier so only the canvas layer repaints.
      lassoTransform.translate(delta);
      return;
    }

    final pagePos =
        toPageCoords(_stylusLocalPosition(event), state, canvasSize);
    final normPressure = _normalizedEventPressure(event);
    final pressure = normPressure > 0 ? normPressure : 0.5;
    // Pass raw pressure (incl. 0) to the active-stroke notifier so it can
    // synth pseudo-pressure from velocity for non-pressure devices
    // (mouse/touchpad). Stylus events report > 0 (or are enriched from the
    // Linux native bridge via penPressure) and pass through.
    final rawPressureForPen = penPressure(event);

    if (tool == CanvasTool.lasso) {
      if (_cancelLongPressOnMove(event.position)) return;
      _onLassoPointerMove(pagePos);
      return;
    }

    // Laser: keep appending to the fading trail, never start a real
    // stroke. Bypasses Riverpod entirely; the painter listens on
    // laserStroke via repaintNotifier.
    if (tool == CanvasTool.laser) {
      laserStroke.addPoint(pagePos);
      return;
    }

    // If a selected element exists and no active stroke, don't draw
    // (If a stroke is in progress, the element was deselected in pointerDown;
    //  allow moves through until the state rebuilds.)
    if (state.selectedElementId != null && !activeStroke.isActive) return;

    // Fast path: during pen/brush drawing, only update the notifier (no Riverpod rebuild).
    // Riverpod is only updated for eraser/lasso/shape tools that need state tracking.
    if (activeStroke.isActive) {
      // Shape recognized during hold:
      // - line: fix start point, drag moves endpoint
      // - circle/rectangle/triangle: fix top-left, drag resizes (bottom-right follows cursor)
      if (_shapeRecognizedDuringHold) {
        final recognizedShape = ref.read(canvasProvider)?.recognizedShape;
        if (recognizedShape != null && recognizedShape.shapeType == 'line') {
          ref.read(canvasProvider.notifier).setRecognizedLineEndpoint(pagePos);
        } else {
          ref.read(canvasProvider.notifier).resizeRecognizedShape(pagePos);
        }
        return;
      }

      // Post-continuation guard: the very first MOVE after a continuation
      // decision must land near the tail of the kept-alive stroke. If it
      // doesn't (the user really started a fresh stroke that happened to
      // arrive inside the defer window), commit the old stroke and start
      // a fresh one — otherwise the new mark would graft a phantom line
      // onto the previous stroke.
      if (_justContinuedFromDefer) {
        _justContinuedFromDefer = false;
        final notifierPts = activeStroke.points;
        if (notifierPts.isNotEmpty) {
          final last = notifierPts.last;
          final ddx = pagePos.dx - last.x;
          final ddy = pagePos.dy - last.y;
          // 12 page-units ≈ 24 screen-px at default 2× zoom — well above
          // any realistic Apple Pencil sample dropout but short enough to
          // catch unintended re-strokes nearby.
          if (ddx * ddx + ddy * ddy > 12 * 12) {
            final keptPts = activeStroke.snapshotForCommit();
            activeStroke.clear();
            ref.read(canvasProvider.notifier).commitAndEndStroke(keptPts);
            ref.read(canvasProvider.notifier).startStroke(pagePos, pressure);
            activeStroke.start(pagePos, rawPressureForPen,
                pageUnitsPerPx: _pageUnitsPerScreenPx(state, canvasSize),
                integerCoords: _onIntegerPixels(event.position),
        eventTime: kIsWeb ? event.timeStamp : null);
            _lastHoldCheckPos = pagePos;
            return;
          }
        }
      }
      if (kIsWeb && !_onIntegerPixels(event.position)) {
        activeStroke.noteFractionalInput();
      }
      activeStroke.addPoint(pagePos, rawPressureForPen,
          eventTime: kIsWeb ? event.timeStamp : null);

      // Reset hold-to-recognize timer (GoodNotes-style: recognize when user pauses)
      // Tolerate micro-jitter from stylus: only reset timer if movement > 3px
      final holdDx = pagePos.dx - _lastHoldCheckPos.dx;
      final holdDy = pagePos.dy - _lastHoldCheckPos.dy;
      final holdDistSq = holdDx * holdDx + holdDy * holdDy;
      const holdThresholdSq = 3.0 * 3.0; // 3px tolerance for stylus jitter

      if (holdDistSq > holdThresholdSq) {
        _lastHoldCheckPos = pagePos;
        holdRecognizeTimer?.cancel();
        final currentState = ref.read(canvasProvider);
        if (currentState != null && currentState.toolSettings.shapeRecognition) {
          holdRecognizeTimer = Timer(const Duration(milliseconds: 200), () {
            _tryRecognizeHeldStroke();
          });
        }
      }
      return;
    }
    ref.read(canvasProvider.notifier).continueStroke(pagePos, pressure);
  }

  void _onLassoPointerMove(Offset pagePos) {
    if (!lassoPath.isActive) return;
    lassoPath.addPoint(pagePos);
  }

  void onPointerUp(PointerEvent event) {
    if (kIsWeb && EditorPointerController.isPenEvent(event)) _webPenUpAt = DateTime.now();
    // Matching cleanup for the synth-mouse pointer suppressed in
    // `onPointerDown` — never bumped `_activePointers`, so don't
    // decrement it here either.
    if (_suppressedSynthBarrelPointers.remove(event.pointer)) return;
    // Ignored palm pointer lifting: never counted, so don't decrement.
    if (ignoredPalmPointers.remove(event.pointer)) return;
    _webTouchPointers.remove(event.pointer);
    if (kIsWeb && EditorPointerController.isPenEvent(event)) _lastStylusAt = DateTime.now();
    final wasMultiTouch = _activePointers >= 2;
    _activePointers = max(0, _activePointers - 1);
    if (wasMultiTouch) _pinched = true;
    // A pinch just ended: keep the page in view.
    if (_pinched && _activePointers == 0) {
      _pinched = false;
      ref.read(canvasProvider.notifier).settlePan();
    }

    // ── PDF text selection: finish the gesture (tap promotes to whole line) ──
    if (_pdfTextDragActive) {
      _pdfTextDragActive = false;
      final liveUp = ref.read(canvasProvider);
      if (liveUp != null) ensurePdfTextSel(liveUp)?.end();
      // If the barrel was released mid-drag, restore the pre-barrel tool now
      // that the selection has committed (the highlighted text stays).
      _resolveBarrelRevert();
      return;
    }
    // ── Mouse marquee: commit the polygon (a click with no drag = deselect) ──
    if (_mouseSelecting) {
      _mouseSelecting = false;
      if (lassoPath.isActive) {
        final pts = List<Offset>.from(lassoPath.points);
        lassoPath.clear();
        ref.read(canvasProvider.notifier).commitLassoPath(pts);
        maybeHintMouseDraw(pts);
      }
      return;
    }

    // Clear stylus tracking when stylus lifts
    if (event.kind == PointerDeviceKind.stylus || event.kind == PointerDeviceKind.invertedStylus) {
      _strokeDbg(
        'UP stylus p=${event.pointer} t=${event.timeStamp.inMilliseconds}ms '
        'active=${activeStroke.isActive} '
        'pts=${activeStroke.points.length} '
        'multiTouch=$wasMultiTouch '
        'activePointers=$_activePointers'
        '${kIsWeb ? ' intPx=${_onIntegerPixels(event.position)}' : ''}',
      );
      stylusDown = false;
    }

    // Don't commit anything if this was a multi-touch gesture (pinch-to-zoom)
    if (wasMultiTouch || _activePointers >= 1) return;

    // Barrel button override: commit + restore previous tool on lift.
    // Eraser → endStroke flushes any erasures. Lasso → commit the
    // collected path through the same provider call the normal lasso
    // pointer-up uses, so a selection lands if the user closed a
    // polygon around something. Either way, the user's original tool
    // (the one they were using before holding the barrel) is restored
    // so they fall right back into writing.
    if (barrelButtonOverride) {
      _finishBarrel('pointerUp.barrelEnd');
      return;
    }

    if (_isTouchPanning) {
      _isTouchPanning = false;
      cancelLongPressTimer();
      _longPressFired = false;
      final latest = ref.read(canvasProvider);
      if (latest != null) {
        commitOrCancelPageDrag(latest, lastCanvasSize);
      } else {
        clearPageHints();
      }
      return;
    }

    holdRecognizeTimer?.cancel();

    if (_isDraggingSelection) {
      _isDraggingSelection = false;
      // Commit the locally-tracked drag offset back to Riverpod in one
      // shot. During the drag lassoTransform received every
      // delta; now Riverpod catches up exactly once per gesture.
      commitLassoTransform();
      // The full transform (rotation/scale + drag) stays in lassoSelection
      // and is baked into the canvas when the user clicks away or
      // changes tool, same as before.
      return;
    }

    final state = ref.read(canvasProvider);
    if (state == null) return;

    // Shape recognized during hold → commit immediately
    if (_shapeRecognizedDuringHold && state.recognizedShape != null) {
      _shapeRecognizedDuringHold = false;
      activeStroke.clear();
      ref.read(canvasProvider.notifier).commitRecognizedShape();
      _markStrokeEnded('pointerUp.shapeCommit');
      return;
    }
    _shapeRecognizedDuringHold = false;

    // Shape adjustment mode: commit the adjusted shape
    if (state.isAdjustingRecognized && state.recognizedShape != null) {
      ref.read(canvasProvider.notifier).commitRecognizedShape();
      _markStrokeEnded('pointerUp.shapeAdjust');
      return;
    }

    if (state.currentTool == CanvasTool.pan) {
      cancelLongPressTimer();
      _longPressFired = false;
      commitOrCancelPageDrag(state, lastCanvasSize);
      _resolveBarrelRevert();
      return;
    }
    if (state.currentTool == CanvasTool.image) return;

    // Lasso: commit the locally-tracked path to Riverpod and trigger selection
    if (state.currentTool == CanvasTool.lasso) {
      cancelLongPressTimer();
      _longPressFired = false;
      if (lassoPath.isActive) {
        final pts = List<Offset>.from(lassoPath.points); // copy before clear
        lassoPath.clear();
        ref.read(canvasProvider.notifier).commitLassoPath(pts);
        // Read fresh state — commitLassoPath sets lassoSelection synchronously
        // if any element was caught by the polygon. Fire a small confirm
        // haptic on success so the user knows their selection landed.
        final afterCommit = ref.read(canvasProvider);
        if (afterCommit?.lassoSelection != null) {
          HapticFeedback.selectionClick();
        }
      }
      // Return in the inactive case too — NEVER fall through to the
      // endStroke() catch-all below with the lasso tool active: with the
      // path already committed (e.g. by the Windows barrel bridge)
      // endStroke() → _endLasso() sees an empty path and clearLasso-wipes
      // the selection that was just made, cancelling the user's lasso the
      // instant they release the pen/barrel.
      // A barrel released mid-circle deferred its keep/revert to here, now
      // that lassoSelection is committed.
      _resolveBarrelRevert();
      return;
    }

    // Commit fast notifier points and finalize in one go to avoid
    // an intermediate render frame showing the raw points (line stretching).
    if (activeStroke.isActive && activeStroke.points.isNotEmpty) {
      // ── Stroke break defense ──
      //
      // For stylus (Apple Pencil on iPad), defer the commit by
      // EditorPointerController._deferStylusMs. iPad/Apple Pencil occasionally emits a spurious
      // PointerUp followed by a PointerDown while the user has not
      // actually lifted the pen. Without defer, each segment would be
      // committed as a separate stroke and the user sees a mid-letter
      // break. If a fresh stylus DOWN arrives in the defer window close
      // to this end position, onPointerDown resumes the same stroke
      // (notifier is kept active during defer; continuation just cancels
      // the timer). Otherwise the timer fires and commits normally
      // (notifier is cleared inside flushDeferredCommit, in the same
      // frame as the commit so the rendered stroke does not blink).
      //
      // For non-stylus (mouse/touchpad/touch) commit immediately as
      // before — the bug is iPad-specific and adding latency on PC
      // would be a regression.
      final isPen = event.kind == PointerDeviceKind.stylus ||
          event.kind == PointerDeviceKind.invertedStylus;
      // Web: the browser samples the pen far more sparsely than iPadOS
      // does natively (Safari: one move per frame at best), and the lift
      // position is never fed in as a point. On a fast stroke that drops
      // its whole last segment, so a quick "I" shrinks to a stub or a
      // dot. End the stroke where the pen actually left the glass. (UP
      // carries no pressure in the browser — reuse the last sample's.)
      if (isPen && kIsWeb) {
        final live = ref.read(canvasProvider);
        if (live != null) {
          activeStroke.addPoint(
              toPageCoords(event.localPosition, live, lastCanvasSize),
              activeStroke.points.last.pressure,
              eventTime: event.timeStamp);
        }
      }
      if (isPen && ref.read(appSettingsProvider).strokeContinuation) {
        // Snapshot points (notifier stays active so the rendered live
        // stroke remains on screen during the defer window). The
        // snapshot is the dequantized commit copy — the pen fallback
        // path benefits from the same refit as the mouse (no-op when
        // sub-pixel data was in use).
        deferredCommitPoints = activeStroke.snapshotForCommit();
        deferredCommitAt = DateTime.now();
        deferredCommitLastScreenPos = event.position;
        deferredCommitTimer?.cancel();
        deferredCommitTimer = Timer(
          const Duration(milliseconds: EditorPointerController._deferStylusMs),
          flushDeferredCommit,
        );
      } else {
        final points = activeStroke.snapshotForCommit();
        // Plain-mouse "dot" suppression: a click that doesn't move (the
        // first half of a double-click-to-select, a click-to-deselect, or a
        // stray click) used to commit a tiny 1-point stroke — a black dot
        // the user never intended. Pen/touch dots (dotting an 'i') are kept;
        // only zero-movement MOUSE clicks are discarded.
        if (event.kind == PointerDeviceKind.mouse && _isDotStroke(points)) {
          activeStroke.clear();
          ref.read(canvasProvider.notifier).cancelStroke();
          _markStrokeEnded('pointerUp.mouseDotDropped');
        } else {
          activeStroke.clear();
          ref.read(canvasProvider.notifier).commitAndEndStroke(points);
          _markStrokeEnded('pointerUp.commit');
        }
      }
    } else {
      activeStroke.clear();
      ref.read(canvasProvider.notifier).endStroke();
      _markStrokeEnded('pointerUp.endEmpty');
    }
    // Catch-all for a barrel released mid-gesture that didn't go through the
    // lasso-commit return above (e.g. a barrel tap with no circle drawn).
    _resolveBarrelRevert();
  }

  void onPointerCancel(PointerCancelEvent event) {
    if (_suppressedSynthBarrelPointers.remove(event.pointer)) return;
    // Ignored palm pointer cancelled: never counted, so don't decrement —
    // and don't touch the active stylus stroke either.
    if (ignoredPalmPointers.remove(event.pointer)) return;
    _webTouchPointers.remove(event.pointer);
    _activePointers = max(0, _activePointers - 1);
    // A pen stroke lifted but held back for a continuation is finished: commit
    // it now instead of clearing the live stroke under it.
    flushDeferredCommit();
    cancelLongPressTimer();
    // End any in-progress PDF text drag / mouse marquee and resolve a deferred
    // barrel revert so a cancelled gesture doesn't leave the flags stuck.
    _pdfTextDragActive = false;
    if (_mouseSelecting) {
      _mouseSelecting = false;
      lassoPath.clear();
    }
    _resolveBarrelRevert();
    _strokeDbg(
      'CANCEL kind=${event.kind.name} p=${event.pointer} '
      't=${event.timeStamp.inMilliseconds}ms '
      'stylusDown=$stylusDown active=${activeStroke.isActive} '
      'pts=${activeStroke.points.length} '
      'activePointers=$_activePointers',
    );
    // If iOS palm-rejection cancels a touch pointer while the stylus is
    // actively drawing, DO NOT tear down the stylus stroke — the pen is
    // still making a valid mark. Only reset touch-specific gesture state
    // and return. Previously this path undid the user's first stroke
    // whenever their palm brushed the screen mid-draw on iPad.
    // The pen's hold-to-recognize state is the pen's, so it stays too.
    if (event.kind == PointerDeviceKind.touch && stylusDown) {
      _isTouchPanning = false;
      return;
    }
    _isTouchPanning = false;
    if (_isDraggingSelection) {
      _isDraggingSelection = false;
      // Close the local transform notifier too: leaving it active applies
      // the stale drag offset/rotation to the NEXT lasso selection and
      // bypasses the picture cache on every frame.
      commitLassoTransform();
    }
    holdRecognizeTimer?.cancel();
    final heldShape = _shapeRecognizedDuringHold &&
        ref.read(canvasProvider)?.recognizedShape != null;
    _shapeRecognizedDuringHold = false;
    // ── Stroke-break defense ──
    //
    // If a stylus PointerCancel arrives while we already have meaningful
    // points buffered, COMMIT the partial stroke instead of discarding it.
    // This way an unexpected cancel (gesture arena race we didn't catch,
    // iPadOS palm-rejection misfire on the pen, transient Pencil
    // disconnect, app briefly losing focus) still leaves the user's mark
    // on the page rather than producing a visible mid-letter break. The
    // next pointer event simply starts a fresh stroke. <2 points means
    // the stroke is effectively a tap and is safe to discard.
    final isStylusCancel = event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    // A cancelled stylus pointer never gets a PointerUp: clear the flag here
    // too, or it stays stuck true and keeps blocking zoom + treating every
    // touch as palm until the pen touches down again.
    if (isStylusCancel) stylusDown = false;
    // A shape the pen held still for is already shown as recognised (its
    // stroke points are gone): keep it, as lifting the pen would. Safari can
    // cancel a pen that rests in place.
    if (isStylusCancel && heldShape) {
      activeStroke.clear();
      ref.read(canvasProvider.notifier).commitRecognizedShape();
      _markStrokeEnded('pointerCancel.shapeCommit');
      _strokeDbg('CANCEL_RESCUED shape kind=${event.kind.name}');
      return;
    }
    if (isStylusCancel &&
        activeStroke.isActive &&
        activeStroke.points.length >= 2) {
      final points = activeStroke.snapshotForCommit();
      activeStroke.clear();
      ref.read(canvasProvider.notifier).commitAndEndStroke(points);
      _markStrokeEnded('pointerCancel.committedStylus');
      _strokeDbg('CANCEL_RESCUED kind=${event.kind.name} pts=${points.length}');
      // Restore barrel button state if needed before returning
      if (barrelButtonOverride) {
        barrelButtonOverride = false;
        _barrelAwaitingContact = false;
        clearPenHover();
        if (barrelButtonPreviousTool != null) {
          ref.read(canvasProvider.notifier).setTool(barrelButtonPreviousTool!);
          barrelButtonPreviousTool = null;
        }
      }
      return;
    }
    // Cancel any in-progress stroke or lasso
    if (activeStroke.isActive) {
      activeStroke.clear();
      ref.read(canvasProvider.notifier).cancelStroke();
      _markStrokeEnded('pointerCancel.stroke');
    }
    if (lassoPath.isActive) {
      lassoPath.clear();
    }
    // Eraser and shape keep their gesture in the state: left there, the eraser
    // cursor holds back autosave and pulls. What was erased stays.
    final cut = ref.read(canvasProvider);
    if (cut != null && !barrelButtonOverride) {
      if (cut.eraserCursorPos != null) {
        ref.read(canvasProvider.notifier).endStroke();
      } else if (cut.currentTool == CanvasTool.shape) {
        ref.read(canvasProvider.notifier).cancelStroke();
      }
    }
    // Restore barrel button state
    if (barrelButtonOverride) {
      final live = ref.read(canvasProvider);
      if (live != null && EditorPointerController.isEraserTool(live.currentTool)) {
        ref.read(canvasProvider.notifier).endStroke();
      }
      barrelButtonOverride = false;
      _barrelAwaitingContact = false;
      clearPenHover();
      if (barrelButtonPreviousTool != null) {
        ref.read(canvasProvider.notifier).setTool(barrelButtonPreviousTool!);
        barrelButtonPreviousTool = null;
      }
    }
  }
}
