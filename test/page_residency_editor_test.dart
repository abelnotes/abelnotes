// Page residency in the editor: with CanvasNotifier.pageResidency on, device
// b opens a 60-page notebook with only the window in memory and the rest
// listed in pagesOnDisk. Navigating moves the window (load + drop), pins
// keep dirty pages, saves never delete on-disk pages, and a real deletion
// still deletes everywhere.

@Timeout(Duration(minutes: 5))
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
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/features/pages_tray/application/pages_tray_provider.dart';
import 'package:abelnotes/features/pages_tray/domain/pages_tray.dart'
    show TrayMode;
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

/// The fileName of the document page at [index] on [d] (page 40 -> index 39).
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

  String deltaDir(String id) =>
      '${server.basePath}${AppConfig.deltaSyncDir}$id/';

  List<String> remotePages(String id) => server.files.keys
      .where((k) => k.startsWith(deltaDir(id)) && k.contains('/pages/'))
      .toList()
    ..sort();

  Uint8List? remotePage(String id, String fileName) =>
      server.files['${deltaDir(id)}pages/$fileName'];

  File localPage(SyncDevice d, String id, String fileName) =>
      File(p.join(d.fs.notebookStoreDir(id), AppConfig.pagesDir, fileName));

  Future<NotebookEntry> entryOn(SyncDevice d, String id) async {
    await d.library.refresh();
    return (d.c.read(notebookListProvider).valueOrNull ?? [])
        .singleWhere((x) => x.metadata.id == id);
  }

  /// A typed text element on the document page at [index] of [d], the way
  /// the editor does (test/page_residency_find_test.dart): state write + dirty.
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

  /// Edits page [index] of [d], saves, and waits until the local write and
  /// the push are both done: the page is on disk and on the server.
  Future<void> editSavePush(
      SyncDevice d, int index, void Function() edit) async {
    final fn = pageFile(d, index);
    d.canvas.goToPage(index);
    await until(d, () => d.state!.pages.containsKey(fn), 'page $fn loaded');
    edit();
    await d.canvas.save();
    await until(d, () => !d.state!.isDirty, 'save left the state clean');
    // remoteSaveInFlight is true from the moment save() hands the upload to
    // the background task, so it clears only when the push is done.
    await until(d, () => !d.canvas.remoteSaveInFlight.value, 'push finished');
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

  test('windowed open: only the window is in memory, every page is known',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      expect(loaderCalls, 0,
          reason: 'the window came with the open, nothing to load');
      expect(b.state!.pages.length, lessThanOrEqualTo(7),
          reason: 'window plus pins only, out of 60 pages');
      expect(b.state!.pages.length, greaterThanOrEqualTo(1));
      for (var i = 0; i < 60; i++) {
        expect(b.canvas.hasPage(pageFile(b, i)), isTrue,
            reason: 'page $i must be known: memory or disk');
      }
      expect(b.canvas.pagesOnDisk, contains(pageFile(b, 59)));
    });
  });

  test('navigating loads the new window and drops page 0', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f0 = pageFile(b, 0);
      final f40 = pageFile(b, 40);
      b.canvas.goToPage(40);
      await until(
          b,
          () =>
              b.state!.pages.containsKey(f40) &&
              !b.state!.pages.containsKey(f0),
          'page 40 resident and page 0 dropped');
      expect(loaderCalls, greaterThan(0),
          reason: 'the new window comes from the store loader');
      for (var i = 37; i <= 43; i++) {
        expect(b.state!.pages.containsKey(pageFile(b, i)), isTrue,
            reason: 'the window around page 40 is resident');
      }
      expect(b.state!.pages.length, lessThanOrEqualTo(24),
          reason: 'maxResident cap');
      expect(b.canvas.hasPage(f0), isTrue,
          reason: 'dropped from memory is not missing');
    });
  });

  test('a dirty page stays resident until saved and pushed', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f40 = pageFile(b, 40);
      final f5 = pageFile(b, 5);
      b.canvas.goToPage(40);
      await until(b, () => b.state!.pages.containsKey(f40), 'page 40 loaded');
      b.draw('edit-40', file: f40, y: 150);
      b.canvas.goToPage(5);
      await until(b, () => b.state!.pages.containsKey(f5), 'page 5 loaded');
      expect(b.state!.pages.containsKey(f40), isTrue,
          reason: 'the dirty pin keeps page 40 resident');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
      // Clean and out of the window now: the next tick may drop it.
      b.canvas.goToPage(20);
      await until(
          b,
          () =>
              b.state!.pages.containsKey(pageFile(b, 17)) &&
              !b.state!.pages.containsKey(f40),
          'window moved to page 20 and page 40 evicted');
      expect(b.canvas.hasPage(f40), isTrue);
    });
  });

  test('a typed-and-saved page is evicted once saved and pushed', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f30 = pageFile(b, 30);
      await editSavePush(b, 30, () {
        writeText(b, 'tiger-30', 30, 'tiger on page 30');
      });
      // Out of the window, on disk and on the server: the tick may drop it.
      b.canvas.goToPage(0);
      final evicted = await b.waitFor(() => !b.state!.pages.containsKey(f30));
      expect(evicted, isTrue,
          reason: 'a saved-and-pushed page must become evictable');
      expect(b.canvas.hasPage(f30), isTrue);
      expect(b.canvas.pagesOnDisk.contains(f30), isTrue);
    });
  });

  test('a stroke-and-saved page is evicted once saved and pushed', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f30 = pageFile(b, 30);
      await editSavePush(b, 30, () => b.draw('edit-30', file: f30, y: 150));
      b.canvas.goToPage(0);
      final evicted = await b.waitFor(() => !b.state!.pages.containsKey(f30));
      expect(evicted, isTrue,
          reason: 'a saved-and-pushed page must become evictable');
      expect(b.canvas.hasPage(f30), isTrue);
      expect(b.canvas.pagesOnDisk.contains(f30), isTrue);
    });
  });

  test('a page edited during the push is evicted after the push lands',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f30 = pageFile(b, 30);
      // Edit and save, but navigate away WHILE the push is still in flight.
      b.canvas.goToPage(30);
      await until(b, () => b.state!.pages.containsKey(f30), 'page 30 loaded');
      writeText(b, 'tiger-30', 30, 'tiger on page 30');
      await b.canvas.save();
      b.canvas.goToPage(0);
      await until(b, () => b.state!.pages.containsKey(pageFile(b, 3)),
          'page 3 loaded after navigating back');
      // Both the local write and the push finish in the background.
      await until(b, () => !b.state!.isDirty, 'background save left clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'background push finished');
      final evicted = await b.waitFor(() => !b.state!.pages.containsKey(f30));
      expect(evicted, isTrue,
          reason: 'the push landed after the page left the window; the tick '
              'that follows it must drop the now-clean page');
      expect(b.canvas.hasPage(f30), isTrue);
      expect(b.canvas.pagesOnDisk.contains(f30), isTrue);
    });
  });

  test('a typed-but-unsaved page is never evicted', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f30 = pageFile(b, 30);
      b.canvas.goToPage(30);
      await until(b, () => b.state!.pages.containsKey(f30), 'page 30 loaded');
      writeText(b, 'tiger-30', 30, 'tiger on page 30');
      b.canvas.goToPage(0);
      await until(b, () => b.state!.pages.containsKey(pageFile(b, 3)),
          'page 3 loaded after navigating back');
      expect(b.state!.pages.containsKey(f30), isTrue,
          reason: 'the dirty pin keeps the unsaved page resident');
    });
  });

  test('saving after visiting every tenth page keeps all 60 pages', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      for (var i = 0; i < 60; i += 10) {
        b.canvas.goToPage(i);
        await until(b, () => b.state!.pages.containsKey(pageFile(b, i)),
            'page $i loaded');
      }
      expect(loaderCalls, greaterThan(0));
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
    });
    expect(remotePages(id), hasLength(60),
        reason: 'no visited-but-evicted page may be deleted');
    for (var i = 0; i < 60; i++) {
      final fn = pageFile(b, i);
      final bytes = remotePage(id, fn);
      expect(bytes, isNotNull, reason: 'page $i on the server');
      expect(utf8.decode(bytes!), contains('base-'),
          reason: 'page $i keeps its original content');
      expect(localPage(b, id, fn).existsSync(), isTrue,
          reason: 'page $i still in the local store');
    }
  });

  test('deleting a page that is not resident deletes it everywhere', () async {
    final id = await create60();
    await seedBStore(id);
    var f50 = '';
    var f49 = '';
    var f51 = '';
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      f50 = pageFile(b, 50);
      f49 = pageFile(b, 49);
      f51 = pageFile(b, 51);
      expect(b.state!.pages.containsKey(f50), isFalse,
          reason: 'page 50 is only on disk');
      b.canvas.deletePage(50);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'delete save left clean');
    });
    expect(remotePage(id, f50), isNull,
        reason: 'a real deletion deletes on the server too');
    expect(remotePages(id), hasLength(59));
    expect(remotePage(id, f49), isNotNull);
    expect(remotePage(id, f51), isNotNull);
    expect(localPage(b, id, f50).existsSync(), isFalse);
    expect(localPage(b, id, f49).existsSync(), isTrue);
    expect(localPage(b, id, f51).existsSync(), isTrue);
  });

  test('an unpushed edit on disk comes back resident and is pushed', () async {
    final id = await create60();
    await seedBStore(id);
    NotebookEntry? be;
    await b.run(() async {
      be = await entryOn(b, id);
      await openWindowed(b, be!);
      b.canvas.goToPage(30);
      final f30 = pageFile(b, 30);
      await until(b, () => b.state!.pages.containsKey(f30), 'page 30 loaded');
      b.draw('edit-30', file: f30, y: 150);
      b.store.offline = true;
      await b.canvas.save();
      await until(b, () => !b.canvas.remoteSaveInFlight.value,
          'the offline push attempt finished');
    });
    await b.crash();
    b.store.offline = false;
    var f30 = '';
    await b.run(() async {
      await openWindowed(b, be!);
      f30 = pageFile(b, 30);
      expect(b.state!.pages.containsKey(f30), isTrue,
          reason: 'the dirty page loads back into memory on open');
      // The unpushed edit flips the notebook dirty shortly after open.
      await until(b, () => b.state!.isDirty, 'unpushed edit flipped dirty');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'the re-push left clean');
    });
    final bytes = remotePage(id, f30);
    expect(bytes, isNotNull);
    expect(utf8.decode(bytes!), contains('edit-30'),
        reason: 'the offline edit reached the server');
  });

  test('jumping to a page that is not resident never shows it unloaded',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final seen = <CanvasState>[];
      void listener(CanvasState? prev, CanvasState? next) {
        if (next != null) seen.add(next);
      }

      final sub = b.c.listen<CanvasState?>(canvasProvider, listener);
      b.canvas.goToPage(45);
      final landed = await b.waitFor(() =>
          b.state!.currentPageIndex == 45 &&
          b.state!.pages.containsKey(pageFile(b, 45)));
      sub.close();
      expect(landed, isTrue, reason: 'the jump lands on page 45');
      for (final s in seen) {
        expect(s.currentPageIndex == 45 && s.currentPage == null, isFalse,
            reason: 'page 45 was shown as current while not loaded');
      }
      expect(b.state!.currentPage, isNotNull);
      expect(b.state!.currentPage!.layers.content, isNotEmpty,
          reason: 'page 45 shows its stored content');
    });
  });

  test('quick page turns count on, and the last one asked for wins', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      await openWindowed(b, await entryOn(b, id));
      b.canvas.goToPage(30);
      b.canvas.nextPage();
      b.canvas.nextPage();
      await until(b, () => b.state!.currentPageIndex == 32, 'lands on 32');
      b.canvas.goToPage(50);
      b.canvas.goToPage(33);
      await until(b, () => b.state!.currentPageIndex == 33, 'lands on 33');
      await Future.delayed(const Duration(seconds: 1));
      expect(b.state!.currentPageIndex, 33, reason: 'the older jump is dropped');
    });
  });

  test('paper for all pages reaches the ones only on disk, as one step',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      await openWindowed(b, await entryOn(b, id));
      final far = pageFile(b, 50);
      final was =
          (await b.canvas.ensurePage(far))!.layers.background.lineSpacing;
      await b.canvas.setLineSpacing(was + 11, allPages: true);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'saved');
      await until(b, () => !b.canvas.remoteSaveInFlight.value, 'pushed');
      for (final i in [0, 20, 50, 59]) {
        expect((await b.canvas.ensurePage(pageFile(b, i)))!
            .layers.background.lineSpacing, was + 11, reason: 'page $i');
      }
      b.canvas.undo();
      expect((await b.canvas.ensurePage(far))!.layers.background.lineSpacing,
          was);
    });
  });

  test('duplicating a page that is not resident keeps 61 pages everywhere',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final f50 = pageFile(b, 50);
      expect(b.state!.pages.containsKey(f50), isFalse,
          reason: 'page 50 is only on disk');
      b.canvas.duplicatePage(50);
      expect(await b.waitFor(() => b.state!.pageCount == 61), isTrue);
      final st = b.state!;
      final f51 = st.document.pages[51].fileName;
      expect(st.document.pages[51].pageId, isNot(st.document.pages[50].pageId));
      expect(st.pages.containsKey(f50), isTrue,
          reason: 'the source page is resident for the copy');
      expect(st.pages[f51]!.layers.content.length,
          st.pages[f50]!.layers.content.length,
          reason: 'the copy carries the source content');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'duplicate save left clean');
    });
    expect(remotePages(id), hasLength(61),
        reason: 'the server holds all 61 pages');
    final dir =
        Directory(p.join(b.fs.notebookStoreDir(id), AppConfig.pagesDir));
    expect(dir.listSync(), hasLength(61),
        reason: 'the local store holds all 61 pages');
  });

  test('tray capture takes pages that are only on disk', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      for (final i in [20, 21, 22]) {
        expect(b.state!.pages.containsKey(pageFile(b, i)), isFalse,
            reason: 'page $i is only on disk');
      }
      final tray = b.c.read(pagesTrayProvider.notifier);
      final result = await tray.capture(TrayMode.copy, b.state!, {20, 21, 22});
      expect(result, CaptureResult.ok);
      final t = b.c.read(pagesTrayProvider).tray;
      expect(t, isNotNull);
      expect(t!.pages, hasLength(3),
          reason: 'three complete tray pages, none skipped');
      final fns = [for (final tp in t.pages) tp.entry.fileName];
      for (final i in [20, 21, 22]) {
        expect(fns, contains(pageFile(b, i)));
      }
    });
  });

  test('two concurrent ensurePage calls for one page make one load', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final fn = pageFile(b, 45);
      expect(b.state!.pages.containsKey(fn), isFalse);
      final before = loaderCalls;
      final results = await Future.wait([
        b.canvas.ensurePage(fn),
        b.canvas.ensurePage(fn),
      ]);
      expect(loaderCalls, before + 1, reason: 'one shared store load');
      expect(results[0], isNotNull);
      expect(results[1], isNotNull);
      expect(b.state!.pages.containsKey(fn), isTrue);
    });
  });

  test('setPageTextLayer reaches a page that is only on disk', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final fn = pageFile(b, 45);
      expect(b.state!.pages.containsKey(fn), isFalse);
      b.canvas.setPageTextLayer(
          fn,
          const PdfTextLayer(
            sourceAssetPath: '',
            runs: [
              PdfTextRun(
                  text: 'on-disk-layer', x: 10, y: 10, width: 100, height: 20),
            ],
          ));
      expect(await b.waitFor(() => b.state!.isDirty), isTrue);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'text-layer save left clean');
    });
    final bytes = remotePage(id, pageFile(b, 45));
    expect(bytes, isNotNull);
    expect(utf8.decode(bytes!), contains('on-disk-layer'),
        reason: 'the text layer reached the server copy');
    expect(localPage(b, id, pageFile(b, 45)).readAsStringSync(),
        contains('on-disk-layer'),
        reason: 'the text layer reached the local store copy');
  });

  test('flag off: pagesOnDisk ignored, the passed pages are kept', () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      CanvasNotifier.pageResidency = false;
      try {
        await openWindowed(b, be);
        expect(b.state!.pages.length, 4, reason: 'exactly the passed window');
        expect(b.canvas.pagesOnDisk, isEmpty,
            reason: 'flag off: the set is ignored completely');
        expect(b.canvas.hasPage(pageFile(b, 59)), isFalse);
      } finally {
        CanvasNotifier.pageResidency = true;
      }
    });
  });
}
