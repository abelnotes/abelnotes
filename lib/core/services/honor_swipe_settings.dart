import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The reported system preference, not proof that the pen emits gestures.
class HonorSwipeSettings {
  static const _channel = MethodChannel('abelnotes/honor_swipe_settings');

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Null means missing or unreadable; never interpret that as disabled.
  static Future<bool?> pageTurningEnabled() async {
    final value = await _invoke('pageTurningEnabled');
    return value is bool ? value : null;
  }

  static Future<bool> openSettings() async =>
      await _invoke('openSettings') == true;

  static Future<Object?> _invoke(String method) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<Object?>(method);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
