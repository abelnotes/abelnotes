import 'dart:convert';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/import/data/squid/squid_templates.dart';

Uint8List _utf8(String s) => Uint8List.fromList(utf8.encode(s));

Uint8List _zip(Map<String, Uint8List> files) {
  final a = Archive();
  files.forEach((n, b) => a.addFile(ArchiveFile(n, b.length, b)));
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}

/// A 100x100 CSS-styled grid: thin black lines on a transparent background
/// (a black-rectangle regression would paint ~everything).
const _grid = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" '
    'width="100" height="100"><style>.bg{fill:none}.ln,.ln2{fill:none;'
    'stroke:#000;stroke-width:1}</style>'
    '<rect class="bg" width="100" height="100"/>'
    '<path class="ln" d="M0 25H100M0 50H100M0 75H100"/>'
    '<path class="ln2" d="M25 0V100M50 0V100M75 0V100"/></svg>';

const _patternRect = '<svg xmlns="http://www.w3.org/2000/svg" width="100" '
    'height="100" viewBox="0 0 100 100"><defs>'
    '<pattern id="p" width="4" height="4" patternUnits="userSpaceOnUse">'
    '<rect width="2" height="2" fill="#000"/></pattern></defs>'
    '<rect x="20" y="20" width="40" height="40" fill="url(#p)"/></svg>';

const _dotTile = '<svg xmlns="http://www.w3.org/2000/svg" width="19.2" '
    'height="19.2" viewBox="0 0 19.2 19.2">'
    '<circle cx="9.6" cy="9.6" r="3" fill="#000"/></svg>';

SquidTemplateLayer _layer(String svg,
        {double width = 100,
        double height = 100,
        double left = 0,
        double top = 0,
        bool tileX = false,
        bool tileY = false}) =>
    SquidTemplateLayer(
        svg: _utf8(svg),
        width: width,
        height: height,
        left: left,
        top: top,
        tileX: tileX,
        tileY: tileY);

SquidTemplate _template(List<SquidTemplateLayer> layers,
        {int bg = 0xFFFFFFFF}) =>
    SquidTemplate(
        name: 't',
        backgroundArgb: bg,
        pageWidth: 100,
        pageHeight: 100,
        layers: layers);

/// Renders and decodes to RGBA; must run inside tester.runAsync.
Future<({int w, int h, Uint8List rgba})?> _render(
    SquidTemplate t, double wPt, double hPt,
    {double pxPerPt = 2}) async {
  final png = await renderSquidTemplate(t,
      widthPt: wPt, heightPt: hPt, pxPerPt: pxPerPt);
  if (png == null) return null;
  final codec = await ui.instantiateImageCodec(png);
  final img = (await codec.getNextFrame()).image;
  final rgba = (await img.toByteData())!.buffer.asUint8List();
  return (w: img.width, h: img.height, rgba: rgba);
}

bool _ink(Uint8List rgba, int i) =>
    rgba[i * 4] < 245 || rgba[i * 4 + 1] < 245 || rgba[i * 4 + 2] < 245;

