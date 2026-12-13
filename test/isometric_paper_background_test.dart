// The bounded paper renderer used to draw both diagonals with the same
// slope and let them bleed into the area outside the page.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

const _width = 240;
const _height = 200;
const _pageWidth = 120.0;
const _pageHeight = 100.0;
const _origin = Offset(50, 40);
const _size = Size(240, 200);

Future<ByteData> _render(String type,
    {bool infinite = false, bool forExport = false, double spacing = 30}) async {
  final page = PageData(
    pageId: 'p1',
    pageNumber: 1,
    width: _pageWidth,
    height: _pageHeight,
    layers: RenderingLayers(
      background: BackgroundLayer(
        type: type,
        lineSpacing: spacing,
        color: 0xFFFFFFFF,
        lineColor: 0xFF000000,
      ),
    ),
  );
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  // An opaque backdrop lets us detect grid leakage outside the page, even
  // where the live renderer draws its normal page shadow.
  canvas.drawRect(
      Offset.zero & _size, Paint()..color = const Color(0xFF90B0D0));
  final engine = CanvasRenderEngine(
    pageData: page,
    infiniteCanvas: infinite,
    // The bounded page fits at 2x, so 0.5x zoom gives a 1:1 transform.
    zoom: infinite ? 1.0 : 0.5,
    panOffset: _origin,
  );
  if (forExport) {
    engine.paintPage(canvas, const Size(_pageWidth, _pageHeight), 1, _origin);
  } else {
    engine.paint(canvas, _size);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(_width, _height);
  picture.dispose();
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  image.dispose();
  return bytes;
}

int _red(ByteData px, int x, int y) =>
    px.getUint8((y * _width + x) * 4);

bool _hasInkNear(ByteData px, double x, double y) {
  for (var dy = -1; dy <= 1; dy++) {
    for (var dx = -1; dx <= 1; dx++) {
      if (_red(px, x.round() + dx, y.round() + dy) < 220) return true;
    }
  }
  return false;
}

void main() {
  setUp(CanvasRenderEngine.disposeStaticCache);
  tearDown(CanvasRenderEngine.disposeStaticCache);

  for (final forExport in [false, true]) {
    test('bounded isometric has three directions (export: $forExport)',
        () async {
      final px = await _render('isometric', forExport: forExport);
      final slope = math.sqrt(3.0);
      // A lattice vertex at page (60, 30*sqrt(3)). Sample each family
      // away from intersections, then sample the interior of a triangle.
      final x = _origin.dx + 60;
      final y = _origin.dy + 30 * slope;
      expect(_hasInkNear(px, x + 15, y), isTrue, reason: 'horizontal');
      expect(_hasInkNear(px, x + 8, y + 8 * slope), isTrue,
          reason: 'positive diagonal');
      expect(_hasInkNear(px, x + 8, y - 8 * slope), isTrue,
          reason: 'negative diagonal');
      expect(_red(px, x.round(), (y + 13).round()), 255,
          reason: 'open triangle');
    });

    test('bounded isometric stays inside the page (export: $forExport)',
        () async {
      final grid = await _render('isometric', forExport: forExport);
      final blank = await _render('blank', forExport: forExport);
      final bounds = _origin & const Size(_pageWidth, _pageHeight);
      // Ignore the immediate antialiased edge; compare everything else
      // outside the sheet to a blank sheet with the same shadow/border.
      final margin = bounds.inflate(2);
      var differences = 0;
      for (var y = 0; y < _height; y++) {
        for (var x = 0; x < _width; x++) {
          if (margin.contains(Offset(x + 0.5, y + 0.5))) continue;
          if (_red(grid, x, y) != _red(blank, x, y)) differences++;
        }
      }
      expect(differences, 0);
    });
  }

  for (final spacing in [18.0, 30.0]) {
    test('paged and infinite isometric share the lattice (spacing: $spacing)',
        () async {
      final paged = await _render('isometric', spacing: spacing);
      final infinite =
          await _render('isometric', infinite: true, spacing: spacing);
      var different = 0;
      var compared = 0;
      // Avoid page border, clipping edge, and shadow.
      for (var y = 45; y < 135; y++) {
        for (var x = 55; x < 165; x++) {
          compared++;
          if ((_red(paged, x, y) - _red(infinite, x, y)).abs() > 25) {
            different++;
          }
        }
      }
      expect(different / compared, lessThan(0.02));
    });
  }
}
