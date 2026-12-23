// The eraser circle on screen is the area it erases (#54).

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';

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
}
