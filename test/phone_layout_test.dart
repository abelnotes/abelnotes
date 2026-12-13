// The editor on a phone: a short top bar, the page strip collapsed, and the
// rest on top of the More sheet. A tablet keeps the full bar and the strip.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/phone_quick_actions.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import 'support/editor_harness.dart';

// flutter test runs as Android, so the harness is a touch device.
void _touch(String name, Size size, Future<void> Function(EditorHarness h) body) =>
    testEditor(name, body, size: size);

Future<void> _settle(EditorHarness h) async {
  for (var i = 0; i < 12; i++) {
    await h.tester.pump(const Duration(milliseconds: 50));
  }
}

// Saves in real time: an autosave on fake timers would hold the sync lock
// past teardown.
Future<void> _save(EditorHarness h) async {
  await h.tester.runAsync(h.notifier.flushPendingWork);
  await h.tester.pump();
}

Finder _tip(String s) => find.byTooltip(s);

const _phone = Size(360, 780);
const _phoneWide = Size(780, 360);
const _tablet = Size(1280, 800);

void main() {
  _touch('a phone shows the short bar and no strip', _phone, (h) async {
    expect(find.text('Harness'), findsOneWidget);
    expect(_tip('Undo'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);
    expect(h.tester.getRect(_tip('More')).right, greaterThan(345),
        reason: 'More sits at the edge whatever the title');
    expect(_tip('Redo'), findsNothing);
    expect(_tip('Add page'), findsNothing);
    expect(find.byType(HwBottomPageStrip), findsNothing);
    await h.tester.tap(find.byType(HwPageStripHandle));
    await _settle(h);
    expect(find.byType(HwBottomPageStrip), findsOneWidget);
    final s = h.container.read(appSettingsProvider);
    expect(s.showPageStripPhone, isTrue);
    expect(s.showPageStrip, isTrue, reason: 'other layouts keep their own');
  });

  _touch('the phone sheet redoes, adds pages and switches the finger', _phone,
      (h) async {
    await h.scribble(h.canvasCenter);
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.strokeCount, 1);
    await h.tester.tap(_tip('Undo'));
    await h.tester.pump();
    await _save(h);
    expect(h.strokeCount, 0);
    await h.tester.tap(_tip('More'));
    await _settle(h);
    expect(find.byType(PhoneQuickActions), findsOneWidget);
    expect(find.text('Point at things without leaving a mark'), findsNothing);
    await h.tester.tap(find.text('Redo'));
    await h.tester.pump();
    await _save(h);
    expect(h.strokeCount, 1);
    expect(find.byType(PhoneQuickActions), findsOneWidget, reason: 'stays open');

    bool pans() => h.container.read(appSettingsProvider).fingerPans;
    expect(pans(), isFalse);
    await h.tester.tap(find.text('Finger writes'));
    await _settle(h);
    expect(pans(), isTrue);
    await h.tester.tap(find.text('Finger writes'));
    await _settle(h);
    expect(pans(), isFalse);

    await h.tester.tap(find.text('Add page'));
    await h.tester.pump();
    await _save(h);
    await _settle(h);
    expect(h.state.document.pages.length, 2);
    expect(find.byType(PhoneQuickActions), findsNothing);
  });

  _touch('on Hand, "Finger writes" also takes the pen', _phone, (h) async {
    h.notifier.setTool(CanvasTool.pan);
    await _settle(h);
    await h.tester.tap(_tip('More'));
    await _settle(h);
    await h.tester.tap(find.text('Finger writes'));
    await _settle(h);
    expect(h.state.currentTool, CanvasTool.pen);
    expect(h.container.read(appSettingsProvider).fingerPans, isFalse);
  });

  _touch('a phone on its side fits every tool in the bar', _phoneWide, (h) async {
    h.container.read(appSettingsProvider.notifier).setToolDock('bar', 0.5);
    await _settle(h);
    expect(h.tester.takeException(), isNull);
    final bar = h.tester.getRect(find.byType(HwEditorTopBar));
    for (final tool in ['Drag to move the toolbar', 'Hand · H']) {
      final r = h.tester.getRect(_tip(tool).hitTestable());
      expect(bar.contains(r.center), isTrue, reason: tool);
    }
    expect(find.byType(HwBottomPageStrip), findsNothing);
  });

  _touch('a tablet keeps the full bar and the strip', _tablet, (h) async {
    expect(_tip('Redo'), findsOneWidget);
    expect(_tip('Add page'), findsOneWidget);
    expect(find.byType(HwBottomPageStrip), findsOneWidget);
    await h.tester.tap(_tip('More'));
    await _settle(h);
    expect(find.byType(PhoneQuickActions), findsNothing);
    expect(find.text('Point at things without leaving a mark'), findsOneWidget);
  });
}
