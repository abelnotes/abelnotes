// Photo of handwritten notes -> centre-line strokes. Steps, choices and
// bench numbers: README.md in this folder.

import 'dart:math' as math;
import 'dart:typed_data';

part 'photo_plan.dart';
part 'photo_pressure.dart';
part 'photo_print.dart';
part 'photo_scan.dart';
part 'photo_sheet.dart';
part 'photo_smooth.dart';
part 'photo_scan_edges.dart';

/// One traced line: flat [x0, y0, x1, y1, ...] in output pixels, the ink's
/// width there, its colour against the paper (ARGB) and whether it is
/// highlighter rather than pen.
class PhotoStroke {
  PhotoStroke(this.points, this.width, this.color, {this.highlighter = false, this.widths});
  final Float64List points;

  /// Per point, a multiple of [width] (null: even).
  final Float64List? widths;
  final double width;
  final int color;
  final bool highlighter;
}

/// The strokes of a photo in an output space of [width] x [height] pixels:
/// the straightened sheet when one was found ([rectified]), else the photo.
/// [toSource] (3x3, row-major) maps output pixels back to photo pixels.
class PhotoInk {
  PhotoInk(this.strokes, this.width, this.height, this.toSource,
      {required this.rectified, this.surface = PhotoSurface.paper, this.pictures = const []});
  final List<PhotoStroke> strokes;

  /// Printed parts kept as pictures (not traced), same output space.
  final List<PhotoPicture> pictures;
  final double width, height;
  final Float64List toSource;
  final bool rectified;

  /// A board's chalk was traced as ink (colours then map by hue).
  final PhotoSurface surface;
}

/// Tunables, defaults from the bench (README.md).
class PhotoInkOptions {
  const PhotoInkOptions({
    this.penPx = 6,
    this.lo = 0.30,
    this.hi = 0.55,
    this.core = 0.55,
    this.sigma = 1.5,
    this.stiff = 0.7,
    this.thin = 0.12,
    this.maxSide = 4800,
    this.page = true,
    this.rule = true,
    this.carve = 1.5,
    this.splice = 6,
    this.printMin = 0.9,
    this.surface,
  });

  /// Ink is printed where the classifier's mean probability reaches this.
  final double printMin;

  /// Paper or board; null reads it from the photo.
  final PhotoSurface? surface;

  /// Working scale: the pen comes out about this many pixels wide.
  final double penPx;

  /// Hysteresis thresholds, as fractions of the page's ink darkness.
  final double lo, hi;

  /// A pixel is ink only within this fraction of the darkest ink near it.
  final double core;

  /// Centre-line smoothing (working pixels).
  final double sigma;

  /// Bends shorter than this many pens are noise; 0: plain smoothing.
  final double stiff;

  /// How far (working pixels) the kept points may leave the line.
  final double thin;
  final int maxSide;
  final bool page, rule;

  /// Loops the photo filled are reopened where the ink is deeper than this
  /// many half pen widths.
  final double carve;

  /// Paths up to this many pen widths long join a longer one they touch.
  final double splice;
}

/// Longest side the photo is read at; bigger ones are averaged down first.
const int _kSourceSide = 4096;

/// Milliseconds since start at the end of each step, when set (benches).
Map<String, int>? photoInkLaps;

/// Benches: called with the last step (paths to strokes) of a trace, to run
/// it again with other options without the rest.
void Function(PhotoInk Function(PhotoInkOptions))? photoInkTap;

/// The ink net: pixel classes at twice [w] x [h] (row-major, 0 paper, 1 ink,
/// 2 highlighter, +4 on a pen line's centre) for the straightened sheet's RGB planes (0..255) at [w] x
/// [h], or null when it could not run.
typedef InkNetFn = Uint8List? Function(Float32List r, Float32List g, Float32List b, int w, int h);

/// Traces the handwriting in an RGBA photo ([w] x [h], row-major); with
/// [net], ink and highlighter come from it (README.md, step 4), with
/// [printNet] printed text is kept as pictures (step 4p).
PhotoInk photoToInk(Uint8List rgba, int w, int h,
    [PhotoInkOptions o = const PhotoInkOptions(), InkNetFn? net, PrintNetFn? printNet, InkNetFn? sheetNet]) {
  final sheet = sheetNet == null ? null : sheetRegion(rgba, w, h, sheetNet);
  final st = photoInkStage(rgba, w, h, o: o, net: net != null, sheet: sheet);
  if (net == null) return st.finish(null);
  final (qr, qg, qb, qw, qh) = st.probeInput();
  st.fitScale(net(qr, qg, qb, qw, qh));
  final (r, g, b) = st.netInput();
  final cls = net(r, g, b, st.netW, st.netH);
  final pin = printNet == null ? null : st.printInput(cls);
  if (pin == null) return st.finish(cls);
  final (x, pw, ph) = pin;
  final tiles = printTiles(pw, ph);
  final logits = [for (final t in tiles) printNet!(printTileInput(x, pw, t), t.$3, t.$4)];
  return st.finish(cls, printAssemble(logits, tiles, pw, ph));
}

/// [photoToInk] in two halves, for a net that answers later (the web's
/// worker): [netInput] goes to the net, its classes to [finish] (null: the
/// heuristic threshold).
class PhotoInkStage {
  PhotoInkStage._(this._size, this._probe, this._fit, this._input, this._finish, {this.board = false});

  /// A blackboard: all chalk is handwriting, the print classifier does not run.
  final bool board;

  /// The net's input size, half the working scale.
  int get netW => _size().$1;
  int get netH => _size().$2;
  final (int, int) Function() _size;
  final (Float32List, Float32List, Float32List, int, int) Function() _probe;
  final void Function(Uint8List) _fit;
  final (Float32List, Float32List, Float32List) Function() _input;
  final PhotoInk Function(Uint8List? classes, Float32List? printLogits) _finish;

  /// A small first look for the net: planes, width, height.
  (Float32List, Float32List, Float32List, int, int) probeInput() => _probe();

  /// Working scale from the pen in the first look's [classes]; before
  /// [netInput]. Without it the scale comes from everything dark, ruling too.
  void fitScale(Uint8List? classes) {
    if (classes != null) _fit(classes);
  }

  (Float32List, Float32List, Float32List) netInput() => _input();

  /// The print classifier's input for the net's [classes] (null if none).
  (Float32List, int, int)? printInput(Uint8List? classes) =>
      !board && classes?.length == 4 * netW * netH ? printNetInput(classes!, 2 * netW, 2 * netH) : null;

  /// [printLogits]: the classifier's output for [printInput], if it ran.
  PhotoInk finish(Uint8List? classes, [Float32List? printLogits]) => _finish(classes, printLogits);
}

/// Longest side of the net's first look ([PhotoInkStage.probeInput]).
const _kProbeSide = 1200;

/// Width the net's mask gives a hairline (added in quadrature).
const _kMaskBlur = 3.0;

/// The net finds more short strokes with the pen a little over its size.
const _kOver = 1.3;

/// Sheet and scale of [photoToInk]; [net]: working size even, for the net.
PhotoInkStage photoInkStage(Uint8List rgba, int w, int h,
    {PhotoInkOptions o = const PhotoInkOptions(), bool net = false, SheetRegion? sheet}) {
  final watch = Stopwatch()..start();
  void lap(String s) => photoInkLaps?[s] = watch.elapsedMilliseconds;
  var src = _Rgb.fromRgba(rgba, w, h);
  var toSrc = _identity();
  if (math.max(w, h) > _kSourceSide) {
    final f = _kSourceSide / math.max(w, h);
    src = src.resize((w * f).round(), (h * f).round());
    toSrc = _scale(w / src.w, h / src.h);
  }
  // A board becomes paper first: chalk as ink, the board as the sheet. The
  // net reads the board as it is.
  final surface = o.surface ?? _surface(src);
  final raw = src;
  if (surface == PhotoSurface.board) src = _boardToPaper(src);
  var work = src;
  var rawWork = raw;
  var rectified = false;
  // The net knows paper only; a board keeps the brightness finder.
  if (surface == PhotoSurface.board) sheet = null;
  if (o.page) {
    final quad = sheet == null ? _findPage(src) : sheet.quad(src.w, src.h);
    if (quad != null) {
      final (img, m) = _rectify(src, quad);
      work = img;
      if (net) rawWork = identical(raw, src) ? img : _rectify(raw, quad).$1;
      toSrc = _mul(toSrc, _invert(m));
      rectified = true;
    }
  }

  lap('page');
  // Pen width at a reference scale, then the working scale from it.
  final yw = work.luma();
  final s0 = 1600 / math.max(work.w, work.h);
  final bw = math.max(1, (work.w * s0).round()), bh = math.max(1, (work.h * s0).round());
  final yb = _resizePlane(yw, work.w, work.h, bw, bh);
  final k0 = math.max(15, math.max(bw, bh) ~/ 60) | 1;
  final d0 = _lumaDarkness(yb, _paperLevel(yb, bw, bh, k0), bw, bh);
  final lvl0 = _inkLevel(d0);
  final m0 = Uint8List(d0.length);
  for (var i = 0; i < d0.length; i++) {
    if (d0[i] >= 0.55 * lvl0) m0[i] = 1;
  }
  // Twice the distance to paper along the ink's ridge, less the centre pixel.
  final dt0 = _chamfer(m0, bw, bh);
  final wv = <double>[];
  for (var y = 1; y < bh - 1; y++) {
    for (var x = 1; x < bw - 1; x++) {
      final i = y * bw + x, v = dt0[i];
      if (v == 0) continue;
      if (v >= dt0[i - 1] && v >= dt0[i + 1] && v >= dt0[i - bw] && v >= dt0[i + bw]) wv.add(v);
    }
  }
  wv.sort();
  final width0 = wv.length > 50 ? 2 * wv[wv.length ~/ 2] - 1 : 3.0;
  final side = math.max(work.w, work.h);
  var W = 1, H = 1;
  // [width]: the pen in pixels of the sheet [ref] px long.
  void fit(double width, double ref) {
    final s = math.min(ref / side * math.max(0.5 * 1600 / ref, o.penPx / math.max(width, 1.0)), o.maxSide / side);
    W = math.max(1, (work.w * s).round());
    H = math.max(1, (work.h * s).round());
    if (net) {
      W += W & 1;
      H += H & 1;
    }
  }

  fit(width0, 1600);
  lap('scale');
  // The net's input: the raw sheet at half the working scale (pen ~3 px).
  (Float32List, Float32List, Float32List) planes(int w, int h) => (
        _resizePlane(rawWork.r, rawWork.w, rawWork.h, w, h, cubic: true),
        _resizePlane(rawWork.g, rawWork.w, rawWork.h, w, h, cubic: true),
        _resizePlane(rawWork.b, rawWork.w, rawWork.h, w, h, cubic: true),
      );
  // Smaller when all that is dark is thick: of a pen past the net's range it
  // sees the edges only.
  final double ps = _kProbeSide * math.min(1.0, 1.5 * o.penPx / (width0 * 2 * _kProbeSide / 1600));
  final pw = math.max(1, (work.w * ps / side).round()), ph = math.max(1, (work.h * ps / side).round());
  return PhotoInkStage._(() => (W ~/ 2, H ~/ 2), () {
    final (r, g, b) = planes(pw, ph);
    return (r, g, b, pw, ph);
  }, (c) {
    // Chalk is the only thing light on a board: the first measure holds.
    if (surface == PhotoSurface.board) return;
    final w = 2 * pw, h = 2 * ph;
    if (c.length != w * h) return;
    final m = Uint8List.fromList([for (final v in c) v & 3 == 1 ? 1 : 0]);
    final pen = _meanWidth(m, w, h);
    if (pen > 0) fit(math.sqrt(math.max(1.0, pen * pen - _kMaskBlur * _kMaskBlur)) / _kOver, 2.0 * ps);
  }, () => planes(W ~/ 2, H ~/ 2), (cls, pl) {
    final ok = cls?.length == W * H;
    final gw = ((W + 63) ~/ 64) * 4, gh = ((H + 63) ~/ 64) * 4;
    if (ok && sheet != null) {
      // Working pixels -> photo pixels, for the region outside the sheet.
      sheet.clearOutside(cls!, W, H, _mul(toSrc, _scale(work.w / W, work.h / H)), w, h);
    }
    return _traceInk(work, yw, W, H, o, surface, rectified, toSrc, ok ? cls : null,
        ok && pl?.length == gw * gh ? pl : null, gw, gh, lap);
  }, board: surface == PhotoSurface.board);
}

