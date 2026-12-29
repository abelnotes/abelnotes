// Asset GC, compaction and PDF-source retire with pages on disk: with
// CanvasNotifier.pageResidency on, the asset sweep must know what the pages
// it cannot see reference (scan the store when refs are unknown), and a save
// must carry a chunked page kept on disk back to the server whole.

@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';
import 'support/page_text.dart';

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

/// A typed text element on the document page at [index] of [d], the way
/// the editor does: state write + dirty.
void writeText(SyncDevice d, String id, int index, String content) {
  final s = d.state!;
  final fn = s.document.pages[index].fileName;
  final page = s.pages[fn]!;
  d.canvas.state = s.copyWith(
    pages: {
      ...s.pages,
      fn: page.copyWith(
          layers: page.layers.copyWith(content: [
        ...page.layers.content,
        ContentElement.text(
            id: id,
            zIndex: 0,
            data: TextData(
                x: 60,
                y: 120,
                width: 300,
                height: 40,
                content: content,
                fontSize: 16)),
      ])),
    },
    isDirty: true,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;
  // Which device the page-residency store loader reads: b for the asset
  // tests, a for the compaction tests that seed their store on a.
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
    a = SyncDevice('a', DeviceStore(server));
    b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    loaderDevice = b;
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

  List<String> remotePages(String id) => server.files.keys
      .where((k) => k.startsWith(deltaDir(id)) && k.contains('/pages/'))
      .toList()
    ..sort();

  Uint8List? remotePage(String id, String fileName) =>
      server.files['${deltaDir(id)}pages/$fileName'];

  /// A notebook with 10 pages on device a, every page drawn once, synced.
  Future<String> create10() => a.run(() async {
        final e = await a.library.createNotebook(title: 'Assets10');
        await until(
            a,
            () => server.files.keys
                .any((k) => k.endsWith(AppConfig.storageExtension)),
            'the notebook reached the server');
        await a.open(e);
        for (var i = 0; i < 9; i++) {
          a.canvas.addPage();
        }
        a.drawAll('base');
        await a.canvas.save();
        await until(a, () => !a.state!.isDirty, 'the initial save synced');
        return e.metadata.id;
      });

  /// Device b opens the WHOLE notebook (residency off: every page must stay
  /// in memory until the loose store exists on disk) and one save writes the
  /// full store; then b closes. Returns the library entry.
  Future<NotebookEntry> seedBStore(String id) async {
    CanvasNotifier.pageResidency = false;
    try {
      return await b.run(() async {
        final be = await entryOn(b, id);
        await b.open(be);
        await until(
            b, () => b.state!.pages.length == 10, 'all 10 pages resident on b');
        await b.canvas.save();
        await until(b, () => !b.state!.isDirty, 'the store write left clean');
        await b.canvas.closeNotebook();
        return be;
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

  /// Edits the page at [index] of [d] twice, saving in between, so the
  /// strokes of the second edit reach the server as a chunk. Page 7 of
  /// [d] with the strokes named c7-1 / c7-2.
  Future<void> chunkPage7(SyncDevice d, String f7) async {
    d.canvas.goToPage(7);
    await until(d, () => d.state!.pages.containsKey(f7), 'page 7 loaded');
    d.draw('c7-1', file: f7, y: 100);
    await d.canvas.save();
    await until(d, () => !d.state!.isDirty, 'the first edit synced');
    await until(d, () => !d.canvas.remoteSaveInFlight.value,
        'its push finished');
    // A tick may have dropped the clean page: make it current again.
    d.canvas.goToPage(7);
    await until(d, () => d.state!.pages.containsKey(f7), 'page 7 loaded again');
    d.draw('c7-2', file: f7, y: 200);
    await d.canvas.save();
    await until(d, () => !d.state!.isDirty, 'the second edit synced');
    await until(d, () => !d.canvas.remoteSaveInFlight.value,
        'its push finished');
  }

  /// The remote chunk files of notebook [id].
  List<String> chunkKeys(String id) => server.files.keys
      .where((k) => k.startsWith(deltaDir(id)) && k.contains(StrokeOps.folder))
      .toList();

  test('orphan pruned after the disk-refs scan, image of a page on disk kept',
      () async {
    final id = await create10();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f8 = pageFile(b, 8);
      b.canvas.goToPage(8);
      await until(b, () => b.state!.pages.containsKey(f8), 'page 8 loaded');
      final assetId =
          b.canvas.addImageElement(const Offset(20, 20), f8, tinyPng, 20, 20);
      expect(assetId, isNotNull, reason: 'the image was stored');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'the push finished');
      // Out of the window and pushed. The tick only drops pages farther
      // than 3*radius from the view, which a 10-page notebook never is: the
      // residency hook puts page 8 on disk instead, and the other on-disk
      // pages keep refs nobody cached, so the sweep must scan the store.
      b.canvas.goToPage(0);
      b.canvas.debugEvictPage(f8);
      expect(b.canvas.pagesOnDisk.contains(f8), isTrue,
          reason: 'page 8 moved to disk');
      // An orphan asset nobody references, plus the image above.
      final s = b.state!;
      b.canvas.state =
          s.copyWith(assetBytes: {...s.assetBytes, 'orph': tinyPng});
      b.canvas.debugPruneOrphanAssets();
      await until(
          b,
          () => !b.state!.assetBytes.containsKey('orph'),
          'the disk-refs scan landed and the sweep pruned');
      expect(b.state!.assetBytes, contains(assetId),
          reason: 'the image of a page on disk is kept');
    });
  });

  test('nothing is pruned while the disk-refs scan is still loading', () async {
    final id = await create10();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f8 = pageFile(b, 8);
      b.canvas.goToPage(8);
      await until(b, () => b.state!.pages.containsKey(f8), 'page 8 loaded');
      final assetId =
          b.canvas.addImageElement(const Offset(20, 20), f8, tinyPng, 20, 20);
      expect(assetId, isNotNull, reason: 'the image was stored');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'the push finished');
      b.canvas.goToPage(0);
      b.canvas.debugEvictPage(f8);
      expect(b.canvas.pagesOnDisk.contains(f8), isTrue,
          reason: 'page 8 moved to disk');
      final s = b.state!;
      b.canvas.state =
          s.copyWith(assetBytes: {...s.assetBytes, 'orph': tinyPng});
      // Gate the store loader: the scan cannot finish while it waits.
      final gate = Completer<void>();
      CanvasNotifier.debugPageLoader = (id2, fns) async {
        await gate.future;
        final r = await b.sync.loadStorePages(b.fs.notebookStoreDir(id2), fns);
        return r.pages;
      };
      b.canvas.debugPruneOrphanAssets();
      await Future.delayed(const Duration(milliseconds: 400));
      expect(b.state!.assetBytes, contains('orph'),
          reason: 'the sweep refuses to prune before the scan lands');
      expect(b.state!.assetBytes, contains(assetId));
      gate.complete();
      await until(
          b,
          () => !b.state!.assetBytes.containsKey('orph'),
          'the scan landed and the sweep pruned');
      expect(b.state!.assetBytes, contains(assetId));
    });
  });

  test('the image of an evicted page stays until the page is deleted', () async {
    final id = await create10();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f2 = pageFile(b, 2);
      b.canvas.goToPage(2);
      await until(
          b,
          () =>
              b.state!.pages.containsKey(f2) && b.state!.currentPageIndex == 2,
          'page 2 loaded and current');
      final assetId =
          b.canvas.addImageElement(const Offset(20, 20), f2, tinyPng, 20, 20);
      expect(assetId, isNotNull, reason: 'the image was stored');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'the push finished');
      // The page leaves memory; its refs go into the disk cache.
      b.canvas.debugEvictPage(f2);
      expect(b.canvas.pagesOnDisk.contains(f2), isTrue);
      b.canvas.debugPruneOrphanAssets();
      await until(
          b,
          () => b.canvas.debugAllReferencedAssetIds(
              b.state!.document, b.state!.pages) != null,
          'the disk-refs scan landed');
      expect(b.state!.assetBytes, contains(assetId),
          reason: 'the page on disk still references the image');
      // A real deletion: the sweep may now prune the image.
      b.canvas.deletePage(2);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'delete save left clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'the delete push finished');
      await until(
          b,
          () => !b.state!.assetBytes.containsKey(assetId),
          'the image was pruned');
    });
  });

  test('the asset-refs answer is null while a page on disk has unknown refs',
      () async {
    // Sanctioned fallback: PdfSources._retireUnused needs a whole
    // CanvasCore + store harness (pdf_sources_sync_test.dart only covers
    // SyncService.syncPdfSources), so the shared answer it now gates on is
    // pinned here directly.
    final id = await create10();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      Set<String>? refs() =>
          b.canvas.debugAllReferencedAssetIds(b.state!.document, b.state!.pages);
      expect(refs(), isNull,
          reason: 'pages on disk with unknown refs: the retire must wait');
      CanvasNotifier.pageResidency = false;
      try {
        expect(refs(), isNotNull,
            reason: 'flag off: the old behaviour never refuses');
      } finally {
        CanvasNotifier.pageResidency = true;
      }
      final f5 = pageFile(b, 5);
      b.canvas.goToPage(5);
      await until(b, () => b.state!.pages.containsKey(f5), 'page 5 loaded');
      final assetId =
          b.canvas.addImageElement(const Offset(20, 20), f5, tinyPng, 20, 20);
      expect(assetId, isNotNull, reason: 'the image was stored');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'the push finished');
      b.canvas.goToPage(0);
      b.canvas.debugEvictPage(f5);
      expect(b.canvas.pagesOnDisk.contains(f5), isTrue,
          reason: 'page 5 moved to disk');
      expect(refs(), isNull,
          reason: 'the evicted page has unknown refs again');
      b.canvas.debugPruneOrphanAssets();
      await until(b, () => refs() != null, 'the disk-refs scan landed');
      expect(refs()!, contains(assetId),
          reason: 'the scanned refs cover the image');
    });
  });

  test('the next save writes a chunked page on disk back whole', () async {
    loaderDevice = a;
    final id = await create10();
    final f7 = pageFile(a, 7);
    var diskLoadsForF7 = 0;
    await a.run(() async {
      await chunkPage7(a, f7);
      expect(chunkKeys(id), isNotEmpty,
          reason: 'the second edit wrote a stroke chunk');
      // Page 7 leaves memory; it stays on disk and on the server.
      a.canvas.goToPage(0);
      a.canvas.debugEvictPage(f7);
      expect(a.state!.pages.containsKey(f7), isFalse);
      expect(a.canvas.pagesOnDisk.contains(f7), isTrue);
      // Count the store reads of page 7 from here on.
      final baseLoader = CanvasNotifier.debugPageLoader!;
      CanvasNotifier.debugPageLoader = (id2, fns) async {
        if (fns.contains(f7)) diskLoadsForF7++;
        return baseLoader(id2, fns);
      };
      // The gate closes: chunks stop being written, compaction is due.
      StrokeOps.readersHold = const Duration(days: 14);
      writeText(a, 'cmp', 0, 'compact-me');
      await a.canvas.save();
      await until(a, () => !a.state!.isDirty,
          'the compaction save left the state clean');
      await until(a, () => !a.canvas.remoteSaveInFlight.value,
          'the compaction push finished');
      expect(diskLoadsForF7, greaterThan(0),
          reason: 'page 7 came from the store, not from memory');
      final bytes = remotePage(id, f7);
      expect(bytes, isNotNull, reason: 'page 7 stayed on the server');
      expect(pageText(bytes!), contains('c7-2'),
          reason: 'the whole write carries the strokes');
      expect(remotePages(id), hasLength(10), reason: 'no page was lost');
      expect(a.state!.pages.containsKey(f7), isFalse,
          reason: 'the compaction never made the page resident');
      expect(a.canvas.pagesOnDisk.contains(f7), isTrue);
      expect(a.canvas.debugCompactQueue(), isEmpty,
          reason: 'the queue was drained by the save');
    });
  });

  test('a compaction page whose store load fails stays queued', () async {
    loaderDevice = a;
    final id = await create10();
    final f7 = pageFile(a, 7);
    await a.run(() async {
      await chunkPage7(a, f7);
      expect(chunkKeys(id), isNotEmpty,
          reason: 'the second edit wrote a stroke chunk');
      a.canvas.goToPage(0);
      a.canvas.debugEvictPage(f7);
      expect(a.canvas.pagesOnDisk.contains(f7), isTrue);
      // The store read of page 7 fails: the save cannot carry it. The loader
      // returns a map without it, the way an unreadable store page does.
      CanvasNotifier.debugPageLoader = (id2, fns) async {
        if (fns.contains(f7)) return {};
        final r =
            await a.sync.loadStorePages(a.fs.notebookStoreDir(id2), fns);
        return r.pages;
      };
      StrokeOps.readersHold = const Duration(days: 14);
      writeText(a, 'brk', 0, 'cannot-compact-yet');
      await a.canvas.save();
      await until(a, () => !a.state!.isDirty,
          'the failed-compaction save left the state clean');
      await until(a, () => !a.canvas.remoteSaveInFlight.value,
          'its push finished');
      expect(a.canvas.debugCompactQueue(), contains(f7),
          reason: 'the load failure left the page queued');
      expect(pageText(remotePage(id, f7)!), isNot(contains('c7-2')),
          reason: 'page 7 was not written whole');
      // Loader fixed: the next save carries the queued page.
      CanvasNotifier.debugPageLoader = (id2, fns) async {
        final r = await a.sync.loadStorePages(a.fs.notebookStoreDir(id2), fns);
        return r.pages;
      };
      writeText(a, 'fin', 0, 'now-compact');
      await a.canvas.save();
      await until(a, () => !a.state!.isDirty,
          'the repair save left the state clean');
      await until(a, () => !a.canvas.remoteSaveInFlight.value,
          'its push finished');
      expect(a.canvas.debugCompactQueue(), isEmpty,
          reason: 'the queued page reached the server');
      expect(pageText(remotePage(id, f7)!), contains('c7-2'),
          reason: 'the queued page reached the server');
      expect(a.state!.pages.containsKey(f7), isFalse,
          reason: 'the compaction never made the page resident');
      expect(a.canvas.pagesOnDisk.contains(f7), isTrue);
    });
  });
}