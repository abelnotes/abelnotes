import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:abelnotes/features/canvas/data/pdf_import_support.dart';
import 'package:abelnotes/features/import/data/squid/squid_layout.dart';
import 'package:abelnotes/features/import/data/squid/squid_page.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

SquidPage page({
  double w = 0,
  double h = 0,
  SquidBackgroundKind kind = SquidBackgroundKind.blank,
  List<SquidStroke> strokes = const [],
  List<SquidText> texts = const [],
  List<SquidImage> images = const [],
}) =>
    SquidPage(
      widthCm: w,
      heightCm: h,
      kind: kind,
      pdfPageIndex: kind == SquidBackgroundKind.pdf ? 0 : null,
      strokes: strokes,
      texts: texts,
      images: images,
      skippedItems: 0,
    );

SquidStroke stroke(List<(double, double)> pts,
        {int color = 0xFF000000, double width = 0.05, int? type}) =>
    SquidStroke(
        color, width, [for (final p in pts) SquidPoint(p.$1, p.$2, 0.7)],
        type: type);

StrokeData dataOf(ContentElement? e) => (e! as dynamic).data as StrokeData;

void main() {
  test('a PDF page takes the PDF import size and scales ink to it', () {
    final p = page(w: 20.32, h: 29.26, kind: SquidBackgroundKind.pdf);
    final l = squidLayout(p, pdfSizePt: (w: 576.0, h: 829.44));
    final logical = pdfPageLogicalSize(576, 829.44);
    expect(l.width, logical.w);
    expect(l.height, logical.h);
    expect(l.scale, closeTo(logical.w / 576, 1e-9));
    expect(l.dx, 0);
    expect(l.dy, 0);
    final el = squidStrokeElement(stroke([(10, 10), (11, 11)]), l, zIndex: 3);
    expect(dataOf(el).points.first.x, closeTo(10 * kPtPerCm * l.scale, 1e-9));
    expect(dataOf(el).points.first.y, closeTo(10 * kPtPerCm * l.scale, 1e-9));
  });

  test('a bounded page is its cm size in points', () {
    final l = squidLayout(page(w: 21.59, h: 27.94));
    expect(l.width, closeTo(612, 0.1));
    expect(l.height, closeTo(792, 0.1));
    expect(l.scale, 1);
  });

  test('a bounded template page is laid out like a bounded blank page', () {
    final l = squidLayout(
        page(w: 21.59, h: 27.94, kind: SquidBackgroundKind.template));
    expect(l.width, closeTo(612, 0.1));
    expect(l.scale, 1);
  });

  test('absurd bounded sizes are clamped to 40..4000 pt', () {
    final big = squidLayout(page(w: 5000, h: 5000));
    expect(big.width, 4000);
    expect(big.height, 4000);
    final tiny = squidLayout(page(w: 0.1, h: 0.1));
    expect(tiny.width, 40);
    expect(tiny.height, 40);
  });

  test('an unbounded page larger than the cap scales its ink to fit', () {
    final st = stroke([(0, 0), (294.5, 10)], width: 0.1); // ~8347 pt wide
    final l = squidLayout(page(strokes: [st]));
    expect(l.scale, lessThan(1));
    expect(l.width, lessThanOrEqualTo(4000));
    final d = dataOf(squidStrokeElement(st, l, zIndex: 0));
    expect(d.points.first.x, closeTo(36, 1e-6));
    expect(d.points.last.x, lessThanOrEqualTo(l.width - 36 + 1e-6));
    expect(d.points.last.x, greaterThan(l.width - 40));
    expect(d.baseWidth, closeTo(0.1 * kPtPerCm * l.scale, 1e-6));
  });

  test('pressure is clamped to 0..1 and non-finite becomes 1', () {
    const st = SquidStroke(0xFF000000, 0.05, [
      SquidPoint(1, 1, 2.5),
      SquidPoint(2, 2, -1),
      SquidPoint(3, 3, double.nan),
      SquidPoint(4, 4, double.infinity),
    ]);
    final l = squidLayout(page(strokes: [st]));
    final d = dataOf(squidStrokeElement(st, l, zIndex: 0));
    expect(d.points.map((p) => p.pressure), [1.0, 0.0, 1.0, 1.0]);
  });

  test('an unbounded page wraps the ink with a margin', () {
    final l = squidLayout(page(strokes: [
      stroke([(-5, -6), (38, 20)]),
    ]));
    expect(l.width, closeTo(43 * kPtPerCm + 72, 1e-6));
    expect(l.height, 842); // 26 cm + margins is under the minimum
    expect(l.scale, 1);
    final el = squidStrokeElement(stroke([(-5, -6), (38, 20)]), l, zIndex: 0);
    expect(dataOf(el).points.first.x, closeTo(36, 1e-6));
    expect(dataOf(el).points.first.y, closeTo(36, 1e-6));
  });

  test('an unbounded page keeps the 595x842 minimum, empty included', () {
    final small = squidLayout(page(strokes: [
      stroke([(0, 0), (1, 1)]),
    ]));
    expect(small.width, 595);
    expect(small.height, 842);
    final empty = squidLayout(page());
    expect(empty.width, 595);
    expect(empty.height, 842);
  });

  test('an unbounded page is capped at 4000 pt per side', () {
    final l = squidLayout(page(strokes: [
      stroke([(0, 0), (4000, 4000)]),
    ]));
    expect(l.width, 4000);
    expect(l.height, 4000);
  });

  test('colour alpha becomes opacity and highlighter, width is in points', () {
    final l = squidLayout(page(w: 21, h: 29));
    final el = squidStrokeElement(
        stroke([(1, 1), (2, 2)], color: 0x80FF0000, width: 0.05), l,
        zIndex: 0);
    final d = dataOf(el);
    expect(d.opacity, closeTo(0.502, 0.001));
    expect(d.isHighlighter, isTrue);
    expect(d.toolType, 'highlighter');
    expect(d.color, 0xFFFF0000);
    expect(d.baseWidth, closeTo(1.417, 0.001));
    expect(d.points.first.pressure, 0.7);
    final pen = dataOf(squidStrokeElement(stroke([(1, 1)]), l, zIndex: 1));
    expect(pen.toolType, 'pen');
    expect(pen.opacity, 1.0);
    expect(pen.isHighlighter, isFalse);
  });

  test('the stroke kind beats translucency when the file has it', () {
    final l = squidLayout(page(w: 21, h: 29));
    final faintPen = dataOf(squidStrokeElement(
        stroke([(1, 1)], color: 0x80FF0000, type: 1), l,
        zIndex: 0));
    expect(faintPen.isHighlighter, isFalse);
    expect(faintPen.toolType, 'pen');
    expect(faintPen.opacity, closeTo(0.502, 0.001));
    final marker = dataOf(squidStrokeElement(
        stroke([(1, 1)], color: 0xFFFFEB3B, type: 3), l,
        zIndex: 1));
    expect(marker.isHighlighter, isTrue);
  });

  test('width is clamped to 0.5..40 pt', () {
    final l = squidLayout(page(w: 21, h: 29));
    expect(
        dataOf(squidStrokeElement(stroke([(1, 1)], width: 0.001), l, zIndex: 0))
            .baseWidth,
        0.5);
    expect(
        dataOf(squidStrokeElement(stroke([(1, 1)], width: 5), l, zIndex: 0))
            .baseWidth,
        40.0);
  });

  test('a NaN width falls back to the minimum', () {
    final l = squidLayout(page(w: 21, h: 29));
    for (final w in [double.nan, double.infinity, double.negativeInfinity]) {
      final d =
          dataOf(squidStrokeElement(stroke([(1, 1)], width: w), l, zIndex: 0));
      expect(d.baseWidth, 0.5);
    }
  });

  test('non-finite points are dropped from a stroke', () {
    final l = squidLayout(page(w: 21, h: 29));
    final el = squidStrokeElement(
        stroke([(1, 1), (double.nan, 2), (3, double.infinity), (4, 4)]), l,
        zIndex: 0);
    final pts = dataOf(el).points;
    expect(pts.length, 2);
    expect(pts.every((p) => p.x.isFinite && p.y.isFinite), isTrue);
  });

  test('a stroke with no finite point yields no element', () {
    final l = squidLayout(page(w: 21, h: 29));
    expect(squidStrokeElement(stroke([(double.nan, 1)]), l, zIndex: 0), isNull);
  });

  test('an infinite point does not make an unbounded layout infinite', () {
    final l = squidLayout(page(strokes: [
      stroke([(1, 1), (double.infinity, 5), (double.nan, 2), (3, 3)]),
    ]));
    for (final v in [l.width, l.height, l.scale, l.dx, l.dy]) {
      expect(v.isFinite, isTrue);
    }
    expect(l.width, 595);
    expect(l.height, 842);
    expect(math.max(l.dx, l.dy), lessThan(4000));
  });

  test('a page with only non-finite points is laid out as empty', () {
    final l = squidLayout(page(strokes: [
      stroke([(double.nan, double.nan)]),
    ]));
    expect(l.width, 595);
    expect(l.height, 842);
    expect(l.dx, 36);
  });

  test('non-finite bounded sizes never reach the layout', () {
    final l = squidLayout(page(w: double.nan, h: double.infinity));
    expect(l.width.isFinite && l.height.isFinite, isTrue);
  });

  test('a text box is placed by its normalised box, size in points', () {
    final l = squidLayout(page(w: 21, h: 29.7));
    final e = squidTextElement(
        const SquidText('Hello', 0x00336699, 20, SquidRect(2, 6, 3, 1)), l,
        zIndex: 4);
    final t = (e as TextElement).data;
    expect(e.zIndex, 4);
    expect(t.content, 'Hello');
    expect(t.fontSize, 20);
    expect(t.color, 0xFF336699);
    expect((t.x, t.y), (2 * kPtPerCm, 1 * kPtPerCm));
    expect((t.width, t.height), (4 * kPtPerCm, 2 * kPtPerCm));
  });

  test('an image is placed by its box and keeps its flip', () {
    final l = squidLayout(page(w: 21, h: 29.7));
    final e = squidImageElement(
        const SquidImage(hash: 'h', rect: SquidRect(1, 11, 2, 7), flipX: true),
        l,
        assetPath: 'k.png',
        zIndex: 1);
    final i = (e as ImageElement).data;
    expect(i.assetPath, 'k.png');
    expect(i.flipHorizontal, isTrue);
    expect((i.x, i.y), (1 * kPtPerCm, 2 * kPtPerCm));
    expect((i.width, i.height), (10 * kPtPerCm, 5 * kPtPerCm));
  });

  test('an unbounded page grows to hold its images and text', () {
    final p = page(images: const [
      SquidImage(hash: 'h', rect: SquidRect(0, 60, 0, 90), flipX: false),
    ]);
    final l = squidLayout(p);
    expect(l.width, greaterThan(60 * kPtPerCm));
    expect(l.height, greaterThan(90 * kPtPerCm));
  });

  test('a full ellipse is a circle shape in its box', () {
    final l = squidLayout(page(w: 21, h: 29.7));
    final e = squidEllipseElement(
        const SquidEllipse(
            colorArgb: 0xFF336699,
            widthCm: 0.2,
            cx: 10,
            cy: 12,
            rx: 2,
            ry: 1,
            startDeg: 0,
            sweepDeg: 360),
        l,
        zIndex: 2);
    final d = (e as ShapeElement).data;
    expect(d.shapeType, 'circle');
    expect((d.x1, d.y1, d.x2, d.y2),
        (8 * kPtPerCm, 11 * kPtPerCm, 12 * kPtPerCm, 13 * kPtPerCm));
    expect(d.strokeColor, 0xFF336699);
  });

  test('an arc is drawn as a stroke along the curve', () {
    final l = squidLayout(page(w: 21, h: 29.7));
    final e = squidEllipseElement(
        const SquidEllipse(
            colorArgb: 0xFF000000,
            widthCm: 0.1,
            cx: 10,
            cy: 12,
            rx: 2,
            ry: 2,
            startDeg: 0,
            sweepDeg: 90),
        l,
        zIndex: 0);
    final pts = dataOf(e).points;
    expect(pts.first.x, closeTo(12 * kPtPerCm, 1e-6));
    expect(pts.first.y, closeTo(12 * kPtPerCm, 1e-6));
    expect(pts.last.x, closeTo(10 * kPtPerCm, 1e-6));
    expect(pts.last.y, closeTo(14 * kPtPerCm, 1e-6));
  });
}
