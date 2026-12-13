// Printed text in the photo: kept as a clean picture, not traced (README.md,
// step 4p).
part of 'photo_ink.dart';

/// A printed part of the photo as a picture: [rgba] (straight alpha, [pw] x
/// [ph]) over the rectangle [x], [y], [w], [h] of the output space.
class PhotoPicture {
  PhotoPicture(this.rgba, this.pw, this.ph, this.x, this.y, this.w, this.h);
  final Uint8List rgba;
  final int pw, ph;
  final double x, y, w, h;
}

/// The print classifier: "printed" logits at [w] / 4 x [h] / 4 for its input
/// ([w] x [h], see [printNetInput]), or null when it could not run.
typedef PrintNetFn = Float32List? Function(Float32List x, int w, int h);

/// One input cell = 4 x 4 working pixels; one output cell = 16 x 16.
const int _kPrintIn = 4, _kPrintCell = 16;

/// The classifier's input from the net's classes at [W] x [H]: ink pixels per
/// 4 x 4 block / 16, padded to a multiple of 16 (zeros).
(Float32List, int, int) printNetInput(Uint8List cls, int W, int H) {
  final pw = ((W + 63) ~/ 64) * 16, ph = ((H + 63) ~/ 64) * 16;
  final x = Float32List(pw * ph);
  for (var y = 0; y < H; y++) {
    final row = (y ~/ _kPrintIn) * pw;
    for (var i = y * W, xx = 0; xx < W; xx++, i++) {
      if (cls[i] & 3 == 1) x[row + xx ~/ _kPrintIn] += 1 / 16;
    }
  }
  return (x, pw, ph);
}

/// Log-odds of print on this page, added to every cell: a lone formula on a
/// printed sheet stays print. The page's share of print counts the cells the
/// classifier is sure of ([_kSure]), an unsure one half: a page it cannot
/// read leans nowhere. Never leans to handwriting: a printed line among
/// notes stays print too.
double _pageShift(Uint8List ink, int W, int H, Float32List logits, int gw, int gh) {
  var total = 0.0, print = 0.0;
  for (var y = 0; y < H; y++) {
    for (var x = 0; x < W; x++) {
      if (ink[y * W + x] == 0) continue;
      final l = logits[(y ~/ _kPrintCell) * gw + x ~/ _kPrintCell];
      total++;
      print += l > _kSure ? 1 : (l < -_kSure ? 0 : 0.5);
    }
  }
  if (total == 0) return 0;
  final p = (print / total).clamp(0.5, _kPageMax);
  return math.log(p / (1 - p));
}

/// Logit of a sure cell (0.9).
const double _kSure = 2.2;

/// Most a printed page may lean: writing on it must still win.
const double _kPageMax = 0.99;

