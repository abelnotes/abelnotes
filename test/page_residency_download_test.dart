// Page residency + first download: with CanvasNotifier.pageResidency on,
// fetchToDevice writes every page and asset to a side store as it arrives
// (never the whole notebook in memory) and swaps it in only when complete.
// The notebook then opens from that store with a small page window. A page
// that does not arrive leaves no store behind, or the old copy untouched.

@Timeout(Duration(minutes: 10))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/services/sync_baselines.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/core/providers/canvas/store_open.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

final Uint8List tinyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

Future<void> until(SyncDevice d, bool Function() cond, String what) async {
  expect(await d.waitFor(cond), isTrue, reason: 'timed out waiting: $what');
}

Future<NotebookEntry> entryOn(SyncDevice d, String id) async {
  await d.library.refresh();
  return (d.c.read(notebookListProvider).valueOrNull ?? [])
      .singleWhere((x) => x.metadata.id == id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    StrokeOps.read = true;
    StrokeOps.write = true;
    StrokeOps.readersHold = Duration.zero;
    server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    a = SyncDevice('a', DeviceStore(server));
    b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    for (final d in syncDevices) {
      await d.init();
    }
    CanvasNotifier.pageResidency = false;
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    CanvasNotifier.pageResidency = false;
    StrokeOps.restoreDefaults();
  });

  String deltaDir(String id) =>
      '${server.basePath}${AppConfig.deltaSyncDir}$id/';

  List<String> pageFilesOn(SyncDevice d, String id) {
    final dir =
        Directory(p.join(d.fs.notebookStoreDir(id), AppConfig.pagesDir));
    if (!dir.existsSync()) return const [];
    return dir.listSync().map((e) => p.basename(e.path)).toList();
  }

  List<String> sideFolders(SyncDevice d, String id) {
    final parent = Directory(p.dirname(d.fs.notebookStoreDir(id)));
    return parent
        .listSync()
        .map((e) => p.basename(e.path))
        .where((n) => n.endsWith('.tmpdir') || n.endsWith('.olddir'))
        .toList();
  }

  /// A 20-page notebook made on a, every page drawn, page 3 with an image.
  Future<({String id, List<String> fns, String asset})> create20() async {
    late String id, asset;
    late List<String> fns;
    await a.run(() async {
      final e = await a.library.createNotebook(title: 'ResidencyDownload20');
      await until(
          a,
          () => server.files.keys
              .any((k) => k.endsWith(AppConfig.storageExtension)),
          'the notebook reached the server');
      await a.open(e);
      for (var i = 0; i < 19; i++) {
        a.canvas.addPage();
      }
      a.drawAll('base');
      fns = [for (final pg in a.state!.document.pages) pg.fileName];
      a.canvas.goToPage(3); // the image goes on the current page
      asset = a.canvas
              .addImageElement(const Offset(20, 20), fns[3], tinyPng, 20, 20) ??
          '';
      expect(asset, isNotEmpty);
      await until(
          a,
          () => a.state!.pages[fns[3]]!.layers.content
              .any((el) => el is ImageElement),
          'the image element landed on page 4');
      await a.canvas.save();
      await until(a, () => !a.state!.isDirty, 'the save synced');
      await until(a, () => !a.canvas.remoteSaveInFlight.value, 'push done');
      id = e.metadata.id;
      await a.canvas.closeNotebook();
    });
    return (id: id, fns: fns, asset: asset);
  }

  test('the first download goes to disk page by page and swaps in whole',
      () async {
    final c = await create20();
    await b.run(() async {
      final e = await entryOn(b, c.id);
      CanvasNotifier.pageResidency = true;
      final r = await b.library.fetchToDevice(c.id, e.remotePath);
      expect(r.pages, isEmpty, reason: 'no page is kept in memory');
      expect(r.assets, isEmpty, reason: 'no asset is kept in memory');
      expect(pageFilesOn(b, c.id).toSet(), c.fns.toSet(),
          reason: 'every page is in the store');
      expect(await b.fs.readStoreAsset(c.id, c.asset), isNotNull,
          reason: 'the image went to the store');
      expect(File(b.fs.localPath(c.id)).existsSync(), isFalse,
          reason: 'no whole-notebook package is built');
      expect(await b.fs.isNotebookDownloadSkipped(c.id), isFalse);
      expect(sideFolders(b, c.id), isEmpty, reason: 'no side folder left');
      final identity = await SyncBaselines.identityOf(server);
      final base = await SyncBaselines.read(
          b.fs.notebookStoreDir(c.id), c.id, identity);
      expect(base.pageEtags.keys.toSet(), c.fns.toSet(),
          reason: 'every page ETag is seeded for the next pull');
    });
  });

  test('the downloaded notebook opens with a page window', () async {
    final c = await create20();
    await b.run(() async {
      final e = await entryOn(b, c.id);
      CanvasNotifier.pageResidency = true;
      await b.library.fetchToDevice(c.id, e.remotePath);
      expect(
          await openStoreWindowed(b.canvas, b.sync, b.fs, c.id,
              remotePath: e.remotePath),
          isTrue);
      final s = b.state!;
      expect(s.document.pages.length, 20);
      expect(s.pages.length, lessThanOrEqualTo(7),
          reason: 'only the window around the start page is in memory');
      expect(b.canvas.pagesOnDisk.length + s.pages.length,
          greaterThanOrEqualTo(20));
      expect(s.assetBytes, contains(c.asset),
          reason: 'the image of a window page is loaded at open');
      b.canvas.goToPage(15);
      final f15 = c.fns[15];
      await until(b, () => b.state!.pages.containsKey(f15), 'page 15 loaded');
      expect(b.state!.pages[f15]!.layers.content, isNotEmpty,
          reason: 'the far page holds its strokes');
      await b.canvas.closeNotebook();
    });
  });

  test('a page that never arrives leaves no store behind', () async {
    final c = await create20();
    server.files.remove('${deltaDir(c.id)}pages/${c.fns[9]}');
    await b.run(() async {
      final e = await entryOn(b, c.id);
      CanvasNotifier.pageResidency = true;
      await expectLater(
          b.library.fetchToDevice(c.id, e.remotePath), throwsA(anything));
      expect(await b.fs.hasLooseStore(c.id), isFalse,
          reason: 'an incomplete download is never swapped in');
      expect(sideFolders(b, c.id), isEmpty, reason: 'the side folder is gone');
    });
  });

  test('a failed download again keeps the old copy whole', () async {
    final c = await create20();
    await b.run(() async {
      final e = await entryOn(b, c.id);
      CanvasNotifier.pageResidency = true;
      await b.library.fetchToDevice(c.id, e.remotePath);
      server.files.remove('${deltaDir(c.id)}pages/${c.fns[9]}');
      await expectLater(
          b.library.fetchToDevice(c.id, e.remotePath), throwsA(anything));
      expect(pageFilesOn(b, c.id).toSet(), c.fns.toSet(),
          reason: 'the old store is untouched');
      expect(sideFolders(b, c.id), isEmpty);
    });
  });

  test('flag off: the download is kept in memory as before', () async {
    final c = await create20();
    await b.run(() async {
      final e = await entryOn(b, c.id);
      final r = await b.library.fetchToDevice(c.id, e.remotePath);
      expect(r.pages.length, 20);
      expect(await b.fs.readNotebookFile(c.id), isNotNull,
          reason: 'the old path still writes the package');
    });
  });
}