PhotoInk _traceInk(_Rgb work, Float32List yw, int W, int H, PhotoInkOptions o, PhotoSurface surface,
    bool rectified, Float64List toSrc, Uint8List? cls, Float32List? printLogits, int gw, int gh,
    void Function(String) lap) {
  final k = math.max(15, (6 * o.penPx).toInt()) | 1;

  // Paper colour on a copy f times smaller (it is smooth); darkness of the
  // grey at full working size against it.
  final int f = math.max(1, k ~/ 8);
  final int sw = math.max(1, (W / f).round()), sh = math.max(1, (H / f).round());
  final ks = math.max(3, (k / f).round() | 1);
  final small = work.resize(sw, sh);
  final pr = _paperLevel(small.r, sw, sh, ks), pg = _paperLevel(small.g, sw, sh, ks);
  final pb = _paperLevel(small.b, sw, sh, ks);
  final py = Float32List(sw * sh);
  for (var i = 0; i < py.length; i++) {
    py[i] = 0.299 * pr[i] + 0.587 * pg[i] + 0.114 * pb[i];
  }
  // Every pixel's darkness: only printed pictures and a run without the
  // net's centre lines need it.
  late final d = _lumaDarkness(
      _resizePlane(yw, work.w, work.h, W, H, cubic: true), _resizePlane(py, sw, sh, W, H), W, H);
  lap('flatten');

  // Highlighter: light and strongly coloured. Out of the ink, traced apart.
  // Its bands are wider than the pen: paper measured over a wider window.
  final kw = 3 * ks;
  final qr = _paperLevel(small.r, sw, sh, kw), qg = _paperLevel(small.g, sw, sh, kw);
  final qb = _paperLevel(small.b, sw, sh, kw);
  final hlSmall = Uint8List(sw * sh);
  final Uint8List ink;
  if (cls != null) {
    ink = _netInk(cls, W, H, rectified, hlSmall, sw, sh);
  } else {
    ink = _thresholdInk(d, W, H, o, surface, rectified, small, sw, sh, ks, py, qr, qg, qb, hlSmall);
  }
  final printed = printLogits == null ? null : _splitPrinted(ink, W, H, printLogits, gw, gh, o.penPx, o.printMin);
  lap('ruling');
  final traced = _traceMask(ink, cls, () => d, yw, py, work, W, H, o, surface, rectified, toSrc, small, sw, sh, f, pr, pg, pb, qr, qg,
      qb, hlSmall, lap);
  if (printed == null) return traced;
  final pictures = _printedPictures(printed, ink, d, work, W, H, pr, pg, pb, sw, sh, o.penPx);
  lap('print');
  return PhotoInk(traced.strokes, traced.width, traced.height, toSrc,
      rectified: rectified, surface: surface, pictures: pictures);
}

/// The net's classes as the ink mask (the sheet's rectified edge cleared);
/// highlighter where it covers half of a block of the small copy.
Uint8List _netInk(Uint8List cls, int W, int H, bool rectified, Uint8List hlSmall, int sw, int sh) {
  final ink = Uint8List(W * H);
  final cnt = Uint32List(sw * sh), tot = Uint32List(sw * sh);
  for (var y = 0; y < H; y++) {
    final int ys = math.min(sh - 1, y * sh ~/ H) * sw;
    for (var x = 0; x < W; x++) {
      final int j = ys + math.min(sw - 1, x * sw ~/ W);
      tot[j]++;
      if (cls[y * W + x] & 3 == 2) cnt[j]++;
    }
  }
  for (var j = 0; j < hlSmall.length; j++) {
    hlSmall[j] = tot[j] > 0 && 2 * cnt[j] >= tot[j] ? 1 : 0;
  }
  final m = rectified ? math.max(3, (0.01 * math.max(W, H)).round()) : 0;
  for (var y = m; y < H - m; y++) {
    for (var x = m; x < W - m; x++) {
      if (cls[y * W + x] & 3 == 1) ink[y * W + x] = 1;
    }
  }
  return ink;
}

/// What to thin: the net's centre lines where the ink is clotted (deeper than
/// [_kClot] times [half], the pen's half width: strokes that touch), the ink
/// itself elsewhere; null when the model has no centre lines.
Uint8List? _centreLines(Uint8List cls, Uint8List ink, Float32List dist, double half, int W, int H, bool board) {
  final clot = Uint8List(W * H);
  var any = false;
  for (var i = 0; i < clot.length; i++) {
    if (dist[i] > _kClot * half) clot[i] = 1;
    if (cls[i] & 4 != 0) any = true;
  }
  if (!any) return null;
  final k = 2 * (_kClot * half + 1).ceil() + 1;
  final near = _dilate(clot, W, H, k, k);
  // One pixel fatter: the lines' small gaps close, touching strokes stay
  // apart (not on a board: chalk is broader, its letters tighter).
  var mid = Uint8List(W * H);
  for (var i = 0; i < mid.length; i++) {
    mid[i] = cls[i] >> 2 & 1;
  }
  if (!board) mid = _dilate(mid, W, H, 3, 3);
  final c = Uint8List(W * H);
  for (var i = 0; i < c.length; i++) {
    if (ink[i] == 1 && (near[i] == 0 || mid[i] == 1)) c[i] = 1;
  }
  // Ink with no line near it (a stroke too thick for the net) is thinned as
  // it is: nothing the mask holds may vanish here.
  final reach = 2 * (2 * _kClot * half + 1).ceil() + 1;
  final near2 = _dilate(c, W, H, reach, reach);
  final bare = Uint8List(W * H);
  var some = false;
  for (var i = 0; i < c.length; i++) {
    if (ink[i] == 1 && near2[i] == 0) {
      bare[i] = 1;
      some = true;
    }
  }
  if (some) {
    final back = _dilate(bare, W, H, 2 * reach - 1, 2 * reach - 1);
    for (var i = 0; i < c.length; i++) {
      if (ink[i] == 1 && back[i] == 1) c[i] = 1;
    }
  }
  return c;
}

const _kClot = 1.3;

/// The heuristic ink mask: darkness hysteresis, highlighter by tint, desk by
/// level, ruling profiles (README.md steps 4-6); fills [hlSmall].
Uint8List _thresholdInk(Float32List d, int W, int H, PhotoInkOptions o, PhotoSurface surface, bool rectified,
    _Rgb small, int sw, int sh, int ks, Float32List py, Float32List qr, Float32List qg, Float32List qb,
    Uint8List hlSmall) {
  final n = W * H;
  final ref = _percentile(Float32List.fromList([for (final v in py) v / 255]), 0.9);
  for (var i = 0; i < hlSmall.length; i++) {
    // Only on the sheet: warm wood and dark cloth look tinted against themselves.
    if (py[i] / 255 < 0.7 * ref || surface == PhotoSurface.board) continue;
    final r = math.min(1.0, small.r[i] / math.max(qr[i], 1)), g = math.min(1.0, small.g[i] / math.max(qg[i], 1));
    final b = math.min(1.0, small.b[i] / math.max(qb[i], 1));
    final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
    if (mx - mn > 0.2 && 1 - (0.299 * r + 0.587 * g + 0.114 * b) < 0.45 && mx > 0.7) hlSmall[i] = 1;
  }
  // Not paper: the background far darker than the sheet (desk, clothes).
  var notPaper = Uint8List(sw * sh);
  for (var i = 0; i < py.length; i++) {
    if (py[i] / 255 < 0.45 * ref) notPaper[i] = 1;
  }
  notPaper = _open(notPaper, sw, sh, ks, ks);
  final hlGrown = _dilate(hlSmall, sw, sh, 3, 3);
  for (var y = 0; y < H; y++) {
    final int ys = math.min(sh - 1, y * sh ~/ H) * sw;
    for (var x = 0; x < W; x++) {
      final int j = ys + math.min(sw - 1, x * sw ~/ W);
      if (notPaper[j] == 1 || hlGrown[j] == 1 && d[y * W + x] < 0.45) d[y * W + x] = 0;
    }
  }
  if (rectified) {
    // The sheet's own edge, a pixel or two off the found corners.
    final m = math.max(3, (0.01 * math.max(W, H)).round());
    for (var y = 0; y < H; y++) {
      for (var x = 0; x < W; x++) {
        if (x < m || y < m || x >= W - m || y >= H - m) d[y * W + x] = 0;
      }
    }
  }
  final lvl = _inkLevel(d);

  var ink = _hysteresis(d, W, H, o.lo * lvl, o.hi * lvl);
  // Gaps between close strokes and small loops are lighter than the ink
  // beside them: they stay open.
  final kk = (2 * o.penPx).toInt() | 1;
  final peak = _maxFilterF(d, W, H, kk, kk);
  for (var i = 0; i < n; i++) {
    if (ink[i] == 1 && d[i] < o.core * peak[i]) ink[i] = 0;
  }

  if (o.rule) {
    final faint = Uint8List(n);
    for (var i = 0; i < n; i++) {
      if (d[i] >= 0.08) faint[i] = 1;
    }
    final lines = _rulingMask(d, W, H, _skew(faint, W, H), math.max(12, (0.015 * math.max(W, H)).toInt()), lvl);
    if (lines.contains(1)) {
      final dd = Float32List(n);
      for (var i = 0; i < n; i++) {
        if (ink[i] == 1 && lines[i] == 0) dd[i] = d[i];
      }
      ink = _hysteresis(dd, W, H, o.lo * lvl, o.hi * lvl);
    }
  }
  return ink;
}

PhotoInk _traceMask(Uint8List ink0, Uint8List? cls, Float32List Function() dark, Float32List yw, Float32List py, _Rgb work, int W, int H, PhotoInkOptions o, PhotoSurface surface,
    bool rectified, Float64List toSrc, _Rgb small, int sw, int sh, int f, Float32List pr, Float32List pg,
    Float32List pb, Float32List qr, Float32List qg, Float32List qb, Uint8List hlSmall, void Function(String) lap) {
  // The pen as it came out: [PhotoInkOptions.maxSide] leaves thin writing on
  // a big photo well under penPx, and every size below follows the pen.
  final half0 = _halfWidth(_chamfer(ink0, W, H), W, H);
  final pen = half0 == 0 ? o.penPx : _lineWidth(half0).clamp(2.0, o.penPx);
  final ink = pen < 4.5 ? Uint8List.fromList(ink0) : _majority(ink0, W, H);
  _fillHoles(ink, W, H, math.max(2, (0.6 * pen * pen).toInt()));
  _dropSmall(ink, W, H, math.max(4, (0.5 * pen * pen).toInt()));
  final dist = _chamfer(ink, W, H);
  // The net's centre lines keep touching strokes apart; without them the
  // mask itself is thinned, closed-up loops reopened first.
  final centre = cls == null ? null : _centreLines(cls, ink, dist, half0, W, H, surface == PhotoSurface.board);
  if (centre == null && o.carve > 0) _carveLoops(ink, dist, dark(), W, H, o.carve);
  final sk = _thin(centre ?? ink, W, H);
  _unstair(sk, W, H);
  // Also after straightening: a sliver of desk along the sheet's edge.
  _dropTouching(ink, sk, dist, W, H, pen);
  _clearFrame(sk, W, H, math.max(2, (0.5 * pen).round()));
  lap('thin');
  final paths = traceSkeleton(sk, W, H, math.max(2, (0.8 * pen).toInt()), (1.7 * pen).toInt());

  lap('trace');
  // Output: working pixels back to the straightened sheet (or the photo).
  final ox = work.w / W, oy = work.h / H;
  double darkAt(int p) {
    final x = p % W, y = p ~/ W;
    final int j = math.min(sh - 1, y * sh ~/ H) * sw + math.min(sw - 1, x * sw ~/ W);
    final int i = math.min(work.h - 1, (y * oy).floor()) * work.w + math.min(work.w - 1, (x * ox).floor());
    return math.max(0, 1 - yw[i] / math.max(py[j], 1));
  }

  // The same between pixels.
  double inkAt(double x, double y) {
    final fx = (x * ox - 0.5).clamp(0.0, work.w - 1.0), fy = (y * oy - 0.5).clamp(0.0, work.h - 1.0);
    final x0 = fx.floor(), y0 = fy.floor(), x1 = math.min(x0 + 1, work.w - 1), y1 = math.min(y0 + 1, work.h - 1);
    final tx = fx - x0, ty = fy - y0;
    final v = (yw[y0 * work.w + x0] * (1 - tx) + yw[y0 * work.w + x1] * tx) * (1 - ty) +
        (yw[y1 * work.w + x0] * (1 - tx) + yw[y1 * work.w + x1] * tx) * ty;
    final int j = (y * sh / H).floor().clamp(0, sh - 1) * sw + (x * sw / W).floor().clamp(0, sw - 1);
    return math.max(0, 1 - v / math.max(py[j], 1));
  }

  // Ink colour against the paper: the photo's pixel over the paper level.
  (double, double, double) colourAt(int p) {
    final x = p % W, y = p ~/ W;
    final wx = math.min(work.w - 1, (x * ox).floor()), wy = math.min(work.h - 1, (y * oy).floor());
    final int j = math.min(sh - 1, y * sh ~/ H) * sw + math.min(sw - 1, x * sw ~/ W);
    final i = wy * work.w + wx;
    return (
      math.min(1.0, work.r[i] / math.max(pr[j], 1)),
      math.min(1.0, work.g[i] / math.max(pg[j], 1)),
      math.min(1.0, work.b[i] / math.max(pb[j], 1)),
    );
  }

  PhotoInk emit(PhotoInkOptions o) {
    final out = <PhotoStroke>[];
    final kept = [for (final p in paths) if (p.length >= 2) p];
    final smooth = <List<(double, double)>>[];
    final widths = <double>[], argb = <int>[];
    for (final path in kept) {
      final closed = path.length > 8 && path.first == path.last;
      final ws = [for (final p in path) dist[p]]..sort();
      final raw = [for (final p in path) (p % W + 0.5, p ~/ W + 0.5)];
      smooth.add(o.stiff > 0
          ? _penLine(raw, math.max(2.0, _lineWidth(ws[ws.length ~/ 2])), closed, o.stiff, inkAt)
          : _smooth(raw, math.max(0.7, o.sigma * pen / o.penPx), closed));
      final dp = [for (final p in path) darkAt(p)], dk = [...dp]..sort();
      final cut = dk[dk.length ~/ 2];
      final rs = <double>[], gs = <double>[], bs = <double>[];
      for (var k = 0; k < path.length; k++) {
        if (dp[k] < cut) continue;
        final (r, g, b) = colourAt(path[k]);
        rs.add(r);
        gs.add(g);
        bs.add(b);
      }
      widths.add(_lineWidth(ws[ws.length ~/ 2]) * ox);
      argb.add(_argb(_median(rs), _median(gs), _median(bs)));
    }
    final half = math.max(1.0, _halfWidth(dist, W, H));
    for (final (i, pts) in _splice(kept, smooth, argb, W, H, o.splice * 2 * half, half + 1.5)) {
      final wide = math.max(2.0, widths[i] / ox), f = _pressure(pts, wide, inkAt), dp = _thinOut(pts, f, wide, o.thin);
      out.add(PhotoStroke(
          Float64List.fromList([for (final k in dp) ...[pts[k].$1 * ox, pts[k].$2 * oy]]), widths[i], argb[i],
          widths: Float64List.fromList([for (final k in dp) f[k]])));
    }

    // Highlighter strokes, on the small copy: wide, along each band's middle.
    final hp = math.max(1, (2 * o.penPx / f).round()) | 1;
    final hm = _open(hlSmall, sw, sh, hp, hp);
    _dropSmall(hm, sw, sh, (30 * o.penPx * o.penPx / (f * f)).ceil());
    if (hm.contains(1)) {
      final hd = _chamfer(hm, sw, sh);
      final hs = _thin(hm, sw, sh);
      _unstair(hs, sw, sh);
      _clearFrame(hs, sw, sh, 2);
      final hx = work.w / sw, hy = work.h / sh;
      for (final path in traceSkeleton(hs, sw, sh, math.max(2, (4 * o.penPx / f).round()))) {
        if (path.length < 2) continue;
        var pts = [for (final p in path) (p % sw + 0.5, p ~/ sw + 0.5)];
        pts = _douglasPeucker(_smooth(pts, 3 * o.sigma / f, false), 1.0 / f);
        final ws = [for (final p in path) hd[p]]..sort();
        double ch(Float32List c, Float32List pc) =>
            _median([for (final p in path) math.min(1.0, c[p] / math.max(pc[p], 1))]);
        out.add(PhotoStroke(
          Float64List.fromList([for (final (x, y) in pts) ...[x * hx, y * hy]]),
          2 * ws[ws.length ~/ 2] * hx,
          _argb(ch(small.r, qr), ch(small.g, qg), ch(small.b, qb)),
          highlighter: true,
        ));
      }
    }
    // A found sheet is the picture: its edge is the frame.
    if (!rectified) dropSheetEdges(out, work.w.toDouble(), work.h.toDouble());
    _dropFrameEdges(out, work.w.toDouble(), work.h.toDouble());
    if (surface == PhotoSurface.paper) dropFaintSpecks(out);
    lap('emit');
    return PhotoInk(out, work.w.toDouble(), work.h.toDouble(), toSrc, rectified: rectified, surface: surface);
  }

  photoInkTap?.call(emit);
  return emit(o);
}

