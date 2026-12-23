// The system Back in Settings on a phone: a section goes back to the list of
// sections first, and only then out of Settings.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/screens/settings_screen.dart';

Future<void> _open(WidgetTester tester, {String? section}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => SettingsScreenV2(initialSection: section))),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Back leaves a section for the list, then Settings', (tester) async {
    await _open(tester);
    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    expect(find.text('Shortcuts'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Shortcuts'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreenV2), findsNothing);
  });

  testWidgets('a section opened directly goes straight back', (tester) async {
    await _open(tester, section: 'general');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreenV2), findsNothing);
  });

  testWidgets('the list keeps no section highlighted after Back', (tester) async {
    await _open(tester);
    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final decorated = find.ancestor(
        of: find.text('General'), matching: find.byType(Container));
    final colors = tester
        .widgetList<Container>(decorated)
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.color)
        .whereType<Color>()
        .where((c) => c.a > 0);
    expect(colors, isEmpty);
  });

  testWidgets('a switch sits beside its title on a phone', (tester) async {
    await _open(tester, section: 'input');
    final title = tester.getRect(find.text('Stylus only'));
    final sw = tester.getRect(find.byType(HwSwitch).first);
    // Beside the text block, not on a line below it.
    expect(sw.center.dy, lessThan(title.bottom + 30));
    expect(sw.left, greaterThan(title.right));
  });
}
