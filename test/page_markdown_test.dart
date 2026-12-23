import 'dart:io';
import 'dart:typed_data';

import 'package:abelnotes/features/import/data/import_models.dart' as imp;
import 'package:abelnotes/features/import/data/obsidian_importer.dart';
import 'package:abelnotes/features/latex/markdown_document.dart';
import 'package:abelnotes/features/latex/math_text.dart';
import 'package:abelnotes/features/latex/page_reader.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Rect _at(double y, {double x = 50, double h = 20}) => Rect.fromLTWH(x, y, 100, h);

String _md(List<PageBlock> blocks, [Map<PageBlock, String> pictures = const {}]) =>
    markdownDocument([(blocks: blocks, pictures: pictures)]);

TextBlock _typed(double y, String text, {List<TextSpanData> spans = const [], double size = 16}) => TextBlock(_at(y), text,
    typed: true, data: TextData(x: 50, y: y, width: 100, height: 20, content: text, spans: spans, fontSize: size));

void main() {
  test('formulas stand between dollars, inline beside text', () {
    final md = _md([
      TextBlock(_at(100), 'the gain'),
      FormulaBlock(_at(100, x: 160), 'A_v'),
      FormulaBlock(_at(200), '\\begin{cases}a\n\n b\\end{cases}', unsure: true),
    ]);
    expect(md, 'the gain \$A_v\$\n\n<!-- Check this formula -->\n\$\$\n\\begin{cases}a\n b\\end{cases}\n\$\$\n');
  });

  test('circuits and drawings are pictures; one without a file leaves no broken link', () {
    final c = CircuitBlock(_at(100), 'tikz', const {'a'}), p = PictureBlock(_at(300), const {'b'});
    expect(_md([c, p], {c: 'images/My note 1-1.png'}), '![](images/My%20note%201-1.png)\n');
  });

  test('marks in read text are shown, not obeyed; lists stay lists', () {
    expect(escapeMarkdown(r'a*b_c [x] $5 #tag <b> ==h== %%c%%'), r'a\*b\_c \[x\] \$5 \#tag \<b> \=\=h\=\= \%\%c\%\%');
    expect(escapeMarkdown('# no\n> no\n---\n- item\n2. item\n• item\n☑  done'),
        '\\# no\n\\> no\n\\---\n- item\n2. item\n- item\n- [x] done');
  });

  test('typed text keeps headings, bold, italics and code', () {
    expect(_md([_typed(100, 'Title', spans: const [TextSpanData(text: 'Title', bold: true, fontSize: 24)])]), '## Title\n');
    expect(
        _md([
          _typed(100, 'a bold word, code', spans: const [
            TextSpanData(text: 'a '),
            TextSpanData(text: 'bold ', bold: true),
            TextSpanData(text: 'word', italic: true),
            TextSpanData(text: ', '),
            TextSpanData(text: 'x*y', fontFamily: 'monospace'),
          ])
        ]),
        'a **bold** *word*, `x*y`\n');
  });

  test('pages are split by a rule, empty ones leave none', () {
    final one = (blocks: <PageBlock>[TextBlock(_at(100), 'one')], pictures: <PageBlock, String>{});
    expect(markdownDocument([one, (blocks: [], pictures: {}), one]), 'one\n\n---\n\none\n');
    expect(markdownDocument([(blocks: [], pictures: {})]), '');
  });

  test('a pasted formula loses its delimiters, text with two formulas does not', () {
    for (final s in [r'$$a+b$$', r'\[a+b\]', r'$a+b$', r'\(a+b\)', ' a+b ']) {
      expect(bareMath(s), 'a+b');
    }
    expect(bareMath(r'$a$ and $b$'), r'$a$ and $b$');
    expect(bareMath(mathToPaste('a\n\nb')), 'a\nb');
  });

  test('the note comes back through the Obsidian import', () async {
    final dir = await Directory.systemTemp.createTemp('abel_md');
    addTearDown(() => dir.delete(recursive: true));
    final pic = CircuitBlock(_at(400, h: 100), 'tikz', const {'a'});
    final md = _md([
      _typed(50, 'Chapter', spans: const [TextSpanData(text: 'Chapter', bold: true, fontSize: 28)]),
      TextBlock(_at(100), r'cost $5 and a_b'),
      FormulaBlock(_at(200), r'\frac{a}{b}'),
      pic,
    ], {pic: 'images/My note 1-1.png'});
    File('${dir.path}/My note.md').writeAsStringSync(md);
    Directory('${dir.path}/images').createSync();
    File('${dir.path}/images/My note 1-1.png')
        .writeAsBytesSync(Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4))));
    final draft = await ObsidianImporter().parse(dir.path);
    expect(draft.issues, isEmpty);
    final blocks = draft.chapters.single.blocks;
    expect(blocks.whereType<imp.MathBlock>().single.latex, r'\frac{a}{b}');
    expect(blocks.whereType<imp.ImageBlock>(), hasLength(1));
    final text = blocks.whereType<imp.TextBlock>().toList();
    expect(text.first.kind, imp.BlockKind.heading1);
    expect(text.last.plain, r'cost $5 and a_b');
  });
}
