// The strips of a thumbnail put together are the thumbnail in one go.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/core/services/thumbnail_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

void main() {
  for (final (name, w, h, paper) in [
    ('page', 1240.0, 1754.0, 'grid'), ('sketch', 6000.0, 6000.0, 'dotted'),
  ]) {
    test('strips of a $name give the same picture, and pause between them', () async {
      final rnd = Random(3);
      final page = PageData(
        pageId: 'p', pageNumber: 0, width: w, height: h,
        layers: RenderingLayers(background: BackgroundLayer(type: paper), content: [
          const ContentElement.text(id: 't', zIndex: 0,
              data: TextData(x: 200, y: 300, width: 400, height: 60, content: 'Title', fontSize: 48)),
          const ContentElement.shape(id: 'q', zIndex: 1,
              data: ShapeData(shapeType: 'arrow', x1: 100, y1: 200, x2: 900, y2: 700)),
          for (var i = 0; i < 40; i++)
            ContentElement.stroke(id: 's$i', zIndex: i + 2,
                data: StrokeData(baseWidth: 3, color: 0xFF000000 | rnd.nextInt(0xFFFFFF), points: [
                  for (var j = 0; j < 40; j++)
                    StrokePoint(x: 100 + (i % 5) * 180 + j * 4, y: 150 + i * 30 + 40 * sin(j / 3)),
                ])),
        ]),
      );
      final width = name == 'page' ? 360 : 504, height = name == 'page' ? 504 : 360;
      final png = await ThumbnailService().renderPng(page, width: width, height: height);
      final whole = (await (await ui.instantiateImageCodec(png!)).getNextFrame()).image;
      final want = (await whole.toByteData())!.buffer.asUint8List();
      var pauses = 0;
      final strips = await ThumbnailService.rgbaInStrips(
          CanvasRenderEngine(pageData: page), width, height,
          strip: 50, pause: () async => pauses++);
      expect(pauses, greaterThanOrEqualTo((height / 50).ceil() - 1));
      expect(strips.length, want.length);
      // Antialiasing moves by a shade with the origin; nothing may be missing.
      double off(Uint8List a) {
        var n = 0;
        for (var i = 0; i < want.length; i++) {
          if ((want[i] - a[i]).abs() > 40) n++;
        }
        return n / want.length;
      }
      expect(off(strips), lessThan(0.002));
      expect(off(Uint8List(want.length)..fillRange(0, want.length, 255)), greaterThan(0.01));
    });
  }
}
