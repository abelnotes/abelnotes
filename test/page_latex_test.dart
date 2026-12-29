import 'package:abelnotes/features/latex/latex_document.dart';
import 'package:abelnotes/features/latex/page_groups.dart';
import 'package:abelnotes/features/latex/page_reader.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';

var _n = 0;
ContentElement _line(double x0, double y0, double x1, double y1) => ContentElement.stroke(
    id: 's${_n++}', zIndex: 0, data: StrokeData(points: [StrokePoint(x: x0, y: y0), StrokePoint(x: x1, y: y1)]));

PageData _page(List<ContentElement> content) =>
    PageData(pageId: 'p', pageNumber: 1, width: 595, height: 842, layers: RenderingLayers(content: content));

/// All the ink as one block.
PageReaders _readers(List<double> probs, {double confidence = 0.9, List<int>? sizes}) => PageReaders(
      group: (s) async => [
        (
          ids: [for (var i = 0; i < s.length; i++) i],
          kind: BlockKind.values[probs.indexOf(probs.reduce((a, b) => a > b ? a : b))],
          probs: probs
        )
      ],
      circuit: (_, __) async => null,
      formula: (s) async {
        sizes?.add(s.length);
        return (latex: r'\frac{a}{b}', confidence: confidence);
      },
      text: (_) async => (text: 'hello', sure: 1.0),
    );

const _formula = [0.02, 0.94, 0.02, 0.01, 0.01];
const _drawing = [0.02, 0.02, 0.02, 0.93, 0.01];
const _mark = [0.02, 0.02, 0.02, 0.01, 0.93];

