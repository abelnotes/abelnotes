import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

void main() {
  final page = PageData(
    pageId: 'p',
    pageNumber: 3,
    width: 400,
    height: 600,
    assetReferences: const ['a.pdf'],
    layers: RenderingLayers(content: [
      for (var i = 0; i < 5; i++) ...[
        ContentElement.stroke(
            id: 's$i',
            zIndex: i,
            data: StrokeData(points: [
              for (var j = 0; j < 30; j++) StrokePoint(x: j * 1.5, y: j * 2.0),
            ])),
        ContentElement.text(
            id: 't$i',
            zIndex: i,
            data: TextData(x: 1, y: 2, width: 3, height: 4, content: 'word $i')),
      ],
    ]),
  );

  for (final (form, bytes) in [
    ('json', compactPageBytes(page)),
    ('binary', binaryPageBytes(page)!),
  ]) {
    test('$form: everything but the strokes, and the page as before with them', () {
      final whole = decodePageBytes(bytes);
      expect(whole.layers.content.whereType<StrokeElement>().length, 5);
      final bare = decodePageBytes(Uint8List.fromList(bytes), ink: false);
      expect(bare.layers.content, whole.layers.content.where((e) => e is! StrokeElement));
      expect(bare.copyWith(layers: whole.layers), whole);
    });
  }
}