/// The sheet's own edge inside the picture (a desk band below a scan, a
/// found sheet a little too large): README.md step 10.
void dropSheetEdges(List<PhotoStroke> strokes, double w, double h) {
  final ws = [
    for (final s in strokes)
      if (!s.highlighter) s.width
  ];
  if (ws.isEmpty) return;
  final pen = math.max(1.0, _median(ws));
  for (var side = 0; side < 4; side++) {
    // u along the side, v the distance from it (0 top, 1 bottom, 2 left, 3 right).
    final along = side < 2 ? w : h, depth = side < 2 ? h : w;
    (double, double) uv(double x, double y) => switch (side) {
          0 => (x, y),
          1 => (x, h - y),
          2 => (y, x),
          _ => (y, w - x),
        };
    final edge = _sheetEdge(strokes, uv, along, depth, pen);
    if (edge == null) continue;
    final (a, b, c, tol) = edge;
    bool off(double x, double y) {
      final (u, v) = uv(x, y);
      return v <= a + b * u + c * u * u + tol;
    }

    final cut = <PhotoStroke>[];
    for (final s in strokes) {
      final p = s.points;
      var any = false;
      for (var k = 0; k + 1 < p.length && !any; k += 2) {
        any = off(p[k], p[k + 1]);
      }
      if (!any) {
        cut.add(s);
        continue;
      }
      // Keep the runs on the sheet, resampled at half a pen width.
      var run = <(double, double)>[];
      void flush() {
        if (_length(run) >= 2 * pen) {
          final dp = _douglasPeucker(run, 0.2);
          cut.add(PhotoStroke(
              Float64List.fromList([
                for (final (x, y) in dp) ...[x, y]
              ]),
              s.width,
              s.color,
              highlighter: s.highlighter));
        }
        run = [];
      }

      for (final (x, y) in _resample(p, pen / 2)) {
        if (off(x, y)) {
          flush();
        } else {
          run.add((x, y));
        }
      }
      flush();
    }
    strokes
      ..clear()
      ..addAll(cut);
  }
}

/// A line of ink along one side ([uv] maps to along / away from it) within
/// its outer tenth, reaching both ends: (a, b, c, tol) of v = a + bu + cu^2.
(double, double, double, double)? _sheetEdge(
    List<PhotoStroke> strokes, (double, double) Function(double, double) uv, double along, double depth, double pen) {
  final band = 0.1 * depth;
  // Per stroke its resampled points as (u, v), only strokes reaching the band.
  final su = <Float64List>[], sv = <Float64List>[];
  var count = 0;
  for (final s in strokes) {
    if (s.highlighter) continue;
    final pts = _resample(s.points, pen / 2);
    final u = Float64List(pts.length), v = Float64List(pts.length);
    var inBand = false;
    for (var i = 0; i < pts.length; i++) {
      final (pu, pv) = uv(pts[i].$1, pts[i].$2);
      u[i] = pu;
      v[i] = pv;
      inBand |= v[i] <= band;
    }
    if (!inBand) continue;
    su.add(u);
    sv.add(v);
    count += pts.length;
  }
  const bins = 40;
  if (count < bins) return null;
  final wide = math.max(3 * pen, 0.01 * depth), tol = math.max(2 * pen, 0.005 * depth);
  final maxSlope = math.tan(8 * math.pi / 180), parallel = math.cos(20 * math.pi / 180);
  // Bins of the side covered by strokes running along the curve: half their
  // steps near it and parallel to it (a written line zigzags), and the span.
  (int, int, int) cover(double a, double b, double c, double t) {
    final hit = List<bool>.filled(bins, false);
    for (var k = 0; k < su.length; k++) {
      final u = su[k], v = sv[k];
      bool near(int i) => (v[i] - a - b * u[i] - c * u[i] * u[i]).abs() <= t;
      var good = 0;
      for (var i = 1; i < u.length; i++) {
        if (!near(i) || !near(i - 1)) continue;
        final du = u[i] - u[i - 1], dv = v[i] - v[i - 1], len = math.sqrt(du * du + dv * dv);
        final tu = 1.0, tv = b + 2 * c * u[i], tl = math.sqrt(1 + tv * tv);
        if (len > 0 && (du * tu + dv * tv).abs() / (len * tl) >= parallel) good++;
      }
      if (u.length > 1 ? 2 * good < u.length - 1 : !near(0)) continue;
      for (var i = 0; i < u.length; i++) {
        if (near(i) && u[i] >= 0 && u[i] <= along) hit[math.min(bins - 1, (u[i] / along * bins).floor())] = true;
      }
    }
    final first = hit.indexOf(true), last = hit.lastIndexOf(true);
    return (hit.where((e) => e).length, first, last);
  }

  // Line hypotheses through pairs of points far apart along the side.
  var best = (0, 0.0, 0.0);
  var seed = 12345;
  int next(int n) => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) % n;
  final us = [for (final u in su) ...u], vs = [for (final v in sv) ...v];
  for (var t = 0; t < 400; t++) {
    final i = next(us.length), j = next(us.length);
    final du = us[j] - us[i];
    if (du.abs() < 0.3 * along || vs[i] > band || vs[j] > band) continue;
    final b = (vs[j] - vs[i]) / du;
    if (b.abs() > maxSlope) continue;
    final a = vs[i] - b * us[i];
    final (n, _, _) = cover(a, b, 0, wide);
    if (n > best.$1) best = (n, a, b);
  }
  if (best.$1 < 0.5 * bins) return null;
  // Refit a gentle curve (a curled edge) to the points near the line.
  final (_, a0, b0) = best;
  final fit = _fitQuadratic([
    for (var i = 0; i < us.length; i++)
      if ((vs[i] - a0 - b0 * us[i]).abs() <= wide && us[i] >= 0 && us[i] <= along) (us[i], vs[i])
  ]);
  if (fit == null) return null;
  final (a, b, c) = fit;
  final (n, first, last) = cover(a, b, c, tol);
  if (n < 0.5 * bins || first > 1 || last < bins - 2) return null;
  for (var k = 0; k <= 10; k++) {
    final u = along * k / 10, v = a + b * u + c * u * u;
    if (v < -tol || v > band + tol || (b + 2 * c * u).abs() > maxSlope) return null;
  }
  // A margin or a ruled line has writing beyond it, a desk next to nothing.
  var onLine = 0.0, beyond = 0.0;
  for (var k = 0; k < su.length; k++) {
    for (var i = 0; i < su[k].length; i++) {
      final u = su[k][i], dv = sv[k][i] - (a + b * u + c * u * u);
      if (dv.abs() <= tol) {
        onLine += 1;
      } else if (dv < 0) {
        beyond += 1;
      }
    }
  }
  return 10 * beyond <= onLine ? (a, b, c, tol) : null;
}

/// Least squares v = a + bu + cu^2 (u scaled for conditioning).
(double, double, double)? _fitQuadratic(List<(double, double)> p) {
  if (p.length < 3) return null;
  var su = 0.0;
  for (final (u, _) in p) {
    su = math.max(su, u.abs());
  }
  if (su == 0) return null;
  final m = List.generate(3, (_) => List<double>.filled(4, 0));
  for (final (u0, v) in p) {
    final u = u0 / su, r = [1.0, u, u * u];
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        m[i][j] += r[i] * r[j];
      }
      m[i][3] += r[i] * v;
    }
  }
  for (var i = 0; i < 3; i++) {
    var piv = i;
    for (var k = i + 1; k < 3; k++) {
      if (m[k][i].abs() > m[piv][i].abs()) piv = k;
    }
    final t = m[i];
    m[i] = m[piv];
    m[piv] = t;
    if (m[i][i].abs() < 1e-9) return null;
    for (var k = 0; k < 3; k++) {
      if (k == i) continue;
      final f = m[k][i] / m[i][i];
      for (var j = i; j < 4; j++) {
        m[k][j] -= f * m[i][j];
      }
    }
  }
  return (m[0][3] / m[0][0], m[1][3] / m[1][1] / su, m[2][3] / m[2][2] / (su * su));
}

/// A flat [x0, y0, ...] polyline as points at most [step] apart.
List<(double, double)> _resample(Float64List p, double step) {
  final out = <(double, double)>[];
  for (var k = 0; k + 1 < p.length; k += 2) {
    if (k == 0) {
      out.add((p[0], p[1]));
      continue;
    }
    final x0 = p[k - 2], y0 = p[k - 1], dx = p[k] - x0, dy = p[k + 1] - y0;
    final n = math.max(1, (math.sqrt(dx * dx + dy * dy) / step).ceil());
    for (var i = 1; i <= n; i++) {
      out.add((x0 + dx * i / n, y0 + dy * i / n));
    }
  }
  return out;
}

/// Highlighter along the picture's border: the sheet's tinted curl or
/// shadow (a highlighter marks writing, never the page's outer 4%).
void _dropFrameEdges(List<PhotoStroke> strokes, double w, double h) {
  final mx = 0.04 * w, my = 0.04 * h;
  strokes.removeWhere((s) {
    if (!s.highlighter) return false;
    final p = s.points;
    var near = 0;
    for (var k = 0; k + 1 < p.length; k += 2) {
      if (p[k] < mx || p[k] > w - mx || p[k + 1] < my || p[k + 1] > h - my) near++;
    }
    return near >= 0.3 * (p.length ~/ 2);
  });
}

/// Marks under 5 pen widths long and under 0.3 of the darkness of the writing
/// around them: ink showing through from the back, dents, grain (README.md 11).
void dropFaintSpecks(List<PhotoStroke> strokes) {
  final pens = [for (final s in strokes) if (!s.highlighter) s.width];
  if (pens.isEmpty) return;
  final pen = _median(pens);
  double ink(int c) => 1 - (0.299 * (c >> 16 & 255) + 0.587 * (c >> 8 & 255) + 0.114 * (c & 255)) / 255;
  final long = <(double, double, double)>[], short = <(PhotoStroke, double, double)>[];
  for (final s in strokes) {
    if (s.highlighter) continue;
    final p = s.points;
    var l = 0.0, x = 0.0, y = 0.0;
    for (var k = 0; k + 1 < p.length; k += 2) {
      x += p[k];
      y += p[k + 1];
      if (k > 0) l += _dist((p[k - 2], p[k - 1]), (p[k], p[k + 1]));
    }
    final n = p.length ~/ 2;
    if (l > 6 * pen) long.add((x / n, y / n, ink(s.color)));
    if (l < 5 * pen) short.add((s, x / n, y / n));
  }
  const around = 15;
  if (long.length < 5) return;
  final gone = <PhotoStroke>{};
  final far = List<double>.filled(around, 0), dark = List<double>.filled(around, 0);
  for (final (s, x, y) in short) {
    var n = 0;
    for (final (lx, ly, d) in long) {
      final q = (lx - x) * (lx - x) + (ly - y) * (ly - y);
      if (n == around && q >= far[n - 1]) continue;
      var k = n < around ? n++ : n - 1;
      for (; k > 0 && far[k - 1] > q; k--) {
        far[k] = far[k - 1];
        dark[k] = dark[k - 1];
      }
      far[k] = q;
      dark[k] = d;
    }
    if (ink(s.color) < 0.3 * _median(dark.sublist(0, n))) gone.add(s);
  }
  strokes.removeWhere(gone.contains);
}

int _argb(double r, double g, double b) {
  int c(double v) => (255 * v).round().clamp(0, 255);
  return 0xFF000000 | (c(r) << 16) | (c(g) << 8) | c(b);
}

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  v.sort();
  return v[v.length ~/ 2];
}

// ---------------------------------------------------------------- images

