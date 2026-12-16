// Sheet finding, straightening, paper/board polarity and the scan look for
// stills and live camera frames. Steps and numbers: ../../../scan/README.md.

part of 'photo_ink.dart';

/// Dark ink on paper, or light chalk on a dark board.
enum PhotoSurface { paper, board }

/// What a live frame or a still shows: the sheet's corners (image pixels,
/// clockwise from top left) when found, the surface, and capture hints.
class SheetLook {
  SheetLook(this.quad, this.surface, this.sharpness, this.light, this.glare, this.width, this.height);

  final List<(double, double)>? quad;
  final PhotoSurface surface;

  /// Mean squared Laplacian of the grey inside the sheet (or the frame).
  final double sharpness;

  /// Median grey of the sheet (board: of the board), 0..1.
  final double light;

  /// Share of the sheet blown out to white.
  final double glare;
  final int width, height;
}

/// An RGBA image averaged down to at most [side] px on its long side,
/// without building full-size planes first.
_Rgb _rgbSmall(Uint8List rgba, int w, int h, int side) {
  final f = math.max(1.0, math.max(w, h) / side);
  final nw = math.max(1, (w / f).round()), nh = math.max(1, (h / f).round());
  final r = Float32List(nw * nh), g = Float32List(nw * nh), b = Float32List(nw * nh);
  // Up to 3x3 taps per cell: enough for a hint, cheap on a 12 MP photo.
  final step = math.max(1, (f / 3).floor());
  for (var y = 0; y < nh; y++) {
    final y0 = (y * h / nh).floor(), y1 = math.max(y0 + 1, ((y + 1) * h / nh).floor());
    for (var x = 0; x < nw; x++) {
      final x0 = (x * w / nw).floor(), x1 = math.max(x0 + 1, ((x + 1) * w / nw).floor());
      var sr = 0.0, sg = 0.0, sb = 0.0, n = 0;
      for (var yy = y0; yy < y1; yy += step) {
        for (var xx = x0; xx < x1; xx += step) {
          final i = 4 * (yy * w + xx);
          final a = rgba[i + 3] / 255;
          sr += rgba[i] * a + 255 * (1 - a);
          sg += rgba[i + 1] * a + 255 * (1 - a);
          sb += rgba[i + 2] * a + 255 * (1 - a);
          n++;
        }
      }
      final o = y * nw + x;
      r[o] = sr / n;
      g[o] = sg / n;
      b[o] = sb / n;
    }
  }
  return _Rgb(nw, nh, r, g, b);
}

/// Paper or board: dark thin lines (ink) or bright ones (chalk) against
/// the surface around them, near the middle of the picture.
PhotoSurface photoSurface(Uint8List rgba, int w, int h) => _surface(_rgbSmall(rgba, w, h, 512));

