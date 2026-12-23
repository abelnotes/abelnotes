// A picture's handwriting as page strokes: traced off the UI thread, placed
// where the picture was, in the nearest pen colour; its printed text as
// clean pictures in place.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:abelnotes/features/canvas/data/circuit_recognizer/image_circuit.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'ink_net.dart';
import 'photo_ink.dart';
import 'package:abelnotes/shared/utils/stamp.dart';

/// The ink net's weights (README.md); an app without them falls back to the
/// heuristic threshold.
const kPhotoInkModelAsset = 'assets/models/photo_ink.abnn';

/// The printed / handwriting classifier (README.md, step 4p); without it
/// everything is traced.
const kPhotoPrintModelAsset = 'assets/models/photo_print.abnn';

/// The sheet finder (README.md, step 2); without it, brightness finds it.
const kPhotoSheetModelAsset = 'assets/models/photo_sheet.abnn';

Future<Uint8List?>? _model, _printModel;

Future<Uint8List?> _asset(String name) async {
  try {
    final d = await rootBundle.load(name);
    return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
  } catch (_) {
    return null;
  }
}

Future<Uint8List?> _photoInkModel() => _model ??= _asset(kPhotoInkModelAsset);
Future<Uint8List?> _photoPrintModel() => _printModel ??= _asset(kPhotoPrintModelAsset);
Future<Uint8List?> photoSheetModel() => _asset(kPhotoSheetModelAsset);

/// A printed part of a picture, cleaned: PNG and its placement on the page.
typedef PhotoInkPicture = ({Uint8List png, ImageData data});

/// The handwriting in image [d] (file [bytes]) as strokes over its box and
/// its printed text as pictures, or null when neither is found; the string
/// says why, for the log.
Future<(({List<StrokeData> strokes, List<PhotoInkPicture> pictures})?, String)> photoInkStrokes(
    Uint8List bytes, ImageData d) async {
  final watch = Stopwatch()..start();
  // The web works at most 3200 px a side: decoding more only costs memory.
  final pixels = await decodeRgba(bytes, maxSide: kIsWeb ? 3200 : null);
  if (pixels == null) return (null, 'image not decoded');
  final tDecode = watch.elapsedMilliseconds;
  final (ink, how) = await tracePhotoInk(pixels.$1, pixels.$2, pixels.$3, await _photoInkModel(),
      await _photoPrintModel(), await photoSheetModel());
  final tTrace = watch.elapsedMilliseconds;
  final strokes = placePhotoInk(ink, d);
  final pictures = [
    for (final p in ink.pictures) (png: await encodePremulPng(premultiplied(p.rgba), p.pw, p.ph), data: placePhotoPicture(ink, p, d)),
  ];
  final why = '${ink.strokes.length} strokes, ${ink.pictures.length} printed, rectified ${ink.rectified}, $how; '
      'decode $tDecode, trace ${tTrace - tDecode}, pictures ${watch.elapsedMilliseconds - tTrace} ms';
  if (strokes.isEmpty && pictures.isEmpty) return (null, why);
  return ((strokes: strokes, pictures: pictures), why);
}

/// Straight-alpha RGBA as premultiplied, the engine's PNG encoder's input.
Uint8List premultiplied(Uint8List rgba) {
  final out = Uint8List.fromList(rgba);
  for (var i = 0; i < out.length; i += 4) {
    final a = out[i + 3];
    if (a == 255) continue;
    for (var c = 0; c < 3; c++) {
      out[i + c] = (out[i + c] * a + 127) ~/ 255;
    }
  }
  return out;
}

