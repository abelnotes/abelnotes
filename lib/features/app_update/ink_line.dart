import 'package:flutter/material.dart';

import 'package:abelnotes/ui/theme/hw_theme.dart';

/// A pen stroke in the accent ink. It draws itself once, or over and over
/// while [writing]. Without animations (e-ink) it is simply there.
class InkLine extends StatefulWidget {
  const InkLine({super.key, this.width = 120, this.writing = false});

  final double width;
  final bool writing;

  @override
  State<InkLine> createState() => _InkLineState();
}

class _InkLineState extends State<InkLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pen = AnimationController(vsync: this);

  void _start() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pen.value = 1;
    } else if (widget.writing) {
      _pen.duration = const Duration(milliseconds: 1600);
      _pen.repeat();
    } else {
      _pen.duration = const Duration(milliseconds: 700);
      _pen.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pen.duration == null) _start();
  }

  @override
  void didUpdateWidget(InkLine old) {
    super.didUpdateWidget(old);
    if (old.writing != widget.writing) _start();
  }

  @override
  void dispose() {
    _pen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(widget.width, 10),
        painter: _InkPainter(_pen, HwThemeScope.of(context).accent),
      );
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(2, h * .62)
      ..cubicTo(w * .22, h * .18, w * .38, h * .3, w * .55, h * .5)
      ..cubicTo(w * .7, h * .68, w * .84, h * .62, w - 2, h * .25);
    final metric = path.computeMetrics().first;
    final end = Curves.easeInOut.transform(progress.value) * metric.length;
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    // Short pieces, thinner at both ends like a real stroke.
    const step = 2.0;
    for (var d = 0.0; d < end; d += step) {
      final t = d / metric.length;
      paint.strokeWidth = 1.2 + 2.2 * (4 * t * (1 - t));
      canvas.drawLine(
          metric.getTangentForOffset(d)!.position,
          metric.getTangentForOffset((d + step).clamp(0, end))!.position,
          paint);
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) => old.color != color;
}
