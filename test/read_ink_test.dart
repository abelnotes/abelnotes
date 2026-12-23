// Lassoed handwriting as text and formulas, with readers that say what they got.

import 'package:abelnotes/features/latex/page_groups.dart';
import 'package:abelnotes/features/latex/read_ink.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter_test/flutter_test.dart';

(String, StrokeData) _at(String id, double x, double y, {double w = 60}) =>
    (id, StrokeData(points: [StrokePoint(x: x, y: y), StrokePoint(x: x + w, y: y + 20)]));

const _kinds = {
  't': [0.9, 0.05, 0.0, 0.0, 0.05],
  'f': [0.1, 0.9, 0.0, 0.0, 0.0],
  'u': [0.4, 0.5, 0.0, 0.1, 0.0], // unsure: words, since text was asked for
  'd': [0.0, 0.1, 0.0, 0.9, 0.0],
};

void main() {
  Future<List<ReadInkText>> read(List<(String, StrokeData)> ink) async => [
        for (final p in await readInk(
          ink,
          group: (s) async => [
            for (var i = 0; i < s.length; i++)
              (
                ids: [i],
                probs: _kinds[ink[i].$1[0]]!,
                kind: BlockKind.values[_kinds[ink[i].$1[0]]!.indexOf(_kinds[ink[i].$1[0]]!.reduce((a, b) => a > b ? a : b))]
              )
          ],
          text: (l) async => (text: 'w${l.y0.round()}', sure: 1.0),
          formula: (s) async => (latex: 'x', confidence: 0.9),
        ))
          (p.ids.toList()..sort(), p.text ?? '\$${p.latex}'),
      ];

  test('lines of a paragraph are one part, a gap starts another', () async {
    expect(await read([_at('t1', 0, 0), _at('t2', 0, 30), _at('t3', 0, 200)]), [
      (['t1', 't2'], 'w0\nw30'),
      (['t3'], 'w200'),
    ].map((e) => isA<ReadInkText>().having((r) => r.$1, 'ids', e.$1).having((r) => r.$2, 'says', e.$2)));
  });

  test('a formula is its own part, a drawing stays ink', () async {
    final got = await read([_at('t1', 0, 0), _at('f1', 0, 60), _at('u1', 0, 120), _at('d1', 0, 300)]);
    expect([for (final g in got) g.$2], ['w0', r'$x', 'w120']);
    expect([for (final g in got) ...g.$1], isNot(contains('d1')));
  });

  test('text beside a formula keeps its place', () async {
    final got = await read([_at('t1', 0, 0), _at('f1', 200, 0), _at('t2', 0, 30)]);
    expect([for (final g in got) g.$2], ['w0', r'$x', 'w30']);
  });

  test('ink taken for a drawing is still read when nothing else is', () async {
    expect((await read([_at('d1', 0, 0)])).single.$2, 'w0');
  });
}

typedef ReadInkText = (List<String> ids, String says);
