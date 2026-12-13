// The photo-to-ink net that ships: listed by name with its notice, pinned by
// hash, and it runs on the engine with the input / output the trace expects.
import 'dart:io';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net_ffi.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

const _sha256 = '5c153492efa0a066b82f74bd807b4069a612b7777f0dd3943b0e45c343718e8a';

void main() {
  test('pubspec lists the model and its notice', () {
    final assets = (loadYaml(File('pubspec.yaml').readAsStringSync())['flutter']['assets'] as List).cast<String>();
    expect(assets, contains(kPhotoInkModelAsset));
    expect(assets, contains('assets/licenses/photo_ink_NOTICE.txt'));
  });

  test('the bundled model is the pinned one', () {
    expect(sha256.convert(File(kPhotoInkModelAsset).readAsBytesSync()).toString(), _sha256);
  });

  final net = InkNet.open(File(kPhotoInkModelAsset).readAsBytesSync());
  test('classes for every pixel at twice the input size, paper on a blank sheet', () {
    const w = 300, h = 200;
    final white = Float32List(w * h)..fillRange(0, w * h, 245);
    final cls = net!.classes(white, white, white, w, h)!;
    expect(cls.length, 4 * w * h);
    expect(cls.where((c) => c != 0).length, lessThan(0.001 * cls.length));
  }, skip: net == null ? 'native engine (packages/circuit_engine/src/build) missing' : false);
}
