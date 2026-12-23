part of '../hw_editor_chrome.dart';

/// Popup with color preset + thickness slider + per-tool extras.
class HwToolPopup extends StatelessWidget {
  static const _chipsPerRow = 6;
  final CanvasTool tool;
  final Color color;
  final ValueChanged<Color> onColorChanged;
  /// Long-press a preset color chip to replace it with a freshly-picked
  /// color (index = slot in [presetColors]). Lets the user change the
  /// default palette directly from the pen panel. Null disables editing.
  final void Function(int index, Color color)? onPresetColorEdited;
  final double thickness;
  final ValueChanged<double> onThicknessChanged;
  final List<Color> presetColors;
  /// Colours used outside the palette, newest first; a row under it.
  final List<Color> recentColors;
  final EraserSize? eraserSize;
  final ValueChanged<EraserSize>? onEraserSizeChanged;
  final double? eraserDiameterPt;
  final ValueChanged<double?>? onEraserDiameterChanged;
  final bool? eraserPerStroke;
  final ValueChanged<bool>? onEraserPerStrokeChanged;
  final VoidCallback onClose;
  /// Auto-shape switch, shown for ink tools when [onShapeGuessChanged] is set.
  final bool shapeGuess;
  final ValueChanged<bool>? onShapeGuessChanged;

  /// "Finger writes" switch, shown for ink tools when [onFingerWritesChanged]
  /// is set.
  final bool fingerWrites;
  final ValueChanged<bool>? onFingerWritesChanged;

  const HwToolPopup({
    super.key,
    required this.tool,
    required this.color,
    required this.onColorChanged,
    this.onPresetColorEdited,
    required this.thickness,
    required this.onThicknessChanged,
    required this.presetColors,
    this.recentColors = const [],
    required this.onClose,
    this.eraserSize,
    this.onEraserSizeChanged,
    this.eraserDiameterPt,
    this.onEraserDiameterChanged,
    this.eraserPerStroke,
    this.onEraserPerStrokeChanged,
    this.shapeGuess = false,
    this.onShapeGuessChanged,
    this.fingerWrites = true,
    this.onFingerWritesChanged,
  });

  bool get _showShapeGuess =>
      onShapeGuessChanged != null && HwFloatingDock._inkTools.contains(tool);

  bool get _showColor => !{
        CanvasTool.eraserStandard,
        CanvasTool.eraserStroke,
        CanvasTool.lasso,
        CanvasTool.pan,
        CanvasTool.laser,
      }.contains(tool);

  bool get _showThickness => !{
        CanvasTool.eraserStandard,
        CanvasTool.eraserStroke,
        CanvasTool.lasso,
        CanvasTool.pan,
        CanvasTool.text,
        CanvasTool.laser,
      }.contains(tool);

  bool get _isEraser =>
      tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke;

