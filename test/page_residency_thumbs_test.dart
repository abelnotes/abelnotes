// Disk page thumbnails (stage 7c of page residency): a windowed 60-page
// notebook renders thumbnails for pages that exist only on disk WITHOUT
// loading them into editor memory, and a page edited then evicted never
// shows its old thumbnail again.
//
// The residency setup is copied from test/page_residency_editor_test.dart.

@Timeout(Duration(minutes: 5))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

/// The fileName of the document page at [index] on [d] (page 40 -> index 39).
String pageFile(SyncDevice d, int index) =>
    d.state!.document.pages[index].fileName;

/// Waits until [cond] holds, failing loudly on timeout.
Future<void> until(SyncDevice d, bool Function() cond, String what) async {
  expect(await d.waitFor(cond), isTrue, reason: 'timed out waiting: $what');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;
  late int loaderCalls;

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
    CanvasNotifier.pageResidency = true;
    loaderCalls = 0;
    CanvasNotifier.debugPageLoader = (id, fileNames) async {
      loaderCalls++;
      final r =
          await b.sync.loadStorePages(b.fs.notebookStoreDir(id), fileNames);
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

  Future<NotebookEntry> entryOn(SyncDevice d, String id) async {
    await d.library.refresh();
    return (d.c.read(notebookListProvider).valueOrNull ?? [])
        .singleWhere((x) => x.metadata.id == id);
  }

  /// A notebook with 60 pages on device a, every page drawn once, synced.
  Future<String> create60() => a.run(() async {
        final e = await a.library.createNotebook(title: 'Residency60');
        await until(
            a,
            () => server.files.keys
                .any((k) => k.endsWith(AppConfig.storageExtension)),
            'the notebook reached the server');
        await a.open(e);
        for (var i = 0; i < 59; i++) {
          a.canvas.addPage();
        }
        a.drawAll('base');
        await a.canvas.save();
        await until(a, () => !a.state!.isDirty, 'the initial save synced');
        return e.metadata.id;
      });

  /// Device b opens the WHOLE notebook (residency off) and one save writes
  /// the full store; then b closes. Returns the library entry.
  Future<NotebookEntry> seedBStore(String id) async {
    CanvasNotifier.pageResidency = false;
    try {
      return await b.run(() async {
        final be = await entryOn(b, id);
        await b.open(be);
        await until(
            b, () => b.state!.pages.length == 60, 'all 60 pages resident on b');
        await b.canvas.save();
        await until(b, () => !b.state!.isDirty, 'the store write left clean');
        await b.canvas.closeNotebook();
        return be;
      });
    } finally {
      CanvasNotifier.pageResidency = true;
    }
  }

  /// Reopen [e] on d with only the window in memory and every stored page
  /// listed in pagesOnDisk (the residency open).
  Future<void> openWindowed(SyncDevice d, NotebookEntry e) async {
    final dir = d.fs.notebookStoreDir(e.metadata.id);
    final idx = await d.sync.loadLooseStoreIndex(dir);
    expect(idx, isNotNull, reason: 'the loose store must be on disk');
    final fns = idx!.document.pages.map((pg) => pg.fileName).toList();
    final window = fns.sublist(0, 4);
    final pages = await d.sync.loadStorePages(dir, window);
    await d.canvas.openNotebook(
        metadata: idx.metadata,
        document: idx.document,
        pages: pages.pages,
        remotePath: e.remotePath,
        pagesOnDisk: idx.pageFiles);
  }

  int diskThumbCount(int from, int to) {
    var n = 0;
    for (var i = from; i < to; i++) {
      if (b.canvas.diskThumbs.imageFor(pageFile(b, i)) != null) n++;
    }
    return n;
  }

  test('disk thumbs render pages that are only on disk', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final pagesBefore = b.state!.pages.length;
      final loaderBefore = loaderCalls;
      for (var i = 20; i < 30; i++) {
        final fn = pageFile(b, i);
        expect(b.state!.pages.containsKey(fn), isFalse,
            reason: 'page $i is only on disk');
        expect(b.canvas.hasPage(fn), isTrue,
            reason: 'page $i is known via disk');
        b.canvas.diskThumbs.request(fn, 60);
      }
      final gotAll = await b.waitFor(() => diskThumbCount(20, 30) == 10);
      expect(gotAll, isTrue, reason: 'all 10 disk thumbnails arrived');
      expect(b.state!.pages.length, pagesBefore,
          reason: 'thumbnails never load pages into editor memory');
      expect(loaderCalls - loaderBefore, lessThanOrEqualTo(2),
          reason: '10 names in one frame go out in at most 2 batches');
      for (var i = 20; i < 30; i++) {
        expect(b.canvas.diskThumbs.imageFor(pageFile(b, i)), isNotNull,
            reason: 'thumbnail for page $i ready');
      }
    });
  });

  test('editing then evicting forgets the old thumbnail', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f30 = pageFile(b, 30);
      expect(b.state!.pages.containsKey(f30), isFalse,
          reason: 'page 30 is only on disk');
      b.canvas.diskThumbs.request(f30, 60);
      expect(await b.waitFor(() => b.canvas.diskThumbs.imageFor(f30) != null),
          isTrue,
          reason: 'the disk thumbnail arrived');
      // Loading it into memory drops the thumbnail: tiles draw the live page.
      b.canvas.goToPage(30);
      await until(b, () => b.state!.pages.containsKey(f30), 'page 30 loaded');
      expect(b.canvas.diskThumbs.imageFor(f30), isNull,
          reason: 'the thumbnail goes when the page enters memory');
      b.draw('edit-30', file: f30, y: 150);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left clean');
      await until(
          b, () => !b.canvas.remoteSaveInFlight.value, 'the push finished');
      // Eviction: whatever the cache held for f30 must be gone.
      b.canvas.debugEvictPage(f30);
      expect(b.state!.pages.containsKey(f30), isFalse);
      expect(b.canvas.diskThumbs.imageFor(f30), isNull,
          reason: 'no stale copy of the edited page');
      // The next request renders the CURRENT on-disk copy.
      b.canvas.diskThumbs.request(f30, 60);
      expect(await b.waitFor(() => b.canvas.diskThumbs.imageFor(f30) != null),
          isTrue,
          reason: 'the fresh thumbnail arrives after eviction');
    });
  });
}