/// Splits [ink] (W x H) by the classifier's [logits] (gw x gh cells): the
/// printed pixels leave [ink] and come back as the printed mask, or null when
/// no printed region is big enough to keep. Each ink component goes whole by
/// its mean, unless it is large and clearly both (a third of it sure print,
/// a third sure handwriting: writing across a printed line): then pixel by
/// pixel. Regions under [minArea] printed pixels go back to the handwriting.
Uint8List? _splitPrinted(Uint8List ink, int W, int H, Float32List logits, int gw, int gh, double pen, double min) {
  final prob = Float32List(logits.length);
  final shift = _pageShift(ink, W, H, logits, gw, gh);
  var any = false;
  for (var i = 0; i < prob.length; i++) {
    prob[i] = 1 / (1 + math.exp(-logits[i] - shift));
    if (prob[i] >= min) any = true;
  }
  if (!any) return null;
  // Per pixel: bilinear between cell centres.
  double pAt(int x, int y) {
    final fx = (x + 0.5) / _kPrintCell - 0.5, fy = (y + 0.5) / _kPrintCell - 0.5;
    final x0 = fx.floor().clamp(0, gw - 1), y0 = fy.floor().clamp(0, gh - 1);
    final x1 = math.min(gw - 1, x0 + 1), y1 = math.min(gh - 1, y0 + 1);
    final tx = (fx - x0).clamp(0.0, 1.0), ty = (fy - y0).clamp(0.0, 1.0);
    final a = prob[y0 * gw + x0] * (1 - tx) + prob[y0 * gw + x1] * tx;
    final b = prob[y1 * gw + x0] * (1 - tx) + prob[y1 * gw + x1] * tx;
    return a * (1 - ty) + b * ty;
  }

  final (lab, stats) = _label(ink, W, H);
  final sum = Float64List(stats.length), hi = Int32List(stats.length), lo = Int32List(stats.length);
  final p = Float32List(W * H);
  for (var i = 0; i < ink.length; i++) {
    final l = lab[i];
    if (l == 0) continue;
    final v = pAt(i % W, i ~/ W);
    p[i] = v;
    sum[l] += v;
    if (v >= 0.8) hi[l]++;
    if (v <= 0.2) lo[l]++;
  }
  final big = 60 * pen * pen;
  final printed = Uint8List(W * H);
  var n = 0;
  for (var i = 0; i < ink.length; i++) {
    final l = lab[i];
    if (l == 0) continue;
    final area = stats[l][0];
    final split = area > big && hi[l] > area / 3 && lo[l] > area / 3;
    if (split ? p[i] >= min : sum[l] >= min * area) {
      printed[i] = 1;
      n++;
    }
  }
  if (n == 0) return null;
  final (rl, rs) = _printRegions(printed, W, H, pen);
  final cnt = Int32List(rs.length);
  for (var i = 0; i < printed.length; i++) {
    if (printed[i] == 1) cnt[rl[i]]++;
  }
  final minArea = 12 * pen * pen;
  n = 0;
  for (var i = 0; i < printed.length; i++) {
    if (printed[i] == 0) continue;
    if (cnt[rl[i]] < minArea) {
      printed[i] = 0;
    } else {
      ink[i] = 0;
      n++;
    }
  }
  return n == 0 ? null : printed;
}

/// The printed regions as pictures: dark where the photo is dark (ramp on
/// the darkness [d] against the print's own ink level), clear elsewhere and
/// under the handwriting ([hand]); colour = photo over paper, deepened.
/// Coordinates in [work]'s pixels; at most [maxSide] px per picture.
List<PhotoPicture> _printedPictures(Uint8List printed, Uint8List hand, Float32List d, _Rgb work, int W, int H,
    Float32List pr, Float32List pg, Float32List pb, int sw, int sh, double pen, {int maxSide = 2400}) {
  final lv = <double>[];
  for (var i = 0; i < printed.length; i += 3) {
    if (printed[i] == 1) lv.add(d[i]);
  }
  if (lv.isEmpty) return const [];
  lv.sort();
  final lvl = math.max(0.15, lv[(0.9 * (lv.length - 1)).round()]);
  final lo = 0.15 * lvl, hi = 0.6 * lvl;
  final grow = math.max(1, (pen / 2).round()) * 2 + 1;
  final near = _dilate(printed, W, H, grow, grow);
  final handNear = _dilate(hand, W, H, 3, 3);
  final (rl, rs) = _printRegions(printed, W, H, pen);
  final ox = work.w / W, oy = work.h / H;
  final out = <PhotoPicture>[];
  for (var k = 1; k < rs.length; k++) {
    final st = rs[k];
    var has = false;
    for (var y = st[2]; y <= st[4] && !has; y++) {
      for (var x = st[1]; x <= st[3]; x++) {
        final i = y * W + x;
        if (rl[i] == k && printed[i] == 1) {
          has = true;
          break;
        }
      }
    }
    if (!has) continue;
    final x0 = st[1], y0 = st[2], cw = st[3] - st[1] + 1, ch = st[4] - st[2] + 1;
    final f = math.max(1, (math.max(cw, ch) / maxSide).ceil());
    final pw = (cw + f - 1) ~/ f, ph = (ch + f - 1) ~/ f;
    final rgba = Uint8List(4 * pw * ph);
    for (var py = 0; py < ph; py++) {
      for (var px = 0; px < pw; px++) {
        // Premultiplied sums over the f x f block, back to straight alpha.
        var sa = 0.0, sr = 0.0, sg = 0.0, sb = 0.0;
        var m = 0;
        for (var dy = 0; dy < f; dy++) {
          final y = y0 + py * f + dy;
          if (y >= y0 + ch) break;
          for (var dx = 0; dx < f; dx++) {
            final x = x0 + px * f + dx;
            if (x >= x0 + cw) break;
            m++;
            final i = y * W + x;
            if (rl[i] != k || near[i] == 0 || handNear[i] == 1) continue;
            final a = math.max(0.0, math.min(1.0, (d[i] - lo) / (hi - lo)));
            if (a == 0) continue;
            final int wi = math.min(work.h - 1, (y * oy).floor()) * work.w + math.min(work.w - 1, (x * ox).floor());
            final int j = math.min(sh - 1, y * sh ~/ H) * sw + math.min(sw - 1, x * sw ~/ W);
            double c(double v, double paper) {
              final t = math.min(1.0, v / math.max(paper, 1));
              return t * t;
            }

            sa += a;
            sr += a * c(work.r[wi], pr[j]);
            sg += a * c(work.g[wi], pg[j]);
            sb += a * c(work.b[wi], pb[j]);
          }
        }
        if (sa == 0) continue;
        final o = 4 * (py * pw + px);
        rgba[o] = (255 * sr / sa).round();
        rgba[o + 1] = (255 * sg / sa).round();
        rgba[o + 2] = (255 * sb / sa).round();
        rgba[o + 3] = (255 * sa / m).round();
      }
    }
    out.add(PhotoPicture(rgba, pw, ph, x0 * ox, y0 * oy, cw * ox, ch * oy));
  }
  return out;
}

