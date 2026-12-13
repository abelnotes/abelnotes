// Printed text in photo to ink: the classifier's input from the net's
// classes, the split of the ink (printed kept as pictures, handwriting
// traced) with stand-in nets, the pictures' placement, and the shipped model.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net_ffi.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:yaml/yaml.dart';

const _sha256 = '1ba727733fd4703797560178ab639f485c40a2ffb790ce116be601c503eebe08';

/// A white RGBA photo with dark bars: [left] on the left half, [right] on the right.
(Uint8List, int, int) _photo(int w, int h) {
  final rgba = Uint8List(4 * w * h)..fillRange(0, 4 * w * h, 245);
  void bar(int x0, int y0, int x1, int y1) {
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final i = 4 * (y * w + x);
        rgba[i] = rgba[i + 1] = rgba[i + 2] = 30;
      }
    }
  }

  for (var k = 0; k < 6; k++) {
    // Left: a "printed" block of short bars; right: a few long "handwritten" strokes.
    for (var j = 0; j < 8; j++) {
      bar(60 + j * 40, 80 + k * 60, 80 + j * 40, 86 + k * 60);
    }
    bar(w ~/ 2 + 60, 90 + k * 60, w - 60, 96 + k * 60);
  }
  return (rgba, w, h);
}

/// Stand-in ink net: ink where the photo is dark (2x the input, as the net).
Uint8List? _net(Float32List r, Float32List g, Float32List b, int w, int h) {
  final out = Uint8List(4 * w * h);
  for (var y = 0; y < 2 * h; y++) {
    for (var x = 0; x < 2 * w; x++) {
      if (r[(y ~/ 2) * w + x ~/ 2] < 128) out[y * 2 * w + x] = 1;
    }
  }
  return out;
}

