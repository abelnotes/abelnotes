import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/honor_swipe_warning.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final variant in HwThemeVariant.values) {
    testWidgets('HONOR warning fits narrow and wide layouts in $variant',
        (tester) async {
      final palette = switch (variant) {
        HwThemeVariant.dark => HwPalette.dark,
        HwThemeVariant.light => HwPalette.light,
        HwThemeVariant.paper => HwPalette.paper,
      };
      var opens = 0;
      for (final width in [280.0, 720.0]) {
        await tester.pumpWidget(MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildHwThemeData(variant),
          home: HwThemeScope(
            palette: palette,
            variant: variant,
            child: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: SingleChildScrollView(
                  child: SizedBox(
                    width: width,
                    child: HonorSwipeWarning(onOpen: () => opens++),
                  ),
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        final title = find.text('Свайпы стилуса отключены');
        final button = find.widgetWithText(FilledButton, 'Открыть настройки HONOR');
        expect(title, findsOneWidget);
        expect(button, findsOneWidget);
        expect(tester.getTopLeft(button).dy, greaterThan(tester.getBottomLeft(title).dy));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(opens, 2);
    });
  }
}
