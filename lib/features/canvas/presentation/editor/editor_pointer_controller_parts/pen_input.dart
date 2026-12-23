part of '../editor_pointer_controller.dart';

extension EditorPointerPenInput on EditorPointerController {
  /// Pressure for the active pen sample, with the Linux fallback applied.
  ///
  /// On Linux the GTK embedder always reports `event.pressure == 0` for a
  /// stylus (flutter#63209), so we substitute the latest real pressure the
  /// native bridge captured. Everywhere else (and when no fresh bridge
  /// sample exists) we return the raw event pressure unchanged — devices
  /// that genuinely have no pressure (mouse) keep returning 0 so the
  /// notifier's velocity-synth path still kicks in.
  double penPressure(PointerEvent event) {
    final p = _rawPenPressure(event);
    // Pressure switched off: a fixed value, the one strokes without
    // pressure start from, so every pen stroke gets the same width. A pen's
    // zero samples get it too: the Apple Pencil can report 0 as it leaves
    // the glass at the end of a fast stroke, and passing those through
    // still tapered the stroke's end. A mouse or a finger keeps its 0 (no
    // pressure at all), which the live stroke turns into speed-based width.
    if (!ref.read(appSettingsProvider).pressureWidth &&
        (p > 0 || EditorPointerController.isPenEvent(event))) {
      return 0.6;
    }
    return p;
  }

  double _rawPenPressure(PointerEvent event) {
    final raw = _normalizedEventPressure(event);
    if (raw > 0.0 || kIsWeb || !io.Platform.isLinux) return raw;
    final bridged = LinuxPenPressure.latest();
    return bridged > 0 ? bridged : raw;
  }

  /// True when this `kind == mouse` event is really a stylus that GDK
  /// mislabelled as a generic pointer.
  ///
  /// Flutter's GTK embedder classifies a pointer from
  /// `gdk_device_get_source()` (fl_view.cc `get_pointer_device_kind`).
  /// Many touchscreen digitizers and driverless tablets (Gaomon / Huion /
  /// XP-Pen, and some Wacom-AES panels on Wayland + Xwayland) report
  /// `GDK_SOURCE_MOUSE`, so their pen arrives as `PointerDeviceKind.mouse`
  /// even in modern Flutter. Left unhandled, a tip-down on a drawing tool
  /// falls into the mouse-as-selector path (see `onPointerDown`) and never
  /// draws — the pen hovers the cursor but can't ink (issue on Fedora
  /// Wayland / Xwayland).
  ///
  /// The native bridge ([LinuxPenPressure]) reads `GDK_AXIS_PRESSURE` off
  /// the raw event regardless of the mislabelled source, so a non-zero
  /// bridged pressure is a positive "the tip is pressing" signal a real
  /// mouse can never produce (a mouse has no pressure axis, so the bridge
  /// stays at -1/0). We treat such an event as a stylus so it draws.
  bool _linuxPenAsMouse(PointerEvent event) {
    if (kIsWeb || !io.Platform.isLinux) return false;
    if (event.kind != PointerDeviceKind.mouse) return false;
    return LinuxPenPressure.latest() > 0;
  }

  /// `PointerEvent.pressure` rescaled to the 0..1 range the whole app
  /// assumes.
  ///
  /// The Windows embedder forwards the RAW digitizer pressure (0..1024,
  /// `pressure_max = kMaxPenPressure = 1024` in the engine's
  /// flutter_window.cc) instead of a normalized value, so a stylus event
  /// arrives with pressure ≈ 300–900 — every width-modulation curve
  /// downstream clamps that to "always max" and strokes come out at a
  /// constant thickness. Rescale by pressureMin/Max only on Windows:
  /// iOS deliberately reports max ≈ 6.67 with 1.0 = "normal press", and
  /// rescaling there would flatten Apple Pencil strokes.
  double _normalizedEventPressure(PointerEvent event) {
    // Web on iPad: Safari hands out the Pencil's force already divided by
    // its full scale (0..1), while the native iOS embedder passes the raw
    // force (0..maximumPossibleForce ≈ 4.17) and everything downstream —
    // smoothing, the renderer's width curve — is tuned on that. Undo
    // Safari's normalisation so a stroke has the same weight as in the app.
    if (kIsWeb &&
        isWebTouchDevice &&
        (event.kind == PointerDeviceKind.stylus ||
            event.kind == PointerDeviceKind.invertedStylus)) {
      return event.pressure * EditorPointerController._applePencilMaxForce;
    }
    if (!kIsWeb && io.Platform.isWindows && event.pressureMax > 1.0) {
      final range = event.pressureMax - event.pressureMin;
      if (range > 0) {
        return ((event.pressure - event.pressureMin) / range)
            .clamp(0.0, 1.0)
            .toDouble();
      }
    }
    return event.pressure;
  }

