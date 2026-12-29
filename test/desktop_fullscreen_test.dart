import 'package:abelnotes/core/services/desktop_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('F11 toggles fullscreen once per press, other keys pass', (t) async {
    final calls = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('handwriter/window'), (c) async {
      calls.add(c.method);
      return false;
    });
    HardwareKeyboard.instance.addHandler(DesktopWindow.handleKey);
    addTearDown(() => HardwareKeyboard.instance.removeHandler(DesktopWindow.handleKey));
    await t.sendKeyDownEvent(LogicalKeyboardKey.f11);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.f11);
    await t.sendKeyUpEvent(LogicalKeyboardKey.f11);
    await t.sendKeyEvent(LogicalKeyboardKey.keyP);
    expect(calls, DesktopWindow.canFullScreen ? ['toggleFullScreen'] : isEmpty);
  });
}
