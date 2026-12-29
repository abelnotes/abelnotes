import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:abelnotes/core/pdf/pdf_export.dart';
import 'package:abelnotes/core/render/page_vector.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

PageData _page(List<ContentElement> content) => PageData(
    pageId: 'p',
    pageNumber: 1,
    width: 595,
    height: 842,
    layers: RenderingLayers(background: const BackgroundLayer(type: 'blank'), content: content));

ContentElement _curve(String id, double x, double y) => ContentElement.stroke(
    id: id,
    zIndex: 0,
    data: StrokeData(points: [
      for (var i = 0; i < 40; i++) StrokePoint(x: x + i * 3, y: y + 15 * math.sin(i / 4), pressure: 0.3 + i / 80)
    ]));

/// Bounds of what the paths draw, after their transform.
Rect _inkBounds(List<PdfVecOp> ops) {
  var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
  for (final op in ops.whereType<PdfVecPath>()) {
    if (op.color == 0xFFFFFFFF) continue; // the paper
    for (var i = 0; i < op.cmds.length;) {
      final n = const [1, 1, 3, 0][op.cmds[i].toInt()];
      for (var k = 0; k < n; k++) {
        final x = op.cmds[i + 1 + 2 * k], y = op.cmds[i + 2 + 2 * k], m = op.m;
        final px = m[0] * x + m[2] * y + m[4], py = m[1] * x + m[3] * y + m[5];
        l = math.min(l, px);
        r = math.max(r, px);
        t = math.min(t, py);
        b = math.max(b, py);
      }
      i += 1 + 2 * n;
    }
  }
  return Rect.fromLTRB(l, t, r, b);
}

void main() {
  test('a drawing is recorded as paths inside a page of its own size', () async {
    const box = Rect.fromLTRB(295, 480, 425, 520);
    final ops = await recordPageVector(_page([_curve('a', 300, 500)]), origin: box.topLeft);
    expect(ops.whereType<PdfVecImage>(), isEmpty);
    final ink = _inkBounds(ops);
    expect(ink.left, closeTo(5, 3));
    expect(ink.top, closeTo(5, 3));
    expect(ink.right, lessThanOrEqualTo(box.width));
    expect(ink.bottom, lessThanOrEqualTo(box.height));
    final pdf = await buildPdfDocument([PdfExportPage(width: box.width, height: box.height, vector: ops)]);
    final text = latin1.decode(pdf);
    expect(text, contains(RegExp(r'/MediaBox\s*\[\s*0 0 130(\.0+)? 40(\.0+)?\s*\]')));
    expect(text, isNot(contains('/Subtype/Image')));
    // Older pdfTeX refuses to include newer files without a warning.
    expect(double.parse(RegExp(r'%PDF-(\d\.\d)').firstMatch(text)!.group(1)!), lessThanOrEqualTo(1.7));
  });

  test('a photo with notes on it keeps its own bytes', () async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 64, 48), Paint()..color = const Color(0xFF3366CC));
    final photo = await rec.endRecording().toImage(64, 48);
    final bytes = (await photo.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final ops = await recordPageVector(
        _page([
          const ContentElement.image(
              id: 'i', zIndex: 0, data: ImageData(x: 100, y: 100, width: 128, height: 96, assetPath: 'a.png')),
          _curve('a', 105, 140),
        ]),
        images: {'a.png': photo},
        knownBytes: Map.identity()..[photo] = bytes,
        origin: const Offset(97, 97));
    final image = ops.whereType<PdfVecImage>().single;
    expect(identical(image.bytes, bytes), isTrue);
    expect(image.m[4] + image.x, closeTo(3, 0.5));
    expect(ops.whereType<PdfVecPath>().length, greaterThan(1));
  });
}