/// Printed pixels grouped into blocks across word and line gaps.
(Int32List, List<Int32List>) _printRegions(Uint8List printed, int W, int H, double pen) =>
    _label(_dilate(printed, W, H, math.max(3, (6 * pen).round()) | 1, math.max(3, (4 * pen).round()) | 1), W, H);

/// Tiles of the classifier's input as in training (384 px, 64 overlap):
/// (x0, y0, w, h), each a multiple of 16.
List<(int, int, int, int)> printTiles(int pw, int ph, {int tile = 384, int overlap = 64}) {
  List<int> starts(int n) {
    if (n <= tile) return [0];
    final out = <int>[];
    for (var s = 0;; s += tile - 2 * overlap) {
      if (s + tile >= n) {
        out.add(n - tile);
        break;
      }
      out.add(s);
    }
    return out;
  }

  return [
    for (final y in starts(ph))
      for (final x in starts(pw)) (x, y, math.min(tile, pw), math.min(tile, ph))
  ];
}

/// Tile [t] of the input [x] ([pw] wide).
Float32List printTileInput(Float32List x, int pw, (int, int, int, int) t) {
  final (x0, y0, w, h) = t;
  final out = Float32List(w * h);
  for (var y = 0; y < h; y++) {
    out.setRange(y * w, y * w + w, x, (y0 + y) * pw + x0);
  }
  return out;
}

/// The tiles' logits put together (each tile keeps its part away from the
/// overlap); null when a tile is missing or the wrong size.
Float32List? printAssemble(List<Float32List?> logits, List<(int, int, int, int)> tiles, int pw, int ph,
    {int overlap = 64}) {
  final gw = pw ~/ 4, gh = ph ~/ 4, m = overlap ~/ 8;
  final out = Float32List(gw * gh);
  for (var k = 0; k < tiles.length; k++) {
    final (x0, y0, w, h) = tiles[k];
    final l = logits[k];
    final tw = w ~/ 4, th = h ~/ 4, cx = x0 ~/ 4, cy = y0 ~/ 4;
    if (l == null || l.length != tw * th) return null;
    final ax = cx == 0 ? 0 : m, ay = cy == 0 ? 0 : m;
    final bx = cx + tw >= gw ? tw : tw - m, by = cy + th >= gh ? th : th - m;
    for (var y = ay; y < by; y++) {
      for (var x = ax; x < bx; x++) {
        out[(cy + y) * gw + cx + x] = l[y * tw + x];
      }
    }
  }
  return out;
}
