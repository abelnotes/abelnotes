import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/features/e2e/e2e_ui.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_remote_store.dart';
import 'e2e_controller_test.dart' show MemoryVault;

void main() {
  for (final lang in ['en', 'it', 'de', 'ru', 'ja']) {
    testWidgets('the library says how far encryption is and that closing is '
        'fine ($lang)', (t) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      E2eKeyFile.pbkdf2Iterations = 1000;
      final fake = FakeRemoteStore();
      final c = E2eController(fake, vault: MemoryVault());
      await t.runAsync(() async {
        await c.check();
        await c.enable('correct horse battery');
      });
      await t.pumpWidget(ProviderScope(
        overrides: [
          backendStoreProvider.overrideWithValue(fake),
          e2eControllerProvider.overrideWith((_) => c),
        ],
        child: MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: E2eLockedNotice()),
        ),
      ));
      await t.pump();
      final l10n = AppLocalizations.of(t.element(find.byType(E2eLockedNotice)));
      c.progress.value = (120, 3223, 0.345);
      await t.pump();
      expect(find.text(l10n.e2eMigratingDesc(120, 3223)), findsOneWidget);
      expect(find.textContaining('34'), findsOneWidget);
      expect(find.text(l10n.e2ePassHint), findsOneWidget);
      c.progress.value = null;
      await t.pump();
      expect(find.text(l10n.e2ePassWaiting), findsOneWidget);
      await t.runAsync(() => c.setState(E2eState.on));
      c.trashNote.value = true;
      await t.pump();
      expect(find.text(l10n.e2eTrashBody), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
