import 'package:abelnotes/core/services/honor_swipe_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('abelnotes/honor_swipe_settings');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('reads enabled, disabled and unknown separately', () async {
    for (final value in <Object?>[true, false, null, '1']) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'pageTurningEnabled');
        return value;
      });
      expect(await HonorSwipeSettings.pageTurningEnabled(),
          value is bool ? value : null);
    }
  });

  test('open settings reports native success or failure', () async {
    for (final value in [true, false]) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'openSettings');
        return value;
      });
      expect(await HonorSwipeSettings.openSettings(), value);
    }
  });

  test('platform failures and missing bridge are safe', () async {
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'denied');
    });
    expect(await HonorSwipeSettings.pageTurningEnabled(), isNull);
    expect(await HonorSwipeSettings.openSettings(), isFalse);
    messenger.setMockMethodCallHandler(channel, null);
    expect(await HonorSwipeSettings.pageTurningEnabled(), isNull);
    expect(await HonorSwipeSettings.openSettings(), isFalse);
  });

  test('other platforms do not call the Android bridge', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    messenger.setMockMethodCallHandler(channel, (_) async =>
        fail('non-Android platform must not call channel'));
    expect(await HonorSwipeSettings.pageTurningEnabled(), isNull);
    expect(await HonorSwipeSettings.openSettings(), isFalse);
  });
}