/// Where printed picture [p] of [ink] lies over image [d]: its box mapped like
/// the strokes ([placePhotoInk]), flip and rotation the image's.
ImageData placePhotoPicture(PhotoInk ink, PhotoPicture p, ImageData d) {
  final ow = ink.width, oh = ink.height;
  final double sx, sy;
  if (ink.rectified) {
    sx = sy = math.min(d.width / ow, d.height / oh);
  } else {
    sx = d.width / ow;
    sy = d.height / oh;
  }
  final cosR = math.cos(d.rotation), sinR = math.sin(d.rotation);
  final lx = ((d.flipHorizontal ? ow - p.x - p.w / 2 : p.x + p.w / 2) - ow / 2) * sx;
  final ly = (p.y + p.h / 2 - oh / 2) * sy;
  final cx = d.x + d.width / 2 + lx * cosR - ly * sinR, cy = d.y + d.height / 2 + lx * sinR + ly * cosR;
  return d.copyWith(x: cx - p.w * sx / 2, y: cy - p.h * sy / 2, width: p.w * sx, height: p.h * sy, comment: null);
}

/// [ink] laid over image [d]: a straightened sheet fits the box keeping its
/// proportions, a photo traced as is fills it; flip and rotation follow the
/// image's.
List<StrokeData> placePhotoInk(PhotoInk ink, ImageData d) {
  final ow = ink.width, oh = ink.height;
  final double sx, sy;
  if (ink.rectified) {
    sx = sy = math.min(d.width / ow, d.height / oh);
  } else {
    sx = d.width / ow;
    sy = d.height / oh;
  }
  final scale = (sx + sy) / 2;
  final cosR = math.cos(d.rotation), sinR = math.sin(d.rotation);
  Float64List toPage(Float64List flat) {
    final out = Float64List(flat.length);
    for (var i = 0; i + 1 < flat.length; i += 2) {
      final lx = ((d.flipHorizontal ? ow - flat[i] : flat[i]) - ow / 2) * sx;
      final ly = (flat[i + 1] - oh / 2) * sy;
      out[i] = d.x + d.width / 2 + lx * cosR - ly * sinR;
      out[i + 1] = d.y + d.height / 2 + lx * sinR + ly * cosR;
    }
    return out;
  }

  final pens = [for (final s in ink.strokes) if (!s.highlighter) s];
  final colors = penColors(pens, board: ink.surface == PhotoSurface.board);
  final now = stampNow();
  final out = <StrokeData>[];
  for (var i = 0; i < pens.length; i++) {
    final s = pens[i];
    // A dot is two equal points: it gets a short tick so it draws.
    final pts = s.points.length == 4 && s.points[0] == s.points[2] && s.points[1] == s.points[3]
        ? Float64List.fromList([s.points[0] - 0.25, s.points[1], s.points[0] + 0.25, s.points[1]])
        : s.points;
    // A ballpoint draws at 0.6 to 1 times its base: the base is the widest part.
    final f = s.widths;
    final top = f == null ? 1.0 : f.reduce(math.max);
    // A ballpoint, not a technical line: it is handwriting, which the
    // handwriting search reads (technical lines are skipped as drawings).
    out.add(StrokeData(
      points: _penPoints(toPage(pts), f == null ? null : [for (final v in f) ((v / top - 0.6) / 0.4).clamp(0.0, 1.0)]),
      toolType: 'ballpoint',
      color: colors[i],
      baseWidth: math.max(0.6, s.width * top * scale),
      opacity: d.opacity,
      timestamp: now,
    ));
  }
  for (final s in ink.strokes) {
    if (!s.highlighter) continue;
    out.add(StrokeData(
      points: _penPoints(toPage(s.points)),
      toolType: 'highlighter',
      color: highlighterColor(s.color),
      baseWidth: math.max(2.0, s.width * scale),
      isHighlighter: true,
      opacity: 0.35,
      timestamp: now,
    ));
  }
  return out;
}

/// Points about every page unit along [flat] at [pressure] (one per point;
/// null: full, a ballpoint's base width).
List<StrokePoint> _penPoints(Float64List flat, [List<double>? pressure]) {
  double at(int k) => pressure == null ? 1 : pressure[k];
  final out = [StrokePoint(x: flat[0], y: flat[1], pressure: at(0))];
  var t = 0.0;
  for (var k = 2; k + 1 < flat.length; k += 2) {
    final x0 = flat[k - 2], y0 = flat[k - 1], x1 = flat[k], y1 = flat[k + 1];
    final len = math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
    final n = math.max(1, len.ceil());
    final p0 = at(k ~/ 2 - 1), p1 = at(k ~/ 2);
    for (var j = 1; j <= n; j++) {
      t += len / n * 5;
      out.add(StrokePoint(x: x0 + (x1 - x0) * j / n, y: y0 + (y1 - y0) * j / n, pressure: p0 + (p1 - p0) * j / n, timestamp: t.round()));
    }
  }
  return out;
}

