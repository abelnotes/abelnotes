// Sheet finding from straight edges, for what the brightness finder misses:
// a sheet on a light desk, a sheet or board running off the frame. Steps
// and numbers: ../../../scan/README.md, "Edge finder".

part of 'photo_ink.dart';

class _Line {
  _Line(this.theta, this.rho, {this.border = false})
      : c = math.cos(theta),
        s = math.sin(theta);
  final double theta, rho, c, s;

  /// A side of the frame: the sheet runs off the picture there.
  final bool border;
}

/// Sheet corners (clockwise from top left) of [im] from its four strongest
/// straight sides, up to two of them the frame's own; null when nothing
/// covers [minArea] of the frame or passes [accept].
List<(double, double)>? _edgeQuad(_Rgb im, {double minArea = 0.15, bool Function(List<(double, double)>)? accept}) {
  final w = im.w, h = im.h;
  if (w < 32 || h < 32) return null;
  final y = _boxBlur(_boxBlur(im.luma(), w, h, 3), w, h, 3);
  final gx = Float32List(w * h), gy = Float32List(w * h), mag = Float32List(w * h);
  for (var yy = 1; yy < h - 1; yy++) {
    for (var xx = 1; xx < w - 1; xx++) {
      final i = yy * w + xx;
      final a = (y[i - w + 1] + 2 * y[i + 1] + y[i + w + 1]) - (y[i - w - 1] + 2 * y[i - 1] + y[i + w - 1]);
      final b = (y[i + w - 1] + 2 * y[i + w] + y[i + w + 1]) - (y[i - w - 1] + 2 * y[i - w] + y[i - w + 1]);
      gx[i] = a;
      gy[i] = b;
      mag[i] = math.sqrt(a * a + b * b);
    }
  }
  // Edge pixels: the strongest eighth, never faint texture.
  final sample = <double>[];
  for (var i = 0; i < mag.length; i += 3) {
    sample.add(mag[i]);
  }
  sample.sort();
  final t = math.max(24.0, sample[(0.88 * (sample.length - 1)).round()]);

  // Hough over normal angle (2 degree bins) and distance, each edge pixel
  // voting only near its own gradient direction.
  const nTheta = 90;
  final diag = math.sqrt(w * w + h * h).ceil();
  final nRho = 2 * diag + 1;
  final acc = Int32List(nTheta * nRho);
  final cs = Float64List(nTheta), sn = Float64List(nTheta);
  for (var k = 0; k < nTheta; k++) {
    cs[k] = math.cos(k * math.pi / nTheta);
    sn[k] = math.sin(k * math.pi / nTheta);
  }
  for (var yy = 2; yy < h - 2; yy++) {
    for (var xx = 2; xx < w - 2; xx++) {
      final i = yy * w + xx;
      if (mag[i] < t) continue;
      var phi = math.atan2(gy[i], gx[i]);
      if (phi < 0) phi += math.pi;
      final kb = (phi / math.pi * nTheta).round();
      for (var d = -3; d <= 3; d++) {
        final k = (kb + d) % nTheta;
        final kk = k < 0 ? k + nTheta : k;
        final r = (xx * cs[kk] + yy * sn[kk]).round() + diag;
        acc[kk * nRho + r]++;
      }
    }
  }
  final minVotes = (0.18 * math.min(w, h)).round();
  final horiz = <(_Line, int)>[], vert = <(_Line, int)>[];
  for (var k = 0; k < nTheta; k++) {
    final deg = k * 180 / nTheta;
    final isH = deg >= 55 && deg <= 125, isV = deg <= 35 || deg >= 145;
    if (!isH && !isV) continue;
    for (var r = 0; r < nRho; r++) {
      final v = acc[k * nRho + r];
      if (v < minVotes) continue;
      var peak = true;
      for (var dk = -2; dk <= 2 && peak; dk++) {
        final k2 = (k + dk + nTheta) % nTheta;
        for (var dr = -3; dr <= 3; dr++) {
          if (dk == 0 && dr == 0) continue;
          final r2 = r + dr;
          if (r2 < 0 || r2 >= nRho) continue;
          final v2 = acc[k2 * nRho + r2];
          if (v2 > v || (v2 == v && (dk < 0 || (dk == 0 && dr < 0)))) {
            peak = false;
            break;
          }
        }
      }
      if (!peak) continue;
      (isH ? horiz : vert).add((_Line(k * math.pi / nTheta, (r - diag).toDouble()), v));
    }
  }
  horiz.sort((a, b) => b.$2.compareTo(a.$2));
  vert.sort((a, b) => b.$2.compareTo(a.$2));
  final hs = [
    for (final (l, _) in horiz.take(8)) l,
    _Line(math.pi / 2, 0, border: true),
    _Line(math.pi / 2, h - 1.0, border: true),
  ];
  final vs = [
    for (final (l, _) in vert.take(8)) l,
    _Line(0, 0, border: true),
    _Line(0, w - 1.0, border: true),
  ];

  (double, double)? meet(_Line a, _Line b) {
    final det = a.c * b.s - a.s * b.c;
    if (det.abs() < 1e-6) return null;
    return ((a.rho * b.s - a.s * b.rho) / det, (a.c * b.rho - a.rho * b.c) / det);
  }

  // Share of a side's length lying on an edge whose gradient is across it.
  double support((double, double) p, (double, double) q, _Line l) {
    final len = math.sqrt(math.pow(q.$1 - p.$1, 2) + math.pow(q.$2 - p.$2, 2));
    final n = math.max(8, len.round());
    var hit = 0, seen = 0;
    // Past half the length missed, the side cannot pass: stop early.
    final maxMiss = n ~/ 2;
    for (var j = 0; j < n; j++) {
      if (seen - hit > maxMiss) return 0;
      final f = 0.05 + 0.9 * j / (n - 1);
      final px = p.$1 + f * (q.$1 - p.$1), py = p.$2 + f * (q.$2 - p.$2);
      seen++;
      for (var o = -2; o <= 2; o++) {
        final sx = (px + o * l.c).round(), sy = (py + o * l.s).round();
        if (sx < 1 || sy < 1 || sx >= w - 1 || sy >= h - 1) continue;
        final i = sy * w + sx;
        if (mag[i] < 0.6 * t) continue;
        if ((gx[i] * l.c + gy[i] * l.s).abs() >= 0.9 * mag[i]) {
          hit++;
          break;
        }
      }
    }
    return seen == 0 ? 0 : hit / seen;
  }

  double atX(_Line l, double x) => (l.rho - x * l.c) / l.s;
  double atY(_Line l, double yv) => (l.rho - yv * l.s) / l.c;

  final area0 = w * h.toDouble();
  final slackX = 0.03 * w, slackY = 0.03 * h;
  List<(double, double)>? best;
  var bestScore = 0.0;
  for (var a = 0; a < hs.length; a++) {
    for (var b = 0; b < hs.length; b++) {
      final top = hs[a], bottom = hs[b];
      if (atX(top, w / 2) >= atX(bottom, w / 2) - 0.25 * h) continue;
      // Opposite sides of a sheet held roughly square to the camera.
      if ((top.theta - bottom.theta).abs() > 0.26) continue;
      for (var c = 0; c < vs.length; c++) {
        for (var d = 0; d < vs.length; d++) {
          final left = vs[c], right = vs[d];
          if (atY(left, h / 2) >= atY(right, h / 2) - 0.25 * w) continue;
          final dv = (left.theta - right.theta).abs();
          if (math.min(dv, math.pi - dv) > 0.26) continue;
          final borders = (top.border ? 1 : 0) + (bottom.border ? 1 : 0) + (left.border ? 1 : 0) + (right.border ? 1 : 0);
          if (borders > 2) continue;
          final tl = meet(top, left), tr = meet(top, right), br = meet(bottom, right), bl = meet(bottom, left);
          if (tl == null || tr == null || br == null || bl == null) continue;
          final q = [tl, tr, br, bl];
          if (q.any((p) => p.$1 < -slackX || p.$2 < -slackY || p.$1 > w - 1 + slackX || p.$2 > h - 1 + slackY)) continue;
          final area = _quadArea(q);
          if (area < minArea * area0) continue;
          if (!_convex(q)) continue;
          final sides = [(tl, tr, top), (tr, br, right), (br, bl, bottom), (bl, tl, left)];
          var sum = 0.0, perim = 0.0, ok = true;
          for (final (p, r, l) in sides) {
            final len = math.sqrt(math.pow(r.$1 - p.$1, 2) + math.pow(r.$2 - p.$2, 2));
            perim += len;
            if (l.border) {
              sum += 0.3 * len;
              continue;
            }
            final s = support(p, r, l);
            if (s < 0.5) {
              ok = false;
              break;
            }
            sum += s * len;
          }
          if (!ok) continue;
          final score = sum / perim * math.sqrt(area / area0);
          if (score > bestScore) {
            final inFrame = [for (final p in q) (p.$1.clamp(0.0, w - 1.0), p.$2.clamp(0.0, h - 1.0))];
            if (accept != null && !accept(inFrame)) continue;
            bestScore = score;
            best = inFrame;
          }
        }
      }
    }
  }
  return best;
}

double _quadArea(List<(double, double)> q) {
  var s = 0.0;
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4];
    s += a.$1 * b.$2 - b.$1 * a.$2;
  }
  return s.abs() / 2;
}

bool _convex(List<(double, double)> q) {
  var sign = 0;
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4], c = q[(i + 2) % 4];
    final z = (b.$1 - a.$1) * (c.$2 - b.$2) - (b.$2 - a.$2) * (c.$1 - b.$1);
    final s = z > 0 ? 1 : (z < 0 ? -1 : 0);
    if (s == 0) return false;
    if (sign == 0) {
      sign = s;
    } else if (s != sign) {
      return false;
    }
  }
  return true;
}

