import 'package:flutter/services.dart';

/// Keeps the FOSS Android app from being frozen while the browser is in
/// front; nothing to do on any other build. Never throws: without it the
/// sign-in still completes once the user comes back to the app.
class SignInKeepAlive {
  static const _channel = MethodChannel('abelnotes/sign_in');

  static Future<void> start() => _call('start');
  static Future<void> stop() => _call('stop');

  static Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }
}
