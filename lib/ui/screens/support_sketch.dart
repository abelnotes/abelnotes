import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:abelnotes/ui/screens/support_sketch_data.dart';

/// A small lined sheet with a note drawn by hand (support_sketch_data.dart),
/// written stroke by stroke the first time it shows (still when the system
/// asks for less motion).
class SupportSketch extends StatefulWidget {
  const SupportSketch({super.key, this.width = 140});

  final double width;

  @override
  State<SupportSketch> createState() => _SupportSketchState();
}

class _SupportSketchState extends State<SupportSketch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _write = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _write.value = 1;
    } else if (!_write.isAnimating && _write.value == 0) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) _write.forward();
      });
    }
  }

  @override
  void dispose() {
    _write.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    return ExcludeSemantics(
      child: SizedBox(
        width: w,
        height: w * 1.2,
        child: AnimatedBuilder(
          animation: _write,
          builder: (_, __) => CustomPaint(
            painter: _SketchPainter(Curves.easeInOut.transform(_write.value)),
          ),
        ),
      ),
    );
  }
}

class _SketchPainter extends CustomPainter {
  _SketchPainter(this.progress);

  final double progress;

  static const _ink = Color(0xFF22303A);
  static const _red = Color(0xFFD64545);
  static const _rule = Color(0xFFCFDCE6);
  static const _margin = Color(0xFFF2B8B8);

  @override
  void paint(Canvas canvas, Size size) {
    // The sheet, a little crooked, as if just put down on the desk.
    final sheet = Rect.fromLTWH(size.width * 0.08, size.height * 0.06,
        size.width * 0.84, size.height * 0.88);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-4 * math.pi / 180);
    canvas.translate(-size.width / 2, -size.height / 2);
    final shape = RRect.fromRectAndRadius(sheet, const Radius.circular(4));
    canvas.drawShadow(Path()..addRRect(shape), Colors.black, 3, false);
    canvas.drawRRect(shape, Paint()..color = Colors.white);

    final row = sheet.height / 9;
    final rule = Paint()
      ..color = _rule
      ..strokeWidth = 1;
    for (var i = 2; i < 9; i++) {
      final y = sheet.top + row * i;
      canvas.drawLine(Offset(sheet.left, y), Offset(sheet.right, y), rule);
    }
    final mx = sheet.left + sheet.width * 0.16;
    canvas.drawLine(
        Offset(mx, sheet.top),
        Offset(mx, sheet.bottom),
        Paint()
          ..color = _margin
          ..strokeWidth = 1);

    // The hand-drawn note, fitted inside the sheet and written in order.
    final box = sheet.deflate(sheet.width * 0.12);
    final k = math.min(box.width / kSketchWidth, box.height / kSketchHeight);
    final origin = Offset(box.left + (box.width - kSketchWidth * k) / 2,
        box.top + (box.height - kSketchHeight * k) / 2);
    final total = kSupportSketch.fold<int>(0, (n, s) => n + s.$3.length ~/ 3);
    var left = total * progress;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final (red, width, flat) in kSupportSketch) {
      if (left <= 0) break;
      final n = flat.length ~/ 3;
      final upto = math.min(n, left.ceil());
      left -= n;
      Offset at(int i) => origin + Offset(flat[i * 3] * k, flat[i * 3 + 1] * k);
      pen.color = red ? _red : _ink;
      for (var i = 1; i < upto; i++) {
        final pr = (flat[i * 3 - 1] + flat[i * 3 + 2]) / 200;
        pen.strokeWidth = width * kSketchPenUnit * k * (0.35 + 0.9 * pr);
        canvas.drawLine(at(i - 1), at(i), pen);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SketchPainter old) => old.progress != progress;
}
