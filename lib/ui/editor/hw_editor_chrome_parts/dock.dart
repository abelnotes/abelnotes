part of '../hw_editor_chrome.dart';

/// Floating tool dock: tools plus three quick pens (colour + width) for
/// the active ink tool.
/// Tap a tool to select; tap again (or popOpen=true) opens the tool popup.
class HwFloatingDock extends StatelessWidget {
  /// Tool the buttons render as active. On desktop this can be the
  /// "what would a mouse click do right now" masquerade (lasso while the
  /// mouse acts as a pure selector) rather than the real tool.
  final CanvasTool currentTool;
  /// The REAL active tool. A tap that did not come from the mouse (stylus,
  /// pen, finger, a11y) is judged against this instead of [currentTool] —
  /// otherwise, after the mouse merely hovered the canvas, the dock thinks
  /// lasso is active and a stylus tap on the already-active pen button is
  /// read as "switch to pen" and never opens the tool popup.
  final CanvasTool? penDeviceTool;
  /// Called with the device that produced the tap so the parent can track
  /// which input is really in the user's hand.
  final void Function(CanvasTool tool, PointerDeviceKind kind) onToolChanged;
  final void Function(PointerDeviceKind kind) onActiveTap;
  final Color activeInkColor;
  final DockPosition position;
  /// Three quick pens of the ink tool the dots apply to.
  final List<PenPreset> quickPens;
  /// Slot matching the current colour + width, if any.
  final int? activeQuickPen;
  final void Function(int slot) onQuickPenTap;
  /// Long press or right click on a quick pen: save / reset menu.
  final void Function(int slot, Offset globalPosition) onQuickPenSecondary;
  /// Last eraser sub-mode the user picked (per-stroke vs per-area). The
  /// dock's eraser button activates THIS instead of always defaulting
  /// to `eraserStroke`, so going pen → eraser → pen → eraser keeps the
  /// area mode the user just chose.
  final CanvasTool lastEraserMode;
  /// Drag-to-reposition callbacks. When [onDragUpdate] is non-null a grip
  /// handle appears at the leading edge of the dock (top when vertical,
  /// left when horizontal); dragging it lets the user park the toolbar on
  /// any screen edge. Deltas are reported in global logical pixels — the
  /// parent decides where the dock lands and re-docks it.
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;
  /// True while the user is actively dragging the dock — tints the grip
  /// so it reads as "live".
  final bool dragging;

  /// When true, a laser pointer button is shown right after the
  /// highlighter. Controlled by the `laserInDock` setting.
  final bool showLaser;

  const HwFloatingDock({
    super.key,
    required this.currentTool,
    this.penDeviceTool,
    required this.onToolChanged,
    required this.onActiveTap,
    required this.activeInkColor,
    required this.quickPens,
    this.activeQuickPen,
    required this.onQuickPenTap,
    required this.onQuickPenSecondary,
    this.lastEraserMode = CanvasTool.eraserStroke,
    this.position = DockPosition.floating,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.dragging = false,
    this.showLaser = false,
  });

  /// Natural (unshrunk) geometry. Seven 40px buttons, three 34px quick-pen
  /// slots and the rules add up to ~400px along the bar, wider than the
  /// usable width of a 360dp phone, so [metricsFor] scales the whole pill
  /// down to fit instead of letting the Flex overflow its edge.
  static const double _btnBase = 40;
  static const double _dotSlotBase = 34;
  static const int _dotCount = 3;
  static const double _iconBase = 18;
  static const double _padBase = 6;
  static const double _ruleBase = 20;
  static const double _rulePadBase = 4;
  static const double _borderBase = 1;
  static const int _btnCount = 6;
  /// Buttons stop shrinking here; narrower than that the bar scrolls.
  static const double _minScale = 0.8;

