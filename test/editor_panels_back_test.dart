// Back and Escape close an open panel before anything else, and notices sit
// above the dock on a phone.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/canvas/presentation/canvas_screen.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import 'support/editor_harness.dart';

Future<void> _openPages(EditorHarness h) async {
  await h.tester.tapAt(h.tester.getCenter(find.byType(HwPageChip)),
      kind: PointerDeviceKind.mouse);
  await h.tester.pump(const Duration(milliseconds: 300));
  expect(find.byType(HwPagePanel), findsOneWidget);
}

void main() {
  testEditor('Back closes the pages panel and stays in the notebook', (h) async {
    await _openPages(h);
    await h.tester.binding.handlePopRoute();
    await h.tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(HwPagePanel), findsNothing);
    expect(find.byType(CanvasScreen), findsOneWidget);
  });

  testEditor('Escape closes the pages panel', (h) async {
    await _openPages(h);
    await h.tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await h.tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(HwPagePanel), findsNothing);
  });

  testEditor('a notice does not cover the dock or the page chip', (h) async {
    ScaffoldMessenger.of(h.tester.element(find.byType(HwPageChip)))
        .showSnackBar(const SnackBar(content: Text('notice')));
    await h.tester.pump();
    await h.tester.pump(const Duration(seconds: 1));
    final bar = h.tester.getRect(find.text('notice'));
    expect(bar.bottom, lessThan(h.tester.getRect(find.byType(HwFloatingDock)).top));
    expect(bar.bottom, lessThan(h.tester.getRect(find.byType(HwPageChip)).top));
  }, size: const Size(400, 860));
}
