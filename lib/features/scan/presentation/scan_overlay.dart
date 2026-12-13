// The sheet drawn over the camera or the photo: the world outside it dimmed,
// its outline as a pen line, and the auto-capture countdown as the pen
// tracing the outline from the top-left corner.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Quad corners in the painter's own pixels.
typedef PixelQuad = List<Offset>;

Path quadPath(PixelQuad q) => Path()
  ..moveTo(q[0].dx, q[0].dy)
  ..lineTo(q[1].dx, q[1].dy)
  ..lineTo(q[2].dx, q[2].dy)
  ..lineTo(q[3].dx, q[3].dy)
  ..close();

class SheetOverlayPainter extends CustomPainter {
  SheetOverlayPainter({
    required this.quad,
    required this.ink,
    required this.paper,
    this.progress = 0,
    this.veil = 0.38,
    this.corners = true,
    this.active,
  });

  /// Fractions of the size, or null for no sheet.
  final List<(double, double)>? quad;
  final Color ink, paper;
  final double progress, veil;
  final bool corners;

  /// The corner being dragged, drawn larger.
  final int? active;

  @override
  void paint(Canvas canvas, Size size) {
    final q = quad;
    if (q == null) return;
    final px = [for (final (x, y) in q) Offset(x * size.width, y * size.height)];
    final sheet = quadPath(px);
    final world = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(sheet, Offset.zero);
    canvas.drawPath(world, Paint()..color = Colors.black.withValues(alpha: veil));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Paper halo under the ink line: readable on any photo.
    canvas.drawPath(sheet, line..color = paper.withValues(alpha: 0.55)..strokeWidth = 4.5);
    canvas.drawPath(sheet, line..color = ink..strokeWidth = 2);
    if (progress > 0) {
      final metric = sheet.computeMetrics().first;
      final trace = metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0));
      canvas.drawPath(trace, line..color = paper..strokeWidth = 7);
      canvas.drawPath(trace, line..color = ink..strokeWidth = 4.5);
    }
    if (!corners) return;
    for (var i = 0; i < 4; i++) {
      final r = i == active ? 9.0 : 6.0;
      canvas.drawCircle(px[i], r + 2.5, Paint()..color = paper);
      canvas.drawCircle(px[i], r, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(SheetOverlayPainter o) =>
      o.quad != quad || o.progress != progress || o.ink != ink || o.active != active || o.veil != veil;
}

/// A round magnifier over [image] around [at] (image pixels), drawn at
/// [centre] of the canvas: the corner lands on the sheet's edge exactly.
class LoupePainter extends CustomPainter {
  LoupePainter(this.image, this.at, this.centre, this.zoom, this.ink, this.paper);

  final ui.Image image;
  final Offset at, centre;

  /// Screen pixels per image pixel inside the loupe.
  final double zoom;
  final Color ink, paper;

  static const radius = 52.0;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Rect.fromCircle(center: centre, radius: radius);
    canvas.drawCircle(centre, radius + 3, Paint()..color = paper);
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawColor(Colors.black, BlendMode.src);
    final half = radius / zoom;
    canvas.drawImageRect(image, Rect.fromCenter(center: at, width: 2 * half, height: 2 * half), circle,
        Paint()..filterQuality = FilterQuality.medium);
    final cross = Paint()
      ..color = ink
      ..strokeWidth = 1.5;
    canvas.drawLine(centre - const Offset(10, 0), centre + const Offset(10, 0), cross);
    canvas.drawLine(centre - const Offset(0, 10), centre + const Offset(0, 10), cross);
    canvas.restore();
    canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ink);
  }

  @override
  bool shouldRepaint(LoupePainter o) => o.at != at || o.centre != centre || o.image != image;
}
