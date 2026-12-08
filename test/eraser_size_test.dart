// The eraser circle on screen is the area it erases (#54).

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_state.dart';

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
}
