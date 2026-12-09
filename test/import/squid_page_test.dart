import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:abelnotes/features/import/data/squid/squid_page.dart';

import 'squid_test_helpers.dart';

void main() {
  test('decodes a PDF page header', () {
    final page = decodeSquidPage(
      squidPageBytes(wCm: 20.32, hCm: 29.26, pdfPage: 3),
    );
    expect(page.kind, SquidBackgroundKind.pdf);
    expect(page.pdfPageIndex, 3);
    expect(page.widthCm, closeTo(20.32, 1e-4));
    expect(page.heightCm, closeTo(29.26, 1e-4));
    expect(page.strokes, isEmpty);
  });

  test('samples are start + offset; the start itself is not drawn', () {
    final page = decodeSquidPage(
      squidPageBytes(
        wCm: 20,
        hCm: 20,
        pdfPage: 0,
        strokes: [
          const TestStroke(
            x: 7.025,
            y: 1.668,
            offsets: [(0.1, 0.2, 0.4), (-0.5, 0.25, 0.6)],
          ),
        ],
      ),
    );
    final s = page.strokes.single;
    expect(s.colorArgb, 0xFF000000);
    expect(s.widthCm, closeTo(0.05, 1e-6));
    // Summing the offsets would put the last point at (6.625, 2.118), and
    // drawing the start would add (7.025, 1.668) in front.
    expect(s.points, hasLength(2));
    final xs = [7.125, 6.525];
    final ys = [1.868, 1.918];
    for (var i = 0; i < 2; i++) {
      expect(s.points[i].x, closeTo(xs[i], 1e-4));
      expect(s.points[i].y, closeTo(ys[i], 1e-4));
    }
    expect(s.points[0].pressure, closeTo(0.4, 1e-6));
    expect(s.points[1].pressure, closeTo(0.6, 1e-6));
  });

  test('a stroke without offsets is a single dot at its start', () {
    final page = decodeSquidPage(
      squidPageBytes(
        wCm: 20,
        hCm: 20,
        pdfPage: 0,
        strokes: [const TestStroke(x: 3, y: 4)],
      ),
    );
    final p = page.strokes.single.points.single;
    expect(p.x, closeTo(3, 1e-6));
    expect(p.y, closeTo(4, 1e-6));
    expect(p.pressure, 1.0);
  });

  test('the stroke kind (field 6) is read when present', () {
    final page = decodeSquidPage(
      squidPageBytes(
        wCm: 20,
        hCm: 20,
        strokes: [
          const TestStroke(x: 1, y: 1, type: 3),
          const TestStroke(x: 2, y: 2),
        ],
      ),
    );
    expect(page.strokes[0].type, 3);
    expect(page.strokes[1].type, isNull);
  });

  test('sign-extended colour varint maps to opaque black', () {
    final w = ProtoWriter()
      ..msg(
        1,
        ProtoWriter()
          ..varint(1, 5)
          ..f32(4, 1)
          ..f32(5, 1),
      );
    final stroke = ProtoWriter()
      ..varint(1, -16777216)
      ..f32(2, 0.05)
      ..msg(
        3,
        ProtoWriter()
          ..f32(1, 1)
          ..f32(2, 1),
      );
    final content = ProtoWriter()..msg(1, ProtoWriter()..msg(1000, stroke));
    w.msg(3, content);
    expect(decodeSquidPage(w.bytes()).strokes.single.colorArgb, 0xFF000000);
  });

  test('a template flag yields a template page', () {
    final page = decodeSquidPage(
      squidPageBytes(wCm: 27.94, hCm: 21.59, template: true),
    );
    expect(page.kind, SquidBackgroundKind.template);
    expect(page.pdfPageIndex, isNull);
  });

  test('an unbounded header without markers is blank', () {
    final page = decodeSquidPage(squidPageBytes(wCm: 0, hCm: 0));
    expect(page.kind, SquidBackgroundKind.blank);
    expect(page.widthCm, 0);
    expect(page.heightCm, 0);
  });

  Uint8List pageWith((int, ProtoWriter) item) => (ProtoWriter()
        ..msg(1, ProtoWriter()..varint(1, 1))
        ..msg(3, ProtoWriter()..msg(1, ProtoWriter()..msg(item.$1, item.$2))))
      .bytes();

  ProtoWriter rect(double l, double r, double t, double b) => ProtoWriter()
    ..f32(1, l)
    ..f32(2, r)
    ..f32(3, t)
    ..f32(4, b);

  test('shapes and unreadable items are counted as skipped', () {
    for (final kind in [1001, 1002, 1003]) {
      final content = ProtoWriter()
        ..msg(1, ProtoWriter()..msg(kind, ProtoWriter()..varint(1, 1)));
      final bytes = (ProtoWriter()
            ..msg(1, ProtoWriter()..varint(1, 1))
            ..msg(3, content))
          .bytes();
      final page = decodeSquidPage(bytes);
      expect(page.skippedItems, 1, reason: '$kind');
      expect(page.strokes, isEmpty);
      expect(page.texts, isEmpty);
      expect(page.images, isEmpty);
    }
  });

  ProtoWriter ellipse({double sweep = 360}) => ProtoWriter()
    ..varint(1, 0xFF336699.toSigned(32))
    ..f32(2, 0.3)
    ..f32(3, 10)
    ..f32(4, 12)
    ..f32(5, 2)
    ..f32(6, 1)
    ..f32(9, 0)
    ..f32(10, sweep);

  test('an ellipse reads its centre, radii and sweep', () {
    final shape = ProtoWriter()
      ..varint(1, 1)
      ..msg(1000, ellipse(sweep: 180));
    final page = decodeSquidPage(pageWith((1001, shape)));
    final e = page.ellipses.single;
    expect(e.colorArgb, 0xFF336699);
    expect((e.cx, e.cy, e.rx, e.ry), (10.0, 12.0, 2.0, 1.0));
    expect((e.startDeg, e.sweepDeg), (0.0, 180.0));
    expect(e.widthCm, closeTo(0.3, 1e-6));
    expect(page.skippedItems, 0);
  });

  test('a text box reads its box as left, right, top, bottom', () {
    final text = ProtoWriter()
      ..blob(1, utf8.encode('Hi \u00e9'))
      ..varint(2, 0xFF336699.toSigned(32))
      ..f32(3, 31)
      ..msg(4, rect(1, 9, 2, 5))
      ..varint(5, 3);
    final page = decodeSquidPage(pageWith((1002, text)));
    expect(page.skippedItems, 0);
    final t = page.texts.single;
    expect(t.content, 'Hi \u00e9');
    expect(t.colorArgb, 0xFF336699);
    expect(t.size, 31);
    expect((t.rect.left, t.rect.right, t.rect.top, t.rect.bottom),
        (1.0, 9.0, 2.0, 5.0));
    expect((t.rect.width, t.rect.height), (8.0, 3.0));
  });

  test('a bare line break is not a text box', () {
    final text = ProtoWriter()
      ..blob(1, [10])
      ..f32(3, 39)
      ..msg(4, rect(1, 2, 3, 4));
    final page = decodeSquidPage(pageWith((1002, text)));
    expect(page.texts, isEmpty);
    expect(page.skippedItems, 0);
  });

  test('an image reads its file hash, box and flip', () {
    final image = ProtoWriter()
      ..blob(1, utf8.encode('some-id'))
      ..blob(2, utf8.encode('abc123'))
      ..msg(3, rect(0.5, 12.5, 4, 9))
      ..varint(4, 1);
    final page = decodeSquidPage(pageWith((1003, image)));
    final i = page.images.single;
    expect(i.hash, 'abc123');
    expect((i.rect.left, i.rect.right, i.rect.top, i.rect.bottom),
        (0.5, 12.5, 4.0, 9.0));
    expect(i.flipX, isTrue);
    expect(page.skippedItems, 0);
  });

  test('unknown top-level fields are ignored', () {
    final base = squidPageBytes(wCm: 10, hCm: 10, pdfPage: 1);
    final extra = (ProtoWriter()
          ..varint(9, 42)
          ..f32(10, 1.5)
          ..msg(11, ProtoWriter()..varint(1, 7)))
        .bytes();
    final page = decodeSquidPage(Uint8List.fromList([...base, ...extra]));
    expect(page.kind, SquidBackgroundKind.pdf);
    expect(page.pdfPageIndex, 1);
  });

  test('truncation at every length never throws anything but FormatException',
      () {
    final bytes = squidPageBytes(
      wCm: 20.32,
      hCm: 29.26,
      pdfPage: 3,
      strokes: [
        const TestStroke(x: 1, y: 2, offsets: [(0.1, 0.2, 0.5)]),
      ],
    );
    for (var n = 0; n <= bytes.length; n++) {
      try {
        decodeSquidPage(Uint8List.sublistView(bytes, 0, n));
      } on FormatException {
        // expected for most truncations
      }
    }
  });

  test('garbage input throws FormatException', () {
    expect(
      () => decodeSquidPage(Uint8List.fromList([0xFF, 0xFF, 0xFF])),
      throwsFormatException,
    );
    expect(
      () => decodeSquidPage(Uint8List.fromList([0x0A, 0x7F, 0x01])),
      throwsFormatException,
    );
  });

  test('squidPageBytes reproduces the fixture PDF page byte for byte', () {
    final zip = ZipDecoder().decodeBytes(
      File('test/import/fixtures/squid/mini.squidnote').readAsBytesSync(),
    );
    final f = zip.findFile(
      'data/pages/00000000-0000-4000-8000-0000000000a1.page',
    )!;
    final expected = Uint8List.fromList(f.content as List<int>);
    final actual = squidPageBytes(
      wCm: 7.0556,
      hCm: 10.5833,
      pdfPage: 0,
      strokes: [
        const TestStroke(
          x: 1,
          y: 1,
          offsets: [(1, 1, 0.5), (1, 1, 0.7), (1, 1, 0.9)],
        ),
      ],
    );
    expect(actual, expected);
  });
}
