// What photo_trace.c (packages/circuit_engine) needs decided before it runs,
// and its answer as a [PhotoInk]: README.md, "In C".

part of 'photo_ink.dart';

/// Sheet, surface and sizes of a photo for the engine.
class PhotoPlan {
  PhotoPlan._(this.surface, this.board, this.srcW, this.srcH, this.inv, this.sheetW, this.sheetH, this.toSource,
      this.outlines, this.outlineCount, this.gridX, this.gridY);

  /// Null when the engine cannot take [o] (its plain smoothing is Dart only).
  static PhotoPlan? of(Uint8List rgba, int w, int h, PhotoInkOptions o, SheetRegion? sheet) {
    if (o.stiff <= 0) return null;
    final surface = o.surface ?? photoSurface(rgba, w, h), board = surface == PhotoSurface.board;
    if (board) sheet = null;
    final f = math.min(1.0, _kSourceSide / math.max(w, h));
    final sw = (w * f).round(), sh = (h * f).round();
    final paper = board ? _toRgba(_boardToPaper(_Rgb.fromRgba(rgba, w, h))) : null;
    var toSrc = _scale(w / sw, h / sh);
    Float64List? inv;
    var tw = sw, th = sh;
    final quad = !o.page
        ? null
        : sheet != null
            ? sheet.quad(sw, sh)
            : _pageOf(paper ?? rgba, w, h, sw, sh);
    if (quad != null) {
      final (qw, qh, m) = _sheetMap(quad);
      (tw, th, inv) = (qw, qh, _invert(m));
      toSrc = _mul(toSrc, inv);
    }
    final (lines, n) = sheet?.outlines ?? (Float64List(0), 0);
    final (gx, gy) = sheet?.gridOver(w, h) ?? (1.0, 1.0);
    return PhotoPlan._(surface, paper, sw, sh, inv, tw, th, toSrc, lines, n, gx, gy);
  }

  static List<(double, double)>? _pageOf(Uint8List rgba, int w, int h, int sw, int sh) {
    final small = _rgbSmall(rgba, w, h, 512), q = _findPage(small);
    return q == null ? null : [for (final (x, y) in q) (x * sw / small.w, y * sh / small.h)];
  }

  final PhotoSurface surface;

  /// A board as paper (RGBA, the photo's size), else null.
  final Uint8List? board;

  /// The size the photo is read at, the sheet's corners in it as [inv]
  /// (straightened pixel to read pixel) and the straightened size.
  final int srcW, srcH;
  final Float64List? inv;
  final int sheetW, sheetH;
  final Float64List toSource;
  final Float64List outlines;
  final int outlineCount;
  final double gridX, gridY;

  /// The engine's strokes ([d], see ce_photo_emit) as a page of [w] x [h].
  PhotoInk ink(Float64List d, double w, double h, List<PhotoPicture> pictures) {
    final out = <PhotoStroke>[];
    for (var i = 0; i + 4 <= d.length;) {
      final n = d[i + 3].toInt(), hl = d[i] != 0, at = i + 4;
      final p = Float64List(2 * n), f = Float64List(n);
      for (var k = 0; k < n; k++) {
        p[2 * k] = d[at + 3 * k];
        p[2 * k + 1] = d[at + 3 * k + 1];
        f[k] = d[at + 3 * k + 2];
      }
      out.add(PhotoStroke(p, d[i + 1], d[i + 2].toInt(), highlighter: hl, widths: hl ? null : f));
      i = at + 3 * n;
    }
    if (inv == null) dropSheetEdges(out, w, h);
    _dropFrameEdges(out, w, h);
    if (surface == PhotoSurface.paper) dropFaintSpecks(out);
    return PhotoInk(out, w, h, toSource, rectified: inv != null, surface: surface, pictures: pictures);
  }
}
