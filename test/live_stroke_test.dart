// The stroke under the pen keeps the part new samples cannot change; at every
// length it must look exactly as the same stroke drawn from scratch.

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

const _page = PageData(
    pageId: 'p',
    pageNumber: 1,
    width: 300,
    height: 300,
    layers: RenderingLayers(background: BackgroundLayer(type: 'blank')));

StrokePoint _sample(Random rnd, int i) => StrokePoint(
    x: 150 + 110 * cos(i * 0.07) + rnd.nextDouble() * 3,
    y: 150 + 90 * sin(i * 0.11) + rnd.nextDouble() * 3,
    pressure: (0.5 + 0.4 * sin(i * 0.13)).clamp(0.0, 1.0),
    timestamp: i * 7);

Future<Uint8List> _paint(String tool, {List<StrokePoint>? live, List<StrokePoint>? whole, double zoom = 1.5}) async {
  final page = whole == null
      ? _page
      : _page.copyWith(
          layers: _page.layers.copyWith(content: [
          ContentElement.stroke(
              id: 's',
              zIndex: 1,
              data: StrokeData(
                  points: whole,
                  toolType: tool,
                  isHighlighter: tool == 'highlighter',
                  color: 0xFF103080,
                  baseWidth: 3)),
        ]));
  final rec = ui.PictureRecorder();
  CanvasRenderEngine(
    pageData: page,
    zoom: zoom,
    activeStrokeGetter: () => live,
    activeToolType: tool,
    activeColor: 0xFF103080,
    activeWidth: 3,
  ).paint(Canvas(rec), const Size(300, 300));
  final img = await rec.endRecording().toImage(300, 300);
  final bytes = (await img.toByteData())!.buffer.asUint8List();
  img.dispose();
  return bytes;
}

void main() {
  for (final tool in ['pen', 'ballpoint', 'brush', 'calligraphy', 'highlighter']) {
    test('$tool: growing stroke equals the finished one', () async {
      final rnd = Random(tool.length);
      final points = <StrokePoint>[];
      while (points.length < 260) {
        // Frames carry one or more samples.
        for (var k = 1 + rnd.nextInt(6); k > 0; k--) {
          points.add(_sample(rnd, points.length));
        }
        // Whole-pixel input: the last samples are smoothed again each frame.
        for (var i = max(0, points.length - 12); i < points.length; i++) {
          points[i] = points[i].copyWith(x: points[i].x + 0.1);
        }
        final live = await _paint(tool, live: points);
        expect(live, await _paint(tool, whole: List.of(points)), reason: '${points.length} samples');
      }
      // Zoom under the pen, then another stroke of the same length.
      expect(await _paint(tool, live: points, zoom: 2.1), await _paint(tool, whole: List.of(points), zoom: 2.1));
      final other = [for (var i = 0; i < points.length; i++) _sample(rnd, i + 40)];
      expect(await _paint(tool, live: other), await _paint(tool, whole: List.of(other)));
    });
  }
}
