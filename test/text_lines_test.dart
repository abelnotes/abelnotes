import 'package:abelnotes/features/latex/text_lines.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter_test/flutter_test.dart';

/// A row of letters 10 high and 8 wide, a wider gap every 4, climbing by [slope].
List<StrokeData> _row(double x, double y, int n, {double slope = 0}) => [
      for (var i = 0; i < n; i++)
        () {
          final l = x + 10 * i + 12 * (i ~/ 4), t = y + slope * (l - x);
          return StrokeData(
              points: [StrokePoint(x: l, y: t), StrokePoint(x: l + 4, y: t + 10), StrokePoint(x: l + 8, y: t)]);
        }()
    ];

void main() {
  test('two lines, level or climbing, are told apart', () {
    for (final slope in [0.0, -0.1, 0.1]) {
      final lines = textLines([..._row(50, 100, 24, slope: slope), ..._row(60, 122, 24, slope: slope)]);
      expect([for (final l in lines) l.fold(0, (a, s) => a + s.strokes.length)], [24, 24], reason: 'slope $slope');
    }
  });

  test('a long line is cut between words, and no stroke is lost', () {
    final line = textLines(_row(50, 100, 24)).single;
    expect(line.length, greaterThan(1));
    expect(line.every((p) => p.strokes.length % 4 == 0), isTrue);
    expect(line.fold(0, (a, p) => a + p.strokes.length), 24);
  });

  test('spaced capitals stay one piece', () {
    final caps = [
      for (var i = 0; i < 24; i++)
        StrokeData(points: [StrokePoint(x: 50.0 + 13 * i, y: 100), StrokePoint(x: 58.0 + 13 * i, y: 110)])
    ];
    expect(textLines(caps).single.length, 1);
  });

  test('a dot goes with its line', () {
    final lines = textLines([
      ..._row(50, 100, 8),
      ..._row(50, 130, 8),
      const StrokeData(points: [StrokePoint(x: 90, y: 94), StrokePoint(x: 90.5, y: 94)]),
    ]);
    expect([for (final l in lines) l.fold(0, (a, s) => a + s.strokes.length)], [9, 8]);
  });

  test('pieces are read in order and lines kept apart', () async {
    var n = 0;
    final t = await readText([..._row(50, 100, 4), ..._row(50, 130, 4)], (_) async => (text: 'w${n++}', sure: n == 1 ? 1.0 : 0.5));
    expect(t?.text, 'w0\nw1');
    expect(t?.sure, 0.75);
  });
}
