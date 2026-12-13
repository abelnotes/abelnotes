// Sketch paper options and the live, unbounded triangular lattice.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/editor_harness.dart';

const _width = 160;
const _height = 120;

Future<ByteData> _render(String type,
    {Offset pan = Offset.zero, double zoom = 1.0}) async {
  final recorder = ui.PictureRecorder();
  final page = PageData(
    pageId: 'p1',
    pageNumber: 1,
    width: AppConfig.scratchPageSize,
    height: AppConfig.scratchPageSize,
    layers: RenderingLayers(
      background: BackgroundLayer(
        type: type,
        lineSpacing: 30,
        color: 0xFFFFFFFF,
        lineColor: 0xFF000000,
      ),
    ),
  );
  CanvasRenderEngine(
    pageData: page,
    infiniteCanvas: true,
    zoom: zoom,
    panOffset: pan,
  ).paint(Canvas(recorder), const Size(_width * 1.0, _height * 1.0));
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

bool _hasInk(ByteData px) {
  for (var i = 0; i < px.lengthInBytes; i += 4) {
    if (px.getUint8(i) < 220) return true;
  }
  return false;
}

void main() {
  setUp(CanvasRenderEngine.disposeStaticCache);
  tearDown(CanvasRenderEngine.disposeStaticCache);

  test('isometric lattice has three directions and open cells', () async {
    final px = await _render('isometric', pan: const Offset(40, 40));
    final slope = math.sqrt(3.0);
    expect(_hasInkNear(px, 50, 40), isTrue, reason: 'horizontal row');
    expect(_hasInkNear(px, 52, 40 + 12 * slope), isTrue,
        reason: 'positive diagonal');
    expect(_hasInkNear(px, 52, 40 - 12 * slope), isTrue,
        reason: 'negative diagonal');
    expect(_red(px, 40, 53), 255, reason: 'inside an open triangle');
  });

  test('isometric lattice is anchored to the page when panning', () async {
    const pan = Offset(22000, -18000); // beyond the nominal page
    final a = await _render('isometric', pan: pan);
    final b = await _render('isometric', pan: pan + const Offset(7, 9));
    expect(_hasInk(a), isTrue);
    expect(_hasInk(b), isTrue);
    var different = 0;
    var compared = 0;
    for (var y = 5; y < _height - 14; y++) {
      for (var x = 5; x < _width - 12; x++) {
        compared++;
        if ((_red(a, x, y) - _red(b, x + 7, y + 9)).abs() > 25) {
          different++;
        }
      }
    }
    expect(different / compared, lessThan(0.02));
  });

  test('isometric spacing scales with zoom', () async {
    final px = await _render('isometric', zoom: 2,
        pan: const Offset(20, 20));
    expect(_hasInkNear(px, 40, 20 + 30 * math.sqrt(3.0)), isTrue);
    expect(_red(px, 20, 46), 255, reason: 'between the enlarged rows');
  });

  test('subpixel isometric texture falls back to plain paper', () async {
    expect(_hasInk(await _render('isometric', zoom: 0.01)), isFalse);
  });

  for (final type in ['cornell', 'music']) {
    test('legacy $type sketch paints plain paper', () async {
      expect(_hasInk(await _render(type)), isFalse);
    });
  }

  for (final scratch in [true, false]) {
    testEditor('paper picker offers the correct templates (scratch: $scratch)',
        (h) async {
      expect(h.state.isScratch, scratch);
      await h.tester.tap(find.byTooltip('More'));
      await h.tester.pumpAndSettle();
      await h.tester.tap(find.text('Change paper type'));
      await h.tester.pumpAndSettle();
      expect(find.text('Isometric'), findsOneWidget);
      expect(find.text('Cornell'), scratch ? findsNothing : findsOneWidget);
      expect(find.text('Music staff'), scratch ? findsNothing : findsOneWidget);
      Navigator.of(h.tester.element(find.text('Isometric'))).pop();
      await h.tester.pumpAndSettle();
    }, paperType: scratch ? AppConfig.infinitePaperType : 'lined');
  }
}