  /// Web palm handling at pointer-down. Returns true when [event] is a palm
  /// and must be dropped.
  bool _webPalmDown(PointerEvent event) {
    if (!kIsWeb) return false;
    if (EditorPointerController.isPenEvent(event)) {
      _lastStylusAt = DateTime.now();
      if (_webTouchPointers.isEmpty) return false;
      // The palm got there first. Undo whatever it started (a finger
      // stroke, a pan) and hand the canvas to the pen.
      if (activeStroke.isActive && deferredCommitPoints == null) {
        activeStroke.clear();
        ref.read(canvasProvider.notifier).cancelStroke();
      }
      _isTouchPanning = false;
      cancelLongPressTimer();
      _activePointers = max(0, _activePointers - _webTouchPointers.length);
      ignoredPalmPointers.addAll(_webTouchPointers);
      _webTouchPointers.clear();
      return false;
    }
    if (event.kind == PointerDeviceKind.touch) {
      if (stylusDown || webPenRecentlyActive) {
        ignoredPalmPointers.add(event.pointer);
        _strokeDbg('PALM dropped p=${event.pointer}');
        return true;
      }
      _webTouchPointers.add(event.pointer);
    }
    return false;
  }

  /// Whether touch pans (true) or draws like the stylus (false); see
  /// [AppSettings.fingerPans].
  bool effectiveStylusOnly() => ref.read(appSettingsProvider).fingerPans;

  /// A stylus event on a phone/tablet: the first one ever switches fingers
  /// to moving the page, unless the user already chose.
  void noteStylus(PointerEvent e) {
    if (!isTouchPlatform ||
        (e.kind != PointerDeviceKind.stylus &&
            e.kind != PointerDeviceKind.invertedStylus) ||
        ref.read(appSettingsProvider).stylusSeen) {
      return;
    }
    if (ref.read(appSettingsProvider.notifier).noteStylusSeen()) {
      onStylusSwitch?.call();
    }
  }

  /// A finger dragged far enough to mean it: [hintFingerPan], once per drag.
  void _hintFingerPan(PointerEvent event) {
    final from = _handDownPos;
    if (from == null ||
        event.kind != PointerDeviceKind.touch ||
        !isTouchPlatform ||
        (event.position - from).distance <= 24) {
      return;
    }
    _handDownPos = null;
    hintFingerPan();
  }

  bool _shouldTouchPan(PointerDeviceKind kind, CanvasTool tool) {
    return effectiveStylusOnly() && kind == PointerDeviceKind.touch && _isDrawLikeTool(tool);
  }

  // Out-of-contact pen sample: some Linux stacks send proximity as
  // PointerMoveEvent without the contact bit instead of PointerHoverEvent.
  bool _isPenHoverSample(PointerEvent event) {
    if (event.kind != PointerDeviceKind.stylus &&
        event.kind != PointerDeviceKind.invertedStylus) {
      return false;
    }
    return event is PointerHoverEvent ||
        (event is PointerMoveEvent &&
            !penTipTouches(event.buttons, downMayPrecedeContact: true));
  }

  void updatePenHover(PointerEvent event, CanvasState? state) {
    noteStylus(event);
    if (EditorPointerController.isPenEvent(event)) _lastPenActivity = DateTime.now();
    // Tip down (a barrel press may have been the pointer-down) or another
    // device: no hover hint.
    if (!_isPenHoverSample(event)) {
      clearPenHover();
      return;
    }
    final buttonTool = penButtonTool(event);
    final tool = state?.currentTool;
    final PenHoverHint? hint = buttonTool != null
        ? EditorPointerController.isEraserTool(buttonTool)
            ? PenHoverHint.eraser
            : buttonTool == CanvasTool.pan
                ? PenHoverHint.hand
                : PenHoverHint.lasso
        : tool == null
                ? null
                : EditorPointerController.isEraserTool(tool)
                    ? PenHoverHint.eraser
                    : tool == CanvasTool.lasso
                        ? PenHoverHint.lasso
                        : null;
    if (hint == null) {
      clearPenHover();
      return;
    }
    if (kIsWeb) {
      // Right after a lift it is the tap's leftover, not a hover. A pen that
      // really hovers keeps sending samples, so the badge stays up for it.
      final up = _webPenUpAt;
      if (up != null &&
          DateTime.now().difference(up) < const Duration(milliseconds: 150)) {
        return;
      }
      webPenHoverTimer?.cancel();
      webPenHoverTimer =
          Timer(const Duration(milliseconds: 300), clearPenHover);
    }
    _penHoverPointer = event.pointer;
    penHoverBarrel = buttonTool != null;
    penHoverButtonTool = buttonTool;
    penHoverHint = hint;
    penHoverPos.value = _stylusLocalPosition(event);
  }

  void clearPenHover() {
    webPenHoverTimer?.cancel();
    webPenHoverTimer = null;
    _penHoverPointer = null;
    penHoverBarrel = false;
    penHoverButtonTool = null;
    penHoverPos.value = null;
  }

  /// Event position for drawing, upgraded to the digitizer's sub-pixel
  /// precision on Windows when the native bridge has a fresh in-contact
  /// sample (see [WindowsPenSubpixel]). The 3-px sanity gate discards a
  /// sample that belongs to a different moment than this event (channel
  /// vs pointer-queue ordering hiccup) — falling back to the quantized
  /// position is always safe.
  Offset _stylusLocalPosition(PointerEvent event) {
    if (kIsWeb || !io.Platform.isWindows) return event.localPosition;
    if (event.kind != PointerDeviceKind.stylus &&
        event.kind != PointerDeviceKind.invertedStylus) {
      return event.localPosition;
    }
    final sample = WindowsPenSubpixel.latestFresh();
    if (sample == null) return event.localPosition;
    final box =
        canvasStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return event.localPosition;
    final local = box.globalToLocal(sample);
    if ((local - event.localPosition).distance > 3.0) {
      return event.localPosition;
    }
    return local;
  }
}