/// Read at most 512 px long: thin chalk on a far board keeps its contrast.
PhotoSurface _surface(_Rgb im0) {
  final im = math.max(im0.w, im0.h) > 512 ? im0.resize(
      math.max(1, (im0.w * 512 / math.max(im0.w, im0.h)).round()),
      math.max(1, (im0.h * 512 / math.max(im0.w, im0.h)).round())) : im0;
  final y = im.luma();
  final hist = Int32List(256);
  var n = 0;
  for (var yy = (0.2 * im.h).floor(); yy < (0.8 * im.h).ceil(); yy++) {
    for (var xx = (0.2 * im.w).floor(); xx < (0.8 * im.w).ceil(); xx++) {
      hist[y[yy * im.w + xx].round().clamp(0, 255)]++;
      n++;
    }
  }
  if (n == 0) return PhotoSurface.paper;
  int pct(double q) {
    var acc = 0;
    for (var i = 0; i < 256; i++) {
      acc += hist[i];
      if (acc >= q * n) return i;
    }
    return 255;
  }

  // Thin features against a block median (the background is most of a
  // block): ink below it, chalk above. Blocks beside a step in the median
  // (a shadow's or the sheet's edge) are skipped.
  final bs = math.max(4, math.max(im.w, im.h) ~/ 24);
  final bw = (im.w + bs - 1) ~/ bs, bh = (im.h + bs - 1) ~/ bs;
  final med = Float32List(bw * bh);
  for (var by = 0; by < bh; by++) {
    for (var bx = 0; bx < bw; bx++) {
      med[by * bw + bx] = _median(<double>[
        for (var yy = by * bs; yy < math.min(im.h, by * bs + bs); yy++)
          for (var xx = bx * bs; xx < math.min(im.w, bx * bs + bs); xx++) y[yy * im.w + xx]
      ]);
    }
  }
  final mlo = _minFilterF(med, bw, bh, 3, 3), mhi = _maxFilterF(med, bw, bh, 3, 3);
  final ref = _resizePlane(med, bw, bh, im.w, im.h);
  var pos = 0, neg = 0;
  for (var yy = (0.2 * im.h).floor(); yy < (0.8 * im.h).ceil(); yy++) {
    for (var xx = (0.2 * im.w).floor(); xx < (0.8 * im.w).ceil(); xx++) {
      final int bi = math.min(bh - 1, yy ~/ bs) * bw + math.min(bw - 1, xx ~/ bs);
      if (mhi[bi] - mlo[bi] > 25) continue;
      final d = y[yy * im.w + xx] - ref[yy * im.w + xx];
      if (d > 40) pos++;
      if (d < -40) neg++;
    }
  }
  // Either sign clearly dominates on a written page (bench: paper never
  // had a bright one, boards at most 5 dark ones).
  if (pos >= 12 && pos > 4 * neg) return PhotoSurface.board;
  if (neg >= 12 && neg > 4 * pos) return PhotoSurface.paper;
  // A blank or barely written surface: a board is dark.
  if (pct(0.5) < 75) return PhotoSurface.board;
  return PhotoSurface.paper;
}

/// A board photo as paper: the board white, chalk as ink of its own hue
/// (white chalk black), the wall around dark so the sheet finder takes the
/// board for the sheet. Glare and eraser haze, wider than chalk, are board.
_Rgb _boardToPaper(_Rgb im) {
  final w = im.w, h = im.h;
  final k = math.max(15, math.max(w, h) ~/ 60) | 1;
  final f = math.max(1, k ~/ 8);
  final sw = math.max(1, (w / f).round()), sh = math.max(1, (h / f).round());
  final ks = math.max(3, (k / f).round() | 1);
  final small = im.resize(sw, sh);
  // Board level: an opening (min then max) takes the chalk out.
  Float32List level(Float32List p) {
    var bg = _maxFilterF(_minFilterF(p, sw, sh, ks, ks), sw, sh, ks, ks);
    bg = _boxBlur(bg, sw, sh, (ks ~/ 2) | 1);
    for (var i = 0; i < bg.length; i++) {
      if (bg[i] > p[i]) bg[i] = p[i];
    }
    return bg;
  }

  final br = level(small.r), bgc = level(small.g), bb = level(small.b);
  final by = Float32List(sw * sh);
  for (var i = 0; i < by.length; i++) {
    by[i] = 0.299 * br[i] + 0.587 * bgc[i] + 0.114 * bb[i];
  }
  // The board: darker than its level (the picture's 5th percentile, so a
  // board off the middle still sets it) plus a third of the way to white;
  // the component holding most of the middle (else the largest), holes
  // (glare) filled.
  final sorted = [for (final v in by) v]..sort();
  final bl = sorted[sorted.length ~/ 20];
  final thr = bl + 0.35 * (255 - bl);
  var m = Uint8List(sw * sh);
  for (var i = 0; i < m.length; i++) {
    if (by[i] < thr) m[i] = 1;
  }
  m = _erode(_dilate(m, sw, sh, 3, 3), sw, sh, 3, 3);
  final (lab, stats) = _label(m, sw, sh);
  final votes = Int32List(stats.length);
  for (var y = (0.25 * sh).floor(); y < (0.75 * sh).ceil(); y++) {
    for (var x = (0.25 * sw).floor(); x < (0.75 * sw).ceil(); x++) {
      votes[lab[y * sw + x]]++;
    }
  }
  var best = 0, most = 0;
  for (var c = 1; c < stats.length; c++) {
    if (votes[c] > most) (best, most) = (c, votes[c]);
  }
  if (best == 0) {
    for (var c = 1; c < stats.length; c++) {
      if (best == 0 || stats[c][0] > stats[best][0]) best = c;
    }
  }
  final board = Uint8List(sw * sh);
  for (var i = 0; i < board.length; i++) {
    if (best == 0 || lab[i] == best) board[i] = 1;
  }
  _fillEnclosed(board, sw, sh);

  final n = w * h;
  final r = Float32List(n), g = Float32List(n), b = Float32List(n);
  final ur = _resizePlane(br, sw, sh, w, h), ug = _resizePlane(bgc, sw, sh, w, h), ub = _resizePlane(bb, sw, sh, w, h);
  final ly = im.luma();
  // Chalk level: a high percentile of what clearly rises over the board.
  final rise = <double>[];
  for (var i = 0; i < n; i += 7) {
    final v = ly[i] - (0.299 * ur[i] + 0.587 * ug[i] + 0.114 * ub[i]);
    if (v > 14) rise.add(v);
  }
  rise.sort();
  final chalk = rise.length < 30 ? 60.0 : math.max(30.0, rise[(0.9 * (rise.length - 1)).round()]);
  for (var y = 0; y < h; y++) {
    final ys = math.min(sh - 1, y * sh ~/ h) * sw;
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (board[ys + math.min(sw - 1, x * sw ~/ w)] == 0) {
        // Wall, frame, desk: dark, so the board stands out as the sheet.
        r[i] = 0.25 * ly[i];
        g[i] = 0.25 * ly[i];
        b[i] = 0.25 * ly[i];
        continue;
      }
      final cr = math.max(0.0, im.r[i] - ur[i]), cg = math.max(0.0, im.g[i] - ug[i]), cb = math.max(0.0, im.b[i] - ub[i]);
      final lum = 0.299 * cr + 0.587 * cg + 0.114 * cb;
      final a = (lum / chalk).clamp(0.0, 1.0);
      if (a == 0) {
        r[i] = g[i] = b[i] = 255;
        continue;
      }
      final (tr, tg, tb) = _chalkInk(cr, cg, cb);
      r[i] = 255 * (1 - a * (1 - tr));
      g[i] = 255 * (1 - a * (1 - tg));
      b[i] = 255 * (1 - a * (1 - tb));
    }
  }
  return _Rgb(w, h, r, g, b);
}

