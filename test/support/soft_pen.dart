import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// Draws a pen line with soft round edges along [at] (0..1); `drawLine`'s
/// edges are too ragged to pass for ink. [width] in pixels along the line.
void softPen(img.Image im, (double, double) Function(double t) at, double Function(double t) width, img.Color ink,
    {int steps = 600}) {
  final cover = <int, double>{};
  for (var i = 0; i <= steps; i++) {
    final (x, y) = at(i / steps);
    final r = width(i / steps) / 2;
    for (var py = (y - r - 1).floor(); py <= y + r + 1; py++) {
      for (var px = (x - r - 1).floor(); px <= x + r + 1; px++) {
        if (px < 0 || py < 0 || px >= im.width || py >= im.height) continue;
        final a = (r + 0.5 - math.sqrt((px - x) * (px - x) + (py - y) * (py - y))).clamp(0.0, 1.0);
        if (a > (cover[py * im.width + px] ?? 0)) cover[py * im.width + px] = a;
      }
    }
  }
  cover.forEach((i, a) {
    final p = im.getPixel(i % im.width, i ~/ im.width);
    p
      ..r = p.r * (1 - a) + ink.r * a
      ..g = p.g * (1 - a) + ink.g * a
      ..b = p.b * (1 - a) + ink.b * a;
  });
}
