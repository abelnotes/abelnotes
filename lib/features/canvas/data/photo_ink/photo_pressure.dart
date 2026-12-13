// How hard the pen pressed along a traced line: README.md, step 9b.

part of 'photo_ink.dart';

/// Width along [pts] (working pixels), as a multiple of the line's own median
/// width. Read from the photo's grey, not the mask (whole pixels, a third of
/// a thin pen): the ink across the line, summed from its middle out to the
/// first valley on each side, over the line's full darkness. [dark]: ink at a
/// working pixel position, 0..1; [pen]: the line's width.
Float64List _pressure(List<(double, double)> pts, double pen, double Function(double, double) dark) {
  final n = pts.length;
  final raw = Float64List(n);
  final step = math.max(0.5, pen / 6), reach = (1.5 * pen / step).ceil();
  for (var i = 0; i < n; i++) {
    final a = pts[math.max(0, i - 3)], b = pts[math.min(n - 1, i + 3)];
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2, l = math.sqrt(dx * dx + dy * dy);
    if (l < 1e-6) continue;
    final nx = -dy / l * step, ny = dx / l * step;
    final (x, y) = pts[i];
    final mid = dark(x, y);
    var sum = mid;
    for (final side in const [-1, 1]) {
      var low = mid;
      for (var k = 1; k <= reach; k++) {
        final v = dark(x + side * k * nx, y + side * k * ny);
        // Past the valley another line starts.
        if (k * step > pen / 2 && v > low + 0.03) break;
        if (v < low) low = v;
        sum += v;
      }
    }
    raw[i] = sum * step;
  }
  // A crossing or a grid line is a spike a few pixels long: median, then mean.
  final r = math.max(2, (1.5 * pen).round());
  final med = Float64List(n);
  for (var i = 0; i < n; i++) {
    final v = [for (var k = math.max(0, i - r); k <= math.min(n - 1, i + r); k++) if (raw[k] > 0) raw[k]]..sort();
    med[i] = v.isEmpty ? 0 : v[v.length ~/ 2];
  }
  final sorted = [for (final v in med) if (v > 0) v]..sort();
  if (sorted.isEmpty) return med..fillRange(0, n, 1);
  final mid = sorted[sorted.length ~/ 2];
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    var s = 0.0, c = 0;
    for (var k = math.max(0, i - r); k <= math.min(n - 1, i + r); k++) {
      s += med[k] > 0 ? med[k] : mid;
      c++;
    }
    out[i] = (s / c / mid).clamp(0.5, 1.6);
  }
  return out;
}

/// [_douglasPeucker] that also keeps the points where the width [f] (times
/// [pen]) bends by more than [eps]: the kept indices.
List<int> _thinOut(List<(double, double)> pts, Float64List f, double pen, double eps) {
  if (pts.length < 3) return [for (var i = 0; i < pts.length; i++) i];
  final keep = List<bool>.filled(pts.length, false);
  keep[0] = keep[pts.length - 1] = true;
  final stack = [(0, pts.length - 1)];
  while (stack.isNotEmpty) {
    final (a, b) = stack.removeLast();
    final (ax, ay) = pts[a];
    final (bx, by) = pts[b];
    final dx = bx - ax, dy = by - ay, len = math.sqrt(dx * dx + dy * dy);
    var far = -1;
    var best = eps;
    for (var i = a + 1; i < b; i++) {
      final (px, py) = pts[i];
      final d = len == 0
          ? math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay))
          : ((px - ax) * dy - (py - ay) * dx).abs() / len;
      final w = (f[i] - f[a] - (f[b] - f[a]) * (i - a) / (b - a)).abs() * pen;
      final e = math.max(d, w);
      if (e > best) (far, best) = (i, e);
    }
    if (far < 0) continue;
    keep[far] = true;
    stack
      ..add((a, far))
      ..add((far, b));
  }
  return [for (var i = 0; i < pts.length; i++) if (keep[i]) i];
}
