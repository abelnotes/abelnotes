part of '../editor_pointer_controller.dart';

extension EditorPointerPointerDown on EditorPointerController {
  void onPointerDown(PointerEvent event, CanvasState state, Size canvasSize) {
    clearPenHover();
    noteStylus(event);
    if (EditorPointerController.isPenEvent(event)) _lastPenActivity = DateTime.now();
    state = _handToolAdjust(event, state);
    // Gaomon driverless: barrel-held + tip-contact arrives as a
    // synth mouse event in parallel with the suppressed pen stream.
    // For the lower barrel it's WM_MBUTTONDOWN (kind=mouse,
    // buttons=0x4 = middle); for the upper barrel it's
    // WM_LBUTTONDOWN (kind=mouse, buttons=0x1 = left). Either way
    // the C++ bridge has already switched tool and is driving the
    // gesture via `onBarrelPen` — we don't want the synth click
    // ALSO landing in the regular pointer flow (would start a
    // phantom stroke / pan at the cursor location). Drop any
    // non-zero-button mouse DOWN while a barrel override is active.
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons != 0 &&
        activeNativeBarrel != null) {
      _suppressedSynthBarrelPointers.add(event.pointer);
      return;
    }
    if (_webPalmDown(event)) return;
    _activePointers++;
    _panAnchorFromPinch = false;
    lastPointerWasMouse = event.kind == PointerDeviceKind.mouse;

    // A pen/touch interaction reverts the cursor to the tool default (so a
    // stale mouse-selection arrow doesn't linger while drawing with the pen).
    if (event.kind != PointerDeviceKind.mouse &&
        mouseHoverCursor.value != null) {
      mouseHoverCursor.value = null;
    }

