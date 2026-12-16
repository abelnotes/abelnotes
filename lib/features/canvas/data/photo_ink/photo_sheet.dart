// The sheet as a small net sees it (assets/models/photo_sheet.abnn, the ink
// net's architecture on the whole photo): README.md step 2.

part of 'photo_ink.dart';

/// Longest side the sheet net reads a photo at.
const int kSheetSide = 256;

/// The sheet net's input: RGB planes (0..255), width, height. A narrow strip
/// is widened to half a square, its border repeated as in the training views.
(Float32List, Float32List, Float32List, int, int) sheetNetInput(Uint8List rgba, int w, int h) {
  final s = _rgbSmall(rgba, w, h, kSheetSide);
  final pw = math.max(s.w, kSheetSide ~/ 2), ph = math.max(s.h, kSheetSide ~/ 2);
  if (pw == s.w && ph == s.h) return (s.r, s.g, s.b, pw, ph);
  final x0 = (pw - s.w) ~/ 2, y0 = (ph - s.h) ~/ 2;
  Float32List pad(Float32List p) {
    final o = Float32List(pw * ph);
    for (var y = 0; y < ph; y++) {
      for (var x = 0; x < pw; x++) {
        o[y * pw + x] = p[(y - y0).clamp(0, s.h - 1) * s.w + (x - x0).clamp(0, s.w - 1)];
      }
    }
    return o;
  }

  return (pad(s.r), pad(s.g), pad(s.b), pw, ph);
}

/// The sheet from the net's [cls] for [sheetNetInput] of a [w] x [h] photo.
SheetRegion? sheetFromClasses(Uint8List? cls, int w, int h, {double minArea = 0.15}) {
  if (cls == null) return null;
  final f = math.min(1.0, kSheetSide / math.max(w, h));
  final sw = math.max(1, (w * f).round()), sh = math.max(1, (h * f).round());
  final pw = math.max(sw, kSheetSide ~/ 2), ph = math.max(sh, kSheetSide ~/ 2);
  if (cls.length != 4 * pw * ph) return null;
  final x0 = 2 * ((pw - sw) ~/ 2), y0 = 2 * ((ph - sh) ~/ 2);
  final c = Uint8List(4 * sw * sh);
  for (var y = 0; y < 2 * sh; y++) {
    c.setRange(2 * sw * y, 2 * sw * (y + 1), cls, (y + y0) * 2 * pw + x0);
  }
  return SheetRegion.fromClasses(c, 2 * sw, 2 * sh, minArea: minArea);
}

/// [SheetRegion] of a photo, null when the net fails or sees no sheet.
SheetRegion? sheetRegion(Uint8List rgba, int w, int h, InkNetFn net, {double minArea = 0.15}) {
  final (r, g, b, sw, sh) = sheetNetInput(rgba, w, h);
  return sheetFromClasses(net(r, g, b, sw, sh), w, h, minArea: minArea);
}

/// The sheet's outline in a photo: the convex hull of the net's largest
/// region, so a bite out of its edge costs no writing.
class SheetRegion {
  SheetRegion._(this._lab, this._best, this._w, this._h, this._hull, this._papers, this._size);

  final int _size;

  final Int32List _lab;
  final int _best, _w, _h;
  final List<(double, double)> _hull;

  /// Every paper in view (a second sheet, the facing page): its writing stays.
  final List<List<(double, double)>> _papers;

  static SheetRegion? fromClasses(Uint8List cls, int w, int h, {double minArea = 0.15}) {
    var m = Uint8List.fromList([for (final c in cls) c & 3 == 1 ? 1 : 0]);
    m = _open(m, w, h, 9, 9);
    final (lab, stats) = _label(m, w, h);
    var best = 0;
    for (var c = 1; c < stats.length; c++) {
      if (best == 0 || stats[c][0] > stats[best][0]) best = c;
    }
    if (best == 0 || stats[best][0] < minArea * w * h) return null;
    final papers = [
      for (var c = 1; c < stats.length; c++)
        if (stats[c][0] >= 0.02 * w * h) _convexHull(_outline(lab, c, w, h)),
    ];
    return SheetRegion._(lab, best, w, h, _convexHull(_outline(lab, best, w, h)), papers, stats[best][0]);
  }

  /// Nothing to cut: the sheet is the picture.
  bool get whole => _area(_hull) > 0.97 * (_w - 1) * (_h - 1);

  /// A compact region. A ragged one (a facing page half seen) is a guess:
  /// nothing is cleared by it, losing writing is worse than keeping specks.
  late final bool sure = _size >= 0.94 * _area(_hull);

  /// The sheet's corners in a [w] x [h] picture when four straight sides
  /// hold all of it, else null.
  List<(double, double)>? quad(int w, int h) {
    if (!sure) return null;
    final q = _regionQuad(_lab, _best, _w, _h);
    if (q == null || !_holds(q)) return null;
    return [for (final (x, y) in q) (x * w / _w, y * h / _h)];
  }

  /// Whether [q] (corners in a [w] x [h] picture) keeps the sheet whole and
  /// little else: the other finders' guesses are checked against the net.
  bool agrees(List<(double, double)> q, int w, int h) =>
      _holds([for (final (x, y) in q) (x * _w / w, y * _h / h)], tight: 0.8);

  bool _holds(List<(double, double)> q, {double tight = 0.9}) {
    var both = 0, hull = 0, four = 0;
    for (var y = 2; y < _h; y += 4) {
      for (var x = 2; x < _w; x += 4) {
        final a = _insideConvex(_hull, x + 0.0, y + 0.0), b = _insideConvex(q, x + 0.0, y + 0.0);
        if (a) hull++;
        if (b) four++;
        if (a && b) both++;
      }
    }
    return both >= 0.98 * hull && both >= tight * four;
  }

  /// What [clearOutside] keeps for photo_trace.c: every paper as its point
  /// count then x y (empty: clear nothing), and their number.
  (Float64List, int) get outlines => whole || !sure
      ? (Float64List(0), 0)
      : (Float64List.fromList([for (final p in _papers) ...[p.length.toDouble(), for (final (x, y) in p) ...[x, y]]]), _papers.length);

  /// The outlines' grid over the photo's size.
  (double, double) gridOver(int w, int h) => (_w / w, _h / h);

  /// Net classes of a [W] x [H] view cleared off the sheet; [m] maps a view
  /// pixel to the [w] x [h] photo.
  void clearOutside(Uint8List cls, int W, int H, Float64List m, int w, int h) {
    if (whole || !sure) return;
    final kx = _w / w, ky = _h / h;
    for (var y = 0; y < H; y++) {
      for (var x = 0; x < W; x++) {
        final i = y * W + x;
        if (cls[i] == 0) continue;
        final z = m[6] * x + m[7] * y + m[8];
        final px = (m[0] * x + m[1] * y + m[2]) / z * kx, py = (m[3] * x + m[4] * y + m[5]) / z * ky;
        if (!_papers.any((p) => _insideConvex(p, px, py))) cls[i] = 0;
      }
    }
  }
}

bool _insideConvex(List<(double, double)> p, double x, double y) {
  var pos = false, neg = false;
  for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
    final c = (p[i].$1 - p[j].$1) * (y - p[j].$2) - (p[i].$2 - p[j].$2) * (x - p[j].$1);
    if (c > 1e-6) pos = true;
    if (c < -1e-6) neg = true;
    if (pos && neg) return false;
  }
  return true;
}
