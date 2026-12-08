// The top bar shows what a finger does (moves the page or writes) as two
// segments, and tapping the other one switches it.

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'support/editor_harness.dart';

void main() {
  testEditor('the finger mode switch has both states and flips them', (h) async {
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
}
