// The cases of e2e_adversity_test.dart against a real Nextcloud: two devices
// on the real WebDAV client, the server's files read back raw. Skipped unless
// ABELNOTES_NC_URL / _USER / _PASS are set (a throwaway user: its library is
// deleted).

@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/notebook/asset_key.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasSaveOps, CanvasSyncBookkeeping;
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/services/nextcloud_share_service.dart';
import 'package:abelnotes/core/services/pending_remote_deletes.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/webdav_service.dart';

import '../support/sync_devices.dart';
import 'e2e_controller_test.dart' show MemoryVault;

final _env = Platform.environment;
final _url = _env['ABELNOTES_NC_URL'];
WebDavService _dav() => WebDavService(
    serverUrl: _url!,
    username: _env['ABELNOTES_NC_USER']!,
    password: _env['ABELNOTES_NC_PASS']!);

const pass = 'correct horse battery';
const base = AppConfig.defaultRemotePath;
const keyFile = '$base$e2eKeyFileName';

void main() {
  final skip = _url == null ? 'ABELNOTES_NC_URL not set' : false;
  TestWidgetsFlutterBinding.ensureInitialized();

  late WebDavService admin;
  late SyncDevice a, b;
  late Map<SyncDevice, MemoryVault> vaults;

  setUpAll(() {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    E2eController.recheckEvery = Duration.zero;
  });

  void wire(SyncDevice d) => d.c = ProviderContainer(overrides: [
        fileServiceProvider.overrideWithValue(d.fs),
        backendStoreProvider.overrideWithValue(d.store),
        e2eControllerProvider.overrideWith(
            (ref) => E2eController(d.store, vault: vaults[d])),
      ]);

  setUp(() async {
    admin = _dav();
    for (var attempt = 0;; attempt++) {
      try {
        await admin.delete(base);
        break;
      } on RemoteStoreException catch (e) {
        if (e.statusCode == 404) break;
        // Locked: an upload of the test before is still being written.
        if (e.statusCode != 423 || attempt == 10) rethrow;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    await admin.ensureBaseDirectory();
    syncDevices.clear();
    a = SyncDevice('a', DeviceStore(_dav()));
    b = SyncDevice('b', DeviceStore(_dav()));
    vaults = {a: MemoryVault(), b: MemoryVault()};
    syncDevices.addAll([a, b]);
    for (final d in syncDevices) {
      await d.init();
      d.c.dispose();
      wire(d);
    }
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    admin.dispose();
    AppConfig.opaqueRemoteNames = false;
  });

  E2eController e2e(SyncDevice d) => d.c.read(e2eControllerProvider);
  List<String> titles(SyncDevice d) => [
        for (final e in d.c.read(notebookListProvider).valueOrNull ?? [])
          e.metadata.title
      ]..sort();
  NotebookEntry entry(SyncDevice d, String title) => d.c
      .read(notebookListProvider)
      .value!
      .firstWhere((e) => e.metadata.title == title);

  /// Every file on the server, path -> bytes.
  Future<Map<String, Uint8List>> files() async {
    final out = <String, Uint8List>{};
    Future<void> walk(String dir) async {
      for (final i in await admin.listDirectory(dir)) {
        final name = i.name.replaceAll('/', '');
        if (name.isEmpty || '$dir$name/' == dir) continue;
        if (i.isDirectory) {
          await walk('$dir$name/');
        } else {
          out['$dir$name'] = i.contentLength == 0
              ? Uint8List(0)
              : await admin.downloadFile('$dir$name');
        }
      }
    }

    await walk(base);
    return out;
  }

  /// Nothing on the server tells [secrets], in a name or inside a file.
  Future<void> expectSealed(List<String> secrets) async {
    for (final f in (await files()).entries) {
      if (f.key == keyFile || f.key.endsWith(e2eOffFileName)) continue;
      expect(E2eFormat.looksEncrypted(f.value), isTrue, reason: f.key);
      for (final s in secrets) {
        expect(f.key.toLowerCase(), isNot(contains(s.toLowerCase())));
      }
    }
  }

  Future<void> sync(SyncDevice d, [int times = 2]) async {
    for (var i = 0; i < times; i++) {
      await d.library.refresh();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<void> write(SyncDevice d, String title, String stroke,
      {double y = 50}) async {
    await d.open(entry(d, title));
    d.draw(stroke, y: y);
    await d.canvas.save();
    await d.canvas.flushPendingWork();
  }

  /// A has [title] with one stroke on the server; B has it too.
  Future<String> shared(String title) async {
    final id = await a.run(() async {
      await e2e(a).check();
      final e = await a.library.createNotebook(title: title);
      await write(a, title, 'a0');
      await sync(a);
      return e.metadata.id;
    });
    await b.run(() async {
      await e2e(b).check();
      await sync(b);
      expect(titles(b), contains(title));
      await b.open(entry(b, title));
    });
    return id;
  }

  Future<void> encryptOnA() => a.run(() async {
        await e2e(a).enable(pass);
        final m = await e2e(a).migrate();
        expect(m.complete, isTrue, reason: '$m');
      });

  test('names, content, two devices, back to plain with the newest page',
      () async {
    final id = await shared('Diagnosi');
    await encryptOnA();
    await expectSealed(['diagnosi']);

    // B was running: it must stop, not upload. Then it unlocks and edits.
    await b.run(() async {
      await b.library.createNotebook(title: 'Segreto');
      await sync(b, 1);
      await expectSealed(['diagnosi', 'segreto']);
      expect(e2e(b).value.mode, E2eMode.locked);
      await e2e(b).unlockWithPassphrase(pass);
      await sync(b, 3);
      await write(b, 'Diagnosi', 'b1', y: 90);
    });
    await expectSealed(['diagnosi', 'segreto']);

    // A picture imported from a file with a telling name.
    final app = EncryptedRemoteStore(admin, e2e(a).value.key, state: E2eState.on);
    final dir = '$base${AppConfig.deltaSyncDir}$id/assets/';
    final name = newAssetKey('referto Mario.pdf');
    await app.createDirectory(dir);
    await app.uploadFileAtomic('$dir$name', Uint8List.fromList([1, 2, 3]));
    expect((await app.listDirectory(dir)).map((i) => i.name), contains(name));
    expect(await app.downloadFile('$dir$name'), [1, 2, 3]);
    await expectSealed(['diagnosi', 'segreto', 'referto', 'mario']);

    await a.run(() async {
      await sync(a);
      expect(titles(a), ['Diagnosi', 'Segreto']);
      await a.open(entry(a, 'Diagnosi'));
      expect(idsOf(a.state!.pages[kPageFile]), ['a0', 'b1']);
      // Old plain page left behind, then off: the newest page must win.
      final plain = '$base${AppConfig.deltaSyncDir}$id/';
      await admin.createDirectory('$base${AppConfig.deltaSyncDir}');
      await admin.createDirectory(plain);
      await admin.createDirectory('${plain}pages/');
      await admin.uploadFile('${plain}pages/$kPageFile',
          Uint8List.fromList(utf8.encode('{"old":true}')));
      final m = await e2e(a).disable();
      expect(m.complete, isTrue, reason: '$m');
    });
    final after = await files();
    expect(after.keys.any((k) => k.contains(e2eTreeName)), isFalse);
    expect(after.values.any(E2eFormat.looksEncrypted), isFalse);
    expect(utf8.decode(after['$base${AppConfig.deltaSyncDir}$id/pages/$kPageFile']!),
        isNot(contains('"old"')));
    await b.run(() async {
      await sync(b);
      expect(e2e(b).value.mode, E2eMode.off);
      expect(titles(b), ['Diagnosi', 'Segreto']);
      await b.open(entry(b, 'Diagnosi'));
      expect(idsOf(b.state!.pages[kPageFile]), ['a0', 'b1']);
    });
    for (final d in [a, b]) {
      expect(await d.fs.listTrash(), isEmpty);
    }
  }, skip: skip);

  test('the server forges "disabling", hides the key file, hides everything',
      () async {
    await shared('Diagnosi');
    await encryptOnA();
    final good = await admin.downloadFile(keyFile);
    Future<void> restart() async {
      a.c.dispose();
      wire(a);
      await e2e(a).check();
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    await a.run(() async {
      if (a.state != null) await a.canvas.flushPendingWork();
      final forged = {...jsonDecode(utf8.decode(good)) as Map, 'state': 'disabling'};
      await admin.uploadFile(keyFile, Uint8List.fromList(utf8.encode(jsonEncode(forged))));
      await restart();
      await sync(a);
      await expectSealed(['diagnosi']);
      await admin.uploadFile(keyFile, good);

      await admin.delete(keyFile);
      await restart();
      expect(e2e(a).value.mode, E2eMode.unlocked);
      expect(await admin.downloadFile(keyFile), good);

      await admin.delete(keyFile);
      await admin.delete('$base$e2eTreeName/');
      await restart();
      expect(e2e(a).value.missing, isTrue);
      await a.library.createNotebook(title: 'Dopo');
      await sync(a);
      expect(await files(), isEmpty);
      // Told it is wanted: everything comes back from this device.
      await a.library.syncWithoutEncryption();
      await sync(a, 3);
      expect(titles(a), ['Diagnosi', 'Dopo']);
      expect(await a.fs.listTrash(), isEmpty);
    });
    final up = (await files()).keys;
    expect(up.where((k) => k.contains('dopo_')), hasLength(1));
    expect(up.where((k) => k.endsWith(kPageFile)), isNotEmpty);
    await b.run(() async {
      await sync(b, 3);
      expect(titles(b), ['Diagnosi', 'Dopo']);
    });
  }, skip: skip);

  test('offline work from before encryption: new title hidden, deletion kept',
      () async {
    await shared('Da buttare');
    await shared('Uno');
    late String gone;
    await b.run(() async {
      await sync(b);
      b.store.offline = true;
      await b.library.createNotebook(title: 'Diagnosi');
      final e = entry(b, 'Da buttare');
      gone = e.metadata.id;
      await b.library.deleteNotebook(e);
      expect(await PendingRemoteDeletes.load(), contains(gone));
    });
    await encryptOnA();
    await b.run(() async {
      b.store.offline = false;
      await sync(b, 1);
      await e2e(b).unlockWithPassphrase(pass);
      await sync(b, 4);
      expect(await PendingRemoteDeletes.load(), isEmpty);
      expect(titles(b), ['Diagnosi', 'Uno']);
    });
    await expectSealed(['diagnosi', 'uno_', 'buttare', gone]);
    await a.run(() async {
      await sync(a, 3);
      expect(titles(a), ['Diagnosi', 'Uno']);
    });
  }, skip: skip);

  test('.ncnote on the server: kept, renamed, seen by a new device', () async {
    late String id;
    await a.run(() async {
      await e2e(a).check();
      id = (await a.library.createNotebook(title: 'Vecchio')).metadata.id;
      for (var i = 0; i < 50; i++) {
        if ((await files()).isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      await sync(a);
      final root = (await files()).keys.singleWhere((k) => k.contains(id) && k.endsWith('.abelnote'));
      await admin.rename(root, root.replaceFirst('.abelnote', '.ncnote'));
      try {
        await admin.delete('$base${AppConfig.deltaSyncDir}$id/');
      } on RemoteStoreException catch (_) {}
      await sync(a, 3);
      expect(titles(a), ['Vecchio']);
    });
    expect(await a.fs.listTrash(), isEmpty);
    await b.run(() async {
      await e2e(b).check();
      await sync(b, 3);
      expect(titles(b), ['Vecchio']);
    });
    expect((await files()).keys.where((k) => k.endsWith('.ncnote')), isEmpty);
  }, skip: skip);

  test('revoking the last link deletes the readable PDF', () async {
    final share = NextcloudShareService(
        webdav: admin,
        serverUrl: _url!,
        username: _env['ABELNOTES_NC_USER']!,
        password: _env['ABELNOTES_NC_PASS']!);
    final link = await share.sharePdf(
        safeName: 'diagnosi', pdfBytes: Uint8List.fromList(utf8.encode('%PDF-1.4')));
    expect((await files()).keys, [share.remotePathFor('diagnosi')]);
    await share.revokeAndDelete(link.id, 'diagnosi');
    expect(await files(), isEmpty);
  }, skip: skip);
}
