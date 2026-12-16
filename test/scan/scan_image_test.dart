// Sheet finding, polarity, straightening, the scan look and live frames,
// on synthetic scenes (scan_fixtures.dart).
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart';
import 'package:abelnotes/features/scan/data/scan_frame.dart';
import 'package:abelnotes/features/scan/data/scan_process.dart';
import 'package:abelnotes/features/scan/data/scan_tracker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'scan_fixtures.dart';

void main() {
  test('paper on a desk: paper, and its corners found at still and live sizes', () {
    final (im, q) = paperOnDesk();
    final rgba = rgbaOf(im);
    expect(photoSurface(rgba, im.width, im.height), PhotoSurface.paper);
    final still = findSheet(rgba, im.width, im.height)!;
    expect(cornerError(still, q), lessThan(0.01 * 2000));
    final live = findSheet(rgba, im.width, im.height, side: 256)!;
    expect(cornerError(live, q), lessThan(0.02 * 2000));
  });

  test('a board on a wall: board, and the board found as the sheet', () {
    final (im, q) = boardOnWall();
    final rgba = rgbaOf(im);
    expect(photoSurface(rgba, im.width, im.height), PhotoSurface.board);
    final found = findSheet(rgba, im.width, im.height)!;
    expect(cornerError(found, q), lessThan(0.015 * 2000));
  });

  test('live: a small board off the middle of the view is still found', () {
    // 256 x 144 frame, board in the left half on a light wall.
    final q = <(double, double)>[(20, 30), (120, 24), (124, 104), (18, 100)];
    final im = scene(256, 144, q, [38, 72, 55], [214, 208, 192]);
    draw(im, words(30, 50, 8, 10), 1.5, [228, 230, 222]);
    draw(im, words(30, 75, 8, 10), 1.5, [228, 230, 222]);
    final look = lookAtFrame(rgbaOf(im), 256, 144);
    expect(look.surface, PhotoSurface.board);
    expect(look.quad, isNotNull);
    expect(cornerError(look.quad!, q), lessThan(6));
  });

  test('a sheet filling the frame gives no quad', () {
    final im = scene(800, 1000, [(-5, -5), (805, -5), (805, 1005), (-5, 1005)], [240, 240, 235], [0, 0, 0]);
    draw(im, words(100, 300, 40, 10), 4, [20, 20, 30]);
    expect(findSheet(rgbaOf(im), 800, 1000), isNull);
  });

  test('straightening maps the corners to the corners and keeps the proportions', () {
    // A 400 x 600 sheet, red marks at its corners, straight on a desk.
    final im = scene(800, 900, [(200, 150), (600, 150), (600, 750), (200, 750)], [240, 240, 240], [40, 40, 40]);
    for (final (x, y) in [(205, 155), (594, 155), (594, 744), (205, 744)]) {
      img.fillRect(im, x1: x - 0, y1: y - 0, x2: x + 4, y2: y + 4, color: img.ColorUint8.rgb(220, 20, 20));
    }
    final (out, w, h) = straightenRgba(rgbaOf(im), 800, 900, [(200, 150), (600, 150), (600, 750), (200, 750)]);
    expect(w / h, closeTo(400 / 600, 0.01));
    int red(int x, int y) => out[4 * (y * w + x)];
    int green(int x, int y) => out[4 * (y * w + x) + 1];
    for (final (x, y) in [(7, 7), (w - 4, 7), (w - 4, h - 4), (7, h - 4)]) {
      expect(red(x, y), greaterThan(150), reason: 'corner $x,$y');
      expect(green(x, y), lessThan(100));
    }
    expect(green(w ~/ 2, h ~/ 2), greaterThan(200));
    final (_, w2, h2) = straightenRgba(rgbaOf(im), 800, 900, [(200, 150), (600, 150), (600, 750), (200, 750)], maxSide: 300);
    expect(h2, 300);
    expect(w2, 200);
  });

  test('the scan look whitens shaded paper and keeps the ink dark', () {
    final im = scene(600, 800, [(-1, -1), (601, -1), (601, 801), (-1, 801)], [200, 196, 185], [0, 0, 0], falloff: 0.4);
    draw(im, words(60, 300, 40, 10), 4, [20, 30, 120]);
    final out = scanLook(rgbaOf(im), 600, 800, PhotoSurface.paper);
    // Bright side and shaded side of the empty paper both near white.
    expect(out[4 * (700 * 600 + 20)], greaterThan(235));
    expect(out[4 * (700 * 600 + 580)], greaterThan(235));
    // Blue ink stays blue and dark.
    var darkest = 255, at = 0;
    for (var i = 0; i < 600 * 800; i++) {
      if (out[4 * i] < darkest) (darkest, at) = (out[4 * i], i);
    }
    expect(darkest, lessThan(80));
    expect(out[4 * at + 2], greaterThan(out[4 * at]));
  });

  test('a board becomes paper: board white, white chalk dark, yellow chalk warm', () {
    final (im, q) = boardOnWall();
    final rgba = rgbaOf(im);
    final (warped, w, h) = straightenRgba(rgba, im.width, im.height, q, maxSide: 1200);
    final out = scanLook(warped, w, h, PhotoSurface.board);
    // Empty board: white.
    final e = 4 * ((h * 0.9).round() * w + (w * 0.9).round());
    expect(out[e], greaterThan(230));
    // White chalk: dark grey. Yellow chalk: red and green above blue.
    var dark = 0, warm = 0;
    for (var i = 0; i < w * h; i++) {
      final r = out[4 * i], g = out[4 * i + 1], b = out[4 * i + 2];
      if (r < 110 && (r - b).abs() < 30) dark++;
      if (r > b + 60 && g > b + 40 && b < 120) warm++;
    }
    expect(dark, greaterThan(2000));
    expect(warm, greaterThan(300));
  });

  test('chalk on a board is traced as ink: black for white chalk, orange for yellow', () {
    final (im, _) = boardOnWall();
    final ink = photoToInk(rgbaOf(im), im.width, im.height);
    expect(ink.surface, PhotoSurface.board);
    expect(ink.rectified, isTrue);
    expect(ink.strokes.length, greaterThan(40));
    final colours = penColors(ink.strokes, board: true).toSet();
    expect(colours, containsAll([kPhotoBlack, kPhotoOrange]));
  });

  test('chalk classes by hue', () {
    expect(chalkClass(0xFF808080), kPhotoBlack);
    expect(chalkClass(0xFF807A10), kPhotoOrange);
    expect(chalkClass(0xFF801040), kPhotoRed);
    expect(chalkClass(0xFF204080), kPhotoBlue);
    expect(chalkClass(0xFF208040), kPhotoGreen);
    // A scanned board's yellow chalk is orange on paper too; red pen stays red.
    expect(inkClass(0xFF807514), kPhotoOrange);
    expect(inkClass(0xFFB81F24), kPhotoRed);
  });

  group('live frames', () {
    test('a YUV frame in sensor orientation comes out upright and small', () {
      // Sensor frame 640 x 480 (landscape); a bright band at its left edge is
      // the top once turned 90 degrees clockwise.
      const w = 640, h = 480;
      final y = Uint8List(w * h);
      for (var r = 0; r < h; r++) {
        for (var c = 0; c < w; c++) {
          y[r * w + c] = c < 64 ? 230 : 40;
        }
      }
      final u = Uint8List(w * h ~/ 4)..fillRange(0, w * h ~/ 4, 128);
      final v = Uint8List(w * h ~/ 4)..fillRange(0, w * h ~/ 4, 128);
      final f = FramePlanes(FrameFormat.yuv420, w, h, [y, u, v], [w, w ~/ 2, w ~/ 2], [1, 1, 1], rotation: 90);
      final (rgba, ow, oh) = smallRgba(f, 256);
      expect((ow, oh), (192, 256));
      expect(rgba[4 * (5 * ow + 96)], greaterThan(200)); // top row bright
      expect(rgba[4 * (200 * ow + 96)], lessThan(60));
    });

    test('a quarter turn of RGBA', () {
      final src = Uint8List.fromList([1, 0, 0, 255, 2, 0, 0, 255, 3, 0, 0, 255, 4, 0, 0, 255, 5, 0, 0, 255, 6, 0, 0, 255]);
      // 3 x 2:  1 2 3 / 4 5 6  ->  2 x 3: 4 1 / 5 2 / 6 3
      final (out, w, h) = rotateRgba(src, 3, 2, 1);
      expect((w, h), (2, 3));
      expect([for (var i = 0; i < 6; i++) out[4 * i]], [4, 1, 5, 2, 6, 3]);
    });

    test('a frame of paper on a desk is looked at: sheet, sharpness and light', () {
      final (im, q) = paperOnDesk();
      final small = img.copyResize(im, width: 192, height: 256, interpolation: img.Interpolation.average);
      final look = lookAtFrame(rgbaOf(small), 192, 256);
      expect(look.surface, PhotoSurface.paper);
      expect(look.quad, isNotNull);
      final scaled = [for (final (x, y) in look.quad!) (x * 1200 / 192, y * 1600 / 256)];
      expect(cornerError(scaled, q), lessThan(0.025 * 2000));
      expect(look.light, greaterThan(0.6));
      expect(look.sharpness, greaterThan(0));
    });
  });

  group('tracker', () {
    SheetLook at(double dx, {double sharp = 100, double light = 0.8, double glare = 0}) =>
        SheetLook([(20 + dx, 20), (180 + dx, 20), (180 + dx, 240), (20 + dx, 240)], PhotoSurface.paper, sharp, light, glare,
            200, 260);

    test('a still sheet counts down and fires once held long enough', () {
      final t = ScanTracker();
      var fired = false;
      for (var ms = 0; ms <= 1000 && !fired; ms += 100) {
        fired = t.update(at(0), Duration(milliseconds: ms));
      }
      expect(fired, isTrue);
      expect(t.hint, ScanHint.ready);
    });

    test('moving or blurred: hold still, no countdown', () {
      final t = ScanTracker();
      for (var i = 0; i < 12; i++) {
        t.update(at(i * 8.0), Duration(milliseconds: i * 100));
      }
      expect(t.hint, ScanHint.holdStill);
      expect(t.progress, 0);
      final b = ScanTracker();
      b.update(at(0), Duration.zero);
      expect(b.update(at(0, sharp: 10), const Duration(milliseconds: 100)), isFalse);
      expect(b.hint, ScanHint.holdStill);
    });

    test('auto off never fires; dark and glare hints', () {
      final t = ScanTracker();
      for (var ms = 0; ms <= 2000; ms += 100) {
        expect(t.update(at(0), Duration(milliseconds: ms), auto: false), isFalse);
      }
      t.update(at(0, light: 0.1), const Duration(milliseconds: 2100), auto: false);
      expect(t.hint, ScanHint.tooDark);
      t.update(at(0, glare: 0.2), const Duration(milliseconds: 2200), auto: false);
      expect(t.hint, ScanHint.glare);
    });

    test('a lost sheet is kept for two frames, then dropped', () {
      final t = ScanTracker();
      t.update(at(0), Duration.zero);
      final none = SheetLook(null, PhotoSurface.paper, 100, 0.8, 0, 200, 260);
      t.update(none, const Duration(milliseconds: 100));
      t.update(none, const Duration(milliseconds: 200));
      expect(t.quad, isNotNull);
      t.update(none, const Duration(milliseconds: 300));
      expect(t.quad, isNull);
      expect(t.hint, ScanHint.searching);
    });
  });

  test('a still is analysed and rendered in both looks, turned', () async {
    final (im, q) = paperOnDesk(w: 600, h: 800);
    final s = analyseStill((rgbaOf(im), 600, 800, null));
    expect(s.surface, PhotoSurface.paper);
    expect(s.quad, isNotNull);
    final (a, aw, ah) = await renderScan(ScanRender(s, s.quad!, ScanLook.scan, 0));
    final (b, bw, bh) = await renderScan(ScanRender(s, s.quad!, ScanLook.original, 1));
    expect((bw, bh), (ah, aw));
    expect(a.length, aw * ah * 4);
    expect(b.length, a.length);
    expect(q, isNotEmpty);
  });

  test('a big still: the review works on a small copy, the stored scan keeps its pixels', () async {
    final (im, _) = paperOnDesk(w: 2400, h: 3200);
    final s = analyseStill((rgbaOf(im), 2400, 3200, null));
    final small = s.small!;
    expect((s.width, s.height, small.width, small.height), (2400, 3200, 1200, 1600));
    final (_, pw, ph) = await renderScan(ScanRender(small, s.onSmall(s.quad!), ScanLook.original, 0));
    final (_, w, h) = await renderScan(ScanRender(s, s.quad!, ScanLook.original, 0));
    expect(w, closeTo(2 * pw, 2));
    expect(h, closeTo(2 * ph, 2));
  });
}