/// Sets every background region of [m] that does not reach the frame.
void _fillEnclosed(Uint8List m, int w, int h) {
  final inv = Uint8List(m.length);
  for (var i = 0; i < m.length; i++) {
    inv[i] = 1 - m[i];
  }
  final (lab, stats) = _label(inv, w, h, eight: false);
  for (var c = 1; c < stats.length; c++) {
    final st = stats[c];
    if (st[1] == 0 || st[2] == 0 || st[3] == w - 1 || st[4] == h - 1) st[0] = -1;
  }
  for (var i = 0; i < m.length; i++) {
    if (lab[i] != 0 && stats[lab[i]][0] >= 0) m[i] = 1;
  }
}

/// The ink a chalk colour (its rise over the board) becomes on paper: grey
/// chalk black, a coloured one its hue at half value.
(double, double, double) _chalkInk(double cr, double cg, double cb) {
  final mx = math.max(cr, math.max(cg, cb)), mn = math.min(cr, math.min(cg, cb));
  if (mx <= 0 || (mx - mn) / mx < 0.3) return (0, 0, 0);
  final s = mx - mn;
  return (0.5 * (cr - mn) / s, 0.5 * (cg - mn) / s, 0.5 * (cb - mn) / s);
}

/// Sheet corners in an RGBA image (image pixels, clockwise from top left),
/// found on a copy at most [side] px long; null when the sheet fills the
/// frame or no clean four-sided shape is found. A board is found as the
/// sheet once its polarity is read ([surface] skips that). On paper the
/// net's [sheet] comes first.
List<(double, double)>? findSheet(Uint8List rgba, int w, int h, {int side = 512, PhotoSurface? surface, SheetRegion? sheet}) {
  var small = _rgbSmall(rgba, w, h, side);
  if ((surface ?? _surface(small)) == PhotoSurface.board) {
    small = _boardToPaper(small);
    sheet = null;
  } else {
    final q = sheet?.quad(w, h);
    if (q != null) return q;
  }
  final q = _guessQuad(small, sheet, side: side, pageArea: 0.2, edgeArea: 0.2);
  if (q == null) return null;
  final sx = w / small.w, sy = h / small.h;
  return [for (final (x, y) in q) (x * sx, y * sy)];
}

