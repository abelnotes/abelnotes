import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_remote_store.dart';

class MemoryVault implements E2eKeyVault {
  final Map<String, String> keys = {};
  @override
  Future<String?> read(String account) async => keys[account];
  @override
  Future<void> write(String account, String value) async =>
      keys[account] = value;
  @override
  Future<void> delete(String account) async => keys.remove(account);
}

/// Fails every call, like a device with no network.
class OfflineStore extends FakeRemoteStore {
  @override
  Future<String?> baselineIdentity() async => 'fake';
  @override
  Future<Uint8List> downloadFile(String remotePath,
          {int? timeoutSeconds, bool criticalVerify = false}) =>
      throw RemoteStoreException('offline', 503);
}

void main() {
  setUpAll(() => E2eKeyFile.pbkdf2Iterations = 1000);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('no key file: off, and remembered', () async {
    final fake = FakeRemoteStore();
    final c = E2eController(fake, vault: MemoryVault());
    expect(c.value.mode, E2eMode.checking);
    await c.check();
    expect(c.value.mode, E2eMode.off);
    // Offline next launch: the remembered answer stands.
    final off = E2eController(OfflineStore(), vault: MemoryVault());
    await off.check();
    expect(off.value.mode, E2eMode.off);
  });

  test('enable on one device, unlock on another', () async {
    final fake = FakeRemoteStore();
    final a = E2eController(fake, vault: MemoryVault());
    await a.check();
    final recovery = await a.enable('correct horse battery');
    expect(a.value.mode, E2eMode.unlocked);
    expect(fake.files.keys, contains('/AbelNotes/$e2eKeyFileName'));
    // Second enable refuses to replace the key file.
    await expectLater(a.enable('another passphrase'),
        throwsA(isA<RemoteStoreException>()));

    SharedPreferences.setMockInitialValues({});
    final bVault = MemoryVault();
    final b = E2eController(fake, vault: bVault);
    await b.check();
    expect(b.value.mode, E2eMode.locked);
    await expectLater(b.unlockWithPassphrase('wrong passphrase!'),
        throwsA(isA<E2eKeyException>()));
    expect(b.value.mode, E2eMode.locked);
    await b.unlockWithPassphrase('correct horse battery');
    expect(b.value.mode, E2eMode.unlocked);
    expect(b.value.key!.key, a.value.key!.key);

    // Files written by A read on B.
    final sa = EncryptedRemoteStore(fake, a.value.key, state: E2eState.on);
    final sb = EncryptedRemoteStore(fake, b.value.key, state: E2eState.on);
    await sa.uploadFile('/AbelNotes/n.abelnote', Uint8List.fromList(utf8.encode('hi')));
    expect(utf8.decode(await sb.downloadFile('/AbelNotes/n.abelnote')), 'hi');

    // A third device with only the recovery key.
    SharedPreferences.setMockInitialValues({});
    final c3 = E2eController(fake, vault: MemoryVault());
    await c3.check();
    await c3.unlockWithRecovery(recovery);
    expect(c3.value.key!.key, a.value.key!.key);

    // B relaunches: unlocked straight from its vault.
    final b2 = E2eController(fake, vault: bVault);
    await b2.check();
    expect(b2.value.mode, E2eMode.unlocked);
  });

  test('passphrase change and state are seen by others', () async {
    final fake = FakeRemoteStore();
    final a = E2eController(fake, vault: MemoryVault());
    await a.check();
    await a.enable('correct horse battery');
    expect(a.value.state, E2eState.migrating);
    await a.setState(E2eState.on);
    await a.changePassphrase('a whole new phrase');

    SharedPreferences.setMockInitialValues({});
    final b = E2eController(fake, vault: MemoryVault());
    await b.check();
    expect(b.value.state, E2eState.on);
    await expectLater(b.unlockWithPassphrase('correct horse battery'),
        throwsA(isA<E2eKeyException>()));
    await b.unlockWithPassphrase('a whole new phrase');
    expect(b.value.mode, E2eMode.unlocked);
  });

  test('forgetting the key locks only this device', () async {
    final fake = FakeRemoteStore();
    final vault = MemoryVault();
    final a = E2eController(fake, vault: vault);
    await a.check();
    await a.enable('correct horse battery');
    await a.forgetKeyOnThisDevice();
    expect(a.value.mode, E2eMode.locked);
    expect(vault.keys, isEmpty);
    expect(fake.files.keys, contains('/AbelNotes/$e2eKeyFileName'));
  });

  test('unreadable key file locks instead of syncing plain', () async {
    final fake = FakeRemoteStore();
    await fake.ensureBaseDirectory();
    fake.files['/AbelNotes/$e2eKeyFileName'] =
        Uint8List.fromList(utf8.encode('{"format":7,"key_id":"x","passphrase":{},"recovery":{}}'));
    final c = E2eController(fake, vault: MemoryVault());
    await c.check();
    expect(c.value.mode, E2eMode.locked);
  });

  test('offline first launch on a new account stays checking (locked store)',
      () async {
    final c = E2eController(OfflineStore(), vault: MemoryVault());
    await c.check();
    expect(c.value.mode, E2eMode.checking);
    expect(c.value.error, isNotNull);
  });

  test('enable, migrate, read on another device, then disable', () async {
    final fake = FakeRemoteStore();
    await fake.ensureBaseDirectory();
    await fake.uploadFile('/AbelNotes/folders.json',
        Uint8List.fromList(utf8.encode('{"f":["Segreti"]}')));
    final a = E2eController(fake, vault: MemoryVault());
    await a.check();
    await a.enable('correct horse battery');
    final r = await a.migrate();
    expect(r.complete, isTrue);
    expect(a.value.state, E2eState.on);
    expect(fake.files.keys, isNot(contains('/AbelNotes/folders.json')));
    expect(utf8.decode(fake.files['/AbelNotes/$e2eTreeName/folders.json']!,
        allowMalformed: true), isNot(contains('Segreti')));

    SharedPreferences.setMockInitialValues({});
    final b = E2eController(fake, vault: MemoryVault());
    await b.check();
    expect(b.value.state, E2eState.on);
    await b.unlockWithPassphrase('correct horse battery');
    final sb = EncryptedRemoteStore(fake, b.value.key, state: b.value.state);
    expect(utf8.decode(await sb.downloadFile('/AbelNotes/folders.json')),
        '{"f":["Segreti"]}');

    final d = await a.disable();
    expect(d.complete, isTrue);
    expect(a.value.mode, E2eMode.off);
    expect(fake.files.keys, isNot(contains('/AbelNotes/$e2eKeyFileName')));
    expect(utf8.decode(fake.files['/AbelNotes/folders.json']!), '{"f":["Segreti"]}');
  });

  test('this device is told when encryption is turned off, not on a sign-out',
      () async {
    final fake = FakeRemoteStore();
    var off = 0;
    final a = E2eController(fake, vault: MemoryVault(), onTurnedOff: () => off++);
    await a.check();
    await a.enable('correct horse battery');
    await a.migrate();
    final b = E2eController(fake, vault: MemoryVault(), onTurnedOff: () => off++);
    await b.check();
    await b.unlockWithPassphrase('correct horse battery');
    await b.forgetKeyOnThisDevice();
    expect(off, 0);
    await b.unlockWithPassphrase('correct horse battery');
    // Each device has preferences of its own.
    final prefs = await SharedPreferences.getInstance();
    final ofB = {for (final k in prefs.getKeys()) k: prefs.get(k)!};
    await a.disable();
    expect(off, 1);
    SharedPreferences.setMockInitialValues(ofB);
    await b.recheck(force: true); // proven off on the other device
    expect(b.value.mode, E2eMode.off);
    expect(off, 2);
  });

  test('a plaintext file found in the encrypted folder is sealed in place',
      () async {
    final fake = FakeRemoteStore();
    await fake.ensureBaseDirectory();
    final a = E2eController(fake, vault: MemoryVault());
    await a.check();
    await a.enable('correct horse battery');
    await a.migrate();
    const id = '3af90959-7a5d-4626-8038-b47e49e34475';
    await fake.uploadFile('/AbelNotes/$e2eTreeName/$id.abelnote',
        Uint8List.fromList(utf8.encode('PK plain')));
    final store = EncryptedRemoteStore(fake, a.value.key, state: a.value.state)
      ..onPlaintext = a.queueSeal;
    await expectLater(store.downloadFile('/AbelNotes/$id.abelnote'),
        throwsA(isA<E2eDecryptException>()));
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(utf8.decode(await store.downloadFile('/AbelNotes/$id.abelnote')),
        'PK plain');
    a.dispose();
  });

  test('plain notebooks an older build adds beside .e2e/ are moved in once '
      'they stop changing', () async {
    final fake = FakeRemoteStore();
    final a = E2eController(fake, vault: MemoryVault());
    await a.check();
    await a.enable('correct horse battery');
    expect((await a.migrate()).complete, isTrue);
    expect(a.value.state, E2eState.on);
    expect(await a.adoptStrays(), isFalse, reason: 'nothing beside .e2e/');

    // An older build sees an empty library and adds a notebook in the open.
    const id = '0b1c2d3e-4f50-4a6b-8c9d-0e1f2a3b4c5d';
    const root = '/AbelNotes/Lab_$id.abelnote';
    const page = '/AbelNotes/_delta/$id/pages/page_001.json';
    for (final d in [
      '_delta/', '_delta/$id/', '_delta/$id/pages/', '_delta/$id/assets/'
    ]) {
      await fake.createDirectory('/AbelNotes/$d');
    }
    await fake.uploadFile(root, Uint8List.fromList(utf8.encode('PK old')));
    await fake.uploadFile(page, Uint8List.fromList(utf8.encode('{"p":1}')));

    final saved = E2eController.strayQuiet;
    addTearDown(() => E2eController.strayQuiet = saved);
    E2eController.strayQuiet = const Duration(hours: 1);
    expect(await a.adoptStrays(), isFalse, reason: 'first look only notes');
    expect(await a.adoptStrays(), isFalse, reason: 'not quiet long enough');
    expect(fake.files.keys, contains(root));

    // Still being written: the wait starts over.
    E2eController.strayQuiet = Duration.zero;
    await fake.uploadFile(page, Uint8List.fromList(utf8.encode('{"p":2}')));
    expect(await a.adoptStrays(), isFalse, reason: 'changed since last look');
    expect(await a.adoptStrays(), isTrue);

    expect(fake.files.keys.where((k) => !k.startsWith('/AbelNotes/.e2e/')),
        ['/AbelNotes/$e2eKeyFileName'],
        reason: 'no plaintext left outside .e2e/');
    expect(fake.directories, contains('/AbelNotes/.e2e/_delta/$id/assets/'),
        reason: 'an empty folder comes along');
    final store = EncryptedRemoteStore(fake, a.value.key, state: E2eState.on);
    expect(fake.files['/AbelNotes/.e2e/$id.abelnote'], isNotNull,
        reason: 'the title left the name');
    expect(utf8.decode(await store.downloadFile('/AbelNotes/$id.abelnote')),
        'PK old');
    expect(
        utf8.decode(await store.downloadFile(page)), '{"p":2}');
    a.dispose();
  });

  test('an unfinished pass tries again by itself', () async {
    final fake = FakeRemoteStore();
    await fake.ensureBaseDirectory();
    await fake.uploadFile(
        '/AbelNotes/folders.json', Uint8List.fromList(utf8.encode('{}')));
    final saved = E2eController.retryDelay;
    addTearDown(() => E2eController.retryDelay = saved);
    E2eController.retryDelay = const Duration(milliseconds: 20);
    final a = E2eController(fake, vault: MemoryVault());
    await a.check();
    await a.enable('correct horse battery');
    fake.failUploads.add('/AbelNotes/$e2eTreeName/folders.json');
    expect((await a.migrate()).complete, isFalse);
    expect(a.value.state, E2eState.migrating);
    expect(fake.files.keys, contains('/AbelNotes/folders.json'));
    fake.failUploads.clear();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(a.value.state, E2eState.on);
    expect(fake.files.keys, isNot(contains('/AbelNotes/folders.json')));
    a.dispose();
  });

  test('says once that the trash holds the originals; a PDF shared later is '
      'no stray', () async {
    final fake = FakeRemoteStore();
    await fake.ensureBaseDirectory();
    await fake.uploadFile(
        '/AbelNotes/folders.json', Uint8List.fromList(utf8.encode('{}')));
    final vault = MemoryVault();
    final a = E2eController(fake, vault: vault);
    await a.check();
    expect(a.trashNote.value, isFalse);
    await a.enable('correct horse battery');
    await a.migrate();
    expect(a.trashNote.value, isTrue);
    final again = E2eController(fake, vault: vault);
    await again.check();
    expect(again.trashNote.value, isTrue, reason: 'kept across a restart');
    await again.dismissTrashNote();
    final last = E2eController(fake, vault: vault);
    await last.check();
    expect(last.trashNote.value, isFalse);

    await fake.createDirectory('/AbelNotes/shared/');
    await fake.uploadFile('/AbelNotes/shared/Lab.pdf', Uint8List(4));
    final saved = E2eController.strayQuiet;
    addTearDown(() => E2eController.strayQuiet = saved);
    E2eController.strayQuiet = Duration.zero;
    await last.adoptStrays();
    expect(await last.adoptStrays(), isFalse);
    expect(fake.files.keys, contains('/AbelNotes/shared/Lab.pdf'));
  });
}
