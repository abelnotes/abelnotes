// The engine's C trace and scan (photo_trace.c) against the Dart code they
// were ported from (local engine build).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net_ffi.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'support/soft_pen.dart';

/// Loops, waves and bars on shaded paper (or light on a board) over a desk.
(Uint8List, int, int) _page({bool board = false}) {
  final im = img.Image(width: 1100, height: 1400, numChannels: 4);
  for (final p in im) {
    final desk = p.x < 60 || p.y < 60 || p.x > 1040 || p.y > 1340;
    final v = board ? (desk ? 25 : 60 + p.x / 60) : (desk ? 70 : 215 + p.x / 40);
    p
      ..r = v
      ..g = v
      ..b = v - 4
      ..a = 255;
  }
  final ink = board ? img.ColorRgb8(235, 235, 235) : img.ColorRgb8(30, 40, 110);
  for (var row = 0; row < 8; row++) {
    for (var k = 0; k < 9; k++) {
      final x = 160.0 + 95 * k, y = 200.0 + 140 * row;
      softPen(
          im,
          switch ((k + row) % 3) {
            0 => (t) => (x + 24 * math.cos(6.5 * t), y + 24 * math.sin(6.5 * t)),
            1 => (t) => (x - 30 + 60 * t, y - 22 * math.sin(9 * t)),
            _ => (t) => (x + 10 * t, y - 45 + 70 * t),
          },
          (t) => 4.5 + math.sin(3 * t),
          ink);
    }
  }
  return (im.getBytes(order: img.ChannelOrder.rgba), im.width, im.height);
}

void main() {
  final model = File(kPhotoInkModelAsset).readAsBytesSync();
  final sheet = File(kPhotoSheetModelAsset).readAsBytesSync();
  final probe = InkNet.open(model);
  probe?.dispose();
  final skip = probe == null ? 'native engine (packages/circuit_engine/src/build) missing' : false;
  tearDown(() => photoInkDartOnly = false);

  for (final board in [false, true]) {
    test('the ${board ? 'board' : 'page'} traces as in Dart', () {
      final (px, w, h) = _page(board: board);
      photoInkLaps = {};
      final (c, how) = traceWithNet(px, w, h, model, sheetModel: sheet);
      expect(how, 'net');
      expect(photoInkLaps, contains('open'), reason: 'the C trace ran');
      photoInkLaps = null;
      photoInkDartOnly = true;
      final (d, _) = traceWithNet(px, w, h, model, sheetModel: sheet);
      expect(c.surface, board ? PhotoSurface.board : PhotoSurface.paper);
      expect((c.width, c.height, c.rectified), (d.width, d.height, d.rectified));
      expect(d.strokes.length, greaterThan(40));
      expect((c.strokes.length - d.strokes.length).abs(), lessThanOrEqualTo(1));
      double ink(PhotoInk p) => p.strokes.fold(0, (s, e) {
            for (var i = 2; i < e.points.length; i += 2) {
              s += math.sqrt(math.pow(e.points[i] - e.points[i - 2], 2) + math.pow(e.points[i + 1] - e.points[i - 1], 2));
            }
            return s;
          });
      expect(ink(c), closeTo(ink(d), 0.01 * ink(d)));
      // Every point of one lies by a point of the other.
      final at = [for (final s in d.strokes) for (var i = 0; i < s.points.length; i += 2) (s.points[i], s.points[i + 1])];
      var far = 0, n = 0;
      for (final s in c.strokes) {
        for (var i = 0; i < s.points.length; i += 2, n++) {
          final x = s.points[i], y = s.points[i + 1];
          if (!at.any((q) => (q.$1 - x).abs() < 2 && (q.$2 - y).abs() < 2)) far++;
        }
      }
      expect(far, lessThan(0.02 * n));
    }, skip: skip);
  }

  test('the scan is straightened and whitened as in Dart', () {
    final (px, w, h) = _page();
    const quad = [(70.0, 55.0), (1050.0, 80.0), (1030.0, 1345.0), (50.0, 1330.0)];
    final (a, aw, ah) = straightenFast(px, w, h, quad, maxSide: 1000);
    final (b, bw, bh) = straightenRgba(px, w, h, quad, maxSide: 1000);
    expect((aw, ah), (bw, bh));
    int worst(Uint8List p, Uint8List q) => [for (var i = 0; i < p.length; i++) (p[i] - q[i]).abs()].reduce(math.max);
    expect(worst(a, b), lessThanOrEqualTo(1));
    expect(worst(scanLookFast(b, bw, bh, PhotoSurface.paper), scanLook(b, bw, bh, PhotoSurface.paper)), lessThanOrEqualTo(1));
  }, skip: skip);

  test('nothing to trace, a speck of a picture: no strokes, no crash', () {
    for (final (w, h) in [(1, 1), (3, 200), (64, 64), (900, 40)]) {
      final px = Uint8List(4 * w * h)..fillRange(0, 4 * w * h, 255);
      expect(traceWithNet(px, w, h, model).$1.strokes, isEmpty, reason: '$w x $h');
    }
  }, skip: skip);
}
