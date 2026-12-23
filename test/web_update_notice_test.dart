import 'package:abelnotes/core/platform/web_update.dart';
import 'package:abelnotes/features/app_update/web_update_notice.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Update implements WebUpdate {
  late void Function() ready;
  bool settled = true;
  int reloads = 0;

  @override
  void watch(void Function() onReady) => ready = onReady;
  @override
  bool settledFor(Duration quiet) => settled;
  @override
  bool storageFailed = false;
  @override
  bool mayReloadAlone = true;
  @override
  void reload() => reloads++;
}

void main() {
  late _Update update;
  late bool busy;
  final navigator = GlobalKey<NavigatorState>();
  const ready = 'A new version of AbelNotes is ready.';

  Future<void> open(WidgetTester tester) async {
    update = _Update();
    busy = false;
    final variant = HwThemeVariant.values.first;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        navigatorKey: navigator,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => HwThemeScope(
            palette: hwPaletteFor(variant), variant: variant, child: child!),
        home: WebUpdateNotice(
          update: update,
          appBusy: () => busy,
          child: const Scaffold(
              body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(width: 200, child: TextField()))),
        ),
      ),
    ));
  }

  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('an idle library reloads once, after a quiet moment',
      (tester) async {
    await open(tester);
    await wait(tester, 10);
    expect(update.reloads, 0);
    update.ready();
    update.ready();
    await wait(tester, 2);
    await tester.tapAt(const Offset(400, 300));
    await wait(tester, 3);
    expect(update.reloads, 0);
    await wait(tester, 20);
    expect(update.reloads, 1);
    expect(find.text(ready), findsNothing);
  });

  testWidgets('an open notebook is never reloaded, the library after it is',
      (tester) async {
    await open(tester);
    navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    update.ready();
    await wait(tester, 200);
    expect(update.reloads, 0);
    navigator.currentState!.pop();
    busy = true; // still saving
    await wait(tester, 10);
    expect(update.reloads, 0);
    busy = false;
    await wait(tester, 2);
    expect(update.reloads, 1);
  });

  testWidgets('a long sync brings the card; Reload waits for it to end',
      (tester) async {
    await open(tester);
    busy = true;
    update.ready();
    await wait(tester, 62);
    expect(find.text(ready), findsOneWidget);
    await tester.tap(find.text('Reload'));
    await wait(tester, 5);
    expect(find.textContaining('Updating'), findsOneWidget);
    expect(update.reloads, 0);
    busy = false;
    await wait(tester, 1);
    expect(update.reloads, 1);
  });

  testWidgets('typing holds it, Later stops it', (tester) async {
    await open(tester);
    await tester.tap(find.byType(TextField));
    update.ready();
    await wait(tester, 62);
    expect(update.reloads, 0);
    await tester.tap(find.text('Later'));
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(tester, 120);
    expect(update.reloads, 0);
    expect(find.text(ready), findsNothing);
  });

  testWidgets('unsaved writes and a second reload are left alone',
      (tester) async {
    await open(tester);
    update.storageFailed = true;
    update.ready();
    await wait(tester, 120);
    expect(update.reloads, 0);
    expect(find.text(ready), findsNothing);
    update
      ..storageFailed = false
      ..mayReloadAlone = false;
    await wait(tester, 62);
    expect(update.reloads, 0);
    expect(find.text(ready), findsOneWidget);
  });
}
