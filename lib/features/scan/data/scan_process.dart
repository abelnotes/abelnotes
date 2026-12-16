// Stills: read the photo, find the sheet, straighten it and give it the
// scan look (the engine's C, or Dart without it), off the UI thread.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart' show scanPage;
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:flutter/foundation.dart' show compute;

import 'scan_frame.dart';

/// Longest side a still is worked at; bigger photos are averaged down.
const int kStillSide = 4096;

/// Longest side of the stored scan: an A4 sheet at 300 dpi.
const int kScanSide = 3500;

/// Longest side of the review's picture; the stored one is made at the end.
const int kPreviewSide = 1600;

/// A still ready for the corner editor.
class ScanStill {
  ScanStill(this.rgba, this.width, this.height, this.surface, this.quad, {this.small});
  final Uint8List rgba;
  final int width, height;
  final PhotoSurface surface;

  /// The sheet found on the still, image pixels; null: none found.
  final List<(double, double)>? quad;

  /// The still averaged down for the review's pictures; null: small already.
  final ScanStill? small;

  /// [q] on this still in pixels of [small].
  List<(double, double)> onSmall(List<(double, double)> q) {
    final s = small;
    return s == null ? q : [for (final (x, y) in q) (x * s.width / width, y * s.height / height)];
  }
}

enum ScanLook { scan, original }

/// RGBA, width, height, the sheet net's find (null: brightness alone).
ScanStill analyseStill((Uint8List, int, int, SheetRegion?) p) {
  final (rgba, w, h) = shrinkRgba(p.$1, p.$2, p.$3, kStillSide);
  final surface = photoSurface(rgba, w, h);
  final (srgba, sw, sh) = shrinkRgba(rgba, w, h, kPreviewSide);
  return ScanStill(rgba, w, h, surface, findSheet(rgba, w, h, surface: surface, sheet: p.$4),
      small: sw == w ? null : ScanStill(srgba, sw, sh, surface, null));
}

/// What the review shows (from [ScanStill.small]) and stores: [quad]
/// straightened, in [look], turned a quarter clockwise [turns] times.
class ScanRender {
  ScanRender(this.still, this.quad, this.look, this.turns);
  final ScanStill still;
  final List<(double, double)> quad;
  final ScanLook look;
  final int turns;
}

Future<(Uint8List, int, int)> renderScan(ScanRender r) async {
  final s = r.still, look = r.look == ScanLook.scan;
  final (out, w, h) =
      await scanPage(s.rgba, s.width, s.height, r.quad, maxSide: kScanSide, look: look, surface: s.surface);
  if (look) _whiteEdge(out, w, h);
  if (r.turns % 4 == 0) return (out, w, h);
  return compute(_turn, (out, w, h, r.turns));
}

(Uint8List, int, int) _turn((Uint8List, int, int, int) p) => rotateRgba(p.$1, p.$2, p.$3, p.$4);

/// The outermost 0.4% (at least 2 px) white: a sliver of desk or board
/// frame a corner a hair outside the sheet leaves along the edge.
void _whiteEdge(Uint8List rgba, int w, int h) {
  final m = math.max(2, (0.004 * math.max(w, h)).round());
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (x >= m && y >= m && x < w - m && y < h - m) continue;
      final i = 4 * (y * w + x);
      rgba[i] = rgba[i + 1] = rgba[i + 2] = 255;
    }
  }
}
