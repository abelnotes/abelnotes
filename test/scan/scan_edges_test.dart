import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';

/// A 144x256 frame: [desk] grey, a sheet of [paper] grey inside [quad]
/// (corners may lie outside the frame), with dark writing lines on it.
Uint8List _frame(List<(double, double)> quad, {int desk = 200, int paper = 238}) {
  const w = 144, h = 256;
  final out = Uint8List(w * h * 4);
  bool inside(double x, double y) {
    var sign = 0;
    for (var i = 0; i < 4; i++) {
      final a = quad[i], b = quad[(i + 1) % 4];
      final z = (b.$1 - a.$1) * (y - a.$2) - (b.$2 - a.$2) * (x - a.$1);
      final s = z >= 0 ? 1 : -1;
      if (sign == 0) sign = s;
      if (s != sign) return false;
    }
    return true;
  }

  final rnd = math.Random(7);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = desk + rnd.nextInt(7) - 3;
      if (inside(x + 0.5, y + 0.5)) {
        v = paper + rnd.nextInt(5) - 2;
        // Handwriting-ish rows: short dark dashes every 14 px.
        if (y % 14 == 0 && (x ~/ 5) % 3 != 0) v = 70;
      }
      final o = 4 * (y * w + x);
      out[o] = out[o + 1] = out[o + 2] = v.clamp(0, 255);
      out[o + 3] = 255;
    }
  }
  return out;
}

double _err(List<(double, double)> a, List<(double, double)> b) {
  var m = 0.0;
  for (var i = 0; i < 4; i++) {
    final ax = a[i].$1.clamp(0.0, 143.0), ay = a[i].$2.clamp(0.0, 255.0);
    m = math.max(m, math.sqrt(math.pow(ax - b[i].$1, 2) + math.pow(ay - b[i].$2, 2)));
  }
  return m;
}

void main() {
  test('a sheet on a light desk is outlined live', () {
    final truth = [(24.0, 34.0), (124.0, 42.0), (118.0, 220.0), (16.0, 214.0)];
    final look = lookAtFrame(_frame(truth, desk: 205, paper: 236), 144, 256);
    expect(look.quad, isNotNull);
    expect(_err(truth, look.quad!), lessThan(6));
  });

  test('a sheet running off the left and right edges is outlined live', () {
    final truth = [(-10.0, 30.0), (154.0, 36.0), (154.0, 230.0), (-10.0, 226.0)];
    final look = lookAtFrame(_frame(truth, desk: 120, paper: 230), 144, 256);
    expect(look.quad, isNotNull);
    expect(_err(truth, look.quad!), lessThan(6));
  });

  test('a plain desk has no sheet', () {
    final look = lookAtFrame(_frame([(0.0, 0.0), (0.0, 0.0), (0.0, 0.0), (0.0, 0.0)]), 144, 256);
    expect(look.quad, isNull);
  });
}
