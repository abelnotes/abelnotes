import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_state.dart' show StrokeFinish;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the armed tool survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    // Nothing picked yet: the editor falls back to pan on phones.
    expect(c.read(appSettingsProvider).lastTool, isNull);

    c.read(appSettingsProvider.notifier).setLastTool('highlighter');
    expect(c.read(appSettingsProvider).lastTool, 'highlighter');

    // Persisted, so the next launch reopens with the same tool.
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString('app_settings_v1')!) as Map<String, dynamic>;
    expect(stored['last_tool'], 'highlighter');

    final restarted = ProviderContainer();
    addTearDown(restarted.dispose);
    // The notifier loads its prefs asynchronously in its constructor.
    restarted.read(appSettingsProvider);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
      if (restarted.read(appSettingsProvider).lastTool != null) break;
    }
    expect(restarted.read(appSettingsProvider).lastTool, 'highlighter');
  });

  test('stylus-only is off unless the user asks for it', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    // Null means "finger draws"; the editor reads it as false on every
    // platform now, phones included.
    expect(c.read(appSettingsProvider).stylusOnlyDrawing, isNull);

    c.read(appSettingsProvider.notifier).setStylusOnlyDrawing(true);
    expect(c.read(appSettingsProvider).stylusOnlyDrawing, isTrue);
  });

  test('pressure width and the selected stroke finish persist across starts',
      () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(appSettingsProvider).pressureWidth, isTrue);
    expect(c.read(appSettingsProvider).strokeFinish, StrokeFinish.standard);

    c.read(appSettingsProvider.notifier)
      ..setPressureWidth(false)
      ..setStrokeFinish(StrokeFinish.short);
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString('app_settings_v1')!) as Map<String, dynamic>;
    expect(stored['pressure_width'], isFalse);
    expect(stored['stroke_finish'], 'short');
    expect(stored['stroke_continuation'], isTrue);

    final restarted = ProviderContainer();
    addTearDown(restarted.dispose);
    restarted.read(appSettingsProvider);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
      if (!restarted.read(appSettingsProvider).pressureWidth) break;
    }
    expect(restarted.read(appSettingsProvider).pressureWidth, isFalse);
    expect(
        restarted.read(appSettingsProvider).strokeFinish, StrokeFinish.short);
  });

  test('the previous stroke continuation switch keeps its timing', () async {
    for (final enabled in [false, true]) {
      SharedPreferences.setMockInitialValues({
        'app_settings_v1': jsonEncode({'stroke_continuation': enabled}),
      });
      final settings = AppSettingsNotifier();
      addTearDown(settings.dispose);
      await settings.ready;
      expect(settings.state.strokeFinish,
          enabled ? StrokeFinish.standard : StrokeFinish.immediate);
    }
  });
}