/// RGB planes, 0..255.
class _Rgb {
  _Rgb(this.w, this.h, this.r, this.g, this.b);
  final int w, h;
  final Float32List r, g, b;

  factory _Rgb.fromRgba(Uint8List rgba, int w, int h) {
    final n = w * h;
    final r = Float32List(n), g = Float32List(n), b = Float32List(n);
    for (var i = 0; i < n; i++) {
      if (rgba[4 * i + 3] == 255) {
        r[i] = rgba[4 * i].toDouble();
        g[i] = rgba[4 * i + 1].toDouble();
        b[i] = rgba[4 * i + 2].toDouble();
        continue;
      }
      final a = rgba[4 * i + 3] / 255;
      r[i] = rgba[4 * i] * a + 255 * (1 - a);
      g[i] = rgba[4 * i + 1] * a + 255 * (1 - a);
      b[i] = rgba[4 * i + 2] * a + 255 * (1 - a);
    }
    return _Rgb(w, h, r, g, b);
  }

  Float32List luma() {
    final y = Float32List(w * h);
    for (var i = 0; i < y.length; i++) {
      y[i] = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i];
    }
    return y;
  }

  /// Area average when shrinking, bilinear when growing.
  _Rgb resize(int nw, int nh) {
    if (nw == w && nh == h) return this;
    return _Rgb(nw, nh, _resizePlane(r, w, h, nw, nh), _resizePlane(g, w, h, nw, nh), _resizePlane(b, w, h, nw, nh));
  }
}

Float32List _resizePlane(Float32List src, int w, int h, int nw, int nh, {bool cubic = false}) {
  if (nw == w && nh == h) return src;
  final tmp = Float32List(nw * h);
  final (nx, ix, wx) = _taps(_resampleWeights(w, nw, cubic));
  for (var y = 0, o = 0; y < h; y++) {
    final row = y * w;
    if (nx == 4) {
      for (var t = 0; t < ix.length; t += 4) {
        tmp[o++] = src[row + ix[t]] * wx[t] + src[row + ix[t + 1]] * wx[t + 1] + src[row + ix[t + 2]] * wx[t + 2] +
            src[row + ix[t + 3]] * wx[t + 3];
      }
    } else if (nx == 2) {
      for (var t = 0; t < ix.length; t += 2) {
        tmp[o++] = src[row + ix[t]] * wx[t] + src[row + ix[t + 1]] * wx[t + 1];
      }
    } else {
      for (var t = 0; t < ix.length;) {
        var sum = 0.0;
        for (final e = t + nx; t < e; t++) {
          sum += src[row + ix[t]] * wx[t];
        }
        tmp[o++] = sum;
      }
    }
  }
  final out = Float32List(nw * nh);
  final (ny, iy, wy) = _taps(_resampleWeights(h, nh, cubic));
  for (var y = 0, o = 0; y < nh; y++, o += nw) {
    final t = y * ny;
    if (ny == 4) {
      final a = iy[t] * nw, b = iy[t + 1] * nw, c = iy[t + 2] * nw, d = iy[t + 3] * nw;
      final fa = wy[t], fb = wy[t + 1], fc = wy[t + 2], fd = wy[t + 3];
      for (var x = 0; x < nw; x++) {
        out[o + x] = tmp[a + x] * fa + tmp[b + x] * fb + tmp[c + x] * fc + tmp[d + x] * fd;
      }
      continue;
    }
    for (var j = t; j < t + ny; j++) {
      final srow = iy[j] * nw, f = wy[j];
      if (f == 0) continue;
      for (var x = 0; x < nw; x++) {
        out[o + x] += tmp[srow + x] * f;
      }
    }
  }
  return out;
}

/// [_resampleWeights] in two flat lists, every output with the same number
/// of taps (the missing ones weigh 0).
(int, Int32List, Float64List) _taps(List<(Int32List, Float64List)> w) {
  var n = 0;
  for (final (i, _) in w) {
    n = math.max(n, i.length);
  }
  final idx = Int32List(n * w.length), wt = Float64List(n * w.length);
  for (var k = 0; k < w.length; k++) {
    final (i, f) = w[k];
    for (var j = 0; j < n; j++) {
      idx[k * n + j] = i[math.min(j, i.length - 1)];
      if (j < i.length) wt[k * n + j] = f[j];
    }
  }
  return (n, idx, wt);
}

/// Per output index along one axis: source indices and weights. Area
/// average when shrinking, linear when growing.
List<(Int32List, Float64List)> _resampleWeights(int n, int nn, bool cubic) {
  final s = n / nn;
  final out = <(Int32List, Float64List)>[];
  for (var i = 0; i < nn; i++) {
    if (s > 1) {
      final f0 = i * s, f1 = (i + 1) * s;
      final idx = <int>[], wt = <double>[];
      for (var k = f0.floor(); k < f1.ceil() && k < n; k++) {
        final c = math.min(f1, k + 1.0) - math.max(f0, k.toDouble());
        if (c <= 0) continue;
        idx.add(k);
        wt.add(c / s);
      }
      out.add((Int32List.fromList(idx), Float64List.fromList(wt)));
    } else if (!cubic) {
      final f = ((i + 0.5) * s - 0.5).clamp(0.0, n - 1.0);
      final k0 = f.floor(), k1 = math.min(k0 + 1, n - 1), t = f - k0;
      out.add((Int32List.fromList([k0, k1]), Float64List.fromList([1 - t, t])));
    } else {
      // Catmull-Rom: thin gaps between strokes stay lighter than linear keeps them.
      final f = ((i + 0.5) * s - 0.5).clamp(0.0, n - 1.0);
      final k0 = f.floor(), t = f - k0, t2 = t * t, t3 = t2 * t;
      out.add((
        Int32List.fromList([for (var j = -1; j <= 2; j++) (k0 + j).clamp(0, n - 1)]),
        Float64List.fromList([
          0.5 * (-t3 + 2 * t2 - t),
          0.5 * (3 * t3 - 5 * t2 + 2),
          0.5 * (-3 * t3 + 4 * t2 + t),
          0.5 * (t3 - t2),
        ]),
      ));
    }
  }
  return out;
}

/// Paper level per pixel (grey closing: ink removed, shadow edges kept), and
/// the image divided by it, 0..1.
/// Paper level of a plane: a grey closing (ink removed, shadow edges kept)
/// over a [k] x [k] window, softened, never below the plane itself.
Float32List _paperLevel(Float32List p, int w, int h, int k) {
  var bg = _minFilterF(_maxFilterF(p, w, h, k, k), w, h, k, k);
  bg = _boxBlur(bg, w, h, (k ~/ 2) | 1);
  for (var i = 0; i < bg.length; i++) {
    if (bg[i] < p[i]) bg[i] = p[i];
  }
  return bg;
}

/// 1 - grey / paper level, 0..1.
Float32List _lumaDarkness(Float32List y, Float32List paper, int w, int h) {
  final d = Float32List(w * h);
  for (var i = 0; i < d.length; i++) {
    final v = 1 - y[i] / math.max(math.max(paper[i], y[i]), 1);
    d[i] = v < 0 ? 0 : v;
  }
  return d;
}

/// How dark the page's ink is: a high percentile of what is clearly not paper.
double _inkLevel(Float32List d) {
  final v = [for (final x in d) if (x > 0.12) x];
  if (v.length < 50) return 0.5;
  v.sort();
  return v[(0.9 * (v.length - 1)).round()];
}

double _percentile(Float32List v, double q) {
  final hist = Int32List(1025);
  for (final x in v) {
    hist[(x.clamp(0.0, 1.0) * 1024).toInt()]++;
  }
  final want = q * v.length;
  var acc = 0;
  for (var i = 0; i < hist.length; i++) {
    acc += hist[i];
    if (acc >= want) return i / 1024;
  }
  return 1;
}

/// Running max/min over a [kx] x [ky] window (van Herk / Gil-Werman: two
/// block scans per axis, the window clipped to the image).
Float32List _extremeF(Float32List src, int w, int h, int kx, int ky, bool max) {
  final pad = max ? double.negativeInfinity : double.infinity;
  var cur = src;
  if (kx > 1) {
    final r = kx ~/ 2, k = 2 * r + 1, n = w + 2 * r;
    final a = Float64List(n), g = Float64List(n), hh = Float64List(n);
    final out = Float32List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var i = 0; i < n; i++) {
        final x = i - r;
        a[i] = x < 0 || x >= w ? pad : cur[row + x];
      }
      for (var i = 0; i < n; i++) {
        g[i] = i % k == 0 ? a[i] : (max ? math.max(g[i - 1], a[i]) : math.min(g[i - 1], a[i]));
      }
      for (var i = n - 1; i >= 0; i--) {
        hh[i] = (i + 1) % k == 0 || i == n - 1 ? a[i] : (max ? math.max(hh[i + 1], a[i]) : math.min(hh[i + 1], a[i]));
      }
      for (var x = 0; x < w; x++) {
        // Window [x, x + 2r] in padded indices.
        final lo = hh[x], hi = g[x + 2 * r];
        out[row + x] = max ? math.max(lo, hi) : math.min(lo, hi);
      }
    }
    cur = out;
  }
  if (ky > 1) {
    final r = ky ~/ 2, k = 2 * r + 1, n = h + 2 * r;
    final g = Float32List(n * w), hh = Float32List(n * w);
    double at(int i, int x) {
      final y = i - r;
      return y < 0 || y >= h ? pad : cur[y * w + x];
    }

    for (var i = 0; i < n; i++) {
      final o = i * w;
      if (i % k == 0) {
        for (var x = 0; x < w; x++) {
          g[o + x] = at(i, x);
        }
      } else {
        for (var x = 0; x < w; x++) {
          final v = at(i, x), p = g[o - w + x];
          g[o + x] = max ? (v > p ? v : p) : (v < p ? v : p);
        }
      }
    }
    for (var i = n - 1; i >= 0; i--) {
      final o = i * w;
      if ((i + 1) % k == 0 || i == n - 1) {
        for (var x = 0; x < w; x++) {
          hh[o + x] = at(i, x);
        }
      } else {
        for (var x = 0; x < w; x++) {
          final v = at(i, x), p = hh[o + w + x];
          hh[o + x] = max ? (v > p ? v : p) : (v < p ? v : p);
        }
      }
    }
    final out = Float32List(w * h);
    for (var y = 0; y < h; y++) {
      final lo = y * w, hi = (y + 2 * r) * w, o = y * w;
      for (var x = 0; x < w; x++) {
        final p = hh[lo + x], q = g[hi + x];
        out[o + x] = max ? (p > q ? p : q) : (p < q ? p : q);
      }
    }
    cur = out;
  }
  return identical(cur, src) ? Float32List.fromList(src) : cur;
}

Float32List _maxFilterF(Float32List s, int w, int h, int kx, int ky) => _extremeF(s, w, h, kx, ky, true);
Float32List _minFilterF(Float32List s, int w, int h, int kx, int ky) => _extremeF(s, w, h, kx, ky, false);

/// Binary dilation/erosion by a [kx] x [ky] box, via running counts.
Uint8List _morph(Uint8List m, int w, int h, int kx, int ky, bool dilate) {
  // Count of set pixels in the window: dilate = any, erode = all (clipped).
  final rx = kx ~/ 2, ry = ky ~/ 2;
  final rowSum = Int32List(w * h);
  for (var y = 0; y < h; y++) {
    final o = y * w;
    var sum = 0;
    for (var x = 0; x <= math.min(rx, w - 1); x++) {
      sum += m[o + x];
    }
    for (var x = 0; x < w; x++) {
      rowSum[o + x] = sum;
      final add = x + rx + 1, sub = x - rx;
      if (add < w) sum += m[o + add];
      if (sub >= 0) sum -= m[o + sub];
    }
  }
  final out = Uint8List(w * h);
  final col = Int32List(w);
  for (var y = 0; y <= math.min(ry, h - 1); y++) {
    for (var x = 0; x < w; x++) {
      col[x] += rowSum[y * w + x];
    }
  }
  for (var y = 0; y < h; y++) {
    final o = y * w;
    final y0 = math.max(0, y - ry), y1 = math.min(h - 1, y + ry);
    for (var x = 0; x < w; x++) {
      final x0 = math.max(0, x - rx), x1 = math.min(w - 1, x + rx);
      final full = (x1 - x0 + 1) * (y1 - y0 + 1);
      if (dilate ? col[x] > 0 : col[x] == full) out[o + x] = 1;
    }
    final add = y + ry + 1, sub = y - ry;
    if (add < h) {
      for (var x = 0; x < w; x++) {
        col[x] += rowSum[add * w + x];
      }
    }
    if (sub >= 0) {
      for (var x = 0; x < w; x++) {
        col[x] -= rowSum[sub * w + x];
      }
    }
  }
  return out;
}

Uint8List _dilate(Uint8List m, int w, int h, int kx, int ky) => _morph(m, w, h, kx, ky, true);
Uint8List _erode(Uint8List m, int w, int h, int kx, int ky) => _morph(m, w, h, kx, ky, false);
Uint8List _open(Uint8List m, int w, int h, int kx, int ky) => _dilate(_erode(m, w, h, kx, ky), w, h, kx, ky);

/// Box mean over a [k] x [k] window clipped to the image (running sums).
Float32List _boxBlur(Float32List src, int w, int h, int k) {
  final r = k ~/ 2;
  final tmp = Float32List(w * h);
  for (var y = 0; y < h; y++) {
    final o = y * w;
    var sum = 0.0;
    var lo = 0, hi = -1;
    for (var x = 0; x < w; x++) {
      final nlo = math.max(0, x - r), nhi = math.min(w - 1, x + r);
      while (hi < nhi) {
        sum += src[o + ++hi];
      }
      while (lo < nlo) {
        sum -= src[o + lo++];
      }
      tmp[o + x] = sum / (hi - lo + 1);
    }
  }
  final out = Float32List(w * h);
  final col = Float64List(w);
  var lo = 0, hi = -1;
  for (var y = 0; y < h; y++) {
    final nlo = math.max(0, y - r), nhi = math.min(h - 1, y + r);
    while (hi < nhi) {
      hi++;
      for (var x = 0; x < w; x++) {
        col[x] += tmp[hi * w + x];
      }
    }
    while (lo < nlo) {
      for (var x = 0; x < w; x++) {
        col[x] -= tmp[lo * w + x];
      }
      lo++;
    }
    final cnt = hi - lo + 1, o = y * w;
    for (var x = 0; x < w; x++) {
      out[o + x] = col[x] / cnt;
    }
  }
  return out;
}

