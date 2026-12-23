import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

Widget _app(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  Future<void> pumpDock(WidgetTester tester,
      {required bool showLaser, void Function(CanvasTool, PointerDeviceKind)? onToolChanged}) {
    onToolChanged ??= (_, __) {};
    return tester.pumpWidget(_app(HwFloatingDock(
      currentTool: CanvasTool.pen,
      onToolChanged: onToolChanged,
      onActiveTap: (_) {},
      activeInkColor: const Color(0xFF000000),
      quickPens: PenPreset.defaultsFor(CanvasTool.pen),
      onQuickPenTap: (_) {},
      onQuickPenSecondary: (_, __) {},
      position: DockPosition.bottom,
      showLaser: showLaser,
    )));
  }

  testWidgets('showLaser false hides the laser button', (tester) async {
    await pumpDock(tester, showLaser: false);
    expect(find.byTooltip('Laser'), findsNothing);
  });

  testWidgets('showLaser true shows the laser button and tapping selects it',
      (tester) async {
    final tools = <CanvasTool>[];
    await pumpDock(tester,
        showLaser: true,
        onToolChanged: (tool, _) => tools.add(tool));
    expect(find.byTooltip('Laser'), findsOneWidget);
    await tester.tap(find.byTooltip('Laser'));
    expect(tools, [CanvasTool.laser]);
  });

  test('metricsFor with extraButtons is wider', () {
    final normal = HwFloatingDock.metricsFor(1000.0);
    final withLaser = HwFloatingDock.metricsFor(1000.0, extraButtons: 1);
    expect(withLaser.extent, greaterThan(normal.extent));
  });

  test('laserInDock round-trips through settings', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(appSettingsProvider).laserInDock, isFalse);

    c.read(appSettingsProvider.notifier).setLaserInDock(true);
    expect(c.read(appSettingsProvider).laserInDock, isTrue);

    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString('app_settings_v1')!) as Map<String, dynamic>;
    expect(stored['laser_in_dock'], isTrue);

    final restarted = ProviderContainer();
    addTearDown(restarted.dispose);
    restarted.read(appSettingsProvider);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
      if (restarted.read(appSettingsProvider).laserInDock) break;
    }
    expect(restarted.read(appSettingsProvider).laserInDock, isTrue);
  });
}