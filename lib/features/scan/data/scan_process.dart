// Stills: read the photo, find the sheet, straighten it and give it the
// scan look. Pure Dart, run through compute (an isolate off the web).

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';

import 'scan_frame.dart';

/// Longest side a still is worked at; bigger photos are averaged down.
const int kStillSide = 3200;

/// Longest side of the stored scan.
const int kScanSide = 2400;

/// A still ready for the corner editor.
class ScanStill {
  ScanStill(this.rgba, this.width, this.height, this.surface, this.quad);
  final Uint8List rgba;
  final int width, height;
  final PhotoSurface surface;

  /// The sheet found on the still, image pixels; null: none found.
  final List<(double, double)>? quad;
}

enum ScanLook { scan, original }

/// RGBA, width, height, the sheet net's find (null: brightness alone).
ScanStill analyseStill((Uint8List, int, int, SheetRegion?) p) {
  final (rgba, w, h) = shrinkRgba(p.$1, p.$2, p.$3, kStillSide);
  final surface = photoSurface(rgba, w, h);
  return ScanStill(rgba, w, h, surface, findSheet(rgba, w, h, surface: surface, sheet: p.$4));
}

/// What the review shows and stores: [quad] straightened, in [look], turned
/// a quarter clockwise [turns] times.
class ScanRender {
  ScanRender(this.still, this.quad, this.look, this.turns);
  final ScanStill still;
  final List<(double, double)> quad;
  final ScanLook look;
  final int turns;
}

(Uint8List, int, int) renderScan(ScanRender r) {
  final s = r.still;
  final (warped, w, h) = straightenRgba(s.rgba, s.width, s.height, r.quad, maxSide: kScanSide);
  final out = r.look == ScanLook.scan ? scanLook(warped, w, h, s.surface) : warped;
  if (r.look == ScanLook.scan) _whiteEdge(out, w, h);
  return rotateRgba(out, w, h, r.turns);
}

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