const int kPhotoBlack = 0xFF000000;
const int kPhotoBlue = 0xFF1F4FC1;
const int kPhotoRed = 0xFFD0312D;
const int kPhotoGreen = 0xFF2E7D32;
const int kPhotoOrange = 0xFFE07B00;

/// Each stroke's measured ink colour (against the paper) as a pen colour:
/// black, blue, red, green or orange (chalk on a [board] by hue).
/// Where one colour covers nearly all the ink (90% of its length), every
/// stroke takes it: a page in one pen stays one.
List<int> penColors(List<PhotoStroke> strokes, {bool board = false}) {
  final ink = evenInk(strokes, [for (final s in strokes) board ? s.color : fullInk(s.color)]);
  final cls = [for (final c in ink) board ? chalkClass(c) : inkClass(c)];
  final len = <int, double>{};
  var total = 0.0;
  for (var i = 0; i < strokes.length; i++) {
    final p = strokes[i].points;
    var l = 0.0;
    for (var k = 2; k + 1 < p.length; k += 2) {
      l += math.sqrt(math.pow(p[k] - p[k - 2], 2) + math.pow(p[k + 1] - p[k - 1], 2));
    }
    len[cls[i]] = (len[cls[i]] ?? 0) + l + 1;
    total += l + 1;
  }
  for (final e in len.entries) {
    if (e.value >= _kOneInk * total) return List.filled(strokes.length, e.key);
  }
  return cls;
}

/// Each stroke's colour ([colors]) evened out with its neighbours on the line that are
/// nearly the same tint: a pen changes between words, not inside one.
List<int> evenInk(List<PhotoStroke> strokes, List<int> colors) {
  final n = strokes.length;
  if (n < 2) return colors;
  final ws = [for (final s in strokes) s.width]..sort();
  final pen = math.max(0.5, ws[n ~/ 2]);
  final x = Float64List(n), y = Float64List(n), m = Float64List(n);
  for (var i = 0; i < n; i++) {
    final p = strokes[i].points;
    var x0 = p[0], x1 = p[0], y0 = p[1], y1 = p[1];
    for (var k = 2; k + 1 < p.length; k += 2) {
      x0 = math.min(x0, p[k]);
      x1 = math.max(x1, p[k]);
      y0 = math.min(y0, p[k + 1]);
      y1 = math.max(y1, p[k + 1]);
    }
    x[i] = (x0 + x1) / 2 / (_kEvenX * pen);
    y[i] = (y0 + y1) / 2 / (_kEvenY * pen);
    // A letter's size counts, a long line no more than a word.
    m[i] = math.min(x1 - x0 + y1 - y0, 30 * pen) + pen;
  }
  final order = [for (var i = 0; i < n; i++) i]..sort((a, b) => y[a].compareTo(y[b]));
  var r = Float64List.fromList([for (final c in colors) (c >> 16 & 255) / 255]);
  var g = Float64List.fromList([for (final c in colors) (c >> 8 & 255) / 255]);
  var b = Float64List.fromList([for (final c in colors) (c & 255) / 255]);
  for (var pass = 0; pass < 3; pass++) {
    final r2 = Float64List(n), g2 = Float64List(n), b2 = Float64List(n);
    var from = 0;
    for (final i in order) {
      while (y[order[from]] < y[i] - 2.5) {
        from++;
      }
      var sw = 0.0, sr = 0.0, sg = 0.0, sb = 0.0;
      for (var k = from; k < n && y[order[k]] <= y[i] + 2.5; k++) {
        final j = order[k];
        final dx = x[j] - x[i], dy = y[j] - y[i];
        if (dx.abs() > 2.5) continue;
        final t1 = (r[j] - g[j] - r[i] + g[i]) / _kEvenTint, t2 = (b[j] - g[j] - b[i] + g[i]) / _kEvenTint;
        final w = m[j] * math.exp(-(dx * dx + dy * dy + t1 * t1 + t2 * t2) / 2);
        sw += w;
        sr += w * r[j];
        sg += w * g[j];
        sb += w * b[j];
      }
      r2[i] = sr / sw;
      g2[i] = sg / sw;
      b2[i] = sb / sw;
    }
    (r, g, b) = (r2, g2, b2);
  }
  int c(double v) => (v * 255).round().clamp(0, 255);
  return [for (var i = 0; i < n; i++) 0xFF000000 | c(r[i]) << 16 | c(g[i]) << 8 | c(b[i])];
}