/// The [value] pixels of a mask as row runs joined into components (8- or
/// 4-connected), numbered 1..n in reading order.
class _Runs {
  _Runs(Uint8List m, int w, int h, {int value = 1, bool eight = true}) {
    var cap = 1024, n = 0;
    var a = Int32List(cap), b = Int32List(cap), up = Int32List(cap);
    int root(int i) {
      while (up[i] != i) {
        i = up[i] = up[up[i]];
      }
      return i;
    }

    final reach = eight ? 1 : 0;
    var prev0 = 0, prev1 = 0;
    for (var y = 0; y < h; y++) {
      final row = y * w, end = row + w, first = n;
      var q = prev0;
      for (var i = row; i < end; i++) {
        if (m[i] != value) continue;
        final s = i;
        while (i < end && m[i] == value) {
          i++;
        }
        if (n == cap) {
          cap *= 2;
          a = Int32List(cap)..setAll(0, a);
          b = Int32List(cap)..setAll(0, b);
          up = Int32List(cap)..setAll(0, up);
        }
        a[n] = s;
        b[n] = i;
        up[n] = n;
        // Runs of the row above touching this one ([s], [i]).
        while (q < prev1 && b[q] + w + reach <= s) {
          q++;
        }
        for (var k = q; k < prev1 && a[k] + w < i + reach; k++) {
          final r0 = root(k), r1 = root(n);
          if (r0 < r1) {
            up[r1] = r0;
          } else {
            up[r0] = r1;
          }
        }
        n++;
      }
      prev0 = first;
      prev1 = n;
    }
    start = a;
    stop = b;
    length = n;
    id = Int32List(n);
    final areas = <int>[0];
    for (var i = 0; i < n; i++) {
      final r = root(i);
      if (r == i) {
        id[i] = areas.length;
        areas.add(0);
      } else {
        id[i] = id[r];
      }
      areas[id[i]] += b[i] - a[i];
    }
    area = Int32List.fromList(areas);
  }

  /// Per run: first pixel, one past the last, component.
  late final Int32List start, stop, id;
  late final int length;

  /// Pixels per component ([0] unused).
  late final Int32List area;
}

/// Components of [m] (8- or 4-connected): labels (0 = none, 1..n) and per
/// component [area, x0, y0, x1, y1].
(Int32List, List<Int32List>) _label(Uint8List m, int w, int h, {bool eight = true}) {
  final r = _Runs(m, w, h, eight: eight);
  final lab = Int32List(m.length);
  final stats = [for (var c = 0; c < r.area.length; c++) Int32List.fromList([r.area[c], w, h, -1, -1])];
  for (var i = 0; i < r.length; i++) {
    final a = r.start[i], b = r.stop[i], y = a ~/ w, x0 = a - y * w, x1 = b - 1 - y * w;
    lab.fillRange(a, b, r.id[i]);
    final st = stats[r.id[i]];
    if (x0 < st[1]) st[1] = x0;
    if (y < st[2]) st[2] = y;
    if (x1 > st[3]) st[3] = x1;
    if (y > st[4]) st[4] = y;
  }
  return (lab, stats);
}

/// Pixels at least [lo], in components holding a pixel at least [hi].
Uint8List _hysteresis(Float32List d, int w, int h, double lo, double hi) {
  final weak = Uint8List(d.length);
  for (var i = 0; i < d.length; i++) {
    if (d[i] >= lo && d[i] > 0) weak[i] = 1;
  }
  final (lab, stats) = _label(weak, w, h);
  final keep = Uint8List(stats.length);
  for (var i = 0; i < d.length; i++) {
    if (lab[i] != 0 && d[i] >= hi) keep[lab[i]] = 1;
  }
  for (var i = 0; i < d.length; i++) {
    weak[i] = lab[i] != 0 && keep[lab[i]] == 1 ? 1 : 0;
  }
  return weak;
}

/// 3x3 majority vote: ragged edges and single-pixel bumps smoothed.
Uint8List _majority(Uint8List m, int w, int h) {
  final out = Uint8List(m.length);
  for (var y = 0; y < h; y++) {
    final ym = y > 0 ? y - 1 : 0, yp = y < h - 1 ? y + 1 : h - 1;
    for (var x = 0; x < w; x++) {
      final xm = x > 0 ? x - 1 : 0, xp = x < w - 1 ? x + 1 : w - 1;
      final c = m[ym * w + xm] + m[ym * w + x] + m[ym * w + xp] + m[y * w + xm] + m[y * w + x] + m[y * w + xp] +
          m[yp * w + xm] + m[yp * w + x] + m[yp * w + xp];
      if (c >= 5) out[y * w + x] = 1;
    }
  }
  return out;
}

/// Pinholes in thick ink (they would thin to small rings).
void _fillHoles(Uint8List m, int w, int h, int maxArea) {
  final r = _Runs(m, w, h, value: 0, eight: false);
  for (var i = 0; i < r.length; i++) {
    if (r.area[r.id[i]] <= maxArea) m.fillRange(r.start[i], r.stop[i], 1);
  }
}

void _dropSmall(Uint8List m, int w, int h, int minArea) {
  final r = _Runs(m, w, h);
  for (var i = 0; i < r.length; i++) {
    if (r.area[r.id[i]] < minArea) m.fillRange(r.start[i], r.stop[i], 0);
  }
}

/// Ink running off the picture (desk, notebook edge) goes; writing cut by
/// the frame stays when it is as thin as the pen.
void _dropTouching(Uint8List m, Uint8List sk, Float32List dist, int w, int h, double pen) {
  final (lab, stats) = _label(m, w, h);
  final edge = <int>{};
  for (var x = 0; x < w; x++) {
    edge
      ..add(lab[x])
      ..add(lab[(h - 1) * w + x]);
  }
  for (var y = 0; y < h; y++) {
    edge
      ..add(lab[y * w])
      ..add(lab[y * w + w - 1]);
  }
  edge.remove(0);
  if (edge.isEmpty) return;
  final widths = <int, List<double>>{for (final c in edge) c: []};
  for (var i = 0; i < m.length; i++) {
    if (sk[i] == 1 && edge.contains(lab[i])) widths[lab[i]]!.add(dist[i]);
  }
  final kill = <int>{};
  for (final c in edge) {
    final st = stats[c];
    final big = (st[3] - st[1] + 1) * (st[4] - st[2] + 1) > 0.25 * w * h;
    final v = widths[c]!..sort();
    if (big || v.isEmpty || 2 * v[v.length ~/ 2] > 1.8 * pen) kill.add(c);
  }
  for (var i = 0; i < m.length; i++) {
    if (kill.contains(lab[i])) m[i] = sk[i] = 0;
  }
}

/// Width of a line whose middle pixel is [half] from the paper ([_chamfer]
/// counts whole pixels: 1, 3, 5 px lines give 1, 2, 3 steps).
double _lineWidth(double half) => math.max(1.0, 2 * half / 0.955 - 1);

/// Mean line width of a mask, from its area and outline; 0 when nearly empty.
double _meanWidth(Uint8List m, int w, int h) {
  var area = 0, edge = 0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      if (m[i] == 0) continue;
      area++;
      edge += 4 - m[i - 1] - m[i + 1] - m[i - w] - m[i + w];
    }
  }
  // Pixel edges along a line of any direction: 4/pi of its length.
  return area < 200 ? 0 : 2 * area / (edge * math.pi / 4);
}

/// Half the pen's width: median distance to paper along the ink's ridges.
double _halfWidth(Float32List dist, int w, int h) {
  final v = <double>[];
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x, d = dist[i];
      if (d == 0) continue;
      if (d >= dist[i - 1] && d >= dist[i + 1] && d >= dist[i - w] && d >= dist[i + w]) v.add(d);
    }
  }
  if (v.length < 50) return 0;
  v.sort();
  return v[v.length ~/ 2];
}

/// Ink far wider than the pen is a loop the photo filled (o, a, e, d): a
/// hole is cut where it is deepest, so it thins to a ring, not a stub.
void _carveLoops(Uint8List ink, Float32List dist, Float32List d, int w, int h, double f) {
  final half = _halfWidth(dist, w, h);
  if (half == 0) return;
  // Dots (i, full stops) stay solid: only ink spanning 3 pen widths.
  final (il, ist) = _label(ink, w, h);
  // A closed-up loop is lighter in its middle than the line around it; a
  // crossing or a thick pen is not, and stays solid.
  final k = (4 * half).round() | 1;
  final peak = _maxFilterF(d, w, h, k, k);
  for (var i = 0; i < ink.length; i++) {
    if (dist[i] <= f * half || d[i] > 0.85 * peak[i]) continue;
    final st = ist[il[i]];
    if (math.max(st[3] - st[1], st[4] - st[2]) + 1 >= 6 * half) ink[i] = 0;
  }
}

/// Nothing is written along the frame itself (a sheet edge, a grid line
/// there): [sk] cleared within [m] pixels of it.
void _clearFrame(Uint8List sk, int w, int h, int m) {
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (x < m || y < m || x >= w - m || y >= h - m) sk[y * w + x] = 0;
    }
  }
}

/// Distance to the nearest paper pixel, 3x3 chamfer (0.955, 1.3693).
Float32List _chamfer(Uint8List m, int w, int h) {
  const a = 0.955, b = 1.3693;
  final d = Float32List(m.length);
  // Off the picture is paper.
  for (var y = 0, i = 0; y < h; y++) {
    for (var x = 0; x < w; x++, i++) {
      if (m[i] == 0) continue;
      if (x == 0 || y == 0 || x == w - 1) {
        d[i] = a;
        continue;
      }
      var v = d[i - 1] + a;
      final n = d[i - w] + a, nw = d[i - w - 1] + b, ne = d[i - w + 1] + b;
      if (n < v) v = n;
      if (nw < v) v = nw;
      if (ne < v) v = ne;
      d[i] = v;
    }
  }
  for (var y = h - 1, i = m.length - 1; y >= 0; y--) {
    for (var x = w - 1; x >= 0; x--, i--) {
      if (m[i] == 0) continue;
      if (x == 0 || y == h - 1 || x == w - 1) {
        d[i] = a;
        continue;
      }
      var v = d[i];
      final e = d[i + 1] + a, s = d[i + w] + a, se = d[i + w + 1] + b, sw = d[i + w - 1] + b;
      if (e < v) v = e;
      if (s < v) v = s;
      if (se < v) v = se;
      if (sw < v) v = sw;
      d[i] = v;
    }
  }
  return d;
}

// 8-neighbourhood as (dy, dx), clockwise from north (Zhang-Suen order).
const _nb = [(-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1)];

int _px(Uint8List img, int w, int h, int x, int y) => x < 0 || y < 0 || x >= w || y >= h ? 0 : img[y * w + x];

/// Bit k = neighbour [_nb][k] of pixel [i] set.
int _ring(Uint8List img, int w, int h, int i) {
  final y = i ~/ w, x = i - y * w;
  if (x > 0 && y > 0 && x < w - 1 && y < h - 1) {
    return img[i - w] | img[i - w + 1] << 1 | img[i + 1] << 2 | img[i + w + 1] << 3 |
        img[i + w] << 4 | img[i + w - 1] << 5 | img[i - 1] << 6 | img[i - w - 1] << 7;
  }
  var r = 0;
  for (var k = 0; k < 8; k++) {
    r |= _px(img, w, h, x + _nb[k].$2, y + _nb[k].$1) << k;
  }
  return r;
}

/// Per ring: bit s set when Zhang-Suen's half step s removes the pixel.
final Uint8List _thinTable = () {
  final t = Uint8List(256);
  for (var r = 0; r < 256; r++) {
    final p = [for (var k = 0; k < 8; k++) r >> k & 1];
    final b = p.reduce((a, b) => a + b);
    var a = 0;
    for (var k = 0; k < 8; k++) {
      if (p[k] == 0 && p[(k + 1) % 8] == 1) a++;
    }
    if (b < 2 || b > 6 || a != 1) continue;
    if (p[0] * p[2] * p[4] == 0 && p[2] * p[4] * p[6] == 0) t[r] |= 1;
    if (p[0] * p[2] * p[6] == 0 && p[0] * p[4] * p[6] == 0) t[r] |= 2;
  }
  return t;
}();

/// Per ring: 1 when the pixel is a staircase corner.
final Uint8List _stairTable = () {
  final t = Uint8List(256);
  for (var r = 0; r < 256; r++) {
    final p = [for (var k = 0; k < 8; k++) r >> k & 1];
    final sum = p.reduce((a, b) => a + b);
    if (sum >= 2 && sum <= 4 && _groups(p) == 1) t[r] = 1;
  }
  return t;
}();

/// The set pixels of [m].
Int32List _set(Uint8List m) {
  var n = 0;
  for (var i = 0; i < m.length; i++) {
    n += m[i];
  }
  final out = Int32List(n);
  n = 0;
  for (var i = 0; i < m.length; i++) {
    if (m[i] == 1) out[n++] = i;
  }
  return out;
}

