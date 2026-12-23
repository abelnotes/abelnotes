part of '../canvas_screen.dart';

extension _CanvasScreenTools on _CanvasScreenState {
  /// A dock button was tapped by [kind]. The dock is part of the canvas as
  /// far as "which device is in the user's hand" goes: without this, hovering
  /// the mouse and then tapping the dock with the pen kept `mouseDraws`
  /// logic pointed at the mouse — so a pen tap on the ALREADY-ACTIVE pen
  /// button was read as "switch to pen" (the dock was masquerading as lasso
  /// for the mouse) and silently opted the mouse into drawing instead of
  /// opening the tool popup. `unknown` comes from the semantics/screen-reader
  /// path and says nothing about the physical device, so it's ignored.
  void _noteDockTapDevice(PointerDeviceKind kind) {
    if (kind == PointerDeviceKind.unknown) return;
    final isMouse = kind == PointerDeviceKind.mouse;
    if (_ptr.lastPointerWasMouse == isMouse) return;
    _ptr.lastPointerWasMouse = isMouse;
  }

  /// Explicit tool pick — dock tap or keyboard shortcut, as opposed to the
  /// transient barrel-button / native-barrel overrides (which restore
  /// afterwards and must NOT go through here). If the mouse was the last
  /// input to touch the canvas, picking an ink tool means "yes, draw with
  /// the mouse now" and picking lasso means "back to pure selection" — so
  /// `mouseDraws` always tracks the user's last deliberate choice instead of
  /// being a separate hidden toggle the toolbar selection can contradict.
  void _pickTool(CanvasTool tool) {
    // A pen-button lasso left its selection up with the pre-button tool to
    // come back on deselect; this pick deselects and must not be undone by it.
    if (_ptr.activeNativeBarrel == null) _ptr.nativeBarrelPreviousTool = null;
    if (!_ptr.barrelButtonOverride) _ptr.barrelButtonPreviousTool = null;
    ref.read(canvasProvider.notifier).setTool(tool);
    _ptr.notePickedTool(tool);
    ref.read(appSettingsProvider.notifier).setHandHintSeen();
    // Remembered across notebooks and restarts, so the editor reopens with
    // the tool the user last held instead of resetting under them.
    ref.read(appSettingsProvider.notifier).setLastTool(tool.name);
    if (_ptr.lastPointerWasMouse != true) return;
    if (EditorPointerController.mouseSelectTools.contains(tool)) {
      ref.read(appSettingsProvider.notifier).setMouseDraws(true);
    } else if (tool == CanvasTool.lasso) {
      ref.read(appSettingsProvider.notifier).setMouseDraws(false);
    }
  }

  /// Tool the editor arms when a notebook opens: the one the user last
  /// picked, else the pen. Palms are handled by [AppSettings.fingerPans]:
  /// fingers draw on a device without a stylus, and pan once one shows up.
  CanvasTool _startupTool() {
    final saved = ref.read(appSettingsProvider).lastTool;
    if (saved != null) {
      for (final t in CanvasTool.values) {
        if (t.name == saved) return t;
      }
    }
    return CanvasTool.pen;
  }

  void _applyStartupTool() {
    if (_startupToolApplied) return;
    _startupToolApplied = true;
    final tool = _startupTool();
    if (tool == ref.read(canvasProvider)?.currentTool) return;
    ref.read(canvasProvider.notifier).setTool(tool);
  }

  void _onFingerTap(int fingers) {
    if (!mounted || !ref.read(appSettingsProvider).tapUndo) return;
    final notif = ref.read(canvasProvider.notifier);
    if (notif.pagesLoading.value || notif.editBlocked) return;
    if (_undoWithFlash(redo: fingers != 2)) HapticFeedback.selectionClick();
  }

