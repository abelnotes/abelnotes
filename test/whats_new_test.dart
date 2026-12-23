import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/features/app_update/update_card.dart';
import 'package:abelnotes/features/app_update/whats_new.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const title = "What's new in AbelNotes ${WhatsNew.version}";

  Future<void> open(WidgetTester tester, Map<String, Object> stored,
      {UpdateCard? above, void Function(BuildContext)? onSupport}) async {
    WhatsNewNotice.askedSupport = false;
    SharedPreferences.setMockInitialValues(stored);
    final variant = HwThemeVariant.values.first;
    await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (_, child) => HwThemeScope(
          palette: hwPaletteFor(variant), variant: variant, child: child!),
      home: UpdateCardHost(
          card: above,
          child: WhatsNewNotice(
              onSupport: onSupport,
              child: const Scaffold(body: Text('library')))),
    ));
    await tester.pumpAndSettle();
  }

  Future<String?> seen() async => (await SharedPreferences.getInstance())
      .getString(WhatsNewNotice.seenKey);

  testWidgets('after an update: once, until OK', (tester) async {
    await open(tester, {'local_mode': true});
    expect(find.text(title), findsOneWidget);
    expect(await seen(), WhatsNew.version);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);
    await open(tester,
        {'local_mode': true, WhatsNewNotice.seenKey: WhatsNew.version});
    expect(find.text(title), findsNothing);
  });

  testWidgets('the support link is there only where it may be', (tester) async {
    await open(tester, {'local_mode': true});
    expect(find.text('Support AbelNotes'), findsNothing);
    expect(WhatsNewNotice.askedSupport, isFalse);
    var opened = 0;
    await open(tester, {'local_mode': true}, onSupport: (_) => opened++);
    await tester.tap(find.text('Support AbelNotes'));
    expect(opened, 1);
    expect(WhatsNewNotice.askedSupport, isTrue);
  });

  testWidgets('a new install is told nothing', (tester) async {
    await open(tester, {});
    expect(find.text(title), findsNothing);
    expect(await seen(), WhatsNew.version);
  });

  testWidgets('waits while an update card is out', (tester) async {
    await open(tester, {'nc_server_url': 'x'},
        above: const UpdateCard(text: 'newer'));
    expect(find.text('newer'), findsOneWidget);
    expect(find.text(title), findsNothing);
    expect(await seen(), isNull);
  });

  testWidgets('fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, {'local_mode': true}, onSupport: (_) {});
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);
  });

  test('never tells about a version that is not out yet', () {
    List<int> n(String v) => v.split('.').map(int.parse).toList();
    final told = n(WhatsNew.version), app = n(AppConfig.appVersion);
    final order = [for (var i = 0; i < 3; i++) told[i].compareTo(app[i])]
        .firstWhere((c) => c != 0, orElse: () => 0);
    expect(order, lessThanOrEqualTo(0));
  });
}