/// Zhang-Suen thinning to a one-pixel skeleton.
Uint8List _thin(Uint8List ink, int w, int h) {
  final img = Uint8List.fromList(ink), table = _thinTable;
  final live = _set(img), kill = Int32List(live.length);
  var n = live.length;
  var changed = true;
  while (changed) {
    changed = false;
    for (var step = 1; step <= 2; step++) {
      var k = 0;
      for (var j = 0; j < n; j++) {
        final i = live[j];
        if (img[i] == 1 && table[_ring(img, w, h, i)] & step != 0) kill[k++] = i;
      }
      for (var j = 0; j < k; j++) {
        img[kill[j]] = 0;
      }
      if (k > 0) changed = true;
    }
    var m = 0;
    for (var j = 0; j < n; j++) {
      if (img[live[j]] == 1) live[m++] = live[j];
    }
    n = m;
  }
  return img;
}

/// Connected groups among the set positions of a 3x3 ring.
int _groups(List<int> ring) {
  var n = 0;
  final seen = List<bool>.filled(8, false);
  for (var k = 0; k < 8; k++) {
    if (ring[k] == 0 || seen[k]) continue;
    n++;
    final stack = [k];
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      if (seen[i]) continue;
      seen[i] = true;
      for (var j = 0; j < 8; j++) {
        if (ring[j] == 0 || seen[j]) continue;
        final d = (i - j) % 8;
        if (d == 1 || d == 7 || ((d == 2 || d == 6) && i.isEven && j.isEven)) stack.add(j);
      }
    }
  }
  return n;
}

/// Staircase corners dropped, so plain runs have exactly two neighbours.
void _unstair(Uint8List sk, int w, int h) {
  final live = _set(sk), table = _stairTable;
  var changed = true;
  while (changed) {
    changed = false;
    for (final i in live) {
      if (sk[i] == 1 && table[_ring(sk, w, h, i)] == 1) {
        sk[i] = 0;
        changed = true;
      }
    }
  }
}

// ---------------------------------------------------------------- rulings

/// Skew (degrees) of the page's long lines: the angle whose projection
/// gives the sharpest row profile, over a coarse copy of [m].
double _skew(Uint8List m, int w, int h) {
  final f = math.max(1, math.max(w, h) ~/ 600);
  final xs = <double>[], ys = <double>[];
  for (var y = 0; y < h; y += f) {
    for (var x = 0; x < w; x += f) {
      if (m[y * w + x] == 1) {
        xs.add(x / f);
        ys.add(y / f);
      }
    }
  }
  if (xs.length < 100) return 0;
  final span = (math.max(w, h) / f * 1.5).ceil() + 2;
  final bins = Float64List(2 * span);
  var best = 0.0, bestScore = -1.0;
  for (var a = -8.0; a <= 8.0001; a += 0.25) {
    final t = a * math.pi / 180, c = math.cos(t), s = math.sin(t);
    var score = 0.0;
    for (final horizontal in [true, false]) {
      bins.fillRange(0, bins.length, 0);
      for (var i = 0; i < xs.length; i++) {
        final v = horizontal ? -s * xs[i] + c * ys[i] : c * xs[i] + s * ys[i];
        bins[(v + span).floor().clamp(0, bins.length - 1)]++;
      }
      for (final b in bins) {
        score += b * b;
      }
    }
    if (score > bestScore) (best, bestScore) = (a, score);
  }
  return best;
}

/// Ruling and grid lines in darkness [d], tilted by [deg]: per strip of
/// [strip] px, the row profile's median darkness peaks above the strip's own
/// noise floor; peaks linked across neighbouring strips (a line drifts or
/// bends) into chains reaching [reach] of the page; four chains or more
/// are a ruling. Returns the line pixels lighter than the ink ([lvl]).
Uint8List _rulingMask(Float32List d, int w0, int h0, double deg, int strip, double lvl, {double reach = 0.4}) {
  final out = Uint8List(d.length);
  final t = math.tan(deg * math.pi / 180);
  for (final transposed in [false, true]) {
    final w = transposed ? h0 : w0, h = transposed ? w0 : h0;
    // Row y of the levelled page at column x, in the picture.
    final tt = transposed ? -t : t;
    final cx = w / 2;
    int? at(int x, int y) {
      final yy = (y + (x - cx) * tt).round();
      if (yy < 0 || yy >= h) return null;
      return transposed ? x * w0 + yy : yy * w0 + x;
    }

    final ns = math.max(1, w ~/ strip);
    final prof = Float32List(h * ns);
    final col = Float32List(strip * 2 + 2);
    for (var k = 0; k < ns; k++) {
      final x0 = k * w ~/ ns, x1 = (k + 1) * w ~/ ns;
      for (var y = 0; y < h; y++) {
        var c = 0;
        for (var x = x0; x < x1; x++) {
          final i = at(x, y);
          if (i != null) col[c++] = d[i];
        }
        if (c < (x1 - x0) ~/ 2) continue;
        final v = Float32List.sublistView(col, 0, c)..sort();
        prof[y * ns + k] = v[c ~/ 2];
      }
    }
    // Peaks: above the strip's median by several of its deviations.
    final peak = Uint8List(h * ns);
    final base = Float32List(ns);
    for (var k = 0; k < ns; k++) {
      final v = [for (var y = 0; y < h; y++) prof[y * ns + k]]..sort();
      final med = v[h ~/ 2];
      final dev = [for (final x in v) (x - med).abs()]..sort();
      final floor = med + math.max(0.02, 6 * dev[h ~/ 2]);
      base[k] = med;
      for (var y = 0; y < h; y++) {
        final p = prof[y * ns + k];
        // A line on the frame edge peaks with one neighbour.
        if (p > floor && (y == 0 || p >= prof[(y - 1) * ns + k]) && (y == h - 1 || p >= prof[(y + 1) * ns + k])) {
          peak[y * ns + k] = 1;
        }
      }
    }
    // Chains: a peak links to the next strip's within two rows.
    final grown = _dilate(peak, ns, h, 1, 5);
    final (lab, stats) = _label(grown, ns, h);
    final long = [for (final st in stats) st[0] > 0 && st[3] - st[1] + 1 >= math.max(3, reach * ns)];
    if (long.where((v) => v).length < 4) continue;
    // Each chain's darkness and half thickness, its medians over the strips
    // (writing crossing it darkens a few).
    final lv = <int, List<double>>{}, th = <int, List<int>>{};
    final span = <int, (int, int)>{};
    for (var k = 0; k < ns; k++) {
      for (var y = 0; y < h; y++) {
        final c = lab[y * ns + k];
        if (peak[y * ns + k] == 0 || !long[c]) continue;
        final p = prof[y * ns + k], half = base[k] + 0.5 * (p - base[k]);
        var a = y, b = y;
        while (a > 0 && y - a < 6 && prof[(a - 1) * ns + k] > half) {
          a--;
        }
        while (b < h - 1 && b - y < 6 && prof[(b + 1) * ns + k] > half) {
          b++;
        }
        (lv[c] ??= []).add(p);
        (th[c] ??= []).add(math.max(y - a, b - y));
        span[y * ns + k] = (a, b);
      }
    }
    double med(List<num> v) => (List<num>.of(v)..sort())[v.length ~/ 2].toDouble();
    for (final en in span.entries) {
      final k = en.key % ns, y = en.key ~/ ns, c = lab[en.key];
      final p = med(lv[c]!), r = med(th[c]!).round() + 1;
      final keep = math.max(1.4 * p, p + 0.35 * (lvl - p));
      final x0 = k * w ~/ ns, x1 = (k + 1) * w ~/ ns;
      for (var yy = y - r; yy <= y + r; yy++) {
        for (var x = x0; x < x1; x++) {
          final i = at(x, yy);
          if (i != null && d[i] < keep) out[i] = 1;
        }
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------- the sheet

/// Corners of the sheet in [im] (photo pixels, clockwise from top left), or
/// null when it fills the frame or no clean four-sided shape is found.
List<(double, double)>? _findPage(_Rgb im, {int side = 512, double minArea = 0.2}) {
  final s = math.min(1.0, side / math.max(im.w, im.h));
  final small = im.resize(math.max(1, (im.w * s).round()), math.max(1, (im.h * s).round()));
  // Kernels and tolerances were set at 512 px.
  final u = math.max(small.w, small.h) / 512;
  int odd(double v) => math.max(3, v.round() | 1);
  final w = small.w, h = small.h, n = w * h;
  final r = _gauss5(small.r, w, h), g = _gauss5(small.g, w, h), b = _gauss5(small.b, w, h);
  // Paper: bright and grey; a shadow keeps it grey.
  final sc = Uint8List(n);
  for (var i = 0; i < n; i++) {
    final v = math.max(r[i], math.max(g[i], b[i])), mn = math.min(r[i], math.min(g[i], b[i]));
    final sat = v > 0 ? (v - mn) / v : 0.0;
    sc[i] = ((v / 255 - 0.8 * sat) * 255).round().clamp(0, 255);
  }
  final t = _otsu(sc);
  var m = Uint8List(n);
  for (var i = 0; i < n; i++) {
    if (sc[i] > t) m[i] = 1;
  }
  m = _erode(_dilate(m, w, h, odd(9 * u), odd(9 * u)), w, h, odd(9 * u), odd(9 * u));
  m = _open(m, w, h, odd(5 * u), odd(5 * u));
  final (lab, stats) = _label(m, w, h);
  var best = 0;
  for (var c = 1; c < stats.length; c++) {
    if (best == 0 || stats[c][0] > stats[best][0]) best = c;
  }
  if (best == 0 || stats[best][0] < minArea * n) return null;
  final fit = _regionQuad(lab, best, w, h);
  return fit == null ? null : [for (final (x, y) in fit) (x / s, y / s)];
}

/// Outline points of region [best]: each row's and each column's two ends.
List<(double, double)> _outline(Int32List lab, int best, int w, int h) {
  final pts = <(double, double)>[];
  for (var y = 0; y < h; y++) {
    var x0 = -1, x1 = -1;
    for (var x = 0; x < w; x++) {
      if (lab[y * w + x] == best) {
        if (x0 < 0) x0 = x;
        x1 = x;
      }
    }
    if (x0 >= 0) pts.addAll([(x0.toDouble(), y.toDouble()), (x1.toDouble(), y.toDouble())]);
  }
  for (var x = 0; x < w; x++) {
    var y0 = -1, y1 = -1;
    for (var y = 0; y < h; y++) {
      if (lab[y * w + x] == best) {
        if (y0 < 0) y0 = y;
        y1 = y;
      }
    }
    if (y0 >= 0) pts.addAll([(x.toDouble(), y0.toDouble()), (x.toDouble(), y1.toDouble())]);
  }
  return pts;
}

/// The four-sided sheet around region [best]; null when it fills the frame
/// or is not four-sided.
List<(double, double)>? _regionQuad(Int32List lab, int best, int w, int h) {
  final u = math.max(w, h) / 512;
  final pts = _outline(lab, best, w, h);
  final hull = _convexHull(pts);
  if (_area(hull) > 0.97 * (w - 1) * (h - 1)) return null;
  final q = fitQuad(hull, w, h);
  if (q == null) return null;
  // A refit corner may move up to 3% of the frame: the simplified hull
  // can cut a corner by more than the old 10 px at 512.
  return _refineQuad(q, pts, u, math.max(10 * u, 0.03 * math.max(w, h))) ?? q;
}

Float32List _gauss5(Float32List a, int w, int h) {
  const k = [1.0, 4.0, 6.0, 4.0, 1.0];
  Float32List pass(Float32List src, bool rows) {
    final out = Float32List(src.length);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var sum = 0.0;
        for (var j = -2; j <= 2; j++) {
          // Mirrored border (OpenCV's default).
          var xx = rows ? x + j : x, yy = rows ? y : y + j;
          if (xx < 0) xx = -xx;
          if (xx >= w) xx = 2 * w - 2 - xx;
          if (yy < 0) yy = -yy;
          if (yy >= h) yy = 2 * h - 2 - yy;
          sum += k[j + 2] * src[yy.clamp(0, h - 1) * w + xx.clamp(0, w - 1)];
        }
        out[y * w + x] = sum / 16;
      }
    }
    return out;
  }

  return pass(pass(a, true), false);
}

int _otsu(Uint8List v) {
  final hist = Float64List(256);
  for (final x in v) {
    hist[x]++;
  }
  final total = v.length.toDouble();
  var sum = 0.0;
  for (var i = 0; i < 256; i++) {
    sum += i * hist[i];
  }
  var sumB = 0.0, wB = 0.0, best = 0.0;
  var t = 0;
  for (var i = 0; i < 256; i++) {
    wB += hist[i];
    if (wB == 0) continue;
    final wF = total - wB;
    if (wF == 0) break;
    sumB += i * hist[i];
    final mB = sumB / wB, mF = (sum - sumB) / wF;
    final between = wB * wF * (mB - mF) * (mB - mF);
    if (between > best) (best, t) = (between, i);
  }
  return t;
}

List<(double, double)> _convexHull(List<(double, double)> p) {
  final pts = [...p]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  if (pts.length < 3) return pts;
  double cross((double, double) o, (double, double) a, (double, double) b) =>
      (a.$1 - o.$1) * (b.$2 - o.$2) - (a.$2 - o.$2) * (b.$1 - o.$1);
  final lower = <(double, double)>[], upper = <(double, double)>[];
  for (final q in pts) {
    while (lower.length >= 2 && cross(lower[lower.length - 2], lower.last, q) <= 0) {
      lower.removeLast();
    }
    lower.add(q);
  }
  for (final q in pts.reversed) {
    while (upper.length >= 2 && cross(upper[upper.length - 2], upper.last, q) <= 0) {
      upper.removeLast();
    }
    upper.add(q);
  }
  return [...lower.sublist(0, lower.length - 1), ...upper.sublist(0, upper.length - 1)];
}

double _area(List<(double, double)> p) {
  var a = 0.0;
  for (var i = 0; i < p.length; i++) {
    final (x0, y0) = p[i];
    final (x1, y1) = p[(i + 1) % p.length];
    a += x0 * y1 - x1 * y0;
  }
  return a.abs() / 2;
}

/// Four corners from a sheet's hull: the four longest sides of the
/// simplified hull, extended to meet (a shadow or a finger cutting a corner
/// adds a short side). Null when a side runs along the frame (the sheet is
/// cropped) or the shape is no sheet.
List<(double, double)>? fitQuad(List<(double, double)> hull, int w, int h) {
  if (hull.length < 4) return null;
  var peri = 0.0;
  for (var i = 0; i < hull.length; i++) {
    final (x0, y0) = hull[i];
    final (x1, y1) = hull[(i + 1) % hull.length];
    peri += math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
  }
  var poly = hull;
  for (final eps in [0.01, 0.015, 0.02, 0.03]) {
    poly = _closedDouglasPeucker(hull, eps * peri);
    if (poly.length <= 8) break;
  }
  if (poly.length < 4) return null;
  final n = poly.length;
  double len(int i) {
    final (x0, y0) = poly[i];
    final (x1, y1) = poly[(i + 1) % n];
    return math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
  }

  final order = List<int>.generate(n, (i) => i)..sort((a, b) => len(b).compareTo(len(a)));
  final keep = order.sublist(0, 4)..sort();
  final q = <(double, double)>[];
  for (var j = 0; j < 4; j++) {
    final a = keep[(j + 3) % 4], b = keep[j];
    final c = _meet(poly[a], poly[(a + 1) % n], poly[b], poly[(b + 1) % n]);
    if (c == null) return null;
    q.add(c);
  }
  final m = 0.01 * math.max(w, h);
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4];
    if ((a.$1.abs() < m && b.$1.abs() < m) ||
        (a.$2.abs() < m && b.$2.abs() < m) ||
        ((a.$1 - (w - 1)).abs() < m && (b.$1 - (w - 1)).abs() < m) ||
        ((a.$2 - (h - 1)).abs() < m && (b.$2 - (h - 1)).abs() < m)) {
      return null;
    }
  }
  for (final (x, y) in q) {
    if (x < -0.03 * w || x > 1.03 * w || y < -0.03 * h || y > 1.03 * h) return null;
  }
  // Convex, corners near right angles.
  var sign = 0;
  for (var i = 0; i < 4; i++) {
    final o = q[i], a = q[(i + 3) % 4], b = q[(i + 1) % 4];
    final ux = a.$1 - o.$1, uy = a.$2 - o.$2, vx = b.$1 - o.$1, vy = b.$2 - o.$2;
    final cr = ux * vy - uy * vx;
    final sg = cr > 0 ? 1 : -1;
    if (sign != 0 && sg != sign) return null;
    sign = sg;
    final cos = (ux * vx + uy * vy) / math.sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy));
    final ang = math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
    if (ang < 55 || ang > 125) return null;
  }
  final ha = _area(hull), qa = _area(q);
  if (qa < 0.97 * ha || qa > 1.35 * ha) return null;
  return _orderQuad(q);
}

