// Encryption of the files kept on this device: format, conversion, key, and
// what must never happen when one of them goes wrong.
// Design: lib/core/vault/README.md.
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/platform/store_snapshot_io.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_convert_io.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';
import 'package:abelnotes/features/canvas/data/pdf_sources.dart';
import 'package:abelnotes/features/search/search_index.dart';
import 'package:abelnotes/features/search/search_indexer.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
  @override
  Future<String?> getTemporaryPath() async => dir;
}

class _Ring implements VaultKeyStore {
  final kept = <String, String>{};
  bool broken = false;
  @override
  Future<String?> read(String name) async =>
      broken ? throw StateError('no keyring') : kept[name];
  @override
  Future<void> write(String name, String value) async =>
      broken ? throw StateError('no keyring') : kept[name] = value;
}

Uint8List _noise(int n, [int seed = 1]) {
  final r = Random(seed);
  return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
}

Uint8List _json(Object o) => Uint8List.fromList(utf8.encode(jsonEncode(o)));

void main() {
  late Directory tmp;
  late FileService fs;
  late _Ring ring;
  late VaultKeeper keeper;
  late E2eLibraryKey lib;
  late E2eKeyFile keyFile;
  late String recovery;
  const pass = 'correct horse battery';

  final skip = LocalVault.available
      ? null
      : 'native engine (packages/circuit_engine/src/build) missing';

  String base() => p.join(tmp.path, AppConfig.appDirName);

  VaultKeeper make() {
    final k = VaultKeeper(keys: ring, batch: 3);
    addTearDown(k.dispose);
    return k;
  }

  void attach(VaultKeeper k) =>
      k.attach(fs.vaultRoots, fs.database, fs.guardPath);

  Future<void> until(bool Function() ok) async {
    for (var i = 0; i < 1000; i++) {
      if (ok()) return;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('never happened');
  }

  Future<void> turnOn() async {
    await keeper.turnOn(lib, keyFile);
    await until(() => keeper.value.mode == VaultMode.sealed);
  }

  /// A new process: the key in memory is gone.
  Future<bool> restart() async {
    LocalVault.forgetKey();
    keeper = make();
    final ok = await keeper.start(base());
    attach(keeper);
    return ok;
  }

  Future<void> notebook(String id, {int pages = 3, String text = 'segreto'}) async {
    await fs.upsertNotebookMeta(
        id: id,
        title: 'Titolo $id',
        remotePath: '/AbelNotes/$id.abelnote',
        localModifiedAt: DateTime(2026));
    await fs.saveNotebookIncremental(id,
        metadataJson: _json(NotebookMetadata(
                id: id,
                title: 'Titolo $id',
                createdAt: DateTime(2026),
                modifiedAt: DateTime(2026))
            .toJson()),
        documentJson: _json({
          'notebookId': id,
          'pages': [
            for (var i = 0; i < pages; i++)
              {'pageId': 'p$i', 'pageNumber': i + 1, 'fileName': 'page_$i.json'}
          ]
        }),
        changedPages: {
          for (var i = 0; i < pages; i++)
            'page_$i.json': _json({
              'pageId': 'p$i',
              'pageNumber': i + 1,
              'width': 10,
              'height': 10,
              'layers': {'content': []},
              'note': '$text $i',
            }),
        });
  }

  List<File> files() => [
        for (final r in fs.vaultRoots)
          if (FileSystemEntity.isDirectorySync(r))
            ...Directory(r).listSync(recursive: true).whereType<File>()
          else if (File(r).existsSync())
            File(r)
      ];
  bool sealed(File f) => LocalVault.isSealed(f.readAsBytesSync());

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    E2eKeyFile.pbkdf2Iterations = 10;
    VaultKeeper.startDelay = const Duration(hours: 1);
    final made = await E2eKeyFile.create(pass);
    lib = made.key;
    keyFile = made.file;
    recovery = made.recovery;
  });

  setUp(() async {
    LocalVault.forgetKey();
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('vault_test');
    PathProviderPlatform.instance = _Paths(tmp.path);
    fs = FileService();
    await fs.init();
    ring = _Ring();
    keeper = make();
    await keeper.start(base());
    attach(keeper);
  });

  tearDown(() async {
    LocalVault.forgetKey();
    try {
      await fs.dispose();
    } catch (_) {}
    await tmp.delete(recursive: true);
  });

  group('format', () {
    setUp(() {
      LocalVault.setKey(List.generate(32, (i) => i));
      LocalVault.setSealing(true);
    });

    test('every size around a segment comes back', () {
      const s = LocalVault.segmentLength;
      for (final n in [0, 1, 15, 16, 4096, s - 1, s, s + 1, 2 * s, 2 * s + 7]) {
        final plain = _noise(n);
        final out = LocalVault.seal(plain);
        expect(out.length, LocalVault.sealedLength(n));
        expect(listEquals(LocalVault.open(out), plain), isTrue, reason: '$n');
      }
    });

    test('a segment is XChaCha20-Poly1305 as another implementation has it',
        () async {
      const s = LocalVault.segmentLength;
      final plain = _noise(s + 100);
      final out = LocalVault.seal(plain);
      final nonce = out.sublist(5, 29);
      final cipher = Xchacha20.poly1305Aead();
      final key = SecretKey(List.generate(32, (i) => i));
      final first = await cipher.decrypt(
          SecretBox(out.sublist(29, 29 + s),
              nonce: nonce, mac: Mac(out.sublist(29 + s, 45 + s))),
          secretKey: key,
          aad: [0]);
      nonce[16] ^= 1;
      final last = await cipher.decrypt(
          SecretBox(out.sublist(45 + s, out.length - 16),
              nonce: nonce, mac: Mac(out.sublist(out.length - 16))),
          secretKey: key,
          aad: [1]);
      final all = [...first, ...last];
      expect(listEquals(all.sublist(0, plain.length), plain), isTrue);
      expect(all.sublist(plain.length, all.length - 8).every((b) => b == 0),
          isTrue);
    });

    test('cut, altered, swapped or lengthened files are refused', () {
      const full = LocalVault.segmentLength + LocalVault.tagLength;
      const h = LocalVault.headLength;
      final out = LocalVault.seal(_noise(2 * LocalVault.segmentLength + 50));
      Matcher damaged = throwsA(isA<LocalVaultDamagedException>());
      for (final cut in [5, 28, h, h + 15, h + full, h + 2 * full, out.length - 1]) {
        expect(() => LocalVault.open(out.sublist(0, cut)), damaged, reason: '$cut');
      }
      for (final at in [5, h, h + full + 3, out.length - 1]) {
        final bad = Uint8List.fromList(out)..[at] ^= 1;
        expect(() => LocalVault.open(bad), damaged, reason: '$at');
      }
      final swapped = Uint8List.fromList(out)
        ..setRange(h, h + full, out, h + full)
        ..setRange(h + full, h + 2 * full, out, h);
      expect(() => LocalVault.open(swapped), damaged);
      expect(() => LocalVault.open(Uint8List.fromList([...out, 0])), damaged);
    });

    test('a size tells no more than a range', () {
      const s = LocalVault.segmentLength;
      final sizes = <int>{};
      for (var n = 70000; n < 80000; n++) {
        sizes.add(LocalVault.sealedLength(n));
      }
      expect(sizes.length, lessThan(10));
      expect({for (var n = 0; n < 56; n++) LocalVault.sealedLength(n)},
          hasLength(1));
      final r = Random(3);
      for (var i = 0; i < 20000; i++) {
        final n = i < 5000 ? i : r.nextInt(i.isEven ? 1 << 30 : 40 * s);
        final t = LocalVault.paddedLength(n);
        expect(t - n, greaterThanOrEqualTo(8));
        expect(t % s == 0 || t % s >= 8, isTrue);
        expect(t % s, isNot(0)); // the length is in the last segment
        if (n > 1000) expect(t, lessThan(n * 1.13));
      }
    });

    test('a name says nothing, and is the same every time', () {
      const name = '3ac8a28f-7913-4380-8aad-0791c9ac866c_Referto medico.pdf';
      final sealed = LocalVault.sealName(name);
      expect(sealed, isNot(contains('Referto')));
      expect(LocalVault.sealName(name), sealed);
      expect(LocalVault.openName(sealed), name);
      expect(LocalVault.openName('photo.png'), 'photo.png');
      final other = '${sealed.substring(0, 10)}x${sealed.substring(11)}';
      expect(LocalVault.openName(other), other);
    });

    test('the same content never gives the same file', () {
      expect(LocalVault.seal([1, 2, 3]), isNot(LocalVault.seal([1, 2, 3])));
    });

    test('large files go through a background isolate', () async {
      final f = File(p.join(tmp.path, 'big'));
      final plain = _noise(5 * 1024 * 1024);
      await f.sealBytes(plain);
      expect(sealed(f), isTrue);
      expect(listEquals(await f.openBytes(), plain), isTrue);
    });
  }, skip: skip);

  group('turning on', () {
    test('seals every file, cell and preference, and all of it reads back',
        () async {
      await notebook('a');
      await notebook('b', pages: 12);
      await fs.writeGlobalSymbols(_json([]));
      final baseline =
          File(p.join(fs.notebookStoreDir('a'), AppConfig.syncBaselineFile))
            ..writeAsStringSync('{"v":1}');
      SharedPreferences.setMockInitialValues({
        'app_settings_v1': '{"folders":["Privato"]}',
        'unpushed_base_doc_a': '{}',
        'theme': 'x',
      });
      // The fixture is one the editor opens, before anything is sealed.
      expect(await SyncService(null).loadLooseStoreFromDisk(fs.notebookStoreDir('b')),
          isNotNull);
      await turnOn();
      final plain = [
        for (final f in files())
          if (!sealed(f)) p.basename(f.path)
      ];
      expect(plain, isEmpty);
      expect(await baseline.openString(), '{"v":1}');
      final db = File(p.join(base(), AppConfig.dbName)).readAsBytesSync();
      expect(latin1.decode(db).contains('Titolo'), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('app_settings_v1'), startsWith('ablv1:'));
      expect(prefs.getString('unpushed_base_doc_a'), startsWith('ablv1:'));
      expect(prefs.getString('theme'), 'x');

      expect((await fs.getAllNotebookMeta()).map((r) => r['title']).toSet(),
          {'Titolo a', 'Titolo b'});
      final store = await SyncService(null).loadLooseStoreFromDisk(fs.notebookStoreDir('b'));
      expect(store!.pages, hasLength(12));
      final zip = ZipDecoder()
          .decodeBytes((await fs.assembleZipFromLooseStore('a'))!);
      expect(
          utf8.decode(zip.files
              .firstWhere((f) => f.name.endsWith('page_1.json'))
              .content as List<int>),
          contains('segreto 1'));
    });

    test('without a keyring nothing is sealed and it says so', () async {
      ring.broken = true;
      await notebook('a');
      await keeper.turnOn(lib, keyFile);
      expect(keeper.value.mode, VaultMode.unavailable);
      expect(files().any(sealed), isFalse);
      expect(LocalVault.sealing, isFalse);
    });

    test('a file that cannot be turned over does not stop the others',
        () async {
      await notebook('a');
      await notebook('b');
      final dir = p.join(fs.notebookStoreDir('a'), 'pages');
      Process.runSync('chmod', ['555', dir]);
      await keeper.turnOn(lib, keyFile);
      await keeper.convert();
      expect(keeper.value.mode, VaultMode.working);
      expect(
          files().where((f) => !sealed(f)).every((f) => p.isWithin(dir, f.path)),
          isTrue);
      Process.runSync('chmod', ['755', dir]);
      expect(await restart(), isTrue);
      await keeper.convert();
      expect(keeper.value.mode, VaultMode.sealed);
      expect(files().every(sealed), isTrue);
    }, skip: Platform.isLinux && Platform.environment['USER'] != 'root'
        ? false
        : 'needs file permissions');

    test('saves during the conversion all survive', () async {
      for (var i = 0; i < 6; i++) {
        await notebook('n$i', pages: 8);
      }
      var stop = false;
      final last = <String, int>{};
      Future<void> write() async {
        for (var k = 0; !stop; k++) {
          final id = 'n${k % 6}';
          await fs.saveNotebookIncremental(id,
              metadataJson: _json({'id': id, 'title': 't'}),
              documentJson: _json({'notebookId': id, 'pages': []}),
              changedPages: {'page_${k % 8}.json': _json({'v': k})});
          last['$id/page_${k % 8}.json'] = k;
        }
      }

      final writer = write();
      await turnOn();
      stop = true;
      await writer;
      await keeper.convert();
      expect(files().every(sealed), isTrue);
      expect(last, isNotEmpty);
      for (final MapEntry(:key, :value) in last.entries) {
        final [id, page] = key.split('/');
        final f = File(p.join(fs.notebookStoreDir(id), 'pages', page));
        expect(jsonDecode(await f.openString()), {'v': value}, reason: key);
      }
    });
  }, skip: skip);

  group('file names', () {
    const asset = '3ac8a28f-7913-4380-8aad-0791c9ac866c_Referto medico.pdf';
    const source = 'abc.pdf';

    Future<void> withAssets() async {
      await notebook('a');
      await fs.saveNotebookIncremental('a',
          changedAssets: {asset: _noise(5000), 'img/nested.png': _noise(10)});
      await PdfSourceStore(fs.notebookStoreDir('a'))
          .writeFile(source, _noise(99));
      await fs.addDirtyPages('a', ['doc', 'asset:$asset']);
      await (await SharedPreferences.getInstance())
          .setStringList('pending_asset_deletes_a', [asset]);
    }

    Future<bool> traces() async {
      final db = File(p.join(base(), AppConfig.dbName)).readAsBytesSync();
      final prefs = await SharedPreferences.getInstance();
      return files().any((f) => f.path.contains('Referto')) ||
          latin1.decode(db).contains('Referto') ||
          prefs
              .getStringList('pending_asset_deletes_a')!
              .any((n) => n.contains('Referto'));
    }

    Future<void> allThere() async {
      final store = await SyncService(null)
          .loadLooseStoreFromDisk(fs.notebookStoreDir('a'));
      expect(store!.assets.keys.toSet(), {asset, 'img/nested.png'});
      expect(listEquals(store.assets[asset], _noise(5000)), isTrue);
      expect(await fs.readStoreAsset('a', asset), isNotNull);
      expect(await PdfSourceStore(fs.notebookStoreDir('a')).list(), {source});
      expect(await fs.dirtyPagesOf('a'), {'doc', 'asset:$asset'});
      final zip = ZipDecoder()
          .decodeBytes((await fs.assembleZipFromLooseStore('a'))!);
      expect(zip.files.map((f) => f.name),
          containsAll(['assets/$asset', 'assets/img/nested.png', 'sources/$source']));
    }

    test('are sealed on disk, in the database and in lists, both ways',
        () async {
      await withAssets();
      expect(await traces(), isTrue);
      await turnOn();
      expect(await traces(), isFalse);
      expect(
          Directory(p.join(fs.notebookStoreDir('a'), 'assets', 'img'))
              .existsSync(),
          isFalse);
      await allThere();

      // Rebuilt from a package, saved again, deleted.
      await fs.explodeZipToLooseStore(
          'a', (await fs.assembleZipFromLooseStore('a'))!);
      await allThere();
      expect(await traces(), isFalse);
      await fs.saveNotebookIncremental('a', changedAssets: {asset: _noise(5000)});
      await allThere();
      await fs.clearDirtyPagesOf('a', {'asset:$asset'});
      expect(await fs.dirtyPagesOf('a'), {'doc'});
      await fs.addDirtyPages('a', ['asset:$asset']);

      await keeper.turnOff();
      await until(() => !files().any(sealed));
      await keeper.convert();
      expect(await traces(), isTrue);
      await allThere();
    });

    test('a file is found, replaced and deleted under either name', () async {
      await withAssets();
      await keeper.turnOn(lib, keyFile);
      // Whatever the pass has done so far.
      await allThere();
      await fs.saveNotebookIncremental('a', changedAssets: {asset: _noise(5000)});
      await allThere();
      await keeper.convert();
      await allThere();
      await fs.saveNotebookIncremental('a', deletedAssets: [asset]);
      expect(await fs.readStoreAsset('a', asset), isNull);
      expect(
          Directory(p.join(fs.notebookStoreDir('a'), 'assets'))
              .listSync(recursive: true)
              .whereType<File>(),
          hasLength(1));
    });

    test('a crash between the new name and the old one leaves one file',
        () async {
      await withAssets();
      LocalVault.setKey(List.filled(32, 9));
      final dir = p.join(fs.notebookStoreDir('a'), 'assets');
      final old = p.join(dir, asset), next = p.join(dir, LocalVault.sealName(asset));
      File(next).writeAsBytesSync(LocalVault.sealAlways(_noise(5000)));
      final todo = vaultPending(([fs.notebooksDir], true));
      expect(vaultConvert((todo, true)).failed, 0);
      expect(File(old).existsSync(), isFalse);
      expect(listEquals(File(next).openBytesSync(), _noise(5000)), isTrue);
    });
  }, skip: skip);

  group('interruptions', () {
    test('a pass cut short goes on at the next start', () async {
      for (var i = 0; i < 4; i++) {
        await notebook('n$i');
      }
      // Killed after the first group: what it was about to do never runs.
      final killed = VaultKeeper(keys: ring, batch: 3);
      await killed.start(base());
      killed.attach(fs.vaultRoots, fs.database, <T>(path, body) async {
        final r = await body();
        killed.dispose();
        return r;
      });
      await killed.turnOn(lib, keyFile);
      await until(() => files().any(sealed));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final half = files().where(sealed).length;
      expect(half, inInclusiveRange(1, 3));
      // Both kinds side by side open all the same.
      for (var i = 0; i < 4; i++) {
        expect(await SyncService(null).loadLooseStoreFromDisk(fs.notebookStoreDir('n$i')),
            isNotNull);
      }
      expect(await restart(), isTrue);
      expect(keeper.value.mode, VaultMode.working);
      await keeper.convert();
      expect(files().every(sealed), isTrue);
      expect(keeper.value.mode, VaultMode.sealed);
    });

    test('switching off halfway ends with everything readable', () async {
      for (var i = 0; i < 4; i++) {
        await notebook('n$i');
      }
      await keeper.turnOn(lib, keyFile);
      await until(() => files().any(sealed));
      await keeper.turnOff();
      await keeper.convert();
      await until(() => !files().any(sealed));
      expect(keeper.value.mode, VaultMode.off);
      expect((await fs.getAllNotebookMeta()), hasLength(4));
      // Nothing needs the key any more.
      ring.kept.clear();
      expect(await restart(), isTrue);
    });
  }, skip: skip);

  group('key', () {
    test('lost from the keyring: locked, then the passphrase opens it',
        () async {
      await notebook('a');
      await turnOn();
      ring.kept.clear();
      expect(await restart(), isFalse);
      expect(keeper.value.mode, VaultMode.locked);
      await expectLater(keeper.unlock('wrong passphrase', recovery: false),
          throwsA(isA<E2eKeyException>()));
      await keeper.unlock(pass, recovery: false);
      expect(LocalVault.sealing, isTrue);
      expect(ring.kept, isNotEmpty);
      expect(await restart(), isTrue);
    });

    test('the recovery key opens it too, and a new passphrase replaces the old',
        () async {
      await turnOn();
      final next = await keyFile.withPassphrase(lib, 'another passphrase');
      await keeper.turnOn(lib, next);
      ring.kept.clear();
      expect(await restart(), isFalse);
      await expectLater(
          keeper.unlock(pass, recovery: false), throwsA(isA<E2eKeyException>()));
      await keeper.unlock('another passphrase', recovery: false);
      ring.kept.clear();
      expect(await restart(), isFalse);
      await keeper.unlock(recovery, recovery: true);
    });

    test('without it a store is an error, never an absent one', () async {
      await notebook('a');
      await turnOn();
      LocalVault.forgetKey();
      await expectLater(SyncService(null).loadLooseStoreFromDisk(fs.notebookStoreDir('a')),
          throwsA(isA<LocalVaultLockedException>()));
    });

    test('a broken card is made good from its copy', () async {
      await notebook('a');
      await turnOn();
      final card = File(p.join(base(), VaultKeeper.fileName));
      card.writeAsStringSync('{"v":1,"id');
      expect(await restart(), isTrue);
      expect(LocalVault.hasKey, isTrue);
    });

    test('both cards lost: the same key, never a new one', () async {
      await notebook('a');
      await turnOn();
      File(p.join(base(), VaultKeeper.fileName)).deleteSync();
      await (await SharedPreferences.getInstance()).clear();
      expect(await restart(), isTrue);
      await turnOn();
      expect(await SyncService(null).loadLooseStoreFromDisk(fs.notebookStoreDir('a')), isNotNull);

      File(p.join(base(), VaultKeeper.fileName)).deleteSync();
      await (await SharedPreferences.getInstance()).clear();
      ring.kept.clear();
      expect(await restart(), isFalse);
      expect(keeper.canUnlock, isFalse);
    });

    test('set aside keeps the sealed files and starts empty', () async {
      await notebook('a');
      await turnOn();
      await fs.dispose();
      ring.kept.clear();
      LocalVault.forgetKey();
      keeper = make();
      expect(await keeper.start(base()), isFalse);
      await keeper.setAside(const []);
      expect(await make().start(base()), isTrue);
      expect(Directory(base()).existsSync(), isFalse);
      expect(
          tmp.listSync().where((e) => e.path.contains('-locked-')), hasLength(1));
      fs = FileService();
      await fs.init();
      expect(await fs.getAllNotebookMeta(), isEmpty);
    });

    test('off and on again keeps the key', () async {
      await notebook('a');
      await turnOn();
      final before = Map.of(ring.kept);
      await keeper.turnOff();
      await until(() => !files().any(sealed));
      await turnOn();
      expect(ring.kept, before);
      expect(files().every(sealed), isTrue);
    });
  }, skip: skip);

  group('search', () {
    test('finds the same pages sealed, and reads none of them again', () async {
      final index = SearchIndex(fs.database);
      final indexer = SearchIndexer(fs,
          useIsolate: false, idle: () async {}, debounce: Duration.zero);
      addTearDown(indexer.dispose);
      for (var i = 0; i < 3; i++) {
        final id = 'n$i';
        await fs.upsertNotebookMeta(
            id: id,
            title: 'T$i',
            remotePath: '/$id',
            localModifiedAt: DateTime(2026, 1, i + 1));
        await fs.saveNotebookIncremental(id,
            metadataJson: _json({'id': id, 'title': 'T$i'}),
            documentJson: _json({
              'notebookId': id,
              'pages': [
                for (var k = 0; k < 4; k++)
                  {'pageId': 'p$k', 'pageNumber': k + 1, 'fileName': 'g$k.json'}
              ]
            }),
            changedPages: {
              for (var k = 0; k < 4; k++)
                'g$k.json': _json({
                  'pageId': 'p$k',
                  'pageNumber': k + 1,
                  'width': 10,
                  'height': 10,
                  'layers': {
                    'content': [
                      {
                        'type': 'text',
                        'id': 't',
                        'zIndex': 1,
                        'data': {
                          'x': 0,
                          'y': 0,
                          'width': 1,
                          'height': 1,
                          'content': 'motore $k 100%'
                        }
                      }
                    ]
                  },
                })
            });
        await indexer.indexNotebook(id);
      }
      List<String> keys(List<RawMatch> m) =>
          [for (final r in m) '${r.notebookId}/${r.pageFile}/${r.raw}'];
      final plain = [
        for (final q in [
          ['motore'],
          ['motore', '2'],
          ['100%'],
          ['assente']
        ])
          keys(await index.match(q, limit: 7, firstNotebooks: {'n1'}))
      ];
      expect(plain.first, hasLength(7));
      Future<List<Object?>> stamps() async => [
            for (final r
                in await fs.database.query('page_text', orderBy: 'rowid'))
              '${r['rowid'] ?? ''}${r['page_file']}${r['stamp']}'
          ];
      await turnOn();
      final again = [
        for (final q in [
          ['motore'],
          ['motore', '2'],
          ['100%'],
          ['assente']
        ])
          keys(await index.match(q, limit: 7, firstNotebooks: {'n1'}))
      ];
      expect(again, plain);
      final before = await stamps();
      for (var i = 0; i < 3; i++) {
        await indexer.indexNotebook('n$i');
      }
      expect(await stamps(), before); // a rewritten row has a new nonce
    });
  }, skip: skip);

  test('the log keeps notebook ids, not titles', () {
    const id = '3ac8a28f-7913-4380-8aad-0791c9ac866c';
    expect(
        CrashLogger.withoutTitles(
            'uri=http://h/AbelNotes/diario_privato_$id.abelnote: 500'),
        'uri=http://h/AbelNotes/…_$id.abelnote: 500');
    expect(CrashLogger.withoutTitles('[Pull] $id ok'), '[Pull] $id ok');
  });

  group('snapshots', () {
    test('are sealed whole and come back', () async {
      await notebook('a');
      await turnOn();
      final dest = p.join(tmp.path, 's.abelnote');
      await zipStoreToFile([fs.notebookStoreDir('a'), dest]);
      expect(sealed(File(dest)), isTrue);
      final zip = ZipDecoder().decodeBytes(await File(dest).openBytes());
      expect(zip.files.map((f) => f.name), contains('pages/page_2.json'));
    });

    test('a large file is turned over both ways, date kept', () async {
      LocalVault.setKey(List.filled(32, 7));
      final f = File(p.join(tmp.path, 'x.abelnote'));
      for (final n in [9 << 20, (9 << 20) + 12345]) {
        final plain = _noise(n);
        f.writeAsBytesSync(plain);
        f.setLastModifiedSync(DateTime(2020));
        expect(vaultConvert(([(f.path, f.path)], true)).converted, 1);
        expect(sealed(f), isTrue);
        expect(f.lengthSync(), LocalVault.sealedLength(n));
        expect(f.lastModifiedSync(), DateTime(2020));
        expect(vaultConvert(([(f.path, f.path)], false)).converted, 1);
        expect(listEquals(f.readAsBytesSync(), plain), isTrue);
      }
      expect(tmp.listSync().where((e) => e.path.endsWith('.tmp')), isEmpty);
    });
  }, skip: skip);
}
