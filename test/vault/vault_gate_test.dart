// The screen shown when the keyring does not give the key, and encryption
// switching this device's files along with the library.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';
import 'package:abelnotes/features/e2e/vault_gate.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

class _Ring implements VaultKeyStore {
  final kept = <String, String>{};
  @override
  Future<String?> read(String name) async => kept[name];
  @override
  Future<void> write(String name, String value) async => kept[name] = value;
}

void main() {
  final skip = !LocalVault.available;
  for (final size in const [Size(360, 640), Size(1280, 800)]) {
    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('asks, refuses a wrong passphrase, opens ($locale $size)',
          (t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        t.platformDispatcher.localesTestValue = [locale];
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        LocalVault.forgetKey();
        addTearDown(LocalVault.forgetKey);
        SharedPreferences.setMockInitialValues({});
        E2eKeyFile.pbkdf2Iterations = 2;
        final ring = _Ring();
        final tmp = Directory.systemTemp.createTempSync('vault_gate');
        addTearDown(() => tmp.deleteSync(recursive: true));
        const pass = 'correct horse battery';
        late VaultKeeper keeper;
        await t.runAsync(() async {
          final made = await E2eKeyFile.create(pass);
          final first = VaultKeeper(keys: ring);
          await first.start(tmp.path);
          await first.turnOn(made.key, made.file);
          ring.kept.clear();
          LocalVault.forgetKey();
          keeper = VaultKeeper(keys: ring);
          expect(await keeper.start(tmp.path), isFalse);
        });
        var open = 0;
        await t.pumpWidget(VaultGate(
            keeper: keeper,
            base: tmp.path,
            ownDirs: const [],
            onOpen: () => open++));
        await t.pump();
        expect(t.takeException(), isNull);
        final l10n =
            AppLocalizations.of(t.element(find.byType(TextField).first));
        Future<void> tap(String label) async {
          await t.ensureVisible(find.text(label));
          await t.runAsync(() async {
            await t.tap(find.text(label));
            await Future<void>.delayed(const Duration(milliseconds: 150));
          });
          await t.pump();
        }

        await t.enterText(find.byType(TextField), 'not this one');
        await tap(l10n.e2eUnlock);
        expect(find.text(l10n.e2eWrongSecret), findsOneWidget);
        await tap(l10n.vaultRetry);
        expect(find.text(l10n.vaultStillLocked), findsOneWidget);
        expect(open, 0);
        await t.enterText(find.byType(TextField), pass);
        await tap(l10n.e2eUnlock);
        expect(open, 1);
        expect(LocalVault.sealing, isTrue);
        expect(base64.decode(ring.kept.values.first), hasLength(32));
      }, skip: skip);
    }
  }
}
