// Gestures of a known Android pen: what the channel accepts, what each action
// does in the editor, and the saved choice.

import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/services/pen_key_channel.dart';

import 'support/editor_harness.dart';

const _pen = {
  'name': 'Test pen',
  'gestures': ['doubleTap', 'swipeUp', 'swipeDown'],
};

Future<void> send(EditorHarness h, Object? args) async {
  await h.tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'abelnotes/pen_keys',
      const StandardMethodCodec().encodeMethodCall(MethodCall('gesture', args)),
      (_) {});
  await h.tester.pump(const Duration(milliseconds: 50));
}

Future<void> gesture(EditorHarness h, PenGesture g) =>
    send(h, {..._pen, 'gesture': g.name});

void main() {
  testEditor('defaults: double tap erases, swipes change the width', (h) async {
    final w = h.state.toolSettings.strokeWidth;
    await gesture(h, PenGesture.swipeUp);
    expect(h.state.toolSettings.strokeWidth, greaterThan(w));
    expect(find.textContaining('px'), findsWidgets);
    await gesture(h, PenGesture.swipeDown);
    await gesture(h, PenGesture.swipeDown);
    expect(h.state.toolSettings.strokeWidth, lessThan(w));
    for (var i = 0; i < 30; i++) {
      await gesture(h, PenGesture.swipeDown);
    }
    expect(h.state.toolSettings.strokeWidth, 0.5);

    await gesture(h, PenGesture.doubleTap);
    expect(h.state.currentTool, h.notifier.lastEraserMode);
    final d = h.state.toolSettings.eraserRadius;
    await gesture(h, PenGesture.swipeUp);
    expect(h.state.toolSettings.eraserRadius, greaterThan(d));
    await gesture(h, PenGesture.doubleTap);
    expect(h.state.currentTool, CanvasTool.pen);
    expect(h.state.toolSettings.strokeWidth, 0.5);
    expect(h.container.read(appSettingsProvider).gesturePen?.name, 'Test pen');
  });

  testEditor('on Hand, which has no width, a swipe changes nothing', (h) async {
    final w = h.state.toolSettings.strokeWidth;
    h.notifier.setTool(CanvasTool.pan);
    await h.tester.pump();
    await gesture(h, PenGesture.swipeUp);
    expect(h.state.currentTool, CanvasTool.pan);
    h.notifier.setTool(CanvasTool.pen);
    expect(h.state.toolSettings.strokeWidth, w);
  });

  testEditor('undo and redo can be picked; nothing happens mid-stroke', (h) async {
    h.container.read(appSettingsProvider.notifier)
      ..setPenGesture(PenGesture.swipeUp, PenGestureAction.redo)
      ..setPenGesture(PenGesture.swipeDown, PenGestureAction.undo);
    final g = await h.tester.startGesture(h.canvasCenter, kind: PointerDeviceKind.stylus);
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(8, i.isEven ? 6 : -4));
      await h.tester.pump(const Duration(milliseconds: 16));
    }
    await gesture(h, PenGesture.doubleTap);
    expect(h.state.currentTool, CanvasTool.pen, reason: 'the tip is down');
    await g.up();
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.strokeCount, 1);
    await gesture(h, PenGesture.swipeDown);
    expect(h.strokeCount, 0);
    await gesture(h, PenGesture.swipeUp);
    expect(h.strokeCount, 1);
  });

  testEditor('malformed and unknown gestures are ignored', (h) async {
    for (final a in [null, 'x', {..._pen}, {..._pen, 'gesture': 'squeeze'}, {'gesture': 'doubleTap'}]) {
      await send(h, a);
    }
    expect(h.state.currentTool, CanvasTool.pen);
  });

  test('the pen and the picked actions survive a restart; unknown ones fall back', () async {
    SharedPreferences.setMockInitialValues({});
    final n = AppSettingsNotifier();
    await n.ready;
    expect(n.state.gesturePen, isNull);
    n.noteGesturePen(GesturePen.from(_pen)!);
    n.setPenGesture(PenGesture.doubleTap, PenGestureAction.undo);
    await Future<void>.delayed(Duration.zero);
    final again = AppSettingsNotifier();
    await again.ready;
    expect(again.state.gesturePen, GesturePen.from(_pen));
    expect(again.state.penGestures[PenGesture.doubleTap], PenGestureAction.undo);

    SharedPreferences.setMockInitialValues({
      'app_settings_v1': jsonEncode({'pen_gestures': {'doubleTap': 'explode'}, 'gesture_pen': 3}),
    });
    final odd = AppSettingsNotifier();
    await odd.ready;
    expect(odd.state.penGestures, defaultPenGestureActions);
    expect(odd.state.gesturePen, isNull);
  });
}
