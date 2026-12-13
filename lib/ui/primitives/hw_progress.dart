import 'package:flutter/material.dart';

import '../theme/hw_theme.dart';

/// [CircularProgressIndicator]; on e-ink an indeterminate one is a still
/// hourglass, since a looping spinner smears the panel.
class HwSpinner extends StatelessWidget {
  final double? value;
  final double strokeWidth;
  final Color? color;
  final Animation<Color?>? valueColor;

  const HwSpinner(
      {super.key,
      this.value,
      this.strokeWidth = 4,
      this.color,
      this.valueColor});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    if (value == null && p.eink) {
      return LayoutBuilder(builder: (context, c) {
        final side = c.biggest.shortestSide;
        return Icon(Icons.hourglass_empty_rounded,
            size: side.isFinite ? side : 36,
            color: valueColor?.value ?? color ?? p.ink0);
      });
    }
    return CircularProgressIndicator(
        value: value,
        strokeWidth: strokeWidth,
        color: color,
        valueColor: valueColor);
  }
}

/// [LinearProgressIndicator]; on e-ink an indeterminate one is a still track.
class HwProgressBar extends StatelessWidget {
  final double? value;
  final double? minHeight;

  const HwProgressBar({super.key, this.value, this.minHeight});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    if (value == null && p.eink) {
      return Container(
          height: minHeight ?? 4,
          decoration: BoxDecoration(border: Border.all(color: p.ink0)));
    }
    return LinearProgressIndicator(value: value, minHeight: minHeight);
  }
}