int _inkIn(({int w, int h, Uint8List rgba}) r, int x0, int y0, int x1, int y1) {
  var n = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      if (_ink(r.rgba, y * r.w + x)) n++;
    }
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('inlineSvgCss', () {
    test('turns class rules into attributes and drops the style block', () {
      final out = inlineSvgCss('<svg><style>.c1{fill:#d9e9f4}'
          '.c2,.c3{fill:none;stroke:#000}</style><path class="c1"/>'
          '<path class="c3"/></svg>');
      expect(out, isNot(contains('<style')));
      expect(out, isNot(contains('class=')));
      expect(out, contains('<path fill="#d9e9f4"/>'));
      expect(out, contains('fill="none"'));
      expect(out, contains('stroke="#000"'));
    });

    test('handles whitespace, comments, several style blocks and classes', () {
      final out = inlineSvgCss('<svg><style type="text/css">\n'
          '  .a , .b {\n  fill : red ;\n}\n/* note { x:y } */\n'
          '</style><style>.b{stroke:blue !important;} .a{fill:green}'
          '</style><rect class="a b" width="1"/></svg>');
      expect(out, isNot(contains('<style')));
      expect(out, contains('width="1"'));
      expect(out, contains('fill="green"'));
      expect(out, contains('stroke="blue"'));
      expect(out, isNot(contains('red')));
    });

    test('a rule replaces the same attribute already on the element', () {
      final out = inlineSvgCss('<svg><style>.k{fill:#111}</style>'
          '<path d="M0 0" fill="#fff" class="k" id="x"/></svg>');
      expect(out, isNot(contains('#fff')));
      expect(out, contains('fill="#111"'));
      expect(out, contains('d="M0 0"'));
      expect(out, contains('id="x"'));
      expect(RegExp('fill=').allMatches(out).length, 1);
    });

    test('leaves an svg without style, and unknown classes, alone', () {
      const plain = '<svg><path class="z" d="M0 0"/></svg>';
      expect(inlineSvgCss(plain), plain);
      expect(
          inlineSvgCss('<svg><style>.a{fill:red}</style><g class="z"/></svg>'),
          '<svg><g/></svg>');
    });

    test('is fast on hostile input', () {
      final sw = Stopwatch()..start();
      inlineSvgCss('<svg><style>${'.a{'}${'x:' * 50000}</style>'
          '${'<p class="' * 20000}</svg>');
      inlineSvgCss('<svg><style>${'a,' * 100000}{fill:red}</style></svg>');
      expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });

  group('readSquidTemplate', () {
    test('reads name, page, colour and layers', () {
      final zip = _zip({
        'papyr.json': _utf8(jsonEncode({
          'name': 'dots',
          'pageWidth': -1,
          'pageHeight': 1056,
          'backgroundColor': '#FFEECC',
          'layers': [
            {
              'src': 'a.svg',
              'width': 19.2,
              'height': 19.2,
              'xFill': 'pattern',
              'yFill': 'single',
              'leftMargin': 3,
              'topMargin': 4
            },
            {'src': 'missing.svg', 'width': 1, 'height': 1},
          ],
        })),
        'a.svg': _utf8(_dotTile),
      });
      final t = readSquidTemplate(zip)!;
      expect(t.name, 'dots');
      expect(t.pageWidth, -1);
      expect(t.pageHeight, 1056);
      expect(t.backgroundArgb, 0xFFFFEECC);
      expect(t.layers, hasLength(1));
      final l = t.layers.single;
      expect(l.width, 19.2);
      expect(l.left, 3);
      expect(l.top, 4);
      expect(l.tileX, isTrue);
      expect(l.tileY, isFalse);
      expect(utf8.decode(l.svg), _dotTile);
    });

    test('an unparseable colour is white', () {
      final t = readSquidTemplate(_zip({
        'papyr.json': _utf8('{"name":"x","backgroundColor":"red","layers":[]}'),
      }))!;
      expect(t.backgroundArgb, 0xFFFFFFFF);
    });

    test('null for anything that is not a template zip', () {
      expect(readSquidTemplate(_utf8('%PDF-1.4 hello')), isNull);
      expect(readSquidTemplate(_zip({'a.txt': _utf8('x')})), isNull);
      expect(readSquidTemplate(_zip({'papyr.json': _utf8('[1]')})), isNull);
      expect(readSquidTemplate(_zip({'papyr.json': _utf8('nope')})), isNull);
    });
  });

  group('renderSquidTemplate', () {
    testWidgets('a css-styled grid is mostly white with some lines',
        (tester) async {
      await tester.runAsync(() async {
        final r = (await _render(_template([_layer(_grid)]), 75, 75))!;
        // 100 css px = 75 pt, at 2 px/pt.
        expect((r.w, r.h), (150, 150));
        final ink = _inkIn(r, 0, 0, r.w, r.h) / (r.w * r.h);
        expect(ink, inInclusiveRange(0.02, 0.30));
      });
    });

    test('expandSvgPatterns unrolls a user-space pattern fill on a rect', () {
      final out = expandSvgPatterns(_patternRect);
      expect(out, isNot(contains('<pattern')));
      expect(out, contains('clip-path'));
      expect(out, contains('translate('));
    });

    test('expandSvgPatterns leaves svg without patterns and huge tilings', () {
      expect(expandSvgPatterns(_dotTile), _dotTile);
      const huge = '<svg><defs><pattern id="p" width="0.001" height="0.001" '
          'patternUnits="userSpaceOnUse"><rect width="1" height="1"/></pattern>'
          '</defs><rect fill="url(#p)" x="0" y="0" width="500" height="500"/>'
          '</svg>';
      expect(expandSvgPatterns(huge), huge);
    });

    testWidgets('a pattern fill paints inside its rect only', (tester) async {
      await tester.runAsync(() async {
        final r = (await _render(_template([_layer(_patternRect)]), 75, 75))!;
        // rect spans css 20..60 = pt 15..45 = px 30..90.
        expect(_inkIn(r, 32, 32, 88, 88), greaterThan(50));
        expect(_inkIn(r, 0, 0, 28, 150), 0);
        expect(_inkIn(r, 92, 0, 150, 150), 0);
        expect(_inkIn(r, 0, 0, 150, 28), 0);
        expect(_inkIn(r, 0, 92, 150, 150), 0);
      });
    });

    testWidgets('a tiled dot paints all four quadrants', (tester) async {
      await tester.runAsync(() async {
        final t = _template([
          _layer(_dotTile, width: 19.2, height: 19.2, tileX: true, tileY: true)
        ]);
        final r = (await _render(t, 200, 300))!;
        expect((r.w, r.h), (400, 600));
        expect(_inkIn(r, 0, 0, 200, 300), greaterThan(20));
        expect(_inkIn(r, 200, 0, 400, 300), greaterThan(20));
        expect(_inkIn(r, 0, 300, 200, 600), greaterThan(20));
        expect(_inkIn(r, 200, 300, 400, 600), greaterThan(20));
      });
    });

    testWidgets('a single layer sits at its margins, scaled to its size',
        (tester) async {
      await tester.runAsync(() async {
        // Dot svg stretched to 192 css px (2x pt 144 -> big dot) at 40,40.
        final t = _template(
            [_layer(_dotTile, width: 192, height: 192, left: 40, top: 40)]);
        final r = (await _render(t, 200, 200, pxPerPt: 1))!;
        expect(_inkIn(r, 0, 0, 30, 200), 0);
        expect(_inkIn(r, 0, 0, 200, 30), 0);
        // centre of the layer: css 40+96 = 136 -> 102 pt.
        expect(_ink(r.rgba, 102 * r.w + 102), isTrue);
      });
    });

    testWidgets('paints the background colour', (tester) async {
      await tester.runAsync(() async {
        final r = (await _render(_template(const [], bg: 0xFF102030), 10, 10))!;
        expect(r.rgba.sublist(0, 4), [0x10, 0x20, 0x30, 0xFF]);
      });
    });

    testWidgets('caps each side at 12000 px', (tester) async {
      await tester.runAsync(() async {
        final r = (await _render(_template(const []), 30000, 10, pxPerPt: 2))!;
        expect(r.w, 12000);
        expect(r.h, 20);
      });
    });

    testWidgets('null on garbage or degenerate input, never throws',
        (tester) async {
      final oldPrint = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) {};
      await tester.runAsync(() async {
        try {
          expect(
              await renderSquidTemplate(
                  _template([_layer('not an svg at all <<<')]),
                  widthPt: 50,
                  heightPt: 50),
              isNull);
          for (final (w, h) in [
            (0.0, 10.0),
            (10.0, -1.0),
            (double.nan, 10.0),
            (double.infinity, 10.0)
          ]) {
            expect(
                await renderSquidTemplate(_template(const []),
                    widthPt: w, heightPt: h),
                isNull);
          }
          // zero tile size: must terminate.
          final zero = _template([
            _layer(_dotTile, width: 0, height: 0, tileX: true, tileY: true)
          ]);
          await renderSquidTemplate(zero, widthPt: 50, heightPt: 50);
          // absurd tile count: must terminate.
          final tiny = _template([
            _layer(
                '<svg xmlns="http://www.w3.org/2000/svg" width="0.001" '
                'height="0.001"><rect width="1" height="1"/></svg>',
                width: 0.001,
                height: 0.001,
                tileX: true,
                tileY: true)
          ]);
          await renderSquidTemplate(tiny, widthPt: 500, heightPt: 500);
        } finally {
          debugPrint = oldPrint;
        }
      });
    });
  });
}
