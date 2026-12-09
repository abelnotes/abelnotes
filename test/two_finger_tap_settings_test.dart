import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';

const _key = 'app_settings_v1';

Future<AppSettingsNotifier> _boot([Map<String, dynamic>? stored]) async {
  SharedPreferences.setMockInitialValues(
      stored == null ? {} : {_key: jsonEncode(stored)});
  final n = AppSettingsNotifier();
  await n.ready;
  return n;
}

void main() {
  test('the two-finger tap is off by default', () async {
    final n = await _boot();
    expect(n.state.twoFingerTap, TwoFingerTapAction.off);
  });

  test('the choice survives a restart', () async {
    final n = await _boot();
    n.setTwoFingerTap(TwoFingerTapAction.fitPage);
    await Future<void>.delayed(Duration.zero);
    final again = AppSettingsNotifier();
    await again.ready;
    expect(again.state.twoFingerTap, TwoFingerTapAction.fitPage);
  });

  test('an unknown stored value falls back to off', () async {
    final n = await _boot({'two_finger_tap': 'teleport'});
    expect(n.state.twoFingerTap, TwoFingerTapAction.off);
  });
}
