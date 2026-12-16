// Encryption against a server that lies, devices that sleep, passes cut
// short and changes made elsewhere: nothing readable leaves, nothing is lost.

@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_migrator.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/services/pending_remote_deletes.dart';
import 'package:abelnotes/core/services/remote_store.dart';

import '../support/fake_remote_store.dart';
import '../support/sync_devices.dart';
import 'e2e_controller_test.dart' show MemoryVault;

const pass = 'correct horse battery';
const base = '/AbelNotes/';
const tree = '$base$e2eTreeName/';
const keyFile = '$base$e2eKeyFileName';
const pagePath = '_delta/n1/pages/page_001.json';

Uint8List b(String s) => Uint8List.fromList(utf8.encode(s));

/// The connection of one device: can drop, or be held.
class Line extends DeviceStore {
  Line(super.inner);
  Future<void> Function(String path)? beforeUpload;

  @override
  Future<String?> uploadFile(String p, Uint8List d,
      {int? timeoutSeconds,
      bool criticalVerify = false,
      bool skipVerify = false}) async {
    await beforeUpload?.call(p);
    return super.uploadFile(p, d);
  }

  @override
  Future<String?> uploadFileConditional(String p, Uint8List d,
      {String? ifMatchVersion,
      bool ifAbsent = false,
      int? timeoutSeconds,
      bool skipVerify = false}) async {
    await beforeUpload?.call(p);
    return super.uploadFileConditional(p, d,
        ifMatchVersion: ifMatchVersion, ifAbsent: ifAbsent);
  }
}