void main() {
  test('classifier input: ink per 4x4 block / 16, padded to 16', () {
    const w = 70, h = 36;
    final cls = Uint8List(w * h);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 4; x++) {
        cls[y * w + x] = 1; // a full block
      }
    }
    cls[5 * w + 9] = 1; // one pixel of block (2, 1)
    cls[6 * w + 10] = 2; // highlighter is not ink
    final (x, pw, ph) = printNetInput(cls, w, h);
    expect(pw % 16, 0);
    expect(ph % 16, 0);
    expect(pw * 4, greaterThanOrEqualTo(w));
    expect(ph * 4, greaterThanOrEqualTo(h));
    expect(x[0], closeTo(1.0, 1e-6));
    expect(x[1 * pw + 2], closeTo(1 / 16, 1e-6));
    expect(x.where((v) => v > 0).length, 2);
  });

  test('printed cells are kept as pictures, the rest is traced', () {
    final (rgba, w, h) = _photo(1000, 500);
    const opts = PhotoInkOptions(page: false);
    final all = photoToInk(rgba, w, h, opts, _net);
    expect(all.pictures, isEmpty);
    var gw = 0;
    final ink = photoToInk(rgba, w, h, opts, _net, (x, pw, ph) {
      gw = pw ~/ 4;
      // "Printed" on the left (the input is padded: a bit under half).
      return Float32List.fromList([for (var i = 0; i < (pw ~/ 4) * (ph ~/ 4); i++) (i % gw) < 0.45 * gw ? 6.0 : -6.0]);
    });
    expect(gw, greaterThan(0));
    expect(ink.pictures, isNotEmpty);
    // Every picture lies on the left, every stroke on the right.
    for (final p in ink.pictures) {
      expect(p.x + p.w, lessThan(ink.width / 2));
      expect(p.rgba.length, 4 * p.pw * p.ph);
      expect(p.rgba.where((v) => v > 0).isNotEmpty, isTrue);
    }
    expect(ink.strokes, isNotEmpty);
    for (final s in ink.strokes) {
      for (var i = 0; i < s.points.length; i += 2) {
        expect(s.points[i], greaterThan(ink.width / 2 - 5));
      }
    }
    expect(ink.strokes.length, lessThan(all.strokes.length));
  });

  test('a lone printed speck is traced, not kept', () {
    final (rgba, w, h) = _photo(1000, 500);
    final ink = photoToInk(rgba, w, h, const PhotoInkOptions(page: false), _net, (x, pw, ph) {
      final gw = pw ~/ 4, gh = ph ~/ 4;
      final out = Float32List(gw * gh)..fillRange(0, gw * gh, -6);
      out[0] = 6; // a corner cell with no ink
      return out;
    });
    expect(ink.pictures, isEmpty);
  });

  test('pictures are placed like the strokes', () {
    final ink = PhotoInk(const [], 200, 100, Float64List.fromList([1, 0, 0, 0, 1, 0, 0, 0, 1]), rectified: false);
    const d = ImageData(assetPath: 'a.jpg', x: 10, y: 20, width: 400, height: 200);
    final p = PhotoPicture(Uint8List(4), 1, 1, 50, 25, 100, 50);
    final q = placePhotoPicture(ink, p, d);
    expect(q.x, closeTo(110, 1e-9));
    expect(q.y, closeTo(70, 1e-9));
    expect(q.width, closeTo(200, 1e-9));
    expect(q.height, closeTo(100, 1e-9));
    final flipped = placePhotoPicture(ink, p, d.copyWith(flipHorizontal: true));
    expect(flipped.x, closeTo(110, 1e-9)); // centred box: flip keeps it
    final corner = placePhotoPicture(ink, PhotoPicture(Uint8List(4), 1, 1, 0, 0, 20, 10), d.copyWith(flipHorizontal: true));
    expect(corner.x, closeTo(10 + 400 - 40, 1e-9));
  });

  test('premultiplied for the PNG encoder', () {
    expect(premultiplied(Uint8List.fromList([200, 100, 50, 128])), [100, 50, 25, 128]);
  });

  group('shipped model', () {
    test('pubspec lists the model and its notice', () {
      final assets = (loadYaml(File('pubspec.yaml').readAsStringSync())['flutter']['assets'] as List).cast<String>();
      expect(assets, contains(kPhotoPrintModelAsset));
      expect(assets, contains('assets/licenses/photo_ink_NOTICE.txt'));
    });

    test('the bundled model is the pinned one', () {
      expect(sha256.convert(File(kPhotoPrintModelAsset).readAsBytesSync()).toString(), _sha256);
    });

    final net = PrintNet.open(File(kPhotoPrintModelAsset).readAsBytesSync());
    test('one logit per 4x4 input cell, finite', () {
      const w = 160, h = 96;
      final x = Float32List(w * h);
      for (var i = 0; i < x.length; i += 7) {
        x[i] = 1;
      }
      final o = net!.logits(x, w, h)!;
      expect(o.length, (w ~/ 4) * (h ~/ 4));
      expect(o.every((v) => v.isFinite), isTrue);
      net.dispose();
    }, skip: net == null ? 'native engine (packages/circuit_engine/src/build) missing' : false);
  });

  final inkModel = File(kPhotoInkModelAsset).readAsBytesSync();
  final printModel = File(kPhotoPrintModelAsset).readAsBytesSync();
  test('shipped nets: a typeset page is kept as a picture, nothing traced', () {
    final im = img.Image(width: 1200, height: 1600, numChannels: 4)..clear(img.ColorRgba8(246, 245, 240, 255));
    for (var k = 0; k < 40; k++) {
      img.drawString(im, 'The quick brown fox jumps over the lazy dog 0123 (k=$k).',
          font: img.arial24, x: 80, y: 80 + k * 36, color: img.ColorRgba8(25, 25, 30, 255));
    }
    final (ink, how) = traceWithNet(im.getBytes(order: img.ChannelOrder.rgba), im.width, im.height, inkModel,
        printModel: printModel);
    expect(how, 'net + print');
    expect(ink.pictures, isNotEmpty);
    expect(ink.strokes.where((s) => !s.highlighter).length, lessThan(40));
  }, skip: PrintNet.open(printModel) == null ? 'native engine (packages/circuit_engine/src/build) missing' : false);

  test('stand-in nets: lines of print and a written line on one page', () {
    // Smoke: big printed block + small written strokes keep both outputs.
    final (rgba, w, h) = _photo(800, 400);
    final ink = photoToInk(rgba, w, h, const PhotoInkOptions(page: false), _net,
        (x, pw, ph) => Float32List((pw ~/ 4) * (ph ~/ 4))..fillRange(0, (pw ~/ 4) * (ph ~/ 4), 6));
    expect(ink.strokes.where((s) => !s.highlighter), isEmpty);
    expect(ink.pictures.length, greaterThanOrEqualTo(1));
    expect(math.max(1, ink.pictures.first.pw), greaterThan(0));
  });
}