/// Each side refitted (total least squares) to the outline points lying
/// along it, corners re-intersected: the hull's vertices alone sit a pixel
/// or two off.
List<(double, double)>? _refineQuad(List<(double, double)> q, List<(double, double)> pts, double u, double maxMove) {
  final lines = <((double, double), (double, double))>[];
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4];
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2, len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return null;
    final ux = dx / len, uy = dy / len;
    var n = 0, mx = 0.0, my = 0.0;
    final sel = <(double, double)>[];
    for (final p in pts) {
      final t = ((p.$1 - a.$1) * ux + (p.$2 - a.$2) * uy) / len;
      final off = ((p.$1 - a.$1) * uy - (p.$2 - a.$2) * ux).abs();
      if (t > 0.1 && t < 0.9 && off < math.max(1.5, 2.5 * u)) {
        sel.add(p);
        mx += p.$1;
        my += p.$2;
        n++;
      }
    }
    if (n < 10) return null;
    mx /= n;
    my /= n;
    var sxx = 0.0, sxy = 0.0, syy = 0.0;
    for (final p in sel) {
      sxx += (p.$1 - mx) * (p.$1 - mx);
      sxy += (p.$1 - mx) * (p.$2 - my);
      syy += (p.$2 - my) * (p.$2 - my);
    }
    final th = 0.5 * math.atan2(2 * sxy, sxx - syy);
    lines.add(((mx, my), (mx + math.cos(th), my + math.sin(th))));
  }
  final out = <(double, double)>[];
  for (var i = 0; i < 4; i++) {
    final a = lines[(i + 3) % 4], b = lines[i];
    final c = _meet(a.$1, a.$2, b.$1, b.$2);
    if (c == null) return null;
    final (ox, oy) = q[i];
    if ((c.$1 - ox).abs() > maxMove || (c.$2 - oy).abs() > maxMove) return null;
    out.add(c);
  }
  return out;
}

(double, double)? _meet((double, double) a0, (double, double) a1, (double, double) b0, (double, double) b1) {
  final d1x = a1.$1 - a0.$1, d1y = a1.$2 - a0.$2, d2x = b1.$1 - b0.$1, d2y = b1.$2 - b0.$2;
  final den = d1x * d2y - d1y * d2x;
  if (den.abs() < 1e-9) return null;
  final t = ((b0.$1 - a0.$1) * d2y - (b0.$2 - a0.$2) * d2x) / den;
  return (a0.$1 + t * d1x, a0.$2 + t * d1y);
}

/// Clockwise (y down) from the corner nearest the top left.
List<(double, double)> _orderQuad(List<(double, double)> q) {
  final cx = q.fold(0.0, (a, p) => a + p.$1) / 4, cy = q.fold(0.0, (a, p) => a + p.$2) / 4;
  final s = [...q]..sort((a, b) => math.atan2(a.$2 - cy, a.$1 - cx).compareTo(math.atan2(b.$2 - cy, b.$1 - cx)));
  var first = 0;
  for (var i = 1; i < 4; i++) {
    if (s[i].$1 + s[i].$2 < s[first].$1 + s[first].$2) first = i;
  }
  return [for (var i = 0; i < 4; i++) s[(first + i) % 4]];
}

List<(double, double)> _closedDouglasPeucker(List<(double, double)> p, double eps) {
  if (p.length < 4) return p;
  var far = 0;
  var best = -1.0;
  for (var i = 1; i < p.length; i++) {
    final d = (p[i].$1 - p[0].$1) * (p[i].$1 - p[0].$1) + (p[i].$2 - p[0].$2) * (p[i].$2 - p[0].$2);
    if (d > best) (best, far) = (d, i);
  }
  final a = _douglasPeucker(p.sublist(0, far + 1), eps);
  final b = _douglasPeucker([...p.sublist(far), p[0]], eps);
  return [...a, ...b.sublist(1, b.length - 1)];
}

/// The straightened sheet's width and height, and photo pixels to it.
(int, int, Float64List) _sheetMap(List<(double, double)> quad) {
  final [tl, tr, br, bl] = quad;
  final wq = (_dist(tl, tr) + _dist(bl, br)) / 2, hq = (_dist(tl, bl) + _dist(tr, br)) / 2;
  final W = math.max(8, wq.round()), H = math.max(8, hq.round());
  return (W, H, _perspective(quad, [(0, 0), (W.toDouble(), 0), (W.toDouble(), H.toDouble()), (0, H.toDouble())]));
}

/// The sheet straightened to its own size, and the matrix taking photo
/// pixels to it.
(_Rgb, Float64List) _rectify(_Rgb im, List<(double, double)> quad) {
  final (W, H, m) = _sheetMap(quad);
  final inv = _invert(m);
  final n = W * H;
  final r = Float32List(n), g = Float32List(n), b = Float32List(n);
  for (var y = 0; y < H; y++) {
    for (var x = 0; x < W; x++) {
      final z = inv[6] * x + inv[7] * y + inv[8];
      final sx = ((inv[0] * x + inv[1] * y + inv[2]) / z).clamp(0.0, im.w - 1.0);
      final sy = ((inv[3] * x + inv[4] * y + inv[5]) / z).clamp(0.0, im.h - 1.0);
      final x0 = sx.floor(), y0 = sy.floor(), x1 = math.min(x0 + 1, im.w - 1), y1 = math.min(y0 + 1, im.h - 1);
      final tx = sx - x0, ty = sy - y0;
      double bil(Float32List p) =>
          (p[y0 * im.w + x0] * (1 - tx) + p[y0 * im.w + x1] * tx) * (1 - ty) +
          (p[y1 * im.w + x0] * (1 - tx) + p[y1 * im.w + x1] * tx) * ty;
      final i = y * W + x;
      r[i] = bil(im.r);
      g[i] = bil(im.g);
      b[i] = bil(im.b);
    }
  }
  return (_Rgb(W, H, r, g, b), m);
}

Float64List _identity() => Float64List.fromList([1, 0, 0, 0, 1, 0, 0, 0, 1]);
Float64List _scale(double sx, double sy) => Float64List.fromList([sx, 0, 0, 0, sy, 0, 0, 0, 1]);

Float64List _mul(Float64List a, Float64List b) {
  final o = Float64List(9);
  for (var i = 0; i < 3; i++) {
    for (var j = 0; j < 3; j++) {
      o[3 * i + j] = a[3 * i] * b[j] + a[3 * i + 1] * b[3 + j] + a[3 * i + 2] * b[6 + j];
    }
  }
  return o;
}

Float64List _invert(Float64List m) {
  final a = m[0], b = m[1], c = m[2], d = m[3], e = m[4], f = m[5], g = m[6], h = m[7], i = m[8];
  final A = e * i - f * h, B = -(d * i - f * g), C = d * h - e * g;
  final det = a * A + b * B + c * C;
  return Float64List.fromList([
    A / det, -(b * i - c * h) / det, (b * f - c * e) / det,
    B / det, (a * i - c * g) / det, -(a * f - c * d) / det,
    C / det, -(a * h - b * g) / det, (a * e - b * d) / det,
  ]);
}

/// Homography taking the four [from] points to [to].
Float64List _perspective(List<(double, double)> from, List<(double, double)> to) {
  final a = List.generate(8, (_) => Float64List(9));
  for (var k = 0; k < 4; k++) {
    final (x, y) = from[k];
    final (u, v) = to[k];
    a[2 * k].setAll(0, [x, y, 1, 0, 0, 0, -u * x, -u * y, u]);
    a[2 * k + 1].setAll(0, [0, 0, 0, x, y, 1, -v * x, -v * y, v]);
  }
  for (var c = 0; c < 8; c++) {
    var p = c;
    for (var r = c + 1; r < 8; r++) {
      if (a[r][c].abs() > a[p][c].abs()) p = r;
    }
    final t = a[c];
    a[c] = a[p];
    a[p] = t;
    for (var r = 0; r < 8; r++) {
      if (r == c) continue;
      final f = a[r][c] / a[c][c];
      for (var k = c; k < 9; k++) {
        a[r][k] -= f * a[c][k];
      }
    }
  }
  return Float64List.fromList([for (var r = 0; r < 8; r++) a[r][8] / a[r][r], 1]);
}

// ---------------------------------------------------------------- skeleton

/// Skeleton -> pixel paths (indices): spurs up to [minSpur] off a junction
/// pruned, paths continued straight through junctions where two branches
/// line up (junctions up to [maxBridge] apart are one), lone dots kept as
/// two-point paths.
List<List<int>> traceSkeleton(Uint8List sk0, int w, int h, int minSpur, [int maxBridge = 0]) {
  var sk = Uint8List.fromList(sk0);
  List<int> nbrs(int p) {
    final x = p % w, y = p ~/ w;
    return [
      for (final (dy, dx) in _nb)
        if (_px(sk, w, h, x + dx, y + dy) == 1) (y + dy) * w + x + dx
    ];
  }

  Map<int, int> degrees() => {
        for (var i = 0; i < sk.length; i++)
          if (sk[i] == 1) i: nbrs(i).length
      };

  for (var round = 0; round < 2; round++) {
    final deg = degrees();
    var removed = false;
    for (final e in [for (final en in deg.entries) if (en.value == 1) en.key]) {
      final path = [e];
      int? prev;
      var cur = e;
      while (true) {
        final tail = path.length > 3 ? path.sublist(path.length - 3) : path;
        final nb = [for (final q in nbrs(cur)) if (q != prev && !tail.contains(q)) q];
        if (nb.length != 1 || (deg[nb[0]] ?? 0) >= 3 || path.length > minSpur) break;
        prev = cur;
        cur = nb[0];
        path.add(cur);
      }
      final nb = [for (final q in nbrs(cur)) if (q != prev) q];
      if (path.length <= minSpur && (deg[cur] ?? 0) < 3 && [...nb, cur].any((q) => (deg[q] ?? 0) >= 3)) {
        for (final p in path) {
          sk[p] = 0;
        }
        removed = true;
      }
    }
    if (!removed) break;
    sk = _thin(sk, w, h);
    _unstair(sk, w, h);
  }

  final deg = degrees();
  final nodeOf = <int, int>{};
  final nodes = <List<int>>[];
  for (final en in deg.entries) {
    if (en.value < 3 || nodeOf.containsKey(en.key)) continue;
    final id = nodes.length;
    final comp = <int>[];
    final stack = [en.key];
    nodeOf[en.key] = id;
    while (stack.isNotEmpty) {
      final q = stack.removeLast();
      comp.add(q);
      for (final r in nbrs(q)) {
        if ((deg[r] ?? 0) >= 3 && !nodeOf.containsKey(r)) {
          nodeOf[r] = id;
          stack.add(r);
        }
      }
    }
    nodes.add(comp);
  }
  for (final en in deg.entries) {
    if (en.value <= 1 && !nodeOf.containsKey(en.key)) {
      nodeOf[en.key] = nodes.length;
      nodes.add([en.key]);
    }
  }
  final n = sk.length;
  final used = <int>{};
  final edges = <(int, int, List<int>)>[];
  for (var ni = 0; ni < nodes.length; ni++) {
    for (final p in nodes[ni]) {
      for (final q in nbrs(p)) {
        if (nodeOf.containsKey(q) || used.contains(p * n + q)) continue;
        final path = [p, q];
        used
          ..add(p * n + q)
          ..add(q * n + p);
        var prev = p, cur = q;
        while (!nodeOf.containsKey(cur)) {
          final nxt = [for (final r in nbrs(cur)) if (r != prev && !used.contains(cur * n + r)) r];
          if (nxt.isEmpty) break;
          int key(int r) => (nodeOf.containsKey(r) ? 10 : 0) + (r % w - cur % w).abs() + (r ~/ w - cur ~/ w).abs();
          nxt.sort((a, b) => key(a).compareTo(key(b)));
          final r = nxt.first;
          used
            ..add(cur * n + r)
            ..add(r * n + cur);
          prev = cur;
          cur = r;
          path.add(cur);
        }
        edges.add((ni, nodeOf[cur] ?? -1, path));
      }
    }
  }
  // Rings with no junction.
  final seen = <int>{for (final e in edges) ...e.$3};
  for (final en in deg.entries) {
    if (en.value != 2 || seen.contains(en.key)) continue;
    final path = [en.key];
    seen.add(en.key);
    int? prev;
    var cur = en.key;
    while (true) {
      final nxt = [for (final r in nbrs(cur)) if (r != prev && !seen.contains(r)) r];
      if (nxt.isEmpty) break;
      prev = cur;
      cur = nxt.first;
      seen.add(cur);
      path.add(cur);
    }
    if (path.length > 4) edges.add((-1, -1, [...path, en.key]));
  }
  final has = <int>{for (final e in edges) ...[e.$1, e.$2]};
  final dots = [
    for (var i = 0; i < nodes.length; i++)
      if (!has.contains(i)) [nodes[i].first, nodes[i].first]
  ];
  return [..._mergeEdges(edges, nodes.length, w, minSpur, maxBridge), ...dots];
}

