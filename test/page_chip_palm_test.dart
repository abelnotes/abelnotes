// A palm resting on the page chip while the pen writes must not turn the
// page; a finger tap with no pen around does.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import 'support/editor_harness.dart';

Finder _next() => find.byWidgetPredicate(
    (w) => w is Tooltip && w.message == 'Next page');

Future<void> _touchTap(EditorHarness h, Offset at) async {
  final g = await h.tester.startGesture(at, kind: PointerDeviceKind.touch, pointer: 7);
  await h.tester.pump(const Duration(milliseconds: 40));
  await g.up();
  await h.tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('the shield drops a finger tap while the pen is active', (t) async {
    var palm = true, taps = 0;
    await t.pumpWidget(_Probe(palm: () => palm, onTap: () => taps++));
    final at = t.getCenter(find.byType(GestureDetector).last);
    await t.tapAt(at, kind: PointerDeviceKind.touch);
    expect(taps, 0, reason: 'finger with the pen active');
    await t.tapAt(at, kind: PointerDeviceKind.stylus);
    expect(taps, 1, reason: 'the pen itself always taps');
    await t.tapAt(at, kind: PointerDeviceKind.mouse);
    expect(taps, 2, reason: 'a mouse is never a palm');
    palm = false;
    await t.tapAt(at, kind: PointerDeviceKind.touch);
    expect(taps, 3, reason: 'finger with no pen around');
  });

  testEditor('a finger on the chip turns the page when no pen is around', (h) async {
    h.notifier.addPage();
    h.notifier.goToPage(0);
    await h.tester.pump(const Duration(milliseconds: 300));
    await _touchTap(h, h.tester.getCenter(_next()));
    expect(h.state.currentPageIndex, 1);
  });

  testEditor('a palm on the chip while the pen writes is ignored', (h) async {
    h.notifier.addPage();
    h.notifier.goToPage(0);
    await h.tester.pump(const Duration(milliseconds: 300));
    final c = h.canvasCenter;
    // A first stroke: the "fingers now move the page" notice comes and goes.
    final first = await h.tester.startGesture(c, kind: PointerDeviceKind.stylus, pointer: 2);
    await first.moveTo(c + const Offset(30, 0));
    await first.up();
    await h.tester.pump(const Duration(milliseconds: 300));
    for (final m in h.tester.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))) {
      m.removeCurrentSnackBar();
    }
    await h.tester.pump(const Duration(milliseconds: 300));
    final pen = await h.tester.startGesture(c, kind: PointerDeviceKind.stylus, pointer: 3);
    for (var i = 1; i <= 6; i++) {
      await pen.moveTo(c + Offset(i * 8.0, 0));
      await h.tester.pump(const Duration(milliseconds: 16));
    }
    await _touchTap(h, h.tester.getCenter(_next()));
    expect(h.state.currentPageIndex, 0, reason: 'palm while the pen is down');
    await pen.up();
    await h.tester.pump(const Duration(milliseconds: 100));
    await _touchTap(h, h.tester.getCenter(_next()));
    expect(h.state.currentPageIndex, 0, reason: 'palm right after the pen lifted');
    // A second later the finger is a finger again.
    await h.tester.runAsync(() => Future.delayed(const Duration(milliseconds: 1100)));
    await _touchTap(h, h.tester.getCenter(_next()));
    expect(h.state.currentPageIndex, 1);
  });
}

class _Probe extends StatelessWidget {
  const _Probe({required this.palm, required this.onTap});
  final bool Function() palm;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => MaterialApp(
        home: HwPalmShield(
          palmActive: palm,
          child: Center(
            child: Builder(
              builder: (ctx) => GestureDetector(
                onTap: HwPalmShield.guard(ctx, onTap),
                child: const SizedBox(width: 80, height: 80, child: ColoredBox(color: Color(0xFF888888))),
              ),
            ),
          ),
        ),
      );
}

