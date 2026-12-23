// A notebook this device does not hold says it is being downloaded, and how
// far; one it holds only says it is opening.
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/services/notebook_opener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opening, then downloading, then how far', (t) async {
    final progress = ValueNotifier<Map<String, ({int done, int total})>>({});
    await t.pumpWidget(MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Center(
          child: Card(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: OpenProgress(progress: progress, id: 'nb')))),
    ));
    expect(find.text('Apertura taccuino…'), findsOneWidget);

    progress.value = {'other': (done: 1, total: 2)};
    await t.pump();
    expect(find.text('Apertura taccuino…'), findsOneWidget);

    progress.value = {'nb': (done: 0, total: 0)};
    await t.pump();
    expect(find.text('Apertura taccuino…'), findsNothing);
    expect(find.text('Scaricamento taccuino…'), findsOneWidget);
    expect(find.text('0 / 0'), findsNothing);

    progress.value = {'nb': (done: 12, total: 64)};
    await t.pump();
    expect(find.text('12 / 64'), findsOneWidget);
    expect(
        t
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .value,
        12 / 64);
  });
}
