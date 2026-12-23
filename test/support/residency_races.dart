// Page residency: a page is either in memory or only on disk, and no rule may
// read "absent from one of them" as "deleted". Two devices over a fake server
// whose requests can be held or made to fail at a chosen moment.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide test;
import 'package:flutter_test/flutter_test.dart' as flutter_test show test;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';

import 'fake_remote_store.dart';
import 'sync_devices.dart';

/// 1x1 transparent PNG, the smallest decodable image asset.
final Uint8List tinyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

/// The fileName of the document page at [index] on [d] (page 8 -> index 7).
String pageFile(SyncDevice d, int index) =>
    d.state!.document.pages[index].fileName;

/// Waits until [cond] holds, failing loudly on timeout instead of letting
/// the test continue with a false assumption.
Future<void> until(SyncDevice d, bool Function() cond, String what) async {
  expect(await d.waitFor(cond), isTrue, reason: 'timed out waiting: $what');
}

Future<NotebookEntry> entryOn(SyncDevice d, String id) async {
  await d.library.refresh();
  return (d.c.read(notebookListProvider).valueOrNull ?? [])
      .singleWhere((x) => x.metadata.id == id);
}

/// Device b opens the WHOLE notebook (residency off: every page must stay
/// in memory until the loose store exists on disk) and one save writes the
/// full store; then b closes.
Future<void> seedStoreOn(SyncDevice d, String id, int expected) async {
  CanvasNotifier.pageResidency = false;
  try {
    await d.run(() async {
      final e = await entryOn(d, id);
      await d.open(e);
      await until(d, () => d.state!.pages.length == expected,
          'all $expected pages resident');
      await d.canvas.save();
      await until(d, () => !d.state!.isDirty, 'the store write left clean');
      await d.canvas.closeNotebook();
    });
  } finally {
    CanvasNotifier.pageResidency = true;
  }
}

/// Reopen [e] on d with only the window [from]..[from+count) in memory and
/// every stored page listed in pagesOnDisk (the residency open).
Future<void> openWindowed(SyncDevice d, NotebookEntry e,
    {int from = 0, int count = 4}) async {
  final dir = d.fs.notebookStoreDir(e.metadata.id);
  final idx = await d.sync.loadLooseStoreIndex(dir);
  expect(idx, isNotNull, reason: 'the loose store must be on disk');
  final fns = idx!.document.pages.map((pg) => pg.fileName).toList();
  final window = fns.sublist(from, (from + count).clamp(0, fns.length));
  final pages = await d.sync.loadStorePages(dir, window);
  await d.canvas.openNotebook(
      metadata: idx.metadata,
      document: idx.document,
      pages: pages.pages,
      remotePath: e.remotePath,
      pagesOnDisk: idx.pageFiles);
}

class HoldStore extends DeviceStore {
  HoldStore(super.inner);
  bool Function(String)? failGet;
  Completer<void>? holdGet;
  String holdGetSuffix = 'document.json';
  Completer<void>? holdPut;
  String holdPutSuffix = 'metadata.json';
  int heldGets = 0, heldPuts = 0;
  final deletes = <String>[];
  @override
  Future<Uint8List> downloadFile(String p,
      {int? timeoutSeconds, bool criticalVerify = false}) async {
    if (failGet?.call(p) ?? false) throw const SocketException('sim');
    if (holdGet != null && p.endsWith(holdGetSuffix)) {
      heldGets++;
      await holdGet!.future;
    }
    return super.downloadFile(p,
        timeoutSeconds: timeoutSeconds, criticalVerify: criticalVerify);
  }

  @override
  Future<String?> uploadFile(String p, Uint8List d,
      {int? timeoutSeconds,
      bool criticalVerify = false,
      bool skipVerify = false}) async {
    if (holdPut != null && p.endsWith(holdPutSuffix)) {
      heldPuts++;
      await holdPut!.future;
    }
    return super.uploadFile(p, d,
        timeoutSeconds: timeoutSeconds,
        criticalVerify: criticalVerify,
        skipVerify: skipVerify);
  }

