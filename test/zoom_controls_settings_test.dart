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
  test('the zoom controls are off by default', () async {
    final n = await _boot();
    expect(n.state.zoomControls, isFalse);
  });

  test('the choices survive a restart', () async {
    final n = await _boot();
    n.setZoomControls(true);
    await Future<void>.delayed(Duration.zero);
    final again = AppSettingsNotifier();
    await again.ready;
    expect(again.state.zoomControls, isTrue);
  });
}
