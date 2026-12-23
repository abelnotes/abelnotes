// A device already running when encryption is turned on or off elsewhere:
// it pauses, asks to unlock, returns to plain, and never trashes a notebook.

@Timeout(Duration(minutes: 2))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasSyncBookkeeping;
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';

import 'package:abelnotes/core/services/remote_store.dart';

import '../support/fake_remote_store.dart';
import '../support/sync_devices.dart';
import 'e2e_controller_test.dart' show MemoryVault;

const pass = 'correct horse battery';

/// WebDAV answers 404 for the version of a missing file; the fake, null.
class _DavLike extends DeviceStore {
  _DavLike(super.inner);
  @override
  Future<String?> getVersion(String p) async =>
      await super.getVersion(p) ?? (throw RemoteStoreException('missing', 404));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice b;
  late E2eController other;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    E2eKeyFile.pbkdf2Iterations = 1000;
  });

  setUp(() async {
    E2eController.recheckEvery = Duration.zero;
    server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    b = SyncDevice('b', _DavLike(server));
    syncDevices.add(b);
    await b.init();
    // Real wiring: backend -> key file check -> plain or encrypting store.
    b.c.dispose();
    b.c = ProviderContainer(overrides: [
      fileServiceProvider.overrideWithValue(b.fs),
      backendStoreProvider.overrideWithValue(b.store),
      e2eControllerProvider
          .overrideWith((ref) => E2eController(b.store, vault: MemoryVault())),
    ]);
    other = E2eController(server, vault: MemoryVault());
  });

  tearDown(() async {
    E2eController.recheckEvery = const Duration(seconds: 15);
    other.dispose();
    await b.dispose();
    syncDevices.clear();
  });

  E2eController e2eOf(SyncDevice d) => d.c.read(e2eControllerProvider);
  List<String> titles(SyncDevice d) => [
        for (final e in d.c.read(notebookListProvider).valueOrNull ?? [])
          e.metadata.title
      ]..sort();

  /// B has two synced notebooks, then the other device works on the server
  /// (its own prefs, like another machine).
  Future<void> twoSyncedNotebooks() => b.run(() async {
        await e2eOf(b).check();
        expect(e2eOf(b).value.mode, E2eMode.off);
        await b.library.createNotebook(title: 'Uno');
        await b.library.createNotebook(title: 'Due');
        await b.waitFor(() =>
            server.files.keys
                .where((k) => k.endsWith(AppConfig.storageExtension))
                .length ==
            2);
        await b.library.refresh();
        expect(titles(b), ['Due', 'Uno']);
      });

  Future<T> onOther<T>(Future<T> Function() f) async {
    b.store.setActive(false);
    SharedPreferences.setMockInitialValues({});
    try {
      return await f();
    } finally {
      b.store.setActive(true);
    }
  }

  Future<int> trashed() async => (await b.fs.listTrash()).length;

  test(
      'key file appears: pauses, nothing trashed, asks to unlock, then '
      'lists the encrypted library', () async {
    await twoSyncedNotebooks();
    await onOther(() async {
      await other.check();
      await other.enable(pass);
    });

    // Migration running elsewhere: B stops syncing at once.
    await b.run(() async {
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.locked);
      expect(e2eOf(b).value.state, E2eState.migrating);
      expect(b.c.read(remoteStoreProvider), isA<EncryptedRemoteStore>());
    });
    expect(await trashed(), 0);

    await onOther(() async => expect((await other.migrate()).complete, isTrue));
    expect(
        server.files.keys.where((k) =>
            k.endsWith(AppConfig.storageExtension) && !k.contains('.e2e/')),
        isEmpty);

    await b.run(() async {
      await b.library.refresh();
      // Library on: the unlock prompt (locked, state on).
      expect(e2eOf(b).value.mode, E2eMode.locked);
      expect(e2eOf(b).value.state, E2eState.on);
      expect(titles(b), ['Due', 'Uno']);
      await e2eOf(b).unlockWithPassphrase(pass);
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.unlocked);
      expect(titles(b), ['Due', 'Uno']);
    });
    expect(await trashed(), 0);
  });

  test('a locked library with a notebook open is not "server unreachable"',
      () async {
    await twoSyncedNotebooks();
    await b.run(() async {
      await b.library.refresh();
      final be = (b.c.read(notebookListProvider).valueOrNull ?? [])
          .singleWhere((x) => x.metadata.title == 'Uno');
      await b.open(be);
      await b.waitFor(() => b.state != null && b.state!.pages.isNotEmpty);
    });

    // Device a turns encryption on and migrates.
    await onOther(() async {
      await other.check();
      await other.enable(pass);
      await other.migrate();
    });

    // A few pull ticks with the notebook still open: the library locks,
    // but the server answers fine — no "server unreachable" notice.
    for (var i = 0; i < 3; i++) {
      await b.run(() => b.canvas.flushPendingWork());
    }
    await b.run(() async {
      expect(e2eOf(b).value.mode, E2eMode.locked);
      expect(b.library.serverUnreachable.value, isFalse);
    });
    expect(await trashed(), 0);
  });

  test('a plain listing that already holds the key file trashes nothing',
      () async {
    await twoSyncedNotebooks();
    // B checked a moment ago: the next sync skips the key file read.
    E2eController.recheckEvery = const Duration(hours: 1);
    await b.run(() => e2eOf(b).recheck(force: true));
    await onOther(() async {
      await other.check();
      await other.enable(pass);
      await other.migrate();
    });
    await b.run(() async {
      await b.library.refresh();
      expect(titles(b), ['Due', 'Uno']);
      // The listing told it: the key file is read now.
      await b.waitFor(() => e2eOf(b).value.mode == E2eMode.locked);
    });
    expect(await trashed(), 0);
  });

  test('key file removed: back to plain without a restart, nothing trashed',
      () async {
    await twoSyncedNotebooks();
    await onOther(() async {
      await other.check();
      await other.enable(pass);
      await other.migrate();
    });
    await b.run(() async {
      await b.library.refresh();
      await e2eOf(b).unlockWithPassphrase(pass);
      await b.library.refresh();
      expect(titles(b), ['Due', 'Uno']);
    });

    await onOther(() async {
      final gen = other.generation;
      expect((await other.disable()).complete, isTrue);
      expect(other.generation, isNot(gen));
    });
    expect(server.files.keys.any((k) => k.contains('.e2e/')), isFalse);

    await b.run(() async {
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.off);
      expect(b.c.read(remoteStoreProvider), isNot(isA<EncryptedRemoteStore>()));
      // Folder ids cached before the move are dropped (Drive).
      expect(server.forgotten, contains(server.basePath));
      await b.library.refresh();
      expect(titles(b), ['Due', 'Uno']);
    });
    expect(await trashed(), 0);
  });

  test(
      'encryption turned off between the key file read and the listing: '
      'the empty listing trashes nothing', () async {
    await twoSyncedNotebooks();
    await onOther(() async {
      await other.check();
      await other.enable(pass);
      await other.migrate();
    });
    await b.run(() async {
      await b.library.refresh();
      await e2eOf(b).unlockWithPassphrase(pass);
      await b.library.refresh();
      E2eController.recheckEvery = const Duration(hours: 1);
      await e2eOf(b).recheck(force: true);
    });
    await onOther(() => other.disable());
    await b.run(() async {
      // Still sure it is encrypted: finds no .e2e, and neither recreates
      // it nor takes it for an empty library.
      await b.library.refresh();
      expect(titles(b), ['Due', 'Uno']);
      expect(server.directories.any((d) => d.contains('.e2e')), isFalse);
      expect(await trashed(), 0);
      await b.library.refresh();
      E2eController.recheckEvery = Duration.zero;
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.off);
      await b.library.refresh();
      expect(titles(b), ['Due', 'Uno']);
    });
    expect(await trashed(), 0);
  });

  test('a locked device returns to plain when encryption is turned off',
      () async {
    await twoSyncedNotebooks();
    await onOther(() async {
      await other.check();
      await other.enable(pass);
      await other.migrate();
    });
    await b.run(() async {
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.locked);
    });
    await onOther(() => other.disable());
    await b.run(() async {
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.off);
      await b.library.refresh();
      expect(titles(b), ['Due', 'Uno']);
    });
    expect(await trashed(), 0);
  });

  test('a key file lost while .e2e still holds files does not go plain',
      () async {
    await twoSyncedNotebooks();
    await onOther(() async {
      await other.check();
      await other.enable(pass);
      await other.migrate();
    });
    await b.run(() async {
      await b.library.refresh();
      await e2eOf(b).unlockWithPassphrase(pass);
    });
    server.files.remove('/AbelNotes/$e2eKeyFileName');
    await b.run(() async {
      await b.library.refresh();
      expect(e2eOf(b).value.mode, E2eMode.unlocked);
      expect(titles(b), ['Due', 'Uno']);
    });
    expect(await trashed(), 0);
  });
}