  bool _undoWithFlash({required bool redo}) {
    final notif = ref.read(canvasProvider.notifier);
    if (!(redo ? notif.canRedo : notif.canUndo)) return false;
    redo ? notif.redo() : notif.undo();
    final l10n = AppLocalizations.of(context);
    _flash(redo ? 'redo' : 'undo', redo ? l10n.csTapRedone : l10n.csTapUndone);
    return true;
  }

  void _flash(String icon, String label) {
    _tapFlash.value = (icon: icon, label: label, visible: true);
    _tapFlashTimer?.cancel();
    _tapFlashTimer = Timer(const Duration(milliseconds: 900), () {
      _tapFlash.value = (icon: icon, label: label, visible: false);
    });
  }

  void _watchToolChanges() {
    _toolChangeSub = ref.listenManual<CanvasTool?>(
      canvasProvider.select((s) => s?.currentTool),
      (prev, next) {
        if (prev == null || next == null || prev == next) return;
        for (final t in [prev, next]) {
          if (t == CanvasTool.pan || t == _lastPenTool) continue;
          _previousPenTool = _lastPenTool;
          _lastPenTool = t;
        }
        _previousTool = prev;
        if (!_CanvasScreenState._isEraser(prev)) _lastNonEraserTool = prev;
      },
    );
  }

  /// OPPO / OnePlus pen gesture, following the system's selected action.
  void _onOplusDoubleTap(int mode) {
    // Never mid-stroke; the rest is checked by [_runPencilAction].
    if (_ptr.stylusDown || _ptr.activeStroke.isActive) return;
    final action = oplusPencilActionForMode(mode);
    if (action != null) _runPencilAction(action, null);
  }

  /// Gesture of a known Android pen (Settings → Stylus & input).
  void _onPenGesture(GesturePen pen, PenGesture gesture) {
    if (!mounted) return;
    ref.read(appSettingsProvider.notifier).noteGesturePen(pen);
    if (_ptr.stylusDown || _ptr.activeStroke.isActive) return;
    final action = switch (ref.read(appSettingsProvider).penGestures[gesture]) {
      PenGestureAction.eraser => 'switchEraser',
      PenGestureAction.previousTool => 'switchPrevious',
      PenGestureAction.toolPanel => 'showColorPalette',
      PenGestureAction.thicker => 'thicker',
      PenGestureAction.thinner => 'thinner',
      PenGestureAction.undo => 'undo',
      PenGestureAction.redo => 'redo',
      PenGestureAction.none || null => null,
    };
    if (action != null) _runPencilAction(action, null);
  }

  /// Apple Pencil double-tap; Settings → Pencil double-tap can turn it off.
  void _onPencilDoubleTap(String action, Offset? at) {
    if (!ref.read(appSettingsProvider).pencilDoubleTap) return;
    _runPencilAction(action, at);
  }

