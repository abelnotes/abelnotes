import 'dart:math' as math;

import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Direction changes along a stroke, radians in all.
double _turn(List<double> p) {
  var sum = 0.0;
  double? last;
  for (var i = 2; i + 1 < p.length; i += 2) {
    final a = math.atan2(p[i + 1] - p[i - 1], p[i] - p[i - 2]);
    if (last != null) {
      var d = (a - last).abs();
      if (d > math.pi) d = 2 * math.pi - d;
      sum += d;
    }
    last = a;
  }
  return sum;
}

void main() {
  test('an arc comes out as an arc: no trembling, no facets, on the pen', () {
    // Half a circle, radius 300 around (600, 600), 6 px wide, soft edged.
    final im = img.Image(width: 1200, height: 900, numChannels: 4);
    for (final p in im) {
      final d = math.sqrt(math.pow(p.x - 600, 2) + math.pow(p.y - 600, 2));
      final ink = p.y > 600 ? 0.0 : (3.5 - (d - 300).abs()).clamp(0.0, 1.0);
      p.setRgba(245 - 215 * ink, 243 - 213 * ink, 238 - 198 * ink, 255);
    }
    final r = photoToInk(im.getBytes(order: img.ChannelOrder.rgba), 1200, 900);
    final s = r.strokes.reduce((a, b) => a.points.length > b.points.length ? a : b);
    final kx = 1200 / r.width, ky = 900 / r.height;
    var worst = 0.0, facet = 0.0;
    for (var i = 0; i < s.points.length; i += 2) {
      final d = math.sqrt(math.pow(s.points[i] * kx - 600, 2) + math.pow(s.points[i + 1] * ky - 600, 2));
      worst = math.max(worst, (d - 300).abs());
      if (i >= 2) {
        facet = math.max(facet, math.sqrt(math.pow(s.points[i] - s.points[i - 2], 2) + math.pow(s.points[i + 1] - s.points[i - 1], 2)));
      }
    }
    expect(worst, lessThan(1.5));
    expect(facet * kx, lessThan(60));
    expect(_turn(s.points), closeTo(math.pi, 0.5));
  });
}
