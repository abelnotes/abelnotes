// Live frames' sheet looks over time: a steadied quad, the hint to show and
// the auto-capture countdown. Pure Dart; thresholds in ../README.md.

import 'dart:math' as math;

import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';

enum ScanHint { searching, boardFills, holdStill, tooDark, glare, ready }

/// A quad as fractions of the frame, clockwise from top left.
typedef NormQuad = List<(double, double)>;

class ScanTracker {
  ScanTracker({this.steadyFor = const Duration(milliseconds: 900)});

  /// How long the sheet must stay still before an automatic capture.
  final Duration steadyFor;

  NormQuad? quad;
  PhotoSurface surface = PhotoSurface.paper;
  ScanHint hint = ScanHint.searching;

  /// Auto-capture countdown, 0..1.
  double progress = 0;

  NormQuad? _raw;
  int _misses = 0;
  double _sharpMax = 0;
  Duration? _steadySince;
  int _boardVotes = 0;

  void reset() {
    quad = _raw = null;
    _misses = 0;
    _sharpMax = 0;
    _steadySince = null;
    progress = 0;
    hint = ScanHint.searching;
  }

  /// Takes the look at one frame at time [now]; true when the sheet has been
  /// still and sharp long enough for an automatic capture.
  bool update(SheetLook look, Duration now, {bool auto = true}) {
    // Polarity flips only after a few frames agree.
    _boardVotes = (_boardVotes + (look.surface == PhotoSurface.board ? 1 : -1)).clamp(-3, 3);
    if (_boardVotes >= 2) surface = PhotoSurface.board;
    if (_boardVotes <= -2) surface = PhotoSurface.paper;

    _sharpMax = math.max(look.sharpness, _sharpMax * 0.97);
    final blurry = look.sharpness < 0.35 * _sharpMax;
    final q = look.quad;
    if (q == null) {
      // A missed frame or two keeps the last sheet: no flicker.
      if (++_misses >= 3) {
        quad = _raw = null;
        _steadySince = null;
        progress = 0;
        hint = surface == PhotoSurface.board ? ScanHint.boardFills : ScanHint.searching;
      }
      return false;
    }
    _misses = 0;
    final nq = [for (final (x, y) in q) (x / look.width, y / look.height)];
    final motion = _raw == null ? 1.0 : _maxShift(_raw!, nq);
    _raw = nq;
    quad = quad == null || motion > 0.08
        ? nq
        : [for (var i = 0; i < 4; i++) (_lerp(quad![i].$1, nq[i].$1), _lerp(quad![i].$2, nq[i].$2))];
    final still = motion < 0.012 && !blurry;
    if (!still) {
      _steadySince = null;
    } else {
      _steadySince ??= now;
    }
    final held = _steadySince == null ? Duration.zero : now - _steadySince!;
    progress = auto ? (held.inMicroseconds / steadyFor.inMicroseconds).clamp(0.0, 1.0) : 0;
    if (!still) {
      hint = ScanHint.holdStill;
    } else if (surface == PhotoSurface.paper && look.light < 0.22) {
      hint = ScanHint.tooDark;
    } else if (look.glare > 0.03) {
      hint = ScanHint.glare;
    } else {
      hint = ScanHint.ready;
    }
    return auto && progress >= 1;
  }

  static double _lerp(double a, double b) => a + 0.5 * (b - a);

  static double _maxShift(NormQuad a, NormQuad b) {
    var m = 0.0;
    for (var i = 0; i < 4; i++) {
      m = math.max(m, math.sqrt(math.pow(a[i].$1 - b[i].$1, 2) + math.pow(a[i].$2 - b[i].$2, 2)));
    }
    return m;
  }
}
