// A pen gesture (OPPO / OnePlus broadcast here) while the Hand tool is on:
// the pen changes tool, a finger keeps panning.

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'support/editor_harness.dart';

Future<void> doubleTapPen(EditorHarness h, int mode) async {
  await h.tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'abelnotes/oplus_pencil',
      const StandardMethodCodec()
          .encodeMethodCall(MethodCall('doubleTap', {'mode': mode})),
      (_) {});
  await h.tester.pump(const Duration(milliseconds: 100));
}

Future<void> drag(EditorHarness h, PointerDeviceKind kind) async {
  final g = await h.tester.startGesture(h.canvasCenter, kind: kind);
  for (var i = 0; i < 10; i++) {
    await g.moveBy(Offset(8, i.isEven ? 6 : -4));
    await h.tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await h.tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testEditor('on Hand the pen switches to the eraser and back, a finger pans', (h) async {
    h.notifier.setTool(CanvasTool.pan);
    await h.tester.pump();
    await drag(h, PointerDeviceKind.stylus);
    expect(h.strokeCount, 1);

    await doubleTapPen(h, 1);
    expect(h.state.currentTool, h.notifier.lastEraserMode);
    expect(h.state.shownTool, CanvasTool.pan, reason: 'Hand stays on');
    expect(find.text('Eraser'), findsOneWidget, reason: 'the pen\'s tool is named');

    await drag(h, PointerDeviceKind.touch);
    expect(h.strokeCount, 1, reason: 'a finger must not erase');
    expect(h.state.currentTool, CanvasTool.pan);

    h.notifier.setPanOffset(Offset.zero);
    await doubleTapPen(h, 1);
    expect(h.state.currentTool, CanvasTool.pen, reason: 'back to the pen');
    expect(h.state.shownTool, CanvasTool.pan);
    await doubleTapPen(h, 2);
    expect(h.state.currentTool, h.notifier.lastEraserMode, reason: 'previous pen tool');
    await doubleTapPen(h, 2);
    expect(h.state.currentTool, CanvasTool.pen);
  });

  testEditor('with the pen picked the double tap switches tool as before', (h) async {
    await doubleTapPen(h, 1);
    expect(h.state.shownTool, h.notifier.lastEraserMode);
    await doubleTapPen(h, 1);
    expect(h.state.shownTool, CanvasTool.pen);
  });
}
