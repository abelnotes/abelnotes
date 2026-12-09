// A two-finger double-tap fits the page when the setting asks for it, never
// undoes twice on the way, and does nothing while the setting is off.

import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/editor_harness.dart';

Map<String, Object> _prefs(String action) => {
      'app_settings_v1': jsonEncode({'two_finger_tap': action}),
    };

Future<void> twoFingerTap(EditorHarness h) async {
  // away from the ink, so the fingers land on empty paper
  final c = h.canvasCenter + const Offset(-300, 200);
  final g1 = await h.tester
      .startGesture(c + const Offset(-40, 0), kind: PointerDeviceKind.touch);
  final g2 = await h.tester
      .startGesture(c + const Offset(40, 0), kind: PointerDeviceKind.touch);
  await h.tester.pump(const Duration(milliseconds: 60));
  await g1.up();
  await g2.up();
  await h.tester.pump(const Duration(milliseconds: 80));
}

Future<void> doubleTwoFingerTap(EditorHarness h) async {
  await twoFingerTap(h);
  await twoFingerTap(h);
  await h.tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testEditor('fit whole page: the double-tap zooms out to the whole page',
      prefs: _prefs('fitPage'), (h) async {
    h.notifier.zoomBy(2.5);
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.state.zoom, greaterThan(1.5));
    await doubleTwoFingerTap(h);
    expect(h.state.zoom, closeTo(1.0, 1e-6));
  });

  testEditor('page width: the double-tap goes to the default view',
      prefs: _prefs('fitWidth'), (h) async {
    final home = h.notifier.defaultZoom();
    h.notifier.zoomBy(2.5);
    await h.tester.pump(const Duration(milliseconds: 100));
    await doubleTwoFingerTap(h);
    expect(h.state.zoom, closeTo(home, 1e-6));
  });

  testEditor('off (the default): the double-tap leaves the zoom alone',
      (h) async {
    h.notifier.zoomBy(2.5);
    await h.tester.pump(const Duration(milliseconds: 100));
    final z = h.state.zoom;
    await doubleTwoFingerTap(h);
    expect(h.state.zoom, z);
  });

  testEditor('the double-tap does not undo the last stroke',
      prefs: _prefs('fitPage'), (h) async {
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    expect(h.strokeCount, 1);
    // fingers right after the pen would count as a palm
    await h.tester.pump(const Duration(seconds: 1));
    await doubleTwoFingerTap(h);
    expect(h.strokeCount, 1, reason: 'a double-tap must not undo');
  });
}