/// The sheet by brightness, then by edges. Where the net saw a [sheet], a
/// guess that cuts into it is dropped: a grid line or a fold passes for a
/// side when the sheet runs off the frame, and takes the writing with it.
List<(double, double)>? _guessQuad(_Rgb im, SheetRegion? sheet,
    {required int side, required double pageArea, required double edgeArea}) {
  bool ok(List<(double, double)> q) => sheet == null || sheet.agrees(q, im.w, im.h);
  final page = _findPage(im, side: side, minArea: pageArea);
  if (page != null && ok(page)) return page;
  return _edgeQuad(im, minArea: edgeArea, accept: ok);
}

/// Sheet, surface and capture hints of a small live frame (RGBA, already
/// at working size: about 256-384 px long). On paper the net's [sheet]
/// comes first.
SheetLook lookAtFrame(Uint8List rgba, int w, int h, {SheetRegion? sheet}) {
  final im = _Rgb.fromRgba(rgba, w, h);
  final surface = _surface(im);
  final work = surface == PhotoSurface.board ? _boardToPaper(im) : im;
  // Live, a tenth of the view is enough: the outline shows the sheet is
  // seen while the user comes closer (stills keep a fifth).
  var quad = (surface == PhotoSurface.board ? null : sheet?.quad(w, h)) ??
      _guessQuad(work, surface == PhotoSurface.board ? null : sheet, side: math.max(w, h), pageArea: 0.1, edgeArea: 0.15);
  // A board filling the view: the whole frame, so the outline still shows it is seen.
  if (quad == null && surface == PhotoSurface.board) {
    final mx = 0.02 * w, my = 0.02 * h;
    quad = [(mx, my), (w - 1 - mx, my), (w - 1 - mx, h - 1 - my), (mx, h - 1 - my)];
  }
  final y = im.luma();
  // Inside the sheet (its bounding box shrunk by a tenth) or the middle.
  var x0 = 0.2 * w, x1 = 0.8 * w, y0 = 0.2 * h, y1 = 0.8 * h;
  if (quad != null) {
    final xs = [for (final p in quad) p.$1], ys = [for (final p in quad) p.$2];
    final ax = xs.reduce(math.min), bx = xs.reduce(math.max), ay = ys.reduce(math.min), by = ys.reduce(math.max);
    x0 = ax + 0.1 * (bx - ax);
    x1 = bx - 0.1 * (bx - ax);
    y0 = ay + 0.1 * (by - ay);
    y1 = by - 0.1 * (by - ay);
  }
  final ix0 = x0.floor().clamp(1, w - 2), ix1 = x1.ceil().clamp(1, w - 2);
  final iy0 = y0.floor().clamp(1, h - 2), iy1 = y1.ceil().clamp(1, h - 2);
  var lap = 0.0, cnt = 0, blown = 0;
  final vals = <double>[];
  for (var yy = iy0; yy <= iy1; yy++) {
    for (var xx = ix0; xx <= ix1; xx++) {
      final i = yy * w + xx;
      final l = 4 * y[i] - y[i - 1] - y[i + 1] - y[i - w] - y[i + w];
      lap += l * l;
      cnt++;
      if (im.r[i] > 248 && im.g[i] > 248 && im.b[i] > 248) blown++;
      if ((xx + yy) & 3 == 0) vals.add(y[i]);
    }
  }
  return SheetLook(quad, surface, cnt == 0 ? 0 : lap / cnt, _median(vals) / 255, cnt == 0 ? 0 : blown / cnt, w, h);
}

/// The straightened size of [quad] and its pixels to the image's.
(int, int, Float64List) straightenMap(List<(double, double)> quad, int maxSide) {
  final [tl, tr, br, bl] = quad;
  final wq = (_dist(tl, tr) + _dist(bl, br)) / 2, hq = (_dist(tl, bl) + _dist(tr, br)) / 2;
  final f = math.min(1.0, maxSide / math.max(wq, hq));
  final W = math.max(8, (wq * f).round()), H = math.max(8, (hq * f).round());
  return (W, H, _invert(_perspective(quad, [(0, 0), (W.toDouble(), 0), (W.toDouble(), H.toDouble()), (0, H.toDouble())])));
}

