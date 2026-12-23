// The notice a second browser tab shows while another one has the library.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/platform/web_tab.dart';
import 'package:abelnotes/features/app_update/web_tab_screen.dart';
import 'package:abelnotes/l10n/app_localizations_en.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';

void main() {
  final l = AppLocalizationsEn();
  for (final (state, text, usable) in [
    (WebTabState.elsewhere, l.webTabBody, true),
    (WebTabState.asking, l.webTabSaving, false),
    (WebTabState.refused, l.webTabRefused, true),
  ]) {
    testWidgets('$state says why and offers the way on', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var used = 0;
      await tester.pumpWidget(ProviderScope(
          child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: WebTabApp(state: state, onUse: () => used++))));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      await tester.ensureVisible(find.byType(HwButton));
      await tester.tap(find.byType(HwButton));
      expect(used, usable ? 1 : 0);
      expect(tester.takeException(), isNull);
    });
  }
}
