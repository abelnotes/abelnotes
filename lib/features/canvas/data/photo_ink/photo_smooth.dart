// A traced line as the pen drew it: README.md, step 8b.

part of 'photo_ink.dart';

/// [pts] (a skeleton path, working pixels, one per pixel) moved onto the
/// middle of the ink and smoothed. The middle is read between pixels from
/// the photo's grey ([dark]: ink at a position, 0..1); where no clean line
/// lies across (a crossing, a touching stroke, a blot) the point counts for
/// less and the curve carries on through. [pen]: the line's width,
/// [stiff]: the length, in pens, below which bends are taken for noise.
List<(double, double)> _penLine(List<(double, double)> pts, double pen, bool closed, double stiff,
    double Function(double, double) dark) {
  if (pts.length < 5) return pts;
  var line = _smooth(pts, math.max(0.7, 0.3 * pen), closed);
  final n = pts.length;
  final step = math.max(0.35, pen / 10), reach = (1.3 * pen / step).ceil();
  final cut = (0.8 * pen / step).round();
  final prof = Float64List(2 * reach + 1);
  for (var round = 0; round < 2; round++) {
    final cx = Float64List(n), cy = Float64List(n), wt = Float64List(n);
    for (var i = 0; i < n; i++) {
      final (x, y) = line[i];
      cx[i] = x;
      cy[i] = y;
      wt[i] = 0.3;
      final a = line[closed ? (i - 2 + n - 1) % (n - 1) : math.max(0, i - 2)];
      final b = line[closed ? (i + 2) % (n - 1) : math.min(n - 1, i + 2)];
      final dx = b.$1 - a.$1, dy = b.$2 - a.$2, l = math.sqrt(dx * dx + dy * dy);
      if (l < 1e-6) continue;
      final nx = -dy / l * step, ny = dx / l * step;
      var top = 0.0, at = reach;
      for (var k = -reach; k <= reach; k++) {
        final v = prof[k + reach] = dark(x + k * nx, y + k * ny);
        if (k.abs() <= cut && v > top) (top, at) = (v, k + reach);
      }
      if (top < 0.08) continue;
      // Out from the darkest point to where the ink fades to paper or grid.
      final floor = 0.4 * top;
      var lo = at, hi = at;
      while (lo > 0 && prof[lo - 1] > floor) {
        lo--;
      }
      while (hi < 2 * reach && prof[hi + 1] > floor) {
        hi++;
      }
      if (lo == 0 || hi == 2 * reach || (hi - lo) * step > 1.6 * pen) continue;
      var s = 0.0, m = 0.0;
      for (var k = lo; k <= hi; k++) {
        s += prof[k] - floor;
        m += (prof[k] - floor) * (k - reach);
      }
      if (s <= 0) continue;
      cx[i] = x + m / s * nx;
      cy[i] = y + m / s * ny;
      wt[i] = 1;
    }
    final fx = _stiffen(cx, wt, stiff * pen, closed), fy = _stiffen(cy, wt, stiff * pen, closed);
    line = [for (var i = 0; i < n; i++) (fx[i], fy[i])];
  }
  return line;
}

/// The smoothest curve near [v] (weights [w]): least squares with a penalty
/// on the second difference, bends shorter than about [len] points flattened.
Float64List _stiffen(Float64List v, Float64List w, double len, bool closed) {
  // A ring is unrolled a little past both ends, so it closes smoothly.
  final pad = closed ? math.min(v.length - 1, (4 * len).ceil()) : 0;
  final n = v.length + 2 * pad, m = v.length - 1;
  int at(int i) => closed ? ((i - pad) % m + m) % m : i;
  final lam = math.pow(len / (2 * math.pi), 4).toDouble() * 4;
  // Pentadiagonal W + lam D'D, LDL' factored.
  final d = Float64List(n), e = Float64List(n), f = Float64List(n), z = Float64List(n);
  for (var i = 0; i < n; i++) {
    final inner = math.min(i, n - 1 - i);
    final c0 = inner == 0 ? 1.0 : inner == 1 ? 5.0 : 6.0;
    final c1 = i == 0 || i == n - 2 ? -2.0 : -4.0;
    var a = w[at(i)] + lam * c0;
    var b = i < n - 1 ? lam * c1 : 0.0;
    final c = i < n - 2 ? lam : 0.0;
    var r = w[at(i)] * v[at(i)];
    if (i > 0) {
      a -= d[i - 1] * e[i - 1] * e[i - 1];
      b -= d[i - 1] * e[i - 1] * f[i - 1];
      r -= e[i - 1] * z[i - 1];
    }
    if (i > 1) {
      a -= d[i - 2] * f[i - 2] * f[i - 2];
      r -= f[i - 2] * z[i - 2];
    }
    d[i] = a;
    e[i] = b / a;
    f[i] = c / a;
    z[i] = r;
  }
  final x = Float64List(n);
  for (var i = n - 1; i >= 0; i--) {
    x[i] = z[i] / d[i] - (i < n - 1 ? e[i] * x[i + 1] : 0) - (i < n - 2 ? f[i] * x[i + 2] : 0);
  }
  if (!closed) return x;
  final out = Float64List(v.length);
  for (var i = 0; i < m; i++) {
    out[i] = x[i + pad];
  }
  out[m] = out[0];
  return out;
}