  /// Any pen gesture. An Apple Pencil's does what the user chose for it in
  /// the system's Apple Pencil settings (see [ApplePencilChannel]). [at]
  /// is where the Pencil hovers, in global coordinates, when known.
  void _runPencilAction(String action, Offset? at) {
    if (!mounted) return;
    // Only the canvas in front, once open and editable.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final editor = ref.read(canvasProvider.notifier);
    if (editor.pagesLoading.value || editor.editBlocked) return;
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final notif = ref.read(canvasProvider.notifier);
    final onHand = _ptr.penOnHand(state);
    switch (action) {
      case 'switchEraser':
        _setPenTool(
            _CanvasScreenState._isEraser(_ptr.penTool(state))
                ? (onHand ? _ptr.lastWritingTool : _lastNonEraserTool) ??
                    CanvasTool.pen
                : notif.lastEraserMode,
            state);
        break;
      case 'switchPrevious':
        final prev = onHand ? _previousPenTool : _previousTool;
        if (prev == null) return;
        _setPenTool(prev, state);
        break;
      // iPadOS has three palettes; the app has one, the tool panel.
      case 'showColorPalette':
      case 'showInkAttributes':
      case 'showContextualPalette':
        if (_presentationMode) return;
        _toggleToolPanelAt(at);
        break;
      case 'thicker' || 'thinner':
        // On Hand the width is the pen's, not Hand's.
        if (onHand) _ptr.setPenTool(_ptr.penTool(state), state);
        final width = notif.stepToolWidth(up: action == 'thicker');
        if (width == null) return;
        _flash(
            'thickness',
            AppLocalizations.of(context).chromeThicknessPx(
                width.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')));
        break;
      case 'undo' || 'redo':
        if (!_undoWithFlash(redo: action == 'redo')) return;
        break;
      default:
        return;
    }
    HapticFeedback.selectionClick();
  }

  /// On Hand the dock keeps showing Hand, so the pen's new tool is named.
  void _setPenTool(CanvasTool tool, CanvasState state) {
    _ptr.setPenTool(tool, state);
    if (!_ptr.penOnHand(state)) return;
    final l10n = AppLocalizations.of(context);
    if (_CanvasScreenState._isEraser(tool)) {
      _flash('eraser', l10n.csToolEraser);
    } else if (tool == CanvasTool.highlighter) {
      _flash('highlighter', l10n.chromeLabelHighlighter);
    } else if (tool == CanvasTool.lasso) {
      _flash('lasso', l10n.csToolLasso);
    } else if (ToolPrefs.hasSettings(tool)) {
      _flash('pen', l10n.csToolPen);
    }
  }

  /// Opens the tool panel next to [global] (the Pencil's tip), or beside
  /// the dock as usual when that is unknown; closes it when it is open.
  void _toggleToolPanelAt(Offset? global) {
    // The panel is laid out in the body stack, which also holds the top bar.
    final body = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final canvas =
        _canvasStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (_popupOpen) {
      _closePopup();
      return;
    }
    _popup.value = (
      open: true,
      at: global != null && body != null && canvas != null
          ? (
              tip: body.globalToLocal(global),
              area: body.globalToLocal(canvas.localToGlobal(Offset.zero)) &
                  canvas.size,
            )
          : null,
    );
  }

  void _onDockToolChanged(CanvasTool tool, PointerDeviceKind kind) {
    _noteDockTapDevice(kind);
    _fingerPickedTool = kind == PointerDeviceKind.touch;
    _pickTool(tool);
    // Switching tool never auto-opens the popup: the user explicitly asks for
    // it by tapping the active tool again.
    _closePopup();
  }

  /// A tap on the dock's active tool; [shown] is the tool the dock displays.
  void _onDockActiveTap(PointerDeviceKind kind, CanvasTool shown) {
    final live = ref.read(canvasProvider);
    if (live == null) return;
    // Dock still shows the real pen while the mouse only selects (not yet seen
    // over the canvas): a mouse tap on it means "draw with the mouse", not
    // "open the popup".
    _fingerPickedTool = kind == PointerDeviceKind.touch;
    final penShown = shown == live.currentTool &&
        EditorPointerController.mouseSelectTools.contains(live.currentTool);
    _noteDockTapDevice(kind);
    if (kind == PointerDeviceKind.mouse &&
        penShown &&
        !ref.read(appSettingsProvider).mouseDraws) {
      ref.read(appSettingsProvider.notifier).setMouseDraws(true);
      return;
    }
    // These tools have no options: their popup would be empty.
    if (const {CanvasTool.lasso, CanvasTool.pan, CanvasTool.laser}
        .contains(live.currentTool)) {
      return;
    }
    _popup.value = (open: !_popupOpen, at: null);
  }

  // ── Selection overlays ──

  /// The tool dock's rect in the canvas stack's coordinates, if laid out.
  Rect? _dockRectInCanvas() {
    final dock = _dock.key.currentContext?.findRenderObject() as RenderBox?;
    final canvas =
        _canvasStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (dock == null || canvas == null || !dock.attached || !canvas.attached) {
      return null;
    }
    return canvas.globalToLocal(dock.localToGlobal(Offset.zero)) & dock.size;
  }

  /// Right-click / long-press on a thumbnail in the bottom strip.
  /// Anchored at [pos] (global), shows quick actions on that page.
  /// Auto-shape options; the same switch as Settings → Fill shapes.
  void _applyQuickPen(CanvasTool tool, int slot) {
    final s = ref.read(canvasProvider);
    if (s == null) return;
    if (s.currentTool != tool) _pickTool(tool);
    _fingerPickedTool = true;
    ref
        .read(canvasProvider.notifier)
        .applyPenPreset(ref.read(appSettingsProvider).quickPensFor(tool)[slot]);
    _closePopup();
  }

  void _showQuickPenMenu(CanvasTool tool, int slot, Offset pos) async {
    final l10n = AppLocalizations.of(context);
    // Saving needs the tool in hand: its live settings are what gets stored.
    final canSave = ref.read(canvasProvider)?.currentTool == tool;
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
      elevation: 8,
      shape: hwEinkShape(context,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      items: [
        PopupMenuItem(
            value: 'save',
            enabled: canSave,
            child: Text(l10n.chromePresetOverwrite)),
        PopupMenuItem(value: 'reset', child: Text(l10n.chromePresetReset)),
      ],
    );
    if (picked == null || !mounted) return;
    final settings = ref.read(appSettingsProvider.notifier);
    if (picked == 'reset') {
      settings.clearPenPreset(tool, slot);
      return;
    }
    final s = ref.read(canvasProvider);
    if (s == null || s.currentTool != tool) return;
    final from = s.toolSettings;
    settings.savePenPreset(
      tool,
      slot,
      PenPreset(
        tool: tool,
        color: from.color,
        strokeWidth: from.strokeWidth,
        opacity: from.opacity,
      ),
    );
  }

  /// Linux: pick which monitor the stylus/tablet should be confined to
  /// (the in-app version of pennina.sh). Maps the pen via xinput so its
  /// active area matches one screen, with a "tutti i monitor" reset entry.
  Future<void> _showPenMonitorPicker() async {
    final service = PenMonitorService();
    final List<PenMonitorInfo> monitors;
    try {
      monitors = await service.listMonitors();
    } catch (e) {
      if (mounted) _toast(_penMonitorErrorText(e));
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: HwThemeScope.of(context).paper0,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(l10n.csMapPenToMonitor,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final m in monitors)
              ListTile(
                leading: const Icon(Icons.monitor_outlined),
                title: Text(m.name),
                subtitle: Text(m.geometry),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  try {
                    await service.mapPenToMonitor(m, monitors);
                    if (mounted) _toast(l10n.csPenMappedTo(m.name));
                  } catch (e) {
                    if (mounted) _toast(_penMonitorErrorText(e));
                  }
                },
              ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.fullscreen),
              title: Text(l10n.csAllMonitors),
              subtitle: Text(l10n.csAllMonitorsSubtitle),
              onTap: () async {
                Navigator.of(ctx).pop();
                try {
                  await service.resetPen();
                  if (mounted) _toast(l10n.csPenReset);
                } catch (e) {
                  if (mounted) _toast(_penMonitorErrorText(e));
                }
              },
            ),
          ],
        )),
      ),
    );
  }

  String _penMonitorErrorText(Object e) {
    final l10n = AppLocalizations.of(context);
    if (e is! PenMonitorException) return l10n.csErrorGeneric('$e');
    return switch (e.error) {
      PenMonitorError.toolMissing => l10n.quPenToolMissing(e.tool ?? ''),
      PenMonitorError.toolFailed => l10n.quPenToolFailed(e.tool ?? ''),
      PenMonitorError.noMonitor => l10n.quPenNoMonitor,
      PenMonitorError.noPen => l10n.quPenNoDevice,
      PenMonitorError.badGeometry => l10n.quPenBadGeometry,
    };
  }
}