  @override
  Future<void> delete(String p) {
    deletes.add(p);
    return super.delete(p);
  }
}

/// Registers one of [parts] shares of the scenarios: they wait on real sync
/// timers, so separate files let them run side by side.
void residencyRaces(int part, {int parts = 3}) {
  var count = 0;
  void test(String name, Future<void> Function() body) {
    if (count++ % parts == part) flutter_test.test(name, body);
  }

  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;
  late HoldStore hs;
  // Which device the page-residency store loader reads: b for the edit runs,
  // a for the puller runs that load their own store copy.
  late SyncDevice loaderDevice;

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
    a = SyncDevice('a', hs = HoldStore(server));
    b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    loaderDevice = a;
    for (final d in syncDevices) {
      await d.init();
    }
    CanvasNotifier.pageResidency = true;
    CanvasNotifier.debugPageLoader = (id, fileNames) async {
      final r = await loaderDevice.sync
          .loadStorePages(loaderDevice.fs.notebookStoreDir(id), fileNames);
      return r.pages;
    };
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    CanvasNotifier.pageResidency = false;
    CanvasNotifier.debugPageLoader = null;
    StrokeOps.restoreDefaults();
  });

  String deltaDir(String id) =>
      '${server.basePath}${AppConfig.deltaSyncDir}$id/';

  /// The remote chunk files of notebook [id].
  List<String> chunkKeys(String id) => server.files.keys
      .where((k) => k.startsWith(deltaDir(id)) && k.contains(StrokeOps.folder))
      .toList();

  /// The file of page [fn] inside the local store of [d].
  String storePagePath(SyncDevice d, String id, String fn) =>
      p.join(d.fs.notebookStoreDir(id), AppConfig.pagesDir, fn);

  /// The page [fn] as stored on [d].
  String localPage(SyncDevice d, String id, String fn) =>
      File(storePagePath(d, id, fn)).readAsStringSync();

  /// A 20-page notebook on device a, every page drawn once, synced. Returns
  /// the id and the page fileNames (state is gone after the close).
  Future<({String id, List<String> fns})> create20() async {
    String id = '';
    List<String> fns = [];
    await a.run(() async {
      final e = await a.library.createNotebook(title: 'ResidencyPull20');
      await until(
          a,
          () => server.files.keys
              .any((k) => k.endsWith(AppConfig.storageExtension)),
          'the notebook reached the server');
      await a.open(e);
      for (var i = 0; i < 19; i++) {
        a.canvas.addPage();
      }
      // No await between addPage and drawAll: a residency tick squeezed in
      // here would drop the never-dirtied first page (create60 pattern).
      a.drawAll('base');
      await a.canvas.save();
      await until(a, () => !a.state!.isDirty, 'the initial save synced');
      id = e.metadata.id;
      fns = [for (final pg in a.state!.document.pages) pg.fileName];
      expect(fns.length, 20, reason: 'create20 must produce 20 pages');
      await a.canvas.closeNotebook();
    });
    return (id: id, fns: fns);
  }

  bool onServer(String id, String fn) =>
      server.files.containsKey('${deltaDir(id)}pages/$fn');
  bool docLists(String id, String fn) =>
      utf8.decode(server.files['${deltaDir(id)}document.json']!).contains(fn);

  Future<String> bAddsPage(String id, {int at = 0}) async {
    late String fNew;
    await seedStoreOn(b, id, 20);
    CanvasNotifier.pageResidency = false;
    await b.run(() async {
      await b.open(await entryOn(b, id));
      b.canvas.goToPage(at);
      final before = b.state!.document.pages.map((e) => e.fileName).toSet();
      b.canvas.addPage();
      fNew = b.state!.document.pages
          .firstWhere((e) => !before.contains(e.fileName))
          .fileName;
      b.draw('new-page', file: fNew);
      await b.settle();
      await b.canvas.closeNotebook();
    });
    CanvasNotifier.pageResidency = true;
    expect(onServer(id, fNew), isTrue);
    return fNew;
  }

  test('a save during the pull of a new page keeps its file', () async {
    final c = await create20();
    final fNew = await bAddsPage(c.id);
    await a.run(() async {
      hs.holdGet = Completer();
      await openWindowed(a, await entryOn(a, c.id), from: 16);
      await until(a, () => File(storePagePath(a, c.id, fNew)).existsSync(),
          'direct write');
      a.draw('mine', file: c.fns[19]);
      final f = a.canvas.save();
      await Future.delayed(const Duration(seconds: 1));
      expect(File(storePagePath(a, c.id, fNew)).existsSync(), isTrue,
          reason: 'a save during the pull keeps the new page');
      hs.holdGet!.complete();
      hs.holdGet = null;
      await f;
      await a.settle();
      await Future.delayed(const Duration(seconds: 4));
      await a.settle();
      expect(File(storePagePath(a, c.id, fNew)).existsSync(), isTrue);
      expect(a.state!.document.pages.any((e) => e.fileName == fNew), isTrue);
      expect(onServer(c.id, fNew), isTrue);
      expect(await a.canvas.ensurePage(fNew), isNotNull);
      expect(hs.deletes.where((p) => p.contains('/pages/')), isEmpty);
    });
  });

  test('a new page whose page list failed to download is not deleted',
      () async {
    final c = await create20();
    final fNew = await bAddsPage(c.id);
    await a.run(() async {
      hs.failGet = (p) => p.endsWith('document.json');
      await openWindowed(a, await entryOn(a, c.id), from: 16);
      await until(a, () => File(storePagePath(a, c.id, fNew)).existsSync(),
          'direct write');
      await Future.delayed(const Duration(seconds: 1));
      hs.failGet = null;
      a.draw('mine', file: c.fns[19]);
      await a.settle();
      await Future.delayed(const Duration(seconds: 5));
      await a.settle();
      for (var i = 0; i < 20 && !docLists(c.id, fNew); i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      await a.settle();
      expect(onServer(c.id, fNew), isTrue);
      expect(docLists(c.id, fNew), isTrue);
      expect(a.state!.document.pages.any((e) => e.fileName == fNew), isTrue);
      expect(hs.deletes.where((p) => p.contains('/pages/')), isEmpty);
    });
  });

  for (final flag in [true, false])
    test(
        'a page deleted offline and edited elsewhere survives (residency $flag)',
        () async {
      final c = await create20();
      final fp = c.fns[3];
      await seedStoreOn(b, c.id, 20);
      CanvasNotifier.pageResidency = flag;
      await a.run(() async {
        final e = await entryOn(a, c.id);
        if (flag)
          await openWindowed(a, e, from: 16);
        else
          await a.open(e);
        await Future.delayed(const Duration(seconds: 2));
        hs.offline = true;
        a.canvas.deletePage(3);
        await a.canvas.save();
        await until(a, () => !a.canvas.remoteSaveInFlight.value, 'x');
      });
      CanvasNotifier.pageResidency = false;
      await b.run(() async {
        await b.open(await entryOn(b, c.id));
        await b.settle();
        b.draw('b-edit', file: fp);
        await b.settle();
        await b.canvas.closeNotebook();
      });
      CanvasNotifier.pageResidency = flag;
      await a.run(() async {
        hs.offline = false;
        a.canvas.state = a.state!.copyWith(isDirty: true);
        for (var i = 0; i < 4; i++) {
          await a.settle();
          await Future.delayed(const Duration(seconds: 3));
        }
        expect(onServer(c.id, fp), isTrue,
            reason: 'the newer edit wins over the queued delete');
        expect(docLists(c.id, fp), isTrue);
      });
    });

  test('strokes on a page opened during a pull survive it', () async {
    final c = await create20();
    final f7 = c.fns[7];
    await seedStoreOn(b, c.id, 20);
    CanvasNotifier.pageResidency = false;
    await b.run(() async {
      await b.open(await entryOn(b, c.id));
      b.draw('b-edit', file: c.fns[1]);
      await b.settle();
      await b.canvas.closeNotebook();
    });
    CanvasNotifier.pageResidency = true;
    await a.run(() async {
      final prefs = await entryOn(a, c.id);
      hs.holdGet = Completer();
      await openWindowed(a, prefs, from: 16);
      await until(a, () => hs.heldGets > 0, 'held');
      a.canvas.goToPage(7);
      await until(
          a,
          () =>
              a.state!.pages.containsKey(f7) && a.state!.currentPageIndex == 7,
          'p7');
      a.draw('mine', file: f7);
      final f = a.canvas.save();
      await Future.delayed(const Duration(seconds: 1));
      hs.holdGet!.complete();
      hs.holdGet = null;
      await Future.delayed(const Duration(milliseconds: 300));
      expect(a.state!.pages.containsKey(f7), isTrue);
      await f;
      for (var i = 0; i < 3; i++) {
        await a.settle();
        await Future.delayed(const Duration(seconds: 3));
      }
      final sv = utf8.decode(server.files['${deltaDir(c.id)}pages/$f7']!,
          allowMalformed: true);
      expect(idsOf(a.state!.pages[f7]), contains('mine'));
      expect(localPage(a, c.id, f7), contains('mine'));
      expect(
          sv.contains('mine') ||
              chunkKeys(c.id).any((k) => utf8
                  .decode(server.files[k]!, allowMalformed: true)
                  .contains('mine')),
          isTrue);
      expect(a.state!.currentPageIndex, 7);
    });
  });

  test('a duplicate opened before its first upload still uploads every page',
      () async {
    final c = await create20();
    await a.run(() async {
      final e = await entryOn(a, c.id);
      final d = (await a.library.duplicateNotebook(e, 'Copy'))!;
      final id = d.metadata.id;
      await openWindowed(a, d, from: 0);
      a.draw('mine', file: c.fns[0]);
      await a.settle();

      for (var i = 0; i < 6; i++) {
        if (server.files.keys
                .where((k) => k.startsWith('${deltaDir(id)}pages/'))
                .length ==
            20) {
          break;
        }
        await Future.delayed(const Duration(seconds: 3));
        await a.settle();
      }

      await a.library.retryPendingUploads();
      expect(
          server.files.keys
              .where((k) => k.startsWith('${deltaDir(id)}pages/'))
              .length,
          20);
      await a.canvas.closeNotebook();
      await a.library.retryPendingUploads();
      await a.fs.deleteNotebook(id);
      await a.library.fetchToDevice(id, d.remotePath);
    });
  });

  test(
      'a duplicate closed right after its first stroke is sent whole by the library',
      () async {
    final c = await create20();
    await a.run(() async {
      final d =
          (await a.library.duplicateNotebook(await entryOn(a, c.id), 'Copy'))!;
      final id = d.metadata.id;
      await openWindowed(a, d, from: 0);
      a.draw('mine', file: c.fns[0]);
      await a.canvas.save();
      await until(a, () => !a.canvas.remoteSaveInFlight.value, 'first push');
      await a.canvas.closeNotebook();
      await a.library.retryPendingUploads();
      expect(
          server.files.keys
              .where((k) => k.startsWith('${deltaDir(id)}pages/'))
              .length,
          20);
    });
  });

  test('pages read from disk during an upload are not marked as unsent',
      () async {
    final c = await create20();
    await a.run(() async {
      await openWindowed(a, await entryOn(a, c.id), from: 0);
      final fns = [for (final e in a.state!.document.pages) e.fileName];
      a.canvas.goToPage(0); // it opens where it was left
      await until(a, () => a.state!.pages.containsKey(fns[0]), 'first page');
      a.draw('mine', file: fns[0]);
      hs.holdPut = Completer<void>();
      final f = a.canvas.save();
      await until(a, () => hs.heldPuts > 0, 'the upload is running');
      a.canvas.goToPage(10);
      await until(a, () => a.state!.pages.containsKey(fns[10]), 'page read');
      hs.holdPut!.complete();
      hs.holdPut = null;
      await f;
      await until(a, () => !a.canvas.remoteSaveInFlight.value, 'pushed');
      await a.canvas.flushPendingWork();
      expect(await a.fs.dirtyPagesOf(c.id), isEmpty);
    });
  });

  test('a page read before a pull rewrote it is read again', () async {
    final c = await create20();
    final f7 = c.fns[7];
    await a.run(() async {
      await openWindowed(a, await entryOn(a, c.id), from: 16);
      await Future.delayed(const Duration(seconds: 3));
      final hold = Completer<void>();
      var started = false;
      final orig = CanvasNotifier.debugPageLoader!;
      CanvasNotifier.debugPageLoader = (id, fns) async {
        final r = await orig(id, fns);
        if (fns.contains(f7)) {
          started = true;
          await hold.future;
        }
        return r;
      };
      a.canvas.goToPage(7);
      await until(a, () => started, 'load');
      final old = (await orig(c.id, [f7]))[f7]!;
      final v2 = old.copyWith(
          layers: old.layers.copyWith(
              content: [...old.layers.content, syncLine('remote', 50)]));
      final ok = await a.canvas.debugStorePulledPage(f7, v2);
      hold.complete();
      await until(a, () => a.state!.pages.containsKey(f7), 'p7');
      expect(ok, isTrue);
      expect(localPage(a, c.id, f7), contains('remote'));
      expect(idsOf(a.state!.pages[f7]), contains('remote'),
          reason: 'memory shows the new copy');
    });
  });

  test('a page file the document does not list is listed on open', () async {
    final c = await create20();
    for (final flag in [false, true]) {
      CanvasNotifier.pageResidency = flag;
      await a.run(() async {
        final src = (await a.sync
                .loadStorePages(a.fs.notebookStoreDir(c.id), [c.fns[2]]))
            .pages[c.fns[2]]!;
        final fn = flag ? 'page_098_bbbb.json' : 'page_099_aaaa.json';
        await a.fs.saveNotebookIncremental(c.id, changedPages: {
          fn: encodePageBytes(src.copyWith(pageId: 'orph-$flag'))
        });
        final e = await entryOn(a, c.id);
        if (flag)
          await openWindowed(a, e, from: 16);
        else
          await a.open(e);
        await Future.delayed(const Duration(seconds: 1));
        a.draw('m$flag', file: c.fns[19]);
        await a.settle();
        await Future.delayed(const Duration(seconds: 2));
        expect(a.state!.document.pages.any((e) => e.fileName == fn), isTrue,
            reason: 'listed again');
        expect(File(storePagePath(a, c.id, fn)).existsSync(), isTrue);
        expect(hs.deletes.where((p) => p.contains('/pages/')), isEmpty);
        await a.canvas.closeNotebook();
      });
    }
  });

  test('turning pages during an upload does not make them edited', () async {
    final c = await create20();
    await a.run(() async {
      await openWindowed(a, await entryOn(a, c.id), from: 16);
      await Future.delayed(const Duration(seconds: 3));
      hs.holdPut = Completer();
      a.draw('x', file: c.fns[19]);
      await a.canvas.save();
      await until(a, () => hs.heldPuts > 0, 'put held');
      a.canvas.goToPage(5);
      await until(a, () => a.state!.pages.containsKey(c.fns[8]), 'win');
      hs.holdPut!.complete();
      hs.holdPut = null;
      await until(a, () => !a.canvas.remoteSaveInFlight.value, 'done');
      hs.putPaths.clear();
      a.draw('y', file: c.fns[5]);
      await a.settle();
      expect(
          hs.putPaths
              .where((p) => p.contains('/pages/'))
              .map(p.basename)
              .where((f) => !f.contains(c.fns[5].split('.').first)),
          isEmpty);
    });
  });
}
