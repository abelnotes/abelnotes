// The eraser circle on screen is the area it erases (#54).

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/editor_harness.dart';

void main() {
  testEditor('the pen button preview uses the eraser size, not the pen one',
      (h) async {
    h.notifier.setTool(CanvasTool.eraserStandard);
    h.notifier.setEraserSize(EraserSize.small);
    h.notifier.setTool(CanvasTool.pen);
    expect(h.notifier.eraserRadiusFor(CanvasTool.eraserStandard),
        eraserSizeToRadius(EraserSize.small));
  });

  testEditor('a fast eraser drag erases the strokes between two samples',
      (h) async {
    final c = h.canvasCenter;
    for (final dy in [-60.0, -20.0, 20.0, 60.0]) {
      await h.drag([for (var x = -120.0; x <= 120; x += 6) c + Offset(x, dy)],
          kind: PointerDeviceKind.stylus);
    }
    expect(h.strokeCount, 4);
    h.notifier.setTool(CanvasTool.eraserStroke);
    await h.tester.pump();
    // Two samples only, far apart: before, nothing between them was erased.
    await h.drag([c + const Offset(0, -100), c + const Offset(0, 100)],
        kind: PointerDeviceKind.stylus);
    expect(h.strokeCount, 0);
  });

  testEditor('one long eraser move equals many short ones', (h) async {
    final s0 = h.state;
    final page = s0.currentPage!;
    ContentElement line(int i) => ContentElement.stroke(
          id: 'l$i',
          zIndex: i,
          data: StrokeData(points: [
            for (var x = 0.0; x <= 400; x += 2)
              StrokePoint(x: 60 + x, y: 60 + i * 9 + x * .1),
          ]),
        );
    final full = page.copyWith(
        layers: page.layers
            .copyWith(content: [for (var i = 0; i < 40; i++) line(i)]));
    const from = Offset(100, 80), to = Offset(380, 400);
    final r = h.notifier.eraserRadiusFor(CanvasTool.eraserStandard);
    final n = ((to - from).distance / r).floor();

    List<List<StrokePoint>> erase(List<Offset> moves) {
      h.notifier.state = s0.copyWith(
          currentTool: CanvasTool.eraserStandard,
          pages: {...s0.pages, s0.currentPageFileName: full});
      h.notifier.startStroke(moves.first, .5);
      for (final m in moves.skip(1)) {
        h.notifier.continueStroke(m, .5);
      }
      h.notifier.endStroke();
      return [
        for (final e in h.content)
          if (e is StrokeElement) e.data.points,
      ];
    }

    final many = erase([
      from,
      for (var i = 1; i <= n; i++) Offset.lerp(from, to, i / (n + 1))!,
      to,
    ]);
    final one = erase([from, to]);
    expect(one, many);
    expect(one.length, greaterThan(40));
  });
}