void main() {
  test('an unsure formula is kept and marked; ink nothing reads becomes a picture', () async {
    final ink = [_line(110, 100, 118, 112), _line(122, 100, 130, 112)];
    final unsure = await readPage(_page(ink), _readers(_formula, confidence: 0.3));
    expect((unsure.single as FormulaBlock).unsure, isTrue);
    final drawing = await readPage(_page(ink), _readers(_drawing));
    expect((drawing.single as PictureBlock).ids, hasLength(2));
  });

  test('no ink is lost: every stroke is read or pictured when nothing can load', () async {
    final ink = [for (var i = 0; i < 9; i++) _line(60.0 * i + 5, 90.0 * i + 5, 60.0 * i + 15, 90.0 * i + 20)];
    for (final kind in [_formula, _drawing, _mark]) {
      final none = PageReaders(
          group: _readers(kind).group,
          circuit: (_, __) async => null,
          formula: (_) async => null,
          text: (_) async => null);
      final blocks = await readPage(_page(ink), none);
      expect({for (final b in blocks.cast<PictureBlock>()) ...b.ids}, {for (final e in ink) e.id});
    }
  });

  test('a straightened line is read with the ink around it, a filled shape is a picture', () async {
    ContentElement shape(String id, String type, {int? fill}) => ContentElement.shape(
        id: id, zIndex: 0, data: ShapeData(shapeType: type, x1: 105, y1: 115, x2: 135, y2: 115.5, fillColor: fill));
    final sizes = <int>[];
    final ink = [_line(110, 100, 118, 112), _line(112, 118, 120, 130)];
    final read = await readPage(_page([...ink, shape('bar', 'line')]), _readers(_formula, sizes: sizes));
    expect((read.single as FormulaBlock).ids, contains('bar'));
    expect(sizes, [3]);
    final filled = await readPage(_page([...ink, shape('box', 'rectangle', fill: 0xFFFF0000)]), _readers(_formula));
    expect(filled.whereType<PictureBlock>().single.ids, {'box'});
  });

  test('a page over an imported sheet stays whole', () async {
    final blocks = await readPage(
        _page([
          const ContentElement.image(
              id: 'pdf', zIndex: 0, data: ImageData(x: 0, y: 0, width: 595, height: 842, assetPath: 'a.png')),
          _line(10, 10, 20, 20),
        ]),
        _readers(_formula));
    expect((blocks.single as PictureBlock).ids, hasLength(2));
  });

  test('the document escapes text and puts a formula beside text inline', () {
    final tex = latexDocument([
      (
        blocks: const [
          TextBlock(Rect.fromLTRB(50, 100, 150, 120), '50% of R_1 & C'),
          FormulaBlock(Rect.fromLTRB(160, 100, 220, 120), 'x^2'),
          FormulaBlock(Rect.fromLTRB(50, 200, 220, 240), r'\int f', unsure: true),
        ],
        pictures: const {},
        width: 595,
      )
    ], title: 'A_b');
    expect(tex, contains(r'50\% of R\_1 \& C $x^2$'));
    expect(tex, contains('% Check this formula\n\\placeat{0.00}{\$\\displaystyle \\int f\$}'));
    // Without an author LaTeX warns.
    expect(tex, contains('\\title{A\\_b}\n\\author{}\n\\date{}'));
    expect(tex, contains(r'\end{document}'));
    expect(escapeLatex('kΦ ≥ 2'), r'k\ensuremath{\Phi} \ensuremath{\ge} 2');
  });

  test('two stacks side by side are read one after the other, lined-up rows across', () {
    TextBlock at(String s, double x, double y) => TextBlock(Rect.fromLTWH(x, y, 100, 20), s);
    final page = [
      at('title', 20, 0),
      at('a1', 20, 60), at('a2', 20, 110), at('a3', 20, 160), //
      at('b1', 300, 84), at('b2', 300, 135), at('b3', 300, 186), //
      TextBlock(const Rect.fromLTWH(20, 260, 380, 20), 'across'),
      at('x=1', 20, 300), at('y=2', 300, 300), at('x=3', 20, 340), at('y=4', 300, 340),
    ];
    expect([for (final b in readingOrder(page.reversed.toList())) (b as TextBlock).text],
        ['title', 'a1', 'a2', 'a3', 'b1', 'b2', 'b3', 'across', 'x=1', 'y=2', 'x=3', 'y=4']);
    // A document flows the same way.
    expect([for (final p in flow(page)) for (final row in p.lines) for (final b in row) (b as TextBlock).text],
        ['title', 'a1', 'a2', 'a3', 'b1', 'b2', 'b3', 'across', 'x=1', 'y=2', 'x=3', 'y=4']);
  });

  test('a sentence under the first of two columns is not torn from its next line', () {
    PageBlock b(String id, double x, double y, double w, double h) =>
        TextBlock(Rect.fromLTWH(x, y, w, h), id, ids: {id});
    final page = [
      b('hyp', 71, 265, 116, 32), b('f1', 257, 113, 172, 51), b('f2', 290, 164, 160, 81), //
      b('f3', 264, 322, 188, 38), b('f4', 267, 383, 146, 41), b('used', 36, 447, 191, 29), //
      b('to show', 51, 478, 206, 27), b('zero', 266, 477, 48, 26),
    ];
    const wrote = ['f1', 'f2', 'hyp', 'f3', 'f4', 'used', 'to show', 'zero'];
    final read = readingOrder(page, written: {for (final (i, w) in wrote.indexed) w: i});
    expect([for (final b in read) (b as TextBlock).text].skip(5), ['used', 'to show', 'zero']);
    // One paragraph, the bracket at the end of its line.
    expect(flow(read).last.lines.map((l) => l.length), [1, 2]);
  });

  test('where the net wavers the surer reader decides', () async {
    final ink = [(id: 'a', data: (_line(0, 0, 10, 10) as StrokeElement).data, box: const Rect.fromLTWH(0, 0, 10, 10))];
    Future<PageBlock?> read(List<double> probs, {required double text, required double formula}) => readGroup(ink, probs,
        text: (_) async => (text: 'words', sure: text), formula: (_) async => (latex: 'x', confidence: formula));
    expect(await read([0.5, 0.3, 0.1, 0.1, 0], text: 0.6, formula: 0.4), isA<FormulaBlock>());
    expect(await read([0.5, 0.3, 0.1, 0.1, 0], text: 0.95, formula: 0.9), isA<TextBlock>());
    expect(await read([0.95, 0.02, 0.01, 0.01, 0.01], text: 0.6, formula: 0.9), isA<TextBlock>());
    expect(await read([0.16, 0.77, 0.03, 0.02, 0.02], text: 0.95, formula: 0.16), isA<TextBlock>());
    expect(await read([0.16, 0.77, 0.03, 0.02, 0.02], text: 0.95, formula: 0.6), isA<FormulaBlock>());
  });

  test('an arrow on its own starts the formula it points to', () async {
    final page = _page([_line(0, 0, 10, 10), _line(40, 0, 140, 40)]);
    final ids = [for (final e in page.layers.content) e.id];
    final read = await readPage(
        page,
        PageReaders(
          group: (s) async => [for (var i = 0; i < 2; i++) (ids: [i], kind: BlockKind.formula, probs: const [0.02, 0.94, 0.02, 0.01, 0.01])],
          circuit: (_, __) async => null,
          formula: (s) async => (latex: s.single.points.last.x < 20 ? r'\Rightarrow' : 'x=1', confidence: 0.9),
          text: (_) async => null,
        ));
    expect((read.single as FormulaBlock).latex, r'\Rightarrow x=1');
    expect(read.single.ids, ids.toSet());
  });
}