class _NoDotfiles extends DeviceStore {
  _NoDotfiles(super.inner);
  @override
  Future<Uint8List> downloadFile(String p,
          {int? timeoutSeconds, bool criticalVerify = false}) =>
      p.split('/').last.startsWith('.')
          ? throw RemoteStoreException('forbidden', 403)
          : super.downloadFile(p);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    E2eKeyFile.pbkdf2Iterations = 1000;
    E2eMigrator.reconnectDelay = Duration.zero;
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    E2eController.recheckEvery = Duration.zero;
    server = FakeRemoteStore();
    await server.ensureBaseDirectory();
  });
  tearDown(() => E2eController.recheckEvery = const Duration(seconds: 15));

  List<String> readable() => [
        for (final e in server.files.entries)
          if (e.key != keyFile && !E2eFormat.looksEncrypted(e.value)) e.key
      ];

  Future<E2eController> encrypted(MemoryVault vault) async {
    for (final d in ['_delta/', '_delta/n1/', '_delta/n1/pages/']) {
      await server.createDirectory('$base$d');
    }
    await server.uploadFile('$base$pagePath', b('old page'));
    final c = E2eController(server, vault: vault);
    await c.check();
    await c.enable(pass);
    expect((await c.migrate()).complete, isTrue);
    return c;
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  group('a server that lies', () {
    test('cannot order the library decrypted', () async {
      final vault = MemoryVault();
      (await encrypted(vault)).dispose();
      final f = E2eKeyFile.parse(server.files[keyFile]!);
      await server.uploadFile(keyFile, b(jsonEncode({...f.json, 'state': 'disabling'})));

      final again = E2eController(server, vault: vault);
      await again.check();
      await settle();
      expect(readable(), isEmpty);
      expect(server.files.keys.any((k) => k.startsWith(tree)), isTrue);
      again.dispose();
    });

    test('cannot turn encryption off by hiding the key file', () async {
      for (final hideTree in [false, true]) {
        server.files.clear();
        SharedPreferences.setMockInitialValues({});
        final vault = MemoryVault();
        final running = await encrypted(vault);
        server.files.remove(keyFile);
        if (hideTree) await server.delete(tree);

        final started = E2eController(server, vault: vault);
        await started.check();
        await running.recheck(force: true);
        for (final c in [started, running]) {
          expect(c.value.mode, isNot(E2eMode.off), reason: 'tree $hideTree');
        }
        expect(vault.keys, isNotEmpty);
        started.dispose();
        running.dispose();
      }
    });
  });

  test('a vanished library asks, and syncs in the clear only once told',
      () async {
    final vault = MemoryVault();
    final c = await encrypted(vault);
    server.files.clear();
    server.directories.removeWhere((d) => d != base);
    await c.recheck(force: true);
    expect(c.value.missing, isTrue);
    // A forged proof changes nothing.
    await server.uploadFile('$base$e2eOffFileName', b('turned off, trust me'));
    await c.recheck(force: true);
    expect(c.value.missing, isTrue);
    await c.acceptMissing();
    expect(c.value.mode, E2eMode.off);
    await c.plainStore!.uploadFile('${base}x', b('x'));
    // And it can be encrypted again.
    await c.enable(pass);
    expect((await c.migrate()).complete, isTrue);
    expect(c.value.mode, E2eMode.unlocked);
    expect(readable(), isEmpty);
    c.dispose();
  });

  test('a lost key file is put back while the library is there', () async {
    final vault = MemoryVault();
    (await encrypted(vault)).dispose();
    final was = server.files.remove(keyFile)!;
    final again = E2eController(server, vault: vault);
    await again.check();
    expect(again.value.mode, E2eMode.unlocked);
    expect(server.files[keyFile], was);
    again.dispose();
  });

  test('a server that refuses dotfiles still syncs in the clear', () async {
    final line = _NoDotfiles(server);
    final c = E2eController(line, vault: MemoryVault());
    await c.check();
    expect(c.value.mode, E2eMode.off);
    await c.plainStore!.uploadFile('${base}x', b('x'));
    expect(server.files, contains('${base}x'));
    c.dispose();
  });

  test('"migrating" put back by the server does not let plain files win',
      () async {
    final vault = MemoryVault();
    final c = await encrypted(vault);
    final signed = E2eKeyFile.parse(server.files[keyFile]!)
        .withState(E2eState.migrating, c.value.key!);
    c.dispose();
    for (final d in ['_delta/', '_delta/n1/', '_delta/n1/pages/']) {
      await server.createDirectory('$base$d');
    }
    await server.uploadFile('$base$pagePath', b('forged page'));
    await server.uploadFile(keyFile, signed.encode());
    final again = E2eController(server, vault: vault);
    await again.check();
    await settle();
    expect(again.value.state, E2eState.on);
    final app = EncryptedRemoteStore(server, again.value.key, state: E2eState.on);
    expect(utf8.decode(await app.downloadFile('$base$pagePath')), 'old page');
    again.dispose();
  });

  test('a pass interrupted before the app closed goes on when the network '
      'comes back', () async {
    final vault = MemoryVault();
    await server.createDirectory('${base}_delta/');
    await server.uploadFile('${base}folders.json', b('{"f":1}'));
    final first = E2eController(server, vault: vault);
    await first.check();
    await first.enable(pass);
    first.dispose(); // killed here, state still "migrating"

    final line = Line(server)..offline = true;
    final c = E2eController(line, vault: vault);
    await c.check();
    line.offline = false;
    await c.recheck(force: true);
    await settle();
    expect(c.value.state, E2eState.on);
    expect(readable(), isEmpty);
    c.dispose();
  });

  test('a device that slept through the pass does not put old pages back',
      () async {
    for (final d in ['_delta/', '_delta/n1/', '_delta/n1/pages/']) {
      await server.createDirectory('$base$d');
    }
    await server.uploadFile('$base$pagePath', b('old page'));
    final made = await E2eKeyFile.create(pass);
    await server.uploadFile(keyFile, made.file.encode());

    final line = Line(server);
    var dropped = false;
    line.beforeUpload = (p) async {
      if (dropped || !p.startsWith(tree)) return;
      dropped = true;
      // Meanwhile another device finishes the pass and writes a new page.
      expect((await E2eMigrator(server, made.key).encrypt()).complete, isTrue);
      await EncryptedRemoteStore(server, made.key, state: E2eState.on)
          .uploadFile('$base$pagePath', b('new page'));
      throw const SocketException('connection closed while asleep');
    };
    await E2eMigrator(line, made.key).encrypt();
    expect(dropped, isTrue);
    final app = EncryptedRemoteStore(server, made.key, state: E2eState.on);
    expect(utf8.decode(await app.downloadFile('$base$pagePath')), 'new page');
  });

  test('turning encryption off keeps the newest page, not a leftover',
      () async {
    final c = await encrypted(MemoryVault());
    // What a removal cut short leaves in the plain folder.
    for (final d in ['_delta/', '_delta/n1/', '_delta/n1/pages/']) {
      await server.createDirectory('$base$d');
    }
    await server.uploadFile('$base$pagePath', b('old page'));
    await EncryptedRemoteStore(server, c.value.key, state: E2eState.on)
        .uploadFile('$base$pagePath', b('new page'));

    expect((await c.disable()).complete, isTrue);
    expect(utf8.decode(server.files['$base$pagePath']!), 'new page');
    expect(server.files.keys.any((k) => k.startsWith(tree)), isFalse);
    c.dispose();
  });

  group('library', () {
    late SyncDevice d;
    late E2eController other;
    final vault = MemoryVault();

    setUp(() async {
      vault.keys.clear();
      syncDevices.clear();
      d = SyncDevice('d', DeviceStore(server));
      syncDevices.add(d);
      await d.init();
      d.c.dispose();
      d.c = ProviderContainer(overrides: [
        fileServiceProvider.overrideWithValue(d.fs),
        backendStoreProvider.overrideWithValue(d.store),
        e2eControllerProvider
            .overrideWith((ref) => E2eController(d.store, vault: vault)),
      ]);
      other = E2eController(server, vault: MemoryVault());
    });
    tearDown(() async {
      other.dispose();
      await d.dispose();
      syncDevices.clear();
      AppConfig.opaqueRemoteNames = false;
    });

    E2eController e2e() => d.c.read(e2eControllerProvider);
    Iterable<String> roots() =>
        server.files.keys.where((k) => k.endsWith(AppConfig.storageExtension));
    List<String> ids() => [
          for (final e in d.c.read(notebookListProvider).valueOrNull ?? [])
            e.metadata.id
        ];

    Future<String> notebook(String title) async {
      final e = await d.library.createNotebook(title: title);
      await d.waitFor(() => roots().any((k) => k.contains(e.metadata.id)));
      await d.library.refresh();
      return e.metadata.id;
    }

    Future<void> elsewhere(Future<void> Function() f) async {
      d.store.setActive(false);
      SharedPreferences.setMockInitialValues({});
      try {
        await f();
      } finally {
        d.store.setActive(true);
      }
    }

    Future<void> encryptElsewhere() => elsewhere(() async {
          await other.check();
          await other.enable(pass);
          expect((await other.migrate()).complete, isTrue);
        });

    test('a server copy still called .ncnote is not a deleted notebook',
        () async {
      late String id;
      await d.run(() async {
        await e2e().check();
        id = await notebook('Vecchio');
        final root = roots().single;
        await server.rename(root,
            root.replaceFirst(AppConfig.storageExtension, '.ncnote'));
        await server.delete('$base${AppConfig.deltaSyncDir}$id/');
        for (var i = 0; i < 3; i++) {
          await d.library.refresh();
        }
        expect(ids(), [id]);
      });
      expect(await d.fs.listTrash(), isEmpty);
    });

    test('a new device still lists a notebook called .ncnote', () async {
      await d.run(() async {
        await e2e().check();
        final id = await notebook('Vecchio');
        final bytes = server.files[roots().single]!;
        server.files.clear();
        server.files['${base}vecchio_$id.ncnote'] = bytes;
        await d.fs.deleteNotebook(id);
        await d.library.refresh();
        await d.library.refresh();
        expect(ids(), [id]);
      });
    });

    test('encryption turned on elsewhere: what this device then creates '
        'waits instead of going up readable', () async {
      await d.run(() async {
        await e2e().check();
        await notebook('Uno');
      });
      await encryptElsewhere();
      expect(readable(), isEmpty);
      await d.run(() async {
        await d.library.createNotebook(title: 'Diagnosi');
        await settle();
        expect(server.files.keys.where((k) => k.contains('diagnosi')), isEmpty);
        expect(readable(), isEmpty);
      });
    });

    test('a notebook created while offline before encryption goes up '
        'without its title', () async {
      await d.run(() async {
        await e2e().check();
        await notebook('Uno');
        d.store.offline = true;
        await d.library.createNotebook(title: 'Diagnosi');
        await settle();
      });
      await encryptElsewhere();
      await d.run(() async {
        d.store.offline = false;
        await d.library.refresh();
        await e2e().unlockWithPassphrase(pass);
        for (var i = 0; i < 3; i++) {
          await d.library.refresh();
          await settle();
        }
        expect(roots(), hasLength(2));
        expect(server.files.keys.where((k) => k.contains('diagnosi')), isEmpty);
        expect(ids().toSet(), hasLength(2));
        expect(ids(), hasLength(2));
      });
    });

    test('a notebook deleted offline stays deleted after encryption',
        () async {
      late String id;
      await d.run(() async {
        await e2e().check();
        id = await notebook('Da buttare');
        await notebook('Uno');
        final e = d.c
            .read(notebookListProvider)
            .value!
            .firstWhere((e) => e.metadata.id == id);
        d.store.offline = true;
        await d.library.deleteNotebook(e);
        await settle();
        expect(await PendingRemoteDeletes.load(), contains(id));
      });
      await encryptElsewhere();
      await d.run(() async {
        d.store.offline = false;
        await d.library.refresh();
        await e2e().unlockWithPassphrase(pass);
        for (var i = 0; i < 3; i++) {
          await d.library.refresh();
          await settle();
        }
        expect(await PendingRemoteDeletes.load(), isEmpty);
        expect(server.files.keys.where((k) => k.contains(id)), isEmpty);
        expect(ids(), isNot(contains(id)));
      });
    });
  });
}