/// Short paths (bars, hooks, a filled bowl's ring) touching a longer one of
/// the same colour join it as a there-and-back detour: strokes stay letter
/// sized, as a pen draws them, instead of pieces cut at every junction.
/// [pts] are the paths' points (one per pixel of [paths]); returns, per
/// kept path, its points with the detours in.
List<(int, List<(double, double)>)> _splice(List<List<int>> paths, List<List<(double, double)>> pts, List<int> argb, int w,
    int h, double maxLen, double reach) {
  final n = paths.length;
  final len = [for (final p in pts) _length(p)];
  // Owner of each path pixel: the longest path through it.
  final owner = <int, (int, int)>{};
  for (var i = 0; i < n; i++) {
    for (var k = 0; k < paths[i].length; k++) {
      final o = owner[paths[i][k]];
      if (o == null || len[o.$1] < len[i]) owner[paths[i][k]] = (i, k);
    }
  }
  bool near(int a, int b) {
    final ca = argb[a], cb = argb[b];
    for (var s = 0; s <= 16; s += 8) {
      if ((((ca >> s) & 255) - ((cb >> s) & 255)).abs() > 40) return false;
    }
    return true;
  }

  // Where path i attaches: (parent, index there, from its end).
  (int, int, bool)? attach(int i) {
    (int, int, bool)? best;
    var bestLen = len[i];
    for (final end in [false, true]) {
      final e = end ? paths[i].last : paths[i].first;
      final ex = e % w, ey = e ~/ w;
      final r = reach.ceil();
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          if (dx * dx + dy * dy > reach * reach) continue;
          final x = ex + dx, y = ey + dy;
          if (x < 0 || y < 0 || x >= w || y >= h) continue;
          final o = owner[y * w + x];
          if (o == null || o.$1 == i || !near(i, o.$1)) continue;
          // Only into a longer path (ties by index): attachments form a tree.
          final l = len[o.$1];
          if (l > bestLen || l == bestLen && o.$1 < i && best == null) {
            best = (o.$1, o.$2, end);
            bestLen = l;
          }
        }
      }
    }
    return best;
  }

  final kids = <int, List<(int, int, bool)>>{};
  final joined = List<bool>.filled(n, false);
  for (var i = 0; i < n; i++) {
    if (len[i] > maxLen || paths[i].length < 2) continue;
    final a = attach(i);
    if (a == null) continue;
    joined[i] = true;
    (kids[a.$1] ??= []).add((i, a.$2, a.$3));
  }
  List<(double, double)> expand(int i) {
    final ks = kids[i];
    if (ks == null) return pts[i];
    ks.sort((a, b) => a.$2.compareTo(b.$2));
    final out = <(double, double)>[];
    var j = 0;
    for (var k = 0; k < pts[i].length; k++) {
      out.add(pts[i][k]);
      for (; j < ks.length && ks[j].$2 == k; j++) {
        final (c, _, fromEnd) = ks[j];
        var sub = expand(c);
        if (fromEnd) sub = sub.reversed.toList();
        final loop = _dist(sub.first, sub.last) < 3;
        out
          ..addAll(sub)
          ..addAll(loop ? const [] : sub.reversed.skip(1))
          ..add(pts[i][k]);
      }
    }
    return out;
  }

  return [for (var i = 0; i < n; i++) if (!joined[i]) (i, expand(i))];
}

double _length(List<(double, double)> p) {
  var l = 0.0;
  for (var i = 1; i < p.length; i++) {
    l += _dist(p[i - 1], p[i]);
  }
  return l;
}

double _dist((double, double) a, (double, double) b) =>
    math.sqrt((a.$1 - b.$1) * (a.$1 - b.$1) + (a.$2 - b.$2) * (a.$2 - b.$2));

/// Where an edge has left its node ([from] pixels on) and the unit direction
/// it takes from there over [len] pixels.
(double, double, double, double)? _heading(List<int> p, bool atStart, int w, int from, int len) {
  final n = p.length;
  if (n < 2) return null;
  final a = math.max(0, math.min(from, n - 4)), b = math.min(n - 1, a + len);
  final pa = atStart ? p[a] : p[n - 1 - a], pb = atStart ? p[b] : p[n - 1 - b];
  final vx = (pb % w - pa % w).toDouble(), vy = (pb ~/ w - pa ~/ w).toDouble();
  final l = math.sqrt(vx * vx + vy * vy);
  return l == 0 ? null : ((pa % w).toDouble(), (pa ~/ w).toDouble(), vx / l, vy / l);
}

/// How straight a pen runs from one edge into the other: 1 = dead straight.
double _through((double, double, double, double) a, (double, double, double, double) b) {
  final vx = a.$1 - b.$1, vy = a.$2 - b.$2, l = math.sqrt(vx * vx + vy * vy);
  final c = -(a.$3 * b.$3 + a.$4 * b.$4);
  if (l < 1) return c;
  return 0.6 * c + 0.4 * (a.$3 * vx + a.$4 * vy - b.$3 * vx - b.$4 * vy) / (2 * l);
}

/// Pairs the edge ends of a junction that a pen ran straight through: the
/// best set of pairs as a whole for four, best first otherwise.
void _pairEnds(List<int> end, List<(double, double, double, double)> at, List<int> link) {
  const straight = 0.85;
  final n = end.length;
  final s = [
    for (var i = 0; i < n; i++)
      [for (var j = 0; j < n; j++) end[i] ~/ 2 == end[j] ~/ 2 ? -1.0 : _through(at[i], at[j])]
  ];
  void join(int i, int j) {
    link[end[i]] = end[j];
    link[end[j]] = end[i];
  }

  if (n == 4) {
    (int, int, int, int)? pick;
    var best = 0.0;
    for (final m in const [(0, 1, 2, 3), (0, 2, 1, 3), (0, 3, 1, 2)]) {
      final v = math.max(0.0, s[m.$1][m.$2] - straight) + math.max(0.0, s[m.$3][m.$4] - straight);
      if (v > best) (best, pick) = (v, m);
    }
    if (pick == null) return;
    if (s[pick.$1][pick.$2] > straight) join(pick.$1, pick.$2);
    if (s[pick.$3][pick.$4] > straight) join(pick.$3, pick.$4);
    return;
  }
  while (true) {
    var best = straight, bi = -1, bj = -1;
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        if (link[end[i]] < 0 && link[end[j]] < 0 && s[i][j] > best) (best, bi, bj) = (s[i][j], i, j);
      }
    }
    if (bi < 0) return;
    join(bi, bj);
  }
}

/// Joins pairs of edges a pen ran straight through a junction, so a crossing
/// stays two strokes, not four; two junctions at most [maxBridge] pixels
/// apart are one crossing (README.md step 8). Edge ends are 2 e + at start.
List<List<int>> _mergeEdges(List<(int, int, List<int>)> edges, int nodes, int w, int minSpur, int maxBridge) {
  final ne = edges.length;
  final inc = List.generate(nodes, (_) => <int>[]);
  for (var e = 0; e < ne; e++) {
    final (a, b, p) = edges[e];
    if (p.length < 2) continue;
    if (a >= 0) inc[a].add(2 * e + 1);
    if (b >= 0) inc[b].add(2 * e);
  }
  int nodeAt(int end) => end.isOdd ? edges[end ~/ 2].$1 : edges[end ~/ 2].$2;
  final link = List<int>.filled(2 * ne, -1);
  final bridge = List<int>.filled(nodes, -1); // its end here, a node's
  final done = List<bool>.filled(ne, false), settled = List<bool>.filled(nodes, false);
  for (var len = 2; len <= maxBridge; len++) {
    for (var e = 0; e < ne; e++) {
      final (a, b, p) = edges[e];
      if (p.length != len || a < 0 || b < 0 || a == b || bridge[a] >= 0 || bridge[b] >= 0) continue;
      if (inc[a].length != 3 || inc[b].length != 3) continue;
      bridge[a] = 2 * e + 1;
      bridge[b] = 2 * e;
    }
  }
  for (final single in [false, true]) {
    for (var v = 0; v < nodes; v++) {
      final br = bridge[v], other = br < 0 ? -1 : nodeAt(br ^ 1);
      if (single ? settled[v] : br < 0 || other < v) continue;
      final end = <int>[];
      final at = <(double, double, double, double)>[];
      for (final x in [...inc[v], if (!single) ...inc[other]]) {
        if ((!single && x ~/ 2 == br ~/ 2) || end.length == 16 || link[x] >= 0) continue;
        final p = edges[x ~/ 2].$3;
        final h = _heading(p, x.isOdd, w, single && p.length <= maxBridge ? 0 : (0.6 * minSpur).toInt(), 2 * minSpur);
        if (h == null) continue;
        end.add(x);
        at.add(h);
      }
      _pairEnds(end, at, link);
      if (single) continue;
      // The bridge goes to the strokes crossing it; between two strokes that
      // only touch it is not a line of its own.
      final free = end.any((x) => link[x] < 0);
      final across = end.any((x) => link[x] >= 0 && nodeAt(x) != nodeAt(link[x]));
      if (across || !free) done[br ~/ 2] = settled[v] = settled[other] = true;
    }
  }
  final out = <List<int>>[];
  for (var e0 = 0; e0 < ne; e0++) {
    if (done[e0]) continue;
    var cur = 2 * e0 + 1;
    for (var guard = 0; link[cur] >= 0 && guard < ne; guard++) {
      final nx = link[cur];
      if (nx ~/ 2 == e0) break;
      cur = nx ^ 1;
    }
    final chain = <int>[];
    var e = cur;
    while (!done[e ~/ 2]) {
      done[e ~/ 2] = true;
      final p = edges[e ~/ 2].$3;
      final seg = e.isOdd ? p : p.reversed;
      chain.addAll(chain.isEmpty ? seg : seg.skip(1));
      final at = e ^ 1, va = nodeAt(at);
      e = link[at];
      if (e < 0) break;
      final br = va < 0 ? -1 : bridge[va];
      if (br < 0 || !done[br ~/ 2] || br ~/ 2 == at ~/ 2 || br ~/ 2 == e ~/ 2 || nodeAt(e) == va) continue;
      final q = edges[br ~/ 2].$3;
      chain.addAll(br.isOdd ? q : q.reversed);
    }
    out.add(chain);
  }
  return out;
}

// ---------------------------------------------------------------- lines

List<(double, double)> _smooth(List<(double, double)> p, double sigma, bool closed) {
  if (p.length < 5 || sigma <= 0) return p;
  final r = (3 * sigma).toInt();
  final k = [for (var i = -r; i <= r; i++) math.exp(-0.5 * (i / sigma) * (i / sigma))];
  final ks = k.fold(0.0, (a, b) => a + b);
  final n = p.length;
  (double, double) at(int i) {
    if (closed) return p[((i % (n - 1)) + (n - 1)) % (n - 1)];
    return p[i.clamp(0, n - 1)];
  }

  final out = [
    for (var i = 0; i < n; i++)
      () {
        var x = 0.0, y = 0.0;
        for (var j = -r; j <= r; j++) {
          final q = at(i + j);
          x += k[j + r] * q.$1;
          y += k[j + r] * q.$2;
        }
        return (x / ks, y / ks);
      }()
  ];
  if (closed) {
    out[n - 1] = out[0];
  } else {
    out[0] = p[0];
    out[n - 1] = p[n - 1];
  }
  return out;
}

/// Douglas-Peucker simplification of an open polyline to within [eps].
List<(double, double)> _douglasPeucker(List<(double, double)> pts, double eps) {
  if (pts.length < 3) return pts;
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
      if (d > best) (far, best) = (i, d);
    }
    if (far < 0) continue;
    keep[far] = true;
    stack
      ..add((a, far))
      ..add((far, b));
  }
  return [for (var i = 0; i < pts.length; i++) if (keep[i]) pts[i]];
}
