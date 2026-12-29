// The ways a formula is put to the model, with a stand-in for the model.

import 'package:abelnotes/features/canvas/data/ink_recognizer/formula_reading.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter_test/flutter_test.dart';

StrokeData _s(List<(double, double)> p) => StrokeData(points: [for (final (x, y) in p) StrokePoint(x: x, y: y)]);

/// A letter as a box of ten by [h], its name kept in the width of the pen.
StrokeData _letter(String c, double x, double y, {double h = 14}) =>
    _s([(x, y), (x + 10, y + h), (x, y + h), (x + 10, y)]).copyWith(baseWidth: c.codeUnitAt(0).toDouble());
StrokeData _line(double x0, double y0, double x1, double y1) => _s([(x0, y0), (x1, y1)]).copyWith(baseWidth: 45);

/// Reads the names in the order they come. The letters standing in have the
/// default width and are read as [mark].
Reading? Function(Ink) _model(List<String> asked, {double sure = 0.5, String mark = 'N'}) => (ink) {
      final t = [for (final s in ink) s.baseWidth < 40 ? mark : String.fromCharCode(s.baseWidth.round())].join();
      asked.add(t);
      return (latex: t, least: sure, sum: -0.1 * ink.length, tokens: ink.length);
    };

void main() {
  // x = a/b + y, the bar drawn last.
  final fraction = [
    _letter('x', 0, 20), _letter('a', 40, 0), _letter('b', 40, 34), _letter('y', 80, 20), _line(36, 25, 56, 25), //
  ];

  test('a fraction is its bar and what stands above and below it', () {
    final f = fractions(fraction).single;
    expect(f.bar, 4);
    expect(f.above, [1]);
    expect(f.below, [2]);
  });

  test('writing past the end of the bar belongs to it, what stands at its level does not', () {
    final ink = [
      _letter('a', 0, 0), _letter('b', 14, 0), _letter('c', 28, 0), // the bar is short
      _line(0, 25, 24, 25), _letter('d', 6, 34), _letter('y', 48, 18), _letter('z', 62, 0),
    ];
    final f = fractions(ink).single;
    expect(f.above, [0, 1, 2]);
    expect(f.below, [4]);
  });

  test('an equals sign and a minus are no fractions', () {
    expect(fractions([_letter('x', 0, 0), _line(16, 5, 28, 5), _line(16, 11, 28, 11), _letter('y', 34, 0)]), isEmpty);
    expect(fractions([_letter('x', 0, 0), _line(16, 7, 28, 7), _letter('y', 34, 0)]), isEmpty);
  });

  test('a fraction is read on its own and put back in its place', () {
    final asked = <String>[];
    // Unsure as a whole, surer in pieces.
    final r = readFormula(fraction, (ink) {
      final q = _model(asked)(ink)!;
      if (ink.length == 5) return (latex: 'wrong', least: 0.2, sum: -9, tokens: 5);
      // The bar was drawn last, so its letter comes last too until put in place.
      return q.latex == 'xyN' ? (latex: q.latex, least: 0.2, sum: -9, tokens: 3) : q;
    });
    expect(r!.latex, r'x\frac{a}{b}y');
    expect(asked, containsAll(['a', 'b', 'xNy']));
  });

  test('a letter that is not read back gives way to the next, then to the whole', () {
    Reading? read(Ink ink, bool Function(Ink) lost) {
      final q = _model([], mark: ink.any((s) => s.baseWidth < 40 && s.points.length == 3) ? 'A' : 'N')(ink)!;
      if (ink.length == 5) return (latex: 'whole', least: 0.2, sum: -9, tokens: 5);
      return lost(ink) ? (latex: 'x0y', least: 0.5, sum: -0.1, tokens: 3) : q;
    }

    bool any(Ink ink) => ink.any((s) => s.baseWidth < 40);
    expect(readFormula(fraction, (i) => read(i, any))!.latex, 'whole');
  });

  test('an index added later is read where it stands', () {
    final late = [_letter('a', 0, 0), _letter('b', 40, 0), _letter('i', 14, 8, h: 6)];
    final r = readFormula(late, (ink) {
      final q = _model([])(ink)!;
      return (latex: q.latex, least: 0.5, sum: q.latex == 'aib' ? -0.1 : -3, tokens: 3);
    });
    expect(r!.latex, 'aib');
  });

  test('a sure reading is not read again', () {
    final asked = <String>[];
    readFormula(fraction, _model(asked, sure: 0.9));
    expect(asked, hasLength(1));
  });

  test('the line that leads to a formula from the row above is not part of it', () {
    final ink = [_line(5, -60, 5, -8), _line(0, 5, 12, 5), _line(0, 11, 12, 11), _letter('y', 20, 0)];
    expect(withoutPointers(ink), ink.sublist(1));
    // An absolute value, a bracket: as tall as what they hold.
    final bars = [_line(0, 0, 0, 24), _letter('y', 5, 5), _line(20, 0, 20, 24)];
    expect(withoutPointers(bars), bars);
  });
}
