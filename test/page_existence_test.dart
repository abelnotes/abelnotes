// Page residency: a page that left memory (debugEvictPage) is "not loaded",
// never "missing" or "deleted". Saves, missing-page checks and pulls must
// keep it alive on the server and in the local store; real deletions still
// delete, everywhere.

@Timeout(Duration(minutes: 2))
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';
import 'support/page_text.dart';

/// The fileName of the document page at [index] on [d] (page 4 → index 3).
String pageFile(SyncDevice d, int index) =>
    d.state!.document.pages[index].fileName;

/// Waits until [cond] holds, failing loudly on timeout instead of letting
/// the test continue with a false assumption.
Future<void> until(SyncDevice d, bool Function() cond, String what) async {
  expect(await d.waitFor(cond), isTrue, reason: 'timed out waiting: $what');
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
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    StrokeOps.restoreDefaults();
  });

  String deltaDir(String id) =>
      '${server.basePath}${AppConfig.deltaSyncDir}$id/';

  List<String> remotePages(String id) => server.files.keys
      .where((k) => k.startsWith(deltaDir(id)) && k.contains('/pages/'))
      .toList()
    ..sort();

  Uint8List? remotePage(String id, String fileName) =>
      server.files['${deltaDir(id)}pages/$fileName'];

  /// A notebook with 6 pages on device a, synced to the server.
  Future<String> createSixPages() => a.run(() async {
        final e = await a.library.createNotebook(title: 'Residency');
        await until(
            a,
            () => server.files.keys
                .any((k) => k.endsWith(AppConfig.storageExtension)),
            'the notebook reached the server');
        await a.open(e);
        for (var i = 0; i < 5; i++) {
          a.canvas.addPage();
        }
        a.drawAll('base');
        await a.canvas.save();
        await until(a, () => !a.state!.isDirty, 'the initial save synced');
        return e.metadata.id;
      });

  /// Device b opens the notebook (all 6 pages arrive) and one save writes
  /// the full loose store to its disk.
  Future<void> openOnB(String id) => b.run(() async {
        await b.library.refresh();
        final be = (b.c.read(notebookListProvider).valueOrNull ?? [])
            .singleWhere((x) => x.metadata.id == id);
        await b.open(be);
        await until(b, () => b.state!.pages.length == 6, 'all 6 pages on b');
        await b.canvas.save();
        await until(b, () => !b.state!.isDirty, 'the store write left clean');
      });

  Future<void> pullOnce(SyncDevice d) =>
      d.run(() => d.canvas.flushPendingWork());

  File localPage(SyncDevice d, String id, String fileName) =>
      File(p.join(d.fs.notebookStoreDir(id), AppConfig.pagesDir, fileName));

  int pageGets(SyncDevice d, String fileName) => d.store.getsByPath.entries
      .where((e) => e.key.endsWith('/pages/$fileName'))
      .fold<int>(0, (sum, e) => sum + e.value);

  test('an evicted page survives a save: server and store keep it', () async {
    final id = await createSixPages();
    await openOnB(id);

    final page4 = pageFile(b, 3);
    await b.run(() async {
      b.canvas.debugEvictPage(page4);
      expect(b.state!.pages.containsKey(page4), isFalse);
      expect(b.canvas.hasPage(page4), isTrue);
      // Edit page 1 and save: guard #2 must not abort over the evicted page.
      b.draw('edit-1', file: pageFile(b, 0), y: 120);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
    });

    // The server still holds page 4, with its original content.
    expect(remotePages(id), hasLength(6),
        reason: 'the save must not drop page 4');
    final bytes = remotePage(id, page4);
    expect(bytes, isNotNull);
    expect(pageText(bytes!), contains('base-$page4'));
    // The local store still holds page 4 too.
    expect(localPage(b, id, page4).existsSync(), isTrue);
  });

  test('checkMissingPages and repairAllMissingPages ignore the evicted page',
      () async {
    final id = await createSixPages();
    await openOnB(id);

    final page4 = pageFile(b, 3);
    await b.run(() async {
      b.canvas.debugEvictPage(page4);
      final res = await b.canvas.checkMissingPages();
      expect(res.goneFromServer, isNot(contains(page4)),
          reason: 'not in memory is not missing');
      expect(b.canvas.repairAllMissingPages({page4}), 0,
          reason: 'the evicted page must not be replaced with a blank');
      expect(b.state!.pages.containsKey(page4), isFalse,
          reason: 'nothing was written into memory either');
    });
  });

  test('a pull with nothing changed does not re-download the evicted page',
      () async {
    final id = await createSixPages();
    await openOnB(id);
    final page4 = pageFile(b, 3);
    final before = pageGets(b, page4);

    await b.run(() async {
      b.canvas.debugEvictPage(page4);
    });
    await pullOnce(b);
    expect(pageGets(b, page4), before,
        reason: 'on disk means known: the pull must not re-download');
    expect(b.state!.pages.containsKey(page4), isFalse);
  });

  test('a real deletion still deletes; the evicted page stays', () async {
    final id = await createSixPages();
    await openOnB(id);
    final page2 = pageFile(b, 1);
    final page4 = pageFile(b, 3);
    expect(localPage(b, id, page4).existsSync(), isTrue);

    await b.run(() async {
      b.canvas.debugEvictPage(page4);
      b.canvas.deletePage(1); // page 2
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'delete save left clean');
    });

    // Server: page 2 gone, page 4 untouched.
    expect(remotePage(id, page2), isNull);
    expect(remotePage(id, page4), isNotNull);
    expect(remotePages(id), hasLength(5));
    // Store: page 2 gone, page 4 still there.
    expect(localPage(b, id, page2).existsSync(), isFalse);
    expect(localPage(b, id, page4).existsSync(), isTrue);
  });
}