/// A thin or pale line is ink mixed with paper: [argb] (ink over paper) with
/// the paper taken out, its darkest channel at a full pen's.
int fullInk(int argb) {
  final r = 255 - (argb >> 16 & 255), g = 255 - (argb >> 8 & 255), b = 255 - (argb & 255);
  final f = math.max(1.0, _kFullInk * 255 / math.max(1, math.max(r, math.max(g, b))));
  int c(int v) => (255 - v * f).round().clamp(0, 255);
  return 0xFF000000 | c(r) << 16 | c(g) << 8 | c(b);
}

const _kFullInk = 0.75;

/// A page is one pen's when this share of its lines is.
const _kOneInk = 0.98;

/// Reach of [evenInk] along and across the line (pen widths), and in tint.
const _kEvenX = 16.0, _kEvenY = 4.0, _kEvenTint = 0.1;

/// The pen colour nearest an ink measured against its paper (ARGB): black,
/// blue, red, green, or orange.
int inkClass(int argb) {
  final r = (argb >> 16 & 255) / 255, g = (argb >> 8 & 255) / 255, b = (argb & 255) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  if (mx - mn < 0.12) return kPhotoBlack;
  if (b >= r && b >= g) return kPhotoBlue;
  // Amber/orange: a board's yellow chalk once the scan made it paper.
  if (r >= g && r - b > 0.3 && g - b > 0.2 && g > 0.55 * r) return kPhotoOrange;
  // Red ink reflects most of the red light; a dark ink leaning red is a
  // black or brown pen under warm light.
  if (r >= g && r >= b) return r - g > 0.15 && r > 0.36 ? kPhotoRed : kPhotoBlack;
  return g - r > 0.08 ? kPhotoGreen : kPhotoBlack;
}

/// The pen colour for chalk turned into ink (see photo_scan.dart): white
/// chalk black, yellow orange, pink red, blue blue, green green.
int chalkClass(int argb) {
  final r = (argb >> 16 & 255) / 255, g = (argb >> 8 & 255) / 255, b = (argb & 255) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  if (mx - mn < 0.15) return kPhotoBlack;
  var hue = math.atan2(math.sqrt(3) * (g - b), 2 * r - g - b) * 180 / math.pi;
  if (hue < 0) hue += 360;
  if (hue < 18 || hue >= 290) return kPhotoRed;
  if (hue < 70) return kPhotoOrange;
  if (hue < 170) return kPhotoGreen;
  return kPhotoBlue;
}

/// A highlighter's measured tint as the nearest highlighter colour.
int highlighterColor(int argb) {
  const presets = [0xFFFFEB3B, 0xFFFFA726, 0xFFFF4081, 0xFF76FF03, 0xFF40C4FF];
  double hue(int c) {
    final r = (c >> 16 & 255) / 255, g = (c >> 8 & 255) / 255, b = (c & 255) / 255;
    return math.atan2(math.sqrt(3) * (g - b), 2 * r - g - b);
  }

  final h = hue(argb);
  var best = presets.first;
  var bestD = double.infinity;
  for (final p in presets) {
    var dd = (hue(p) - h).abs();
    if (dd > math.pi) dd = 2 * math.pi - dd;
    if (dd < bestD) (best, bestD) = (p, dd);
  }
  return best;
}
