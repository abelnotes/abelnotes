// The document keeps the page's layout: lines, indents, things side by side.

import 'package:abelnotes/features/latex/latex_document.dart';
import 'package:abelnotes/features/latex/page_layout.dart';
import 'package:abelnotes/features/latex/page_reader.dart';
import 'package:abelnotes/features/latex/placed.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

TextBlock _t(String s, double x, double y, {double w = 100, double h = 20}) =>
    TextBlock(Rect.fromLTWH(x, y, w, h), s, ids: {s});
FormulaBlock _f(String s, double x, double y, {double w = 100, double h = 20}) =>
    FormulaBlock(Rect.fromLTWH(x, y, w, h), s, ids: {s});

List<String> _names(List<PageBlock> v) => [for (final b in v) b.ids.single];
String _tex(List<PageBlock> blocks) => latexDocument([(blocks: blocks, pictures: const {}, width: 600)], title: '');

void main() {
  test('written lines stay lines, each as far in as it was', () {
    final tex = _tex([_t('one', 30, 0), _t('two', 57, 25), _f('x', 160, 25, w: 20)]);
    expect(tex, contains('\none\\\\\n\\hspace*{0.05\\linewidth}two \$x\$\n'));
  });

  test('a formula stands where it was written, a numbered one by itself', () {
    expect(_tex([_t('a', 0, 0), _f('y=1', 450, 60)]), contains(r'\placeat{0.75}{$\displaystyle y=1$}'));
    expect(_tex([_f(r'y \tag{1}', 0, 0)]), contains('\\[\ny \\tag{1}\n\\]'));
    expect(_tex([_f('y % why', 0, 0)]), contains('y % why\n\$}'));
  });

  test('a stack beside another stays beside it, what is under them does not', () {
    final bands = pageBands([
      _t('circuit', 0, 0, h: 200), _f('f1', 300, 40), _f('f2', 320, 120), _t('under', 0, 230), //
    ], 600);
    expect(bands, hasLength(2));
    expect(_names(bands[0].left), ['circuit']);
    expect(_names(bands[0].right), ['f1', 'f2']);
    expect(_names(bands[1].left), ['under']);
    expect(bands[0].at, 200);
  });

  test('what was added later under the left stack joins it', () {
    final bands = pageBands([_f('v', 0, 0), _f('long', 200, 0, w: 300, h: 60), _f('r', 0, 24)], 600);
    expect(_names(bands.single.left), ['v', 'r']);
    expect(_names(bands.single.right), ['long']);
  });

  test('words and the formula that ends them are one line, far apart they are two things', () {
    expect(pageBands([_t('so', 0, 0), _f('x', 110, 0)], 600).single.right, isEmpty);
    expect(_names(pageBands([_t('so', 0, 0), _f('x', 300, 0)], 600).single.right), ['x']);
  });

  test('stacks as tall as the page follow each other', () {
    expect(pageBands([_t('a', 0, 0, h: 500), _t('b', 300, 0, h: 500)], 600).single.right, isEmpty);
  });

  testWidgets('a piece too wide for its place is moved back', (t) async {
    Future<double> left(double at, double w) async {
      await t.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 400, child: Placed(at: at, child: SizedBox(key: const Key('p'), width: w, height: 10))),
        ),
      ));
      expect(t.getSize(find.byType(Placed)), const Size(400, 10));
      return t.getTopLeft(find.byKey(const Key('p'))).dx;
    }

    expect(await left(0.5, 100), 200);
    expect(await left(0.9, 100), 300);
    expect(await left(0.9, 900), 0);
  });
}
