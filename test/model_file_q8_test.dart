// q8 storage (ml/quantize.py): int8 values times one scale per channel.
import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/ink_recognizer/model_file.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _file(List<Map<String, Object>> tensors, List<int> payload) {
  var json = utf8.encode(jsonEncode({'kind': 'weights', 'tensors': tensors}));
  json = Uint8List.fromList([...json, ...List.filled((16 - (12 + json.length) % 16) % 16, 32)]);
  final head = ByteData(12)
    ..setUint8(0, 0x41)
    ..setUint8(1, 0x42)
    ..setUint8(2, 0x4c)
    ..setUint8(3, 0x4d)
    ..setUint32(4, 1, Endian.little)
    ..setUint32(8, json.length, Endian.little);
  return Uint8List.fromList([...head.buffer.asUint8List(), ...json, ...payload]);
}

List<int> _q8(List<double> scales, List<int> q) {
  final s = ByteData(scales.length * 4);
  for (var i = 0; i < scales.length; i++) {
    s.setFloat32(i * 4, scales[i], Endian.little);
  }
  return [...s.buffer.asUint8List(), ...Int8List.fromList(q).buffer.asUint8List()];
}

void main() {
  test('widens q8 along the first and the last axis', () {
    final a = _q8([0.5, 2], [1, -2, 3, 127, -127, 0]);
    final b = _q8([1, 10, 100], [1, 2, 3, -1, -2, -3]);
    final file = ModelFile.parse(_file([
      {'name': 'a', 'dtype': 'q8', 'axis': 0, 'shape': [2, 3], 'offset': 0, 'bytes': a.length},
      {'name': 'b', 'dtype': 'q8', 'axis': 1, 'shape': [2, 3], 'offset': 16, 'bytes': b.length},
    ], [...a, ...List.filled(16 - a.length, 0), ...b]));
    expect(file['a'].floats, [0.5, -1, 1.5, 254, -254, 0]);
    expect(file['b'].floats, [1, 20, 300, -1, -20, -300]);
  });

  test('rejects a q8 tensor whose size does not match its shape', () {
    final a = _q8([1], [1, 2]);
    expect(
        () => ModelFile.parse(_file([
              {'name': 'a', 'dtype': 'q8', 'axis': 0, 'shape': [1, 3], 'offset': 0, 'bytes': a.length},
            ], a)),
        throwsA(isA<ModelFileException>()));
  });
}