    // ── Mouse LEFT button = pure SELECTION device (it never draws) ──
    // While a drawing tool is active, a left-click selects instead of drawing:
    //   1. over PDF text   → text selection (drag to extend);
    //   2. over an element → select it (single click skips the locked PDF page;
    //      a DOUBLE-click grabs even the locked page/image);
    //   3. empty space     → marquee (drag) / deselect (click).
    // Only the LEFT button: the middle button still pans (handled below) and
    // the right button still opens the context menu. The pen/touch keep drawing.
    //
    // The literal lasso tool always qualifies, independent of `mouseDraws`:
    // that flag only redirects an INK tool into acting as a selector, and
    // code paths that set `currentTool` directly (e.g. PDF import lands on
    // CanvasTool.lasso via addImageElement) don't go through _pickTool, so
    // mouseDraws can be stale-true while the tool is already lasso. Without
    // this, the PDF-text hit-test below was unreachable right after import
    // — the single moment a user is most likely to try selecting text —
    // and a click there fell through to the plain marquee-only lasso path
    // further down, which never checks for PDF text at all.
    // Pending paste placement via mouse LEFT click. Must run BEFORE the
    // selection/marquee block below: that block returns for every left click
    // on a drawing/lasso tool, so it swallowed the click and the touch/pen
    // tap-to-place check further down was never reached on desktop — the
    // "tap to place the copy" banner did nothing when clicked with a mouse.
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons == kPrimaryMouseButton &&
        state.pendingPaste &&
        state.clipboard != null) {
      final pagePos = toPageCoords(event.localPosition, state, canvasSize);
      final n = ref.read(canvasProvider.notifier);
      n.paste(at: pagePos);
      n.cancelPendingPaste();
      return;
    }

    // Pending symbol placement via mouse LEFT click — the same hole the paste
    // branch above plugs, and for the same reason: the marquee block below
    // returns on every left click with a drawing/lasso tool armed, so the
    // touch/pen placement check further down never ran on desktop. The
    // "tocca per posizionare" banner appeared and the click did nothing.
    // Nothing arms pendingSymbol today (the library places on tap instead),
    // but leaving the path broken is how it silently breaks again.
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons == kPrimaryMouseButton &&
        state.pendingSymbol != null) {
      final pagePos = toPageCoords(event.localPosition, state, canvasSize);
      ref.read(canvasProvider.notifier).insertSymbol(state.pendingSymbol!, pagePos);
      return;
    }

    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons == kPrimaryMouseButton &&
        !_linuxPenAsMouse(event) &&
        (state.currentTool == CanvasTool.lasso ||
            (!ref.read(appSettingsProvider).mouseDraws &&
                EditorPointerController.mouseSelectTools.contains(state.currentTool)))) {
      final pagePos = toPageCoords(event.localPosition, state, canvasSize);
      final notif = ref.read(canvasProvider.notifier);
      final isDouble = _isDoubleTap(event.localPosition);

      // 1. PDF text under the cursor → text selection.
      final sel = ensurePdfTextSel(state);
      if (sel != null && !sel.isEmpty && sel.isOverText(pagePos)) {
        _pdfTextDragActive = true;
        sel.begin(pagePos);
        return;
      }
      sel?.clear();

      // 1b. Press INSIDE an existing marquee/lasso selection → drag it.
      // Without this the fall-through below treats the press as "empty
      // space", clears the selection and starts a new marquee — making a
      // mouse-made selection impossible to move.
      if (state.lassoSelection != null) {
        final lassoSel = state.lassoSelection!;
        final bounds = lassoSel.bounds
            .translate(lassoSel.dragOffset.dx, lassoSel.dragOffset.dy);
        if (bounds.inflate(10).contains(pagePos)) {
          _isDraggingSelection = true;
          _lastLassoDragPos = pagePos;
          // Snapshot the current Riverpod transform so drag deltas
          // accumulate locally (same contract as the lasso-tool branch).
          lassoTransform.begin(
            dragOffset: lassoSel.dragOffset,
            rotation: lassoSel.rotation,
            scale: lassoSel.scale,
          );
          return;
        }
      }

      // 2. An element under the cursor → select it. Single click skips the
      //    locked PDF raster (so you can annotate/marquee over the page);
      //    a double click includes it (to grab the whole page/image).
      final elId = ElementHitTest.findElementAt(state, pagePos, skipLocked: !isDouble);
      if (elId != null) {
        // Double-click a text element → open the rich text editor (the topmost
        // text under the cursor must be the hit element, i.e. not behind an
        // image). Single click still just selects it.
        if (isDouble) {
          final txt = ElementHitTest.findTextElementAt(state, pagePos);
          if (txt != null && txt.id == elId) {
            handleTextTool(event.localPosition, state, canvasSize);
            return;
          }
          // A math element: its LaTeX editor.
          final math = state.currentPage?.layers.content
              .whereType<MathElement>()
              .where((e) => e.id == elId)
              .firstOrNull;
          if (math != null) {
            notif.selectElement(elId);
            editMath(math);
            return;
          }
        }
        notif.selectElement(elId);
        return;
      }

      // 3. Empty space → start a marquee (drives the lasso path directly; its
      //    preview renders without switching the dock tool). A click with no
      //    drag commits an empty polygon ⇒ deselect.
      if (state.selectedElementId != null) notif.deselectElement();
      if (state.lassoSelection != null) notif.clearSelection();
      notif.clearLassoPath();
      lassoPath.start(pagePos,
          minStep: 3 * _pageUnitsPerScreenPx(state, canvasSize));
      _mouseSelecting = true;
      return;
    }

    // Track stylus presence so we can suppress palm-triggered long-press
    if (event.kind == PointerDeviceKind.stylus || event.kind == PointerDeviceKind.invertedStylus) {
      // Debug: log every stylus-down with the gap from the previous stroke
      // end. A short gap (<200 ms) right after a non-UP end (cancel / commit
      // mid-stroke) is the smoking gun for a "stroke break".
      final now = DateTime.now();
      final gapMs = _strokeEndedAt == null
          ? -1
          : now.difference(_strokeEndedAt!).inMilliseconds;
      final isBreakSusp = gapMs >= 0 && gapMs < 200 && _lastStrokeEndReason != 'pointerUp.commit';
      // Distance from the previous deferred-commit position, if any. Logs
      // even when no continuation happens — helps tune EditorPointerController._deferStylusPx if
      // a break sneaks past the threshold.
      String distStr = '';
      if (deferredCommitLastScreenPos != null) {
        final d = (event.position - deferredCommitLastScreenPos!).distance;
        distStr = ' deferDist=${d.toStringAsFixed(1)}px';
      }
      _strokeDbg(
        'DOWN stylus p=${event.pointer} t=${event.timeStamp.inMilliseconds}ms '
        'gap=${gapMs}ms prevEnd=$_lastStrokeEndReason '
        'tool=${state.currentTool.name} '
        'active=${activeStroke.isActive} '
        'activePointers=$_activePointers$distStr'
        '${isBreakSusp ? " BREAK_SUSPECTED" : ""} '
        'adjusting=${state.isAdjustingRecognized} '
        'shape=${state.recognizedShape?.shapeType} '
        'selected=${state.selectedElementId != null} '
        'lasso=${state.lassoSelection != null} '
        'paste=${state.pendingPaste}',
      );

      // ── Continuation check (iPad spurious Up→Down) ──
      //
      // If we just deferred a commit, see if this DOWN is close enough in
      // time and space to be the resumption of the same stroke. If so,
      // cancel the deferred commit and skip the rest of the DOWN handling
      // — the notifier is already active with the buffered points (we
      // intentionally never cleared it on PointerUp), so the next move
      // event simply appends to the existing live stroke. Without this
      // iPad / Apple Pencil produces visible mid-letter breaks because
      // the OS occasionally emits a spurious UP+DOWN pair (sample
      // dropout / pressure threshold / pointer rebatching).
      final deferredPts = deferredCommitPoints;
      if (deferredPts != null && deferredCommitAt != null && deferredCommitLastScreenPos != null) {
        final defGapMs = now.difference(deferredCommitAt!).inMilliseconds;
        final defDist = (event.position - deferredCommitLastScreenPos!).distance;
        if (defGapMs < EditorPointerController._deferStylusMs && defDist < EditorPointerController._deferStylusPx) {
          deferredCommitTimer?.cancel();
          deferredCommitTimer = null;
          deferredCommitPoints = null;
          deferredCommitAt = null;
          deferredCommitLastScreenPos = null;
          _justContinuedFromDefer = true;
          _strokeDbg(
            'CONTINUATION p=${event.pointer} '
            'gap=${defGapMs}ms dist=${defDist.toStringAsFixed(1)}px '
            'liveStrokePts=${activeStroke.points.length}',
          );
          stylusDown = true;
          cancelLongPressTimer();
          return;
        }
        // Out of range → flush the pending commit before starting a new one
        flushDeferredCommit();
      }

      stylusDown = true;
      cancelLongPressTimer(); // kill any pending palm long-press immediately
    }

    if (_activePointers >= 2) {
      // Palm rejection: if a stylus is already drawing and the incoming
      // second pointer is a touch (the user's wrist landing on the screen
      // while writing), DO NOT treat this as a pinch-to-zoom. Previously
      // we cancelled the active stroke here the moment the palm touched
      // down, which wiped the first few strokes the user had just drawn.
      // Instead, ignore the palm touch entirely — the Listener keeps
      // feeding stylus moves to onPointerMove, and the scale handlers
      // below also early-return while stylusDown is true.
      if (stylusDown && event.kind == PointerDeviceKind.touch) {
        // Un-count the palm: leaving it in _activePointers blocks every
        // subsequent stylus move (>= 2 guard in onPointerMove) and
        // suppresses the pen-up commit. Its own UP/CANCEL is skipped via
        // ignoredPalmPointers so the counter stays balanced.
        _activePointers = max(0, _activePointers - 1);
        ignoredPalmPointers.add(event.pointer);
        cancelLongPressTimer();
        return;
      }
      // True multi-touch (two fingers, no stylus): pinch-to-zoom gesture.
      _strokeDbg('MULTITOUCH p=${event.pointer} kind=${event.kind.name} '
          'activePointers=$_activePointers');
      if (activeStroke.isActive) {
        activeStroke.clear();
        ref.read(canvasProvider.notifier).cancelStroke();
      }
      _isTouchPanning = false;
      _handDownPos = null; // a pinch, not a finger trying to write
      cancelLongPressTimer();
      return;
    }

    // Ctrl/Cmd + click on a text element that contains a URL → open the
    // link in the system browser instead of drawing. Mouse-only (Ctrl+click
    // is a desktop interaction); the tip-down keeps drawing as normal.
    if (event.kind == PointerDeviceKind.mouse &&
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed)) {
      final linkPos = toPageCoords(event.localPosition, state, canvasSize);
      if (tryOpenLinkAt(state, linkPos)) return;
    }

    final tool = state.currentTool;

    // Middle mouse button → always pan, EXCEPT when a native barrel
    // override is active. Reason: a Gaomon driverless pen reports
    // "barrel held + tip in contact" as a synthesised middle-mouse
    // click. Without the guard, the existing middle-mouse-pan branch
    // swallows the pen tip touch before the lasso/eraser branch
    // could pick it up — the toolbar already shows lasso (the C++
    // bridge switched it on the barrel press) but the tap goes
    // into pan mode and the lasso never starts.
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons == kMiddleMouseButton &&
        activeNativeBarrel == null) {
      _isTouchPanning = true;
      _lastFocalPoint = event.position;
      return;
    }

    // Stylus barrel buttons — OneNote-style temporary tool override.
    //
    // Driver landscape:
    //   - Wacom EMR / Surface / Galaxy: bits 0x02 / 0x04 on the
    //     standard buttons mask (`kPrimaryStylusButton`,
    //     `kSecondaryStylusButton`).
    //   - Gaomon (and most off-brand Huion-derived drivers) on
    //     Windows: the UPPER side button switches the pointer kind
    //     to `PointerDeviceKind.invertedStylus` (the same signal a
    //     pen's flip-eraser end emits). The LOWER button is exposed
    //     by their driver as a configurable shortcut — by default
    //     "Right click" — which Flutter still routes to a stylus
    //     PointerDown with bit 0x02 set.
    //   - Apple Pencil 2: no buttons, only double-tap (ignored
    //     here; covered separately).
    //
    // We accept BOTH paths: invertedStylus kind for the upper
    // override, and the bit-mask test for the lower. Bitmask (not
    // strict equality) is required because contact + barrel report
    // the OR — `0x03` or `0x05` — never the raw barrel bit alone.
    //
    //   - eraser end → eraser
    //   - upper / lower barrel → the tool set in Settings (default eraser /
    //     lasso), see [penButtonTool]
    //
    // Pending modal states (pendingSymbol / selectedElement /
    // lassoSelection) get "escape first" — either path cancels the
    // modal instead of switching tool.
    if (event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus) {
      final buttonTool = penButtonTool(event);
      if (buttonTool != null) {
        // Escape pending modal states first (any button).
        if (state.pendingSymbol != null) {
          ref.read(canvasProvider.notifier).clearPendingSymbol();
          return;
        }
        if (state.selectedElementId != null) {
          ref.read(canvasProvider.notifier).deselectElement();
          return;
        }
        if (state.lassoSelection != null) {
          ref.read(canvasProvider.notifier).clearSelection();
          return;
        }

        final pagePos = toPageCoords(event.localPosition, state, canvasSize);
        barrelButtonOverride = true;
        barrelButtonPreviousTool = state.currentTool;

        // The eraser keeps the user's last picked sub-mode (per-stroke vs
        // per-area) so it feels like the dock button.
        ref.read(canvasProvider.notifier).setTool(buttonTool);
        if (!penTipTouches(event.buttons,
            downMayPrecedeContact: EditorPointerController._downMayPrecedeContact)) {
          // Pressed while hovering: switch now, act once the tip touches.
          _barrelAwaitingContact = true;
          return;
        }
        _beginBarrelGesture(pagePos, event.position);
        return;
      }
    }

    final pagePos =
        toPageCoords(_stylusLocalPosition(event), state, canvasSize);
    final normPressure = _normalizedEventPressure(event);
    final pressure = normPressure > 0 ? normPressure : 0.5;

    // Touch pan: only if no selected image is under the finger
    if (_shouldTouchPan(event.kind, tool)) {
      // If there's a selected element and we're touching it, let the overlay handle it
      if (state.selectedElementId != null) {
        final selBounds = ElementHitTest.getSelectedElementBounds(state);
        // Expand bounds to include the action bar and handles above the element.
        // The action bar sits ~92px above in screen coords; convert to page coords.
        final scale = state.zoom * getRenderScale(state, canvasSize);
        final topPadding = 100.0 / scale; // action bar + rotation handle
        final sidePadding = 20.0 / scale; // resize handles
        final extendedBounds = selBounds == null ? null : Rect.fromLTRB(
          selBounds.left - sidePadding,
          selBounds.top - topPadding,
          selBounds.right + sidePadding,
          selBounds.bottom + sidePadding,
        );
        if (extendedBounds != null && extendedBounds.contains(pagePos)) {
          // Fall through to selected element handling below
        } else {
          // Double-tap on an image to select it (single tap just pans)
          if (_isDoubleTap(event.localPosition)) {
            final tappedImage = ElementHitTest.findImageOrShapeAt(state, pagePos);
            if (tappedImage != null) {
              ref.read(canvasProvider.notifier).selectElement(tappedImage);
              return;
            }
          }
          // Tapped away from selection and no other image → deselect
          ref.read(canvasProvider.notifier).deselectElement();
          _isTouchPanning = true;
          _lastFocalPoint = event.position;
          _handDownPos = event.position;
          // Don't show context menu if stylus is actively drawing (palm rest)
          if (!activeStroke.isActive) {
            _startLongPressTimer(event.position, event.localPosition, state, canvasSize);
          }
          return;
        }
      } else {
        // No selection — double-tap an image to select it
        if (_isDoubleTap(event.localPosition)) {
          final tappedImage = ElementHitTest.findImageOrShapeAt(state, pagePos);
          if (tappedImage != null) {
            ref.read(canvasProvider.notifier).selectElement(tappedImage);
            return;
          }
        }
        _isTouchPanning = true;
        _lastFocalPoint = event.position;
        _handDownPos = event.position;
        // Don't show context menu if stylus is actively drawing (palm rest)
        if (!activeStroke.isActive) {
          _startLongPressTimer(event.position, event.localPosition, state, canvasSize);
        }
        return;
      }
    }

    // Pending symbol placement: tap to place symbol at this position
    if (state.pendingSymbol != null) {
      ref.read(canvasProvider.notifier).insertSymbol(state.pendingSymbol!, pagePos);
      return;
    }

    // Pending paste placement: tap to place duplicated/pasted content here
    if (state.pendingPaste && state.clipboard != null) {
      ref.read(canvasProvider.notifier).paste(at: pagePos);
      ref.read(canvasProvider.notifier).cancelPendingPaste();
      return;
    }

    // If we're in shape adjustment mode, user is adjusting the recognized shape
    if (state.isAdjustingRecognized && state.recognizedShape != null) {
      ref.read(canvasProvider.notifier).startAdjustRecognized(pagePos);
      return;
    }

    if (tool == CanvasTool.image) {
      pickAndInsertImage(pagePos);
      return;
    }

    if (tool == CanvasTool.pan) {
      _lastFocalPoint = event.position;
      _handDownPos = event.position;
      // A finger on Hand never writes: holding it opens the menu.
      if (event.kind == PointerDeviceKind.touch) {
        _startLongPressTimer(event.position, event.localPosition, state, canvasSize);
      }
      return;
    }

    if (tool == CanvasTool.text) {
      handleTextTool(event.localPosition, state, canvasSize);
      return;
    }

    // If there's a selected element, handle tap interactions.
    // For draw tools: stylus/tablet pen deselects and draws through; plain mouse can interact.
    // For non-draw tools: all input devices can interact.
    if (state.selectedElementId != null) {
      final isPenLikeDevice = event.kind == PointerDeviceKind.stylus ||
          (event.kind == PointerDeviceKind.mouse && event.pressure > 0) ||
          _linuxPenAsMouse(event) ||
          (event.kind == PointerDeviceKind.touch && !effectiveStylusOnly());
      // The lasso counts as "draw-like" everywhere else, but it is a
      // SELECTION tool: a pen or finger landing on the current selection
      // means "move this", never "deselect and mark here". Without the
      // exclusion, a symbol dropped into selection mode (insertSymbol arms
      // the lasso and selects the new element) deselected itself the instant
      // it was touched, so it could be seen selected but never dragged.
      // Mouse users never hit this — a pressure-less mouse isn't pen-like.
      final drawsThrough = _isDrawLikeTool(tool) && tool != CanvasTool.lasso;
      if (drawsThrough && isPenLikeDevice) {
        // Stylus/tablet pen in draw mode: deselect image and proceed to draw
        ref.read(canvasProvider.notifier).deselectElement();
      } else {
        final selBounds = ElementHitTest.getSelectedElementBounds(state);
        // Expand bounds to include action bar/handles above
        final scale = state.zoom * getRenderScale(state, canvasSize);
        final topPad = 100.0 / scale;
        final sidePad = 20.0 / scale;
        final extended = selBounds == null ? null : Rect.fromLTRB(
          selBounds.left - sidePad,
          selBounds.top - topPad,
          selBounds.right + sidePad,
          selBounds.bottom + sidePad,
        );
        if (extended != null && extended.contains(pagePos)) {
          // Let ImageHandleOverlay or selection tool handle this interaction
          return;
        }
        // Tapped outside selection — deselect. Return so a plain-mouse
        // deselect click doesn't fall through and start a 1-point stroke
        // (the stray "black dot on deselect" the user reported)...
        ref.read(canvasProvider.notifier).deselectElement();
        // ...except for the lasso, which must still open a fresh marquee
        // from this point: returning here would make the first drag after
        // a deselect do nothing at all.
        if (tool != CanvasTool.lasso) return;
      }
    }

    // Check if tapping an image/shape to select it
    if (tool == CanvasTool.lasso) {
      // Check existing selection drag
      if (state.lassoSelection != null) {
        final sel = state.lassoSelection!;
        final bounds = sel.bounds.translate(sel.dragOffset.dx, sel.dragOffset.dy);
        if (bounds.inflate(10).contains(pagePos)) {
          _isDraggingSelection = true;
          _lastLassoDragPos = pagePos;
          // Snapshot the current Riverpod transform so subsequent drag
          // deltas accumulate locally — no per-frame Riverpod rebuild.
          lassoTransform.begin(
            dragOffset: sel.dragOffset,
            rotation: sel.rotation,
            scale: sel.scale,
          );
          return;
        }
      }
    }

    // Check if double-tapping on an image/shape → select it.
    // MUST run before tool-specific early returns below (eraser/shape/lasso),
    // otherwise double-click is swallowed by the lasso path start for lasso,
    // and by the stroke start for eraser/shape.
    //
    // For non-draw tools (lasso/pan/text): check images and shapes.
    // For draw tools: only select images (not shapes) if input is a plain mouse
    // (no pressure), so stylus and tablet pens always draw through images.
    {
      final bool shouldCheckImageTap;
      if (tool == CanvasTool.lasso || tool == CanvasTool.pan || tool == CanvasTool.text) {
        shouldCheckImageTap = true;
      } else if (_isDrawLikeTool(tool) &&
                 event.kind == PointerDeviceKind.mouse &&
                 event.pressure <= 0 &&
                 !_linuxPenAsMouse(event)) {
        shouldCheckImageTap = true;
      } else {
        shouldCheckImageTap = false;
      }
      if (shouldCheckImageTap && _isDoubleTap(event.localPosition)) {
        final onlyImages = _isDrawLikeTool(tool);
        final tappedImageOrShape = ElementHitTest.findImageOrShapeAt(state, pagePos, imagesOnly: onlyImages);
        if (tappedImageOrShape != null) {
          ref.read(canvasProvider.notifier).selectElement(tappedImageOrShape);
          return;
        }
      }
    }

    // Starting any pen/eraser/shape gesture dismisses a PDF text selection.
    if (tool != CanvasTool.lasso &&
        tool != CanvasTool.pan &&
        tool != CanvasTool.text) {
      ensurePdfTextSel(state)?.clear();
    }

    // Eraser: only erase, don't start a stroke visual
    if (tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke) {
      ref.read(canvasProvider.notifier).startStroke(pagePos, pressure);
      return;
    }

    // Laser pointer: append to the fading-trail notifier ONLY. Never
    // touches Riverpod, never commits a stroke; the trail evaporates
    // on its own after a couple of seconds. start:true marks this as
    // the first point of a new gesture so the painter doesn't bridge
    // it with a long straight line from the previous stroke's end.
    if (tool == CanvasTool.laser) {
      laserStroke.addPoint(pagePos, start: true);
      return;
    }

    // Shape tool: only set start pos, no visual stroke
    if (tool == CanvasTool.shape) {
      ref.read(canvasProvider.notifier).startStroke(pagePos, pressure);
      return;
    }

    // Lasso tool: only track via provider (no visual pen stroke).
    // ORDER MATTERS: bake+clear the previous selection BEFORE starting the new
    // lasso path. Otherwise the render engine paints one frame with the stale
    // selection bounds (still carrying the previous dragOffset) while the new
    // path already contains its first point — the user perceives this as the
    // new lasso "starting offset" from the true touch location.
    if (tool == CanvasTool.lasso) {
      ref.read(canvasProvider.notifier).clearLassoPath(); // bake previous + reset provider path
      lassoPath.start(pagePos,
          minStep: 3 * _pageUnitsPerScreenPx(state, canvasSize));
      // A finger lasso selects, never writes: held still, it opens the menu.
      if (event.kind == PointerDeviceKind.touch) {
        _startLongPressTimer(event.position, event.localPosition, state, canvasSize);
      }
      return;
    }

    // For pen/brush/highlighter only: pass the RAW pressure (incl. 0 for
    // mouse/touchpad) to the fast notifier. The notifier synthesises a
    // velocity-derived pseudo-pressure when the device reports no pressure,
    // restoring stroke modulation that's otherwise stuck at the 0.5
    // fallback. The provider keeps the 0.5 fallback for its own bookkeeping
    // (its activeStroke is overwritten on commit by the notifier's points).
    // A mouse-made marquee selection is transient: drawing with the pen
    // dismisses it so the dashed lasso doesn't linger on the page "forever".
    if (state.lassoSelection != null) {
      ref.read(canvasProvider.notifier).clearSelection();
    }
    final rawPressureForPen = penPressure(event);
    if (EditorPointerController.isPenEvent(event)) _strokeDbg('START stroke p=${event.pointer}');
    ref.read(canvasProvider.notifier).startStroke(pagePos, pressure);
    activeStroke.start(pagePos, rawPressureForPen,
        pageUnitsPerPx: _pageUnitsPerScreenPx(state, canvasSize),
        integerCoords: _onIntegerPixels(event.position),
        eventTime: kIsWeb ? event.timeStamp : null);
    _lastHoldCheckPos = pagePos;
  }
}
