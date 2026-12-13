import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/features/canvas/presentation/canvas_painter_notifiers.dart';
import 'package:abelnotes/features/eink/eink_display.dart';
import 'package:abelnotes/features/eink/eink_providers.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/primitives/hw_progress.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('isEinkDevice', () {
    final cases = <(String, String, String), bool>{
      ('ONYX', 'ONYX', 'NoteAir3C'): true,
      ('Onyx International', 'BOOX', 'Tab Ultra C Pro'): true,
      ('ONYX', 'Onyx', 'Palma'): true,
      ('Bigme', 'Bigme', 'inkNote Color'): true,
      ('Meebook', 'Meebook', 'M7'): true,
      ('BOYUE', 'Likebook', 'P78'): true,
      ('PocketBook', 'PocketBook', 'InkPad Color'): true,
      ('PocketBook', 'PocketBook', 'SURFpad 4 L'): false,
      ('Hisense', 'Hisense', 'A5 Pro'): true,
      ('Hisense', 'Hisense', 'A9'): true,
      ('Hisense', 'Hisense', 'Infinity H50'): false,
      ('Xiaomi', 'Moaan', 'InkPalm 5'): true,
      ('Xiaomi', 'Xiaomi', 'InkPalm Plus'): true,
      ('Google', 'google', 'sdk_gphone64_x86_64'): false,
      ('samsung', 'samsung', 'SM-X710'): false,
      ('HONOR', 'HONOR', 'HEY2-W09'): false,
      ('', '', ''): false,
    };
    cases.forEach((k, want) {
      test('$k -> $want', () {
        expect(isEinkDevice(manufacturer: k.$1, brand: k.$2, model: k.$3),
            want);
      });
    });
  });

  test('resolveEink: On and Off ignore detection, Auto follows it', () {
    for (final detected in [true, false]) {
      expect(resolveEink(EinkSetting.on, detected: detected), isTrue);
      expect(resolveEink(EinkSetting.off, detected: detected), isFalse);
      expect(resolveEink(EinkSetting.auto, detected: detected), detected);
    }
  });

  test('einkActiveProvider combines the stored setting and detection',
      () async {
    for (final (stored, detected, want) in [
      (null, true, true),
      (null, false, false),
      ('on', false, true),
      ('off', true, false),
    ]) {
      SharedPreferences.setMockInitialValues({
        if (stored != null) 'app_settings_v1': '{"eink":"$stored"}',
      });
      final c = ProviderContainer(overrides: [
        einkDetectedProvider.overrideWith((ref) async => detected),
      ]);
      await c.read(appSettingsProvider.notifier).ready;
      await c.read(einkDetectedProvider.future);
      expect(c.read(einkActiveProvider), want,
          reason: 'stored=$stored detected=$detected');
      c.dispose();
    }
  });

  test('detection is off on the test host (not Android)', () async {
    expect(await EinkDetector.detect(), isFalse);
  });

  group('e-ink theme', () {
    final t = buildHwThemeData(HwThemeVariant.dark, eink: true);

    test('white surfaces, black text, no dimming', () {
      const p = HwPalette.einkMono;
      expect(p.eink, isTrue);
      expect(p.paper1, const Color(0xFFFFFFFF));
      expect(p.ink0, const Color(0xFF000000));
      expect(p.glass.a, 1.0);
      expect(p.scrim.a, 0.0);
      expect(t.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
      expect(t.textTheme.bodyLarge!.color, const Color(0xFF000000));
    });

    test('no shadows anywhere', () {
      const p = HwPalette.einkMono;
      expect(hwShadow1(p), isEmpty);
      expect(hwShadow2(p), isEmpty);
      expect(hwShadow3(p), isEmpty);
      expect(hwShadow2(HwPalette.paper), isNotEmpty);
      expect(t.popupMenuTheme.elevation, 0);
      expect(t.dialogTheme.elevation, 0);
      expect(t.bottomSheetTheme.modalElevation, 0);
    });

    test('route transitions take no time', () {
      for (final b in t.pageTransitionsTheme.builders.values) {
        expect(b.transitionDuration, Duration.zero);
        expect(b.reverseTransitionDuration, Duration.zero);
      }
      final normal = buildHwThemeData(HwThemeVariant.paper);
      expect(normal.pageTransitionsTheme.builders[TargetPlatform.android],
          isA<CupertinoPageTransitionsBuilder>());
    });

    test('paper lines turn darker opaque grey', () {
      final c = CanvasRenderEngine.einkLineColor(const Color(0xFFB0B8C0));
      expect(c.a, 1.0);
      expect(c.r, c.g);
      expect(c.r * 255, lessThan(0x80));
      expect(c.r * 255, greaterThan(0x50));
    });
  });

  Widget host(HwPalette p, Widget child) => MaterialApp(
        home: HwThemeScope(
          palette: p,
          variant: HwThemeVariant.paper,
          child: Scaffold(body: Center(child: child)),
        ),
      );

  testWidgets('glass is solid with a 1 px border on e-ink', (tester) async {
    await tester.pumpWidget(host(HwPalette.einkMono,
        const HwGlass(child: SizedBox(width: 100, height: 40))));
    expect(find.byType(BackdropFilter), findsNothing);
    final boxes = tester
        .widgetList<DecoratedBox>(find.descendant(
            of: find.byType(HwGlass), matching: find.byType(DecoratedBox)))
        .map((d) => d.decoration as BoxDecoration);
    expect(boxes.every((b) => b.boxShadow == null || b.boxShadow!.isEmpty),
        isTrue);
    final border = boxes.first.border as Border;
    expect(border.top.width, 1);
    expect(border.top.color, const Color(0xFF000000));

    await tester.pumpWidget(host(HwPalette.paper,
        const HwGlass(child: SizedBox(width: 100, height: 40))));
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('indeterminate spinner is still on e-ink', (tester) async {
    await tester.pumpWidget(host(HwPalette.einkMono,
        const SizedBox(width: 20, height: 20, child: HwSpinner())));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.hourglass_empty_rounded), findsOneWidget);
    // Nothing left ticking.
    expect(tester.binding.transientCallbackCount, 0);

    await tester.pumpWidget(host(HwPalette.einkMono,
        const SizedBox(width: 20, height: 20, child: HwSpinner(value: 0.5))));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(host(HwPalette.paper,
        const SizedBox(width: 20, height: 20, child: HwSpinner())));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  test('laser trail on e-ink: no per-frame fade, cleared in one step',
      () async {
    CanvasRenderEngine.einkContrast = true;
    addTearDown(() => CanvasRenderEngine.einkContrast = false);
    final n = LaserStrokeNotifier();
    addTearDown(n.dispose);
    var notifies = 0;
    n.addListener(() => notifies++);
    n.addPoint(Offset.zero, start: true);
    n.addPoint(const Offset(10, 10));
    expect(notifies, 2);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(notifies, 2, reason: 'no repaints while the trail holds');
    expect(n.points, hasLength(2));
    await Future<void>.delayed(
        const Duration(milliseconds: LaserStrokeNotifier.trailMs));
    expect(n.points, isEmpty);
    expect(notifies, 3);
  });
}