  String _label(AppLocalizations l10n) {
    switch (tool) {
      case CanvasTool.pen:
        return l10n.chromeLabelPen;
      case CanvasTool.ballpoint:
        return l10n.chromeLabelBallpoint;
      case CanvasTool.brush:
        return l10n.chromeLabelBrush;
      case CanvasTool.calligraphy:
        return l10n.chromeLabelCalligraphy;
      case CanvasTool.highlighter:
        return l10n.chromeLabelHighlighter;
      case CanvasTool.eraserStandard:
      case CanvasTool.eraserStroke:
        return l10n.chromeLabelEraser;
      case CanvasTool.lasso:
        return l10n.chromeLabelLasso;
      case CanvasTool.text:
        return l10n.chromeLabelText;
      case CanvasTool.shape:
        return l10n.chromeLabelShape;
      case CanvasTool.image:
        return l10n.chromeLabelImage;
      case CanvasTool.pan:
        return l10n.chromeLabelPan;
      case CanvasTool.laser:
        return l10n.chromeLabelLaser;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    // Heavier glass than the dock: never light glass stacked on light glass.
    return SizedBox(
      width: math.min(300, MediaQuery.of(context).size.width - 32),
      child: HwGlass(
      strong: true,
      borderRadius: BorderRadius.circular(HwTheme.rXl - 2),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
            children: [
              Expanded(
                child: Text(_label(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.ink0)),
              ),
              HwButton.icon(
                  icon: const HwIcon('x', size: 14), onPressed: onClose),
            ],
          ),
          ),
          const SizedBox(height: 8),
          // The header stays; the rest scrolls where the window is short.
          Flexible(
            child: SingleChildScrollView(
              // Inside the clip, so the chosen colour's ring stays whole.
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
          if (_showColor) ...[
            _section(l10n.chromeColorSection, p),
            const SizedBox(height: 6),
            // Fixed rows, so the custom chip always closes the first one.
            for (int r = 0; r * _chipsPerRow < presetColors.length; r++) ...[
              if (r > 0) const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int i = r * _chipsPerRow;
                      i < presetColors.length && i < (r + 1) * _chipsPerRow;
                      i++)
                    _colorChip(presetColors[i], i, p, context),
                  if (r == 0) _customColorChip(context, p),
                ],
              ),
            ],
            const SizedBox(height: 6),
            if (onPresetColorEdited != null)
              Text(
                l10n.chromeColorEditHint,
                style: TextStyle(fontSize: 10, color: p.ink3),
              ),
            if (recentColors.isNotEmpty) ...[
              const SizedBox(height: 10),
              _section(l10n.chromeRecentColors, p),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in recentColors.take(_chipsPerRow))
                    _colorChip(c, -1, p, context),
                ],
              ),
            ],
            const SizedBox(height: 14),
          ],
          if (_showThickness) ...[
            Row(
              children: [
                Flexible(child: _section(l10n.chromeThicknessSection, p)),
                const SizedBox(width: 8),
                Text(l10n.chromeThicknessPx(
                    thickness.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')),
                    style: TextStyle(
                      fontSize: 12,
                      color: p.ink1,
                      fontFamily: HwTheme.fontMono,
                    )),
              ],
            ),
            const SizedBox(height: 6),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8, elevation: 1),
                activeTrackColor: p.ink0,
                inactiveTrackColor: p.paper3,
                thumbColor: p.ink0,
              ),
              child: Slider(
                min: 0.5,
                max: 20.0,
                // Quarter-pixel steps, so fine pens like 0.75 can be picked.
                divisions: 78,
                value: thickness.clamp(0.5, 20.0),
                onChanged: onThicknessChanged,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: p.paper2)),
              ),
              // The 160px preview and the label together overflow the
              // 300px panel once the system font scale goes up, so both
              // give ground: the label ellipsizes, the stroke preview
              // shrinks to whatever width is left.
              child: Row(
                children: [
                  Expanded(
                    child: Text(l10n.chromePreview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.ink2)),
                  ),
                  const SizedBox(width: 8),
                  CustomPaint(
                    size: const Size(160, 20),
                    painter: _StrokePreviewPainter(
                        color: color,
                        width: thickness,
                        isHighlighter: tool == CanvasTool.highlighter),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_showShapeGuess)
            _switchRow(p, l10n.chromeAutoShape, shapeGuess, onShapeGuessChanged),
          if (onFingerWritesChanged != null &&
              HwFloatingDock._inkTools.contains(tool)) ...[
            const SizedBox(height: 6),
            _switchRow(
                p, l10n.csFingerWrites, fingerWrites, onFingerWritesChanged),
          ],
          if (_isEraser) ...[
            _section(l10n.chromeModeSection, p),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _modeBtn(
                      p,
                      l10n.chromeEraserPerArea,
                      !(eraserPerStroke ?? false),
                      () => onEraserPerStrokeChanged?.call(false)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _modeBtn(p, l10n.chromeEraserPerStroke,
                      eraserPerStroke ?? false,
                      () => onEraserPerStrokeChanged?.call(true)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _section(l10n.chromeSizeSection, p),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final s in EraserSize.values) ...[
                  Expanded(
                    child: _modeBtn(
                        p,
                        switch (s) {
                          EraserSize.small => 'S',
                          EraserSize.medium => 'M',
                          EraserSize.large => 'L',
                        },
                        eraserSize == s,
                        () => onEraserSizeChanged?.call(s)),
                  ),
                  if (s != EraserSize.large) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Builder(builder: (context) {
              final presetDia =
                  eraserSizeToRadius(eraserSize ?? EraserSize.medium) * 2;
              final dia = eraserDiameterPt ?? presetDia;
              final custom = eraserDiameterPt != null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.chromeThicknessPx(dia.toStringAsFixed(1)),
                          style: TextStyle(
                            fontSize: 12,
                            color: p.ink1,
                            fontFamily: HwTheme.fontMono,
                            fontWeight:
                                custom ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (custom)
                        GestureDetector(
                          onTap: () => onEraserDiameterChanged?.call(null),
                          child: Icon(Icons.restart_alt,
                              size: 16, color: p.ink2),
                        ),
                    ],
                  ),
                  // Same look as the pen thickness slider.
                  SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 8, elevation: 1),
                      activeTrackColor: p.ink0,
                      inactiveTrackColor: p.paper3,
                      thumbColor: p.ink0,
                    ),
                    child: Slider(
                      value: dia.clamp(1.0, 40.0).toDouble(),
                      min: 1.0,
                      max: 40.0,
                      divisions: 78,
                      onChanged: (v) => onEraserDiameterChanged?.call(v),
                    ),
                  ),
                ],
              );
            }),
          ],
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _section(String label, HwPalette p) => Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          color: p.ink2,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      );

  Widget _colorChip(Color c, int index, HwPalette p, BuildContext context) {
    final selected = c.toARGB32() == color.toARGB32();
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onColorChanged(c),
        onLongPress: onPresetColorEdited == null || index < 0
            ? null
            : () async {
                final picked = await showHwColorPicker(context, c);
                if (picked != null) onPresetColorEdited!(index, picked);
              },
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: selected
                ? Border.all(color: p.paper0, width: 2)
                : Border.all(color: const Color(0x1A000000), width: 1),
            boxShadow: selected
                ? [
                    BoxShadow(
                        color: c, blurRadius: 0, spreadRadius: 2),
                  ]
                : null,
          ),
        ),
      ),
    );
  }

  Widget _customColorChip(BuildContext context, HwPalette p) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          final picked = await showHwColorPicker(context, color);
          if (picked != null) onColorChanged(picked);
        },
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: p.paper3),
            gradient: const SweepGradient(colors: [
              Colors.red,
              Colors.yellow,
              Colors.green,
              Colors.cyan,
              Colors.blue,
              Colors.purple,
              Colors.red,
            ]),
          ),
        ),
      ),
    );
  }

  /// Same row pattern as the stroke preview.
  Widget _switchRow(
          HwPalette p, String label, bool value, ValueChanged<bool>? onChanged) =>
      Container(
        padding: const EdgeInsets.only(top: 6),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.paper2)),
        ),
        child: MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.ink2)),
              ),
              SizedBox(
                height: 28,
                child: FittedBox(
                  child: Switch(value: value, onChanged: onChanged),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _modeBtn(HwPalette p, String label, bool active, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? p.ink0 : p.paper2,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(label,
                style: TextStyle(
                    color: active ? p.paper0 : p.ink0,
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}

class _StrokePreviewPainter extends CustomPainter {
  final Color color;
  final double width;
  final bool isHighlighter;
  _StrokePreviewPainter(
      {required this.color, required this.width, this.isHighlighter = false});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isHighlighter ? color.withValues(alpha: 0.35) : color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width.clamp(0.5, size.height)
      ..strokeCap = StrokeCap.round
      ..blendMode = isHighlighter ? BlendMode.multiply : BlendMode.srcOver;
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..quadraticBezierTo(
          size.width * 0.25, 4, size.width * 0.5, size.height / 2)
      ..quadraticBezierTo(size.width * 0.75, size.height - 4, size.width,
          size.height / 2);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_StrokePreviewPainter old) =>
      old.color != color ||
      old.width != width ||
      old.isHighlighter != isHighlighter;
}