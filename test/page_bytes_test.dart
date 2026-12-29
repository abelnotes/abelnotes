// Stored page bytes: the binary form must read back exactly what the compact
// JSON reads back, damage must look like damage (FormatException), and a
// later binary format must never look like damage.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/search/page_text.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter_test/flutter_test.dart';

ContentElement _stroke(String id, List<StrokePoint> points) =>
    ContentElement.stroke(id: id, zIndex: 0, data: StrokeData(points: points));

PageData _page(List<ContentElement> content) => PageData(
      pageId: 'p',
      pageNumber: 1,
      width: 595,
      height: 842,
      layers: RenderingLayers(content: content),
    );

PageData _viaJson(PageData page) =>
    decodePageBytes(utf8.encode(compactPageJson(page)));

void main() {
  final rich = _page([
    _stroke('plain', const [StrokePoint(x: 1.5, y: 2), StrokePoint(x: 3, y: 4)]),
    _stroke('pressure', const [
      StrokePoint(x: 10.12345, y: 20.98765, pressure: 0.25),
      StrokePoint(x: 11, y: 21, pressure: 0.5004),
    ]),
    _stroke('tilt', const [StrokePoint(x: -5.5, y: -0.0004, tilt: 0.3)]),
    _stroke('time', const [
      StrokePoint(x: 6000, y: 5999.999, pressure: 0.9, timestamp: 1730000000000),
      StrokePoint(x: 0, y: 0, timestamp: -3),
    ]),
    _stroke('empty', const []),
    const ContentElement.text(
        id: 't', zIndex: 1, data: TextData(x: 1, y: 2, width: 10, height: 10, content: 'h"i "points":[]')),
    const ContentElement.image(
        id: 'i', zIndex: 2, data: ImageData(x: 0.1234, y: 0, width: 10, height: 10, assetPath: 'a.png')),
    const ContentElement.unknown(id: 'u', zIndex: 3, raw: {'type': 'future', 'points': [1, 2]}),
  ]);

  test('binary reads back what the compact JSON reads back', () {
    final bin = binaryPageBytes(rich)!;
    expect(isBinaryPage(bin), isTrue);
    expect(decodePageBytes(bin), _viaJson(rich));
    expect(compactPageJson(decodePageBytes(bin)), compactPageJson(rich));
    final blank = _page(const []);
    expect(decodePageBytes(binaryPageBytes(blank)!), _viaJson(blank));
  });

  test('values the binary form cannot hold go to JSON', () {
    for (final v in [1e12, 1e13, 6e15, 1e16, -1e16]) {
      final page = _page([_stroke('far', [StrokePoint(x: v, y: 0), StrokePoint(x: -v, y: 1)])]);
      final bin = binaryPageBytes(page);
      if (bin != null) expect(decodePageBytes(bin), _viaJson(page), reason: '$v');
    }
    expect(binaryPageBytes(_page([_stroke('s', const [StrokePoint(x: 1e16, y: 0)])])), isNull);
    expect(
        binaryPageBytes(_page([
          _stroke('s', const [StrokePoint(x: 0, y: 0, timestamp: 9007199254740992)])
        ])),
        isNull);
  });

  test('a page cut inside its length is damage to the search too', () {
    for (final head in [
      [0x41, 0x42, 0x50, 0x47, 1, 0x85],
      [0x41, 0x42, 0x50, 0x47, 1, 0x85, 0xFF],
      [0x41, 0x42, 0x50, 0x47, 1, for (var i = 0; i < 40; i++) 0xFF],
    ]) {
      expect(() => extractPageTextFromBytes(Uint8List.fromList(head)), throwsFormatException);
      expect(() => decodePageBytes(Uint8List.fromList(head)), throwsFormatException);
    }
  });

  test('JSON pages still read; what is written follows the build', () {
    final js = utf8.encode(compactPageJson(rich));
    expect(isBinaryPage(js), isFalse);
    expect(decodePageBytes(js), _viaJson(rich));
    expect(encodePageBytes(rich),
        AppConfig.writeBinaryPages ? binaryPageBytes(rich) : js);
  });

  test('a cut-off or garbled binary page is a FormatException', () {
    final bin = binaryPageBytes(rich)!;
    for (final cut in [5, 6, bin.length ~/ 3, bin.length ~/ 2, bin.length - 1]) {
      expect(() => decodePageBytes(Uint8List.sublistView(bin, 0, cut)),
          throwsFormatException, reason: 'cut at $cut');
    }
    final extra = Uint8List.fromList([...bin, 0]);
    expect(() => decodePageBytes(extra), throwsFormatException);
    final bad = Uint8List.fromList(bin)..[4] = 0;
    expect(() => decodePageBytes(bad), throwsFormatException);
  });

  test('a binary page of a later format is not taken for a damaged one', () {
    final later = Uint8List.fromList(binaryPageBytes(rich)!)..[4] = 2;
    expect(() => decodePageBytes(later), throwsA(isA<PageFormatTooNewException>()));
  });

  test('non-finite points have no binary form', () {
    expect(binaryPageBytes(_page([_stroke('n', const [StrokePoint(x: double.nan, y: 0)])])), isNull);
  });

  test('a long stroke round-trips', () {
    final pts = [
      for (var i = 0; i < 5000; i++)
        StrokePoint(x: i * 0.37, y: 300 - i * 0.011, pressure: (i % 97) / 97, timestamp: i * 4),
    ];
    final page = _page([_stroke('long', pts)]);
    final bin = binaryPageBytes(page)!;
    expect(decodePageBytes(bin), _viaJson(page));
    expect(bin.length, lessThan(utf8.encode(compactPageJson(page)).length ~/ 2));
  });

  test('strokes of any pen encode as the generated JSON says', () {
    final r = Random(8);
    ContentElement any(int i) => ContentElement.stroke(
          id: ['s$i', 'q"\\$i', 'any-stroke-id', '987654321', 'é$i'][r.nextInt(5)],
          zIndex: r.nextInt(5) == 0 ? 987654321 : r.nextInt(9000) - 10,
          data: StrokeData(
            points: const [],
            toolType: ['pen', 'brush', 'any-stroke-id'][r.nextInt(3)],
            color: r.nextBool() ? 0xFF000000 : 987654321,
            baseWidth: r.nextInt(4) * 0.33333,
            isHighlighter: r.nextBool(),
            opacity: r.nextBool() ? 1 : 0.4567,
            timestamp: [null, DateTime(2026, 1, 2, 3, 4), DateTime.utc(1987, 6, 5, 4, 3, 2, 1), DateTime.now()][r.nextInt(4)],
          ),
        );
    Object? rounded(Object? v) => switch (v) {
          double() => (v * 1000).round() / 1000,
          Map() => {for (final e in v.entries) e.key: rounded(e.value)},
          List() => [for (final e in v) rounded(e)],
          _ => v,
        };
    for (var i = 0; i < 2000; i++) {
      final e = any(i);
      expect(compactElementJson(e), jsonEncode(rounded(e.toJson())));
    }
  });

  test('a page read from the binary form is written back byte for byte', () {
    final r = Random(9);
    double c() => (r.nextDouble() - 0.3) * [1, 100, 6000, 90000][r.nextInt(4)];
    final page = _page([
      for (var s = 0; s < 60; s++)
        _stroke('s$s', [
          for (var i = r.nextInt(90); i > 0; i--)
            StrokePoint(
                x: c(),
                y: c(),
                pressure: r.nextDouble(),
                tilt: s.isEven ? 0 : r.nextDouble(),
                timestamp: s % 3 == 0 ? 0 : 1781849370321 + r.nextInt(1 << 30)),
        ]),
    ]);
    final bin = binaryPageBytes(page)!;
    // One file inside a bigger download.
    final batch = Uint8List(bin.length + 50)..setRange(20, 20 + bin.length, bin);
    final read = decodePageBytes(Uint8List.sublistView(batch, 20, 20 + bin.length));
    batch.fillRange(0, batch.length, 0);
    expect(read, _viaJson(page));
    expect(binaryPageBytes(read), bin);
    expect(compactPageJson(read), compactPageJson(page));
    // Without the kept blocks too.
    expect(binaryPageBytes(_viaJson(page)), bin);
  });
}