  /// Geometry for a dock rendered into [avail] logical pixels along its
  /// main axis. Also used by the editor to place the tool popup next to
  /// the bar, which needs the bar's real thickness.
  static DockMetrics metricsFor(double avail,
      {bool hasGrip = true, int extraButtons = 0}) {
    final gaps = hasGrip ? 2 : 1;
    // The 1px separator rules and the pill's 1px border keep their size;
    // only the rest scales.
    final fixed = _borderBase * 2 + gaps;
    final scalable = _padBase * 2 +
        _btnBase * (_btnCount + extraButtons + (hasGrip ? 1 : 0)) +
        _dotSlotBase * _dotCount +
        _rulePadBase * 2 * gaps;
    var scale = 1.0;
    if (avail.isFinite && avail > 0 && fixed + scalable > avail) {
      scale = math.max(_minScale, (avail - fixed) / scalable);
    }
    return DockMetrics._(scale, fixed + scalable * scale);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVert =
        position == DockPosition.left || position == DockPosition.right;
    final hasGrip = onDragUpdate != null;
    return LayoutBuilder(builder: (ctx, c) {
      final avail = isVert ? c.maxHeight : c.maxWidth;
      final m = metricsFor(avail,
          hasGrip: hasGrip, extraButtons: showLaser ? 1 : 0);
      final indicatorAt = _indicatorOffset(m, hasGrip);
      final p = HwThemeScope.of(context);
      final flex = Flex(
        direction: isVert ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasGrip) ...[
            _dragHandle(context, isVert, m),
            _gap(isVert, context, m),
          ],
          _toolBtn(context, CanvasTool.pen, 'pen', l10n.chromeToolPen, m),
          _toolBtn(context, CanvasTool.highlighter, 'highlighter',
              l10n.chromeToolHighlighter, m),
          if (showLaser)
            _toolBtn(context, CanvasTool.laser, 'laser',
                l10n.chromeToolLaser, m),
          for (var i = 0; i < _dotCount && i < quickPens.length; i++)
            _quickPenBtn(context, i, m),
          _gap(isVert, context, m),
          // Eraser button restores whichever sub-mode (per-stroke or
          // per-area) the user picked last. `lastEraserMode` is the
          // memory; flipping it happens in CanvasNotifier.setTool
          // whenever the user explicitly chooses one variant via the
          // popup. Tapping this dock button when eraser is NOT active
          // restores that memory; tapping it when active opens the
          // popup so the user can flip.
          _toolBtn(context, lastEraserMode, 'eraser', l10n.chromeToolEraser, m),
          _toolBtn(context, CanvasTool.lasso, 'lasso', l10n.chromeToolLasso, m),
          _toolBtn(context, CanvasTool.text, 'text', l10n.chromeToolText, m),
          _toolBtn(context, CanvasTool.pan, 'hand', l10n.chromeToolPan, m),
        ],
      );
      // The active-tool pill slides between buttons instead of cutting.
      final bar = Stack(children: [
        if (indicatorAt != null)
          HwSpringOffset(
            offset: isVert ? Offset(0, indicatorAt) : Offset(indicatorAt, 0),
            child: Container(
              width: m.btn,
              height: m.btn,
              decoration: BoxDecoration(
                color: p.accentSoft,
                shape: BoxShape.circle,
              ),
            ),
          ),
        flex,
      ]);
      if (position == DockPosition.bar) {
        // Inside the top bar: flat, no pill of its own.
        return m.extent > avail
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: bar,
              )
            : bar;
      }
      return HwGlass(
        // Dark glass over a white page turns grey: keep the dock dark there.
        strong: p.brightness == Brightness.dark,
        borderRadius: BorderRadius.circular(m.btn / 2 + m.pad + 1),
        padding: EdgeInsets.all(m.pad),
        // Too narrow even at the smallest button size (small phone, or a
        // vertical dock in landscape): scroll the bar rather than let it
        // overflow into a render error.
        child: m.extent > avail
            ? SingleChildScrollView(
                scrollDirection: isVert ? Axis.vertical : Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: bar,
              )
            : bar,
      );
    });
  }

  /// Main-axis offset of the active tool's button inside the bar, mirroring
  /// the child order in [build]. Null when no dock button is active.
  double? _indicatorOffset(DockMetrics m, bool hasGrip) {
    final gap = m.rulePad * 2 + 1;
    var off = hasGrip ? m.btn + gap : 0.0;
    final order = <List<CanvasTool>?>[
      [CanvasTool.pen],
      [CanvasTool.highlighter],
      if (showLaser) [CanvasTool.laser],
      null, // quick pens
      [],
      [CanvasTool.eraserStroke, CanvasTool.eraserStandard],
      [CanvasTool.lasso],
      [CanvasTool.text],
      [CanvasTool.pan],
    ];
    for (final slot in order) {
      if (slot == null) {
        off += m.dotSlot * _dotCount;
        continue;
      }
      if (slot.isEmpty) {
        off += gap;
        continue;
      }
      if (slot.contains(currentTool)) return off;
      off += m.btn;
    }
    return null;
  }

  /// Grip the user drags to move + re-dock the toolbar. Shows the
  /// 6-dot grip when the dock is horizontal (handle on the left) and
  /// the horizontal-bars grip when vertical (handle on top), so the
  /// affordance always points "along" the bar. onPan* forwards raw
  /// drag details to the parent, which owns the positioning maths.
  Widget _dragHandle(BuildContext context, bool isVert, DockMetrics m) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.chromeDragToMoveBar,
      child: MouseRegion(
        cursor: SystemMouseCursors.move,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _GripRecognizer:
                GestureRecognizerFactoryWithHandlers<_GripRecognizer>(
              _GripRecognizer.new,
              (r) => r
                ..onStart = onDragStart
                ..onUpdate = onDragUpdate
                ..onEnd = onDragEnd,
            ),
          },
          child: Tooltip(
            message: l10n.chromeDragToMoveBar,
            waitDuration: const Duration(milliseconds: 500),
            child: SizedBox(
              width: m.btn,
              height: m.btn,
              child: Center(
                child: Icon(
                  isVert ? Icons.drag_handle : Icons.drag_indicator,
                  size: m.icon,
                  color: dragging ? p.accentDeep : p.ink3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _gap(bool isVert, BuildContext context, DockMetrics m) {
    final p = HwThemeScope.of(context);
    return Padding(
      padding: isVert
          ? EdgeInsets.symmetric(vertical: m.rulePad)
          : EdgeInsets.symmetric(horizontal: m.rulePad),
      child: Container(
        width: isVert ? m.rule : 1,
        height: isVert ? 1 : m.rule,
        color: p.paper3,
      ),
    );
  }

  static const Set<CanvasTool> _inkTools = {
    CanvasTool.pen,
    CanvasTool.ballpoint,
    CanvasTool.brush,
    CanvasTool.calligraphy,
    CanvasTool.highlighter,
  };

  Widget _toolBtn(BuildContext context, CanvasTool tool, String icon,
      String tooltip, DockMetrics m) {
    // The eraser dock button represents both per-stroke and per-area
    // erasers — the user picks the mode in the popup. Highlight the
    // single button whichever variant is active.
    final isEraserBtn = tool == CanvasTool.eraserStroke ||
        tool == CanvasTool.eraserStandard;
    bool isActiveFor(CanvasTool t) => isEraserBtn
        ? (t == CanvasTool.eraserStroke || t == CanvasTool.eraserStandard)
        : t == tool;
    final active = isActiveFor(currentTool);
    final p = HwThemeScope.of(context);
    final isInkTool = _inkTools.contains(tool);

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // onTapUp (not onTap) so the tap carries the device kind. The
          // semantics/screen-reader path still fires it, with kind
          // `unknown` — which correctly takes the non-mouse branch.
          onTapUp: (d) {
            final judgeAgainst = d.kind == PointerDeviceKind.mouse
                ? currentTool
                : (penDeviceTool ?? currentTool);
            if (isActiveFor(judgeAgainst)) {
              onActiveTap(d.kind);
            } else {
              onToolChanged(tool, d.kind);
            }
          },
          child: HwPressable(
            pressedScale: 0.9,
            child: SizedBox(
            width: m.btn,
            height: m.btn,
            child: Stack(
              alignment: Alignment.center,
              children: [
                HwIcon(icon,
                    size: m.icon, color: active ? p.accentDeep : p.ink1),
                // Color stripe under active ink tool
                if (active && isInkTool)
                  Positioned(
                    bottom: 6 * m.scale,
                    child: Container(
                      width: 14 * m.scale,
                      height: 3,
                      decoration: BoxDecoration(
                        color: activeInkColor,
                        borderRadius: BorderRadius.circular(2),
                        // A thin edge keeps near-black ink visible on a dark dock.
                        border: _lowContrast(activeInkColor, p.paper0)
                            ? Border.all(color: p.ink1, width: 1)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ),
        ),
      ),
    ),
    );
  }

  /// A quick pen is drawn as a short ink sample in its real colour and
  /// width, not a flat colour dot: fine and thick pens read apart.
  Widget _quickPenBtn(BuildContext context, int slot, DockMetrics m) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final pen = quickPens[slot];
    final active = activeQuickPen == slot;
    final isVert =
        position == DockPosition.left || position == DockPosition.right;
    final isHl = pen.tool == CanvasTool.highlighter;
    final sampleW = (isHl ? 7.0 : pen.strokeWidth.clamp(1.2, 6.0) * 1.3) *
        m.scale;
    return Semantics(
      button: true,
      selected: active,
      label: l10n.chromeQuickPen(slot + 1),
      child: Tooltip(
        message: l10n.chromeHoldForOptions,
        waitDuration: const Duration(milliseconds: 600),
        triggerMode: TooltipTriggerMode.manual,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onQuickPenTap(slot),
            onSecondaryTapDown: (d) =>
                onQuickPenSecondary(slot, d.globalPosition),
            onLongPressStart: (d) =>
                onQuickPenSecondary(slot, d.globalPosition),
            child: SizedBox(
              width: isVert ? m.btn : m.dotSlot,
              height: isVert ? m.dotSlot : m.btn,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  width: isVert ? m.btn - 6 * m.scale : m.dotSlot - 4 * m.scale,
                  height: isVert ? m.dotSlot - 4 * m.scale : m.btn - 6 * m.scale,
                  decoration: BoxDecoration(
                    color: active ? p.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(10 * m.scale),
                  ),
                  child: CustomPaint(
                    painter: _InkSamplePainter(
                      color: Color(pen.color),
                      width: sampleW,
                      isHighlighter: isHl,
                      vertical: isVert,
                      // Black ink on a dark dock (or white on a light one).
                      // Never under a highlighter: its wash would show it through.
                      halo: !isHl && _lowContrast(Color(pen.color), p.paper0)
                          ? p.ink2
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// WCAG contrast below 1.6: the sample would vanish into the dock.
bool _lowContrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05) < 1.6;
}

/// Short S-curve of ink used by the dock's quick pens.
class _InkSamplePainter extends CustomPainter {
  final Color color;
  final double width;
  final bool isHighlighter;
  final bool vertical;
  /// Outline drawn under the ink when it is too close to the background.
  final Color? halo;
  _InkSamplePainter({
    required this.color,
    required this.width,
    required this.isHighlighter,
    required this.vertical,
    this.halo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (vertical) {
      canvas.translate(size.width, 0);
      canvas.rotate(math.pi / 2);
      size = Size(size.height, size.width);
    }
    final w = size.width, h = size.height;
    final paint = Paint()
      ..color = isHighlighter ? color.withValues(alpha: 0.55) : color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = isHighlighter ? StrokeCap.butt : StrokeCap.round;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.62)
      ..cubicTo(w * 0.40, h * 0.20, w * 0.60, h * 0.80, w * 0.78, h * 0.38);
    if (halo != null) {
      canvas.drawPath(
          path,
          Paint()
            ..color = halo!
            ..style = PaintingStyle.stroke
            ..strokeWidth = width + 2.5
            ..strokeCap = paint.strokeCap);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_InkSamplePainter old) =>
      old.color != color ||
      old.width != width ||
      old.isHighlighter != isHighlighter ||
      old.vertical != vertical ||
      old.halo != halo;
}

/// Sizes for one rendering of [HwFloatingDock]. Everything derives from a
/// single scale, so a shrunken bar keeps the pill's proportions.
class DockMetrics {
  final double scale;
  /// Extent along the main axis, outer padding included.
  final double extent;
  const DockMetrics._(this.scale, this.extent);

  double get btn => HwFloatingDock._btnBase * scale;
  double get dotSlot => HwFloatingDock._dotSlotBase * scale;
  double get icon => HwFloatingDock._iconBase * scale;
  double get pad => HwFloatingDock._padBase * scale;
  double get rule => HwFloatingDock._ruleBase * scale;
  double get rulePad => HwFloatingDock._rulePadBase * scale;
  /// Thickness across the bar: button, padding and border on both sides.
  double get thickness =>
      btn + (pad + HwFloatingDock._borderBase) * 2;
}