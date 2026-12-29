import 'dart:async';

import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/platform/io.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// OS-level window control for desktop, backed by our own runner code
/// instead of a plugin.
///
/// History: presentation mode first used the `window_manager` package for
/// fullscreen, but its Linux side hooks GTK window signals and raced the
/// embedder during window teardown — closing the app crashed with
/// "invalid unclassed pointer in cast to 'FlView'" GTK criticals. The
/// replacement is a ~20-line method channel in `linux/runner/
/// my_application.cc` (same infrastructure the pen-pressure bridge already
/// uses) calling plain `gtk_window_fullscreen()` — nothing new is attached
/// to the window lifecycle, so quitting while fullscreen can't race.
///
/// Windows/macOS: currently a silent no-op — presentation mode there hides
/// the in-app chrome only. Wire the equivalent runner-side call when those
/// desktops become a launch target.
class DesktopWindow {
  static const MethodChannel _channel = MethodChannel('handwriter/window');

  /// Whether the window can go fullscreen (Linux only, see above).
  static bool get canFullScreen => !kIsWeb && Platform.isLinux;

  /// Returns whether the window was fullscreen before.
  static Future<bool> setFullScreen(bool enabled) => _call('setFullScreen', enabled);

  /// F11 and Ctrl+Shift+N (new window) anywhere in the app, also inside
  /// dialogs and text fields.
  static void listenForKeys() {
    if (canFullScreen) HardwareKeyboard.instance.addHandler(handleKey);
  }

  @visibleForTesting
  static bool handleKey(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event.logicalKey == LogicalKeyboardKey.keyN &&
        keys.isControlPressed &&
        keys.isShiftPressed) {
      if (event is KeyDownEvent) unawaited(AppWindows.openInNewWindow());
      return true;
    }
    if (event.logicalKey != LogicalKeyboardKey.f11) return false;
    if (event is KeyDownEvent) unawaited(_call('toggleFullScreen'));
    return true;
  }

  static Future<bool> _call(String method, [Object? args]) async {
    if (!canFullScreen) return false;
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on MissingPluginException {
      return false; // Older runner build without the channel — chrome-only.
    }
  }
}
