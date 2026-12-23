// The recognised-line format.

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/search/ink_text.dart';

void main() {
  test('InkLine survives its JSON round trip', () {
    const l = InkLine('Laplace', 1, 2, 30, 12, [3, 6, 9]);
    final back = InkLine.decodeAll(InkLine.encodeAll([l])).single;
    expect(back.text, 'Laplace');
    expect(back.xs, [3, 6, 9]);
    expect(back.alt, isFalse);
    const plain = InkLine('Lapiace', 1, 2, 30, 12, [3], alt: true);
    expect(InkLine.decodeAll(InkLine.encodeAll([plain])).single.alt, isTrue);
    expect(InkLine.decodeAll('not json'), isEmpty);
  });
}