/// The [quad] of an RGBA image straightened to its own proportions, at most
/// [maxSide] px long (bilinear): RGBA, width, height.
(Uint8List, int, int) straightenRgba(Uint8List rgba, int w, int h, List<(double, double)> quad, {int maxSide = 2400}) {
  final (W, H, inv) = straightenMap(quad, maxSide);
  final out = Uint8List(W * H * 4);
  for (var y = 0; y < H; y++) {
    for (var x = 0; x < W; x++) {
      final px = x + 0.5, py = y + 0.5;
      final z = inv[6] * px + inv[7] * py + inv[8];
      final sx = ((inv[0] * px + inv[1] * py + inv[2]) / z - 0.5).clamp(0.0, w - 1.0);
      final sy = ((inv[3] * px + inv[4] * py + inv[5]) / z - 0.5).clamp(0.0, h - 1.0);
      final x0 = sx.floor(), y0 = sy.floor(), x1 = math.min(x0 + 1, w - 1), y1 = math.min(y0 + 1, h - 1);
      final tx = sx - x0, ty = sy - y0;
      final a = 4 * (y0 * w + x0), b = 4 * (y0 * w + x1), c = 4 * (y1 * w + x0), d = 4 * (y1 * w + x1);
      final o = 4 * (y * W + x);
      for (var k = 0; k < 3; k++) {
        out[o + k] = ((rgba[a + k] * (1 - tx) + rgba[b + k] * tx) * (1 - ty) + (rgba[c + k] * (1 - tx) + rgba[d + k] * tx) * ty)
            .round();
      }
      out[o + 3] = 255;
    }
  }
  return (out, W, H);
}

/// An RGBA image at most [maxSide] px long, area averaged.
(Uint8List, int, int) shrinkRgba(Uint8List rgba, int w, int h, int maxSide) {
  if (math.max(w, h) <= maxSide) return (rgba, w, h);
  final im = _rgbSmall(rgba, w, h, maxSide);
  return (_toRgba(im), im.w, im.h);
}

/// The scan look: paper evened out to white with the ink kept in its
/// colours, or a board turned into paper with chalk as ink.
Uint8List scanLook(Uint8List rgba, int w, int h, PhotoSurface surface) {
  final im = _Rgb.fromRgba(rgba, w, h);
  if (surface == PhotoSurface.board) return _toRgba(_boardToPaper(im));
  final k = math.max(15, math.max(w, h) ~/ 60) | 1;
  final f = math.max(1, k ~/ 8);
  final sw = math.max(1, (w / f).round()), sh = math.max(1, (h / f).round());
  final ks = math.max(3, (k / f).round() | 1);
  final small = im.resize(sw, sh);
  final out = Uint8List(w * h * 4);
  final planes = [im.r, im.g, im.b];
  final smalls = [small.r, small.g, small.b];
  for (var c = 0; c < 3; c++) {
    final lvl = _resizePlane(_paperLevel(smalls[c], sw, sh, ks), sw, sh, w, h);
    final p = planes[c];
    for (var i = 0; i < w * h; i++) {
      // Within 6% of the paper level is paper (no banding from the coarse
      // level); below it, a quarter darker so faint ink reads.
      final v = math.min(1.0, p[i] / math.max(lvl[i], 1) / 0.94);
      out[4 * i + c] = (255 * (1 - 1.25 * (1 - v))).round().clamp(0, 255);
    }
  }
  for (var i = 0; i < w * h; i++) {
    out[4 * i + 3] = 255;
  }
  return out;
}

Uint8List _toRgba(_Rgb im) {
  final out = Uint8List(im.w * im.h * 4);
  for (var i = 0; i < im.w * im.h; i++) {
    out[4 * i] = im.r[i].round().clamp(0, 255);
    out[4 * i + 1] = im.g[i].round().clamp(0, 255);
    out[4 * i + 2] = im.b[i].round().clamp(0, 255);
    out[4 * i + 3] = 255;
  }
  return out;
}
