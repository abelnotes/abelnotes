// The top bar shows what a finger does (moves the page or writes) as two
// segments, and tapping the other one switches it.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import 'support/editor_harness.dart';

Map<String, Object> _stored(String settings) => {'app_settings_v1': settings};

void main() {
  testEditor('the finger mode switch has both states and flips them', (h) async {
    h.container.read(appSettingsProvider.notifier).noteStylusSeen();
    final moves = find.byTooltip('Finger moves the page');
    final writes = find.byTooltip('Finger writes');
    expect(moves, findsOneWidget);
    expect(writes, findsOneWidget);
    // On Hand a finger pans; asking it to write arms the pen.
    h.notifier.setTool(CanvasTool.pan);
    await h.tester.pump();
    await h.tester.tap(writes);
    await h.tester.pump();
    expect(h.container.read(appSettingsProvider).stylusOnlyDrawing ?? false, isFalse);
    expect(h.state.currentTool, CanvasTool.pen);
    // With the pen armed, asking it to move keeps the pen and makes touch pan.
    await h.tester.tap(moves);
    await h.tester.pump();
    expect(h.container.read(appSettingsProvider).stylusOnlyDrawing, isTrue);
    expect(h.state.currentTool, CanvasTool.pen);
  });

  testEditor('without a stylus the switch picks Hand, and the pen writes again',
      (h) async {
    AppSettings settings() => h.container.read(appSettingsProvider);
    h.notifier.setTool(CanvasTool.pen);
    await h.tester.pump();
    await h.tester.tap(find.byTooltip('Finger moves the page'));
    await h.tester.pump();
    expect(h.state.currentTool, CanvasTool.pan);
    expect(settings().stylusOnlyDrawing, isNull, reason: 'nothing stored');
    await h.tester.tap(find.byTooltip('Finger writes'));
    await h.tester.pump();
    expect(h.state.currentTool, CanvasTool.pen);
    expect(settings().fingerPans, isFalse);
  }, prefs: _stored('{}'));

  testEditor('"stylus only" left on by an older version: a finger still writes',
      (h) async {
    h.notifier.setTool(CanvasTool.pen);
    await h.tester.pump();
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    await h.settle();
    expect(h.strokeCount, 1);
    expect(find.byType(SnackBar), findsNothing);
  }, prefs: _stored('{"stylus_only_drawing":true}'));

  testEditor('a pen seen before: the finger pans, and one tap makes it write',
      (h) async {
    h.notifier.setTool(CanvasTool.pen);
    await h.tester.pump();
    final pan = h.state.panOffset;
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    await h.settle();
    expect(h.strokeCount, 0);
    expect(h.state.panOffset, isNot(pan));
    expect(find.text('Your finger moves the page, only the stylus writes'),
        findsOneWidget);
    expect(h.container.read(appSettingsProvider).fingerPanHints, 1);
    await h.settle(const Duration(seconds: 1));
    await h.tester.tap(find.text('Draw with finger'));
    await h.settle();
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    await h.settle();
    expect(h.strokeCount, 1);
  }, prefs: _stored('{"stylus_seen":true}'));

  testEditor('no hint while the pen is in use', (h) async {
    h.notifier.setTool(CanvasTool.pen);
    await h.tester.pump();
    await h.scribble(h.canvasCenter);
    await h.settle();
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    await h.settle();
    expect(h.strokeCount, 1);
    expect(find.byType(SnackBar), findsNothing);
  }, prefs: _stored('{"stylus_seen":true}'));

  testEditor('hints used up: scrolling stays quiet, picking the pen speaks',
      (h) async {
    final text = find.text('Your finger moves the page, only the stylus writes');
    h.notifier.setTool(CanvasTool.pen);
    await h.tester.pump();
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    await h.settle();
    expect(text, findsNothing);
    await h.tester.tap(find.byTooltip('Highlighter'));
    await h.settle();
    await h.scribble(h.canvasCenter, kind: PointerDeviceKind.touch);
    await h.settle();
    expect(text, findsOneWidget);
    expect(h.strokeCount, 0);
  }, prefs: _stored('{"stylus_seen":true,"finger_pan_hints":3}'));

  testEditor('on a phone the pen panel has the finger switch', (h) async {
    await h.tester.tap(find.byTooltip('Pen · P'));
    await h.settle(const Duration(milliseconds: 600));
    expect(find.text('Finger writes'), findsOneWidget);
    await h.tester.tap(find.byType(Switch).last);
    await h.settle();
    expect(h.container.read(appSettingsProvider).fingerPans, isFalse);
  }, size: const Size(360, 780), prefs: _stored('{"stylus_seen":true}'));

  testEditor('without a stylus the pen panel has no finger switch', (h) async {
    await h.tester.tap(find.byTooltip('Pen · P'));
    await h.settle(const Duration(milliseconds: 600));
    expect(find.text('Auto-shape'), findsOneWidget);
    expect(find.text('Finger writes'), findsNothing);
  }, size: const Size(360, 780), prefs: _stored('{}'));

  testEditor('on a phone held sideways the whole pen panel can be reached',
      (h) async {
    await h.tester.tap(find.byTooltip('Pen · P'));
    await h.settle(const Duration(milliseconds: 600));
    expect(h.tester.getRect(find.byType(HwToolPopup)).top, greaterThanOrEqualTo(0));
    await h.tester.ensureVisible(find.text('Finger writes'));
    await h.settle();
    await h.tester.tap(find.byType(Switch).last);
    await h.settle();
    expect(h.container.read(appSettingsProvider).fingerPans, isFalse);
  }, size: const Size(780, 360), prefs: _stored('{"stylus_seen":true}'));
}
