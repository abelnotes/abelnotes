// Page residency + find in notebook: with CanvasNotifier.pageResidency on,
// "find in notebook" also matches pages that are on disk and not in memory,
// via text-only stubs (strokes removed) built once per page and cached by
// the notifier. An evicted page is covered without a new disk read.

@Timeout(Duration(minutes: 5))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/features/search/notebook_find.dart';
import 'package:abelnotes/features/search/notebook_find_bar.dart';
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

  /// A notebook with 60 pages on device a, every page drawn once and the
  /// word "zebra" typed on pages 3, 30 and 55; synced.
  Future<String> create60Text() => a.run(() async {
        final e = await a.library.createNotebook(title: 'ResidencyFind60');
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
        for (final i in [3, 30, 55]) {
          writeText(a, 'zebra-$i', i, 'zebra on page $i');
        }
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

  bool hasZebra(PageData page) => page.layers.content
      .whereType<TextElement>()
      .any((e) => e.data.content.contains('zebra'));

  test('find stubs cover every on-disk page and find matches everywhere',
      () async {
    final id = await create60Text();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      expect(b.state!.pages.containsKey(pageFile(b, 30)), isFalse,
          reason: 'page 30 is only on disk');
      final stubs = await b.canvas.findStubs();
      final st = b.state!;
      for (var i = 0; i < 60; i++) {
        final fn = pageFile(b, i);
        if (st.pages.containsKey(fn)) {
          expect(stubs.containsKey(fn), isFalse,
              reason: 'a resident page needs no stub');
        } else {
          expect(stubs.containsKey(fn), isTrue,
              reason: 'every on-disk page has a stub');
        }
      }
      for (final stub in stubs.values) {
        expect(stub.layers.content.whereType<StrokeElement>(), isEmpty,
            reason: 'the stub carries no strokes');
      }
      final s30 = stubs[pageFile(b, 30)]!;
      expect(hasZebra(s30), isTrue,
          reason: 'the stub of page 30 holds the typed word');
      // Find over the merged map: resident page 3 plus the disk stubs.
      final matches =
          findInNotebook(st.document, {...stubs, ...st.pages}, 'zebra');
      expect([for (final m in matches) m.pageIndex], [3, 30, 55]);
    });
  });

  test('a page evicted after visiting is found without a new disk read',
      () async {
    final id = await create60Text();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      // Stubs for everything on disk, cached by the notifier.
      await b.canvas.findStubs();
      final f30 = pageFile(b, 30);
      b.canvas.goToPage(30);
      await until(b, () => b.state!.pages.containsKey(f30), 'page 30 loaded');
      b.canvas.goToPage(0);
      await until(
          b,
          () =>
              !b.state!.pages.containsKey(f30) &&
              b.canvas.pagesOnDisk.contains(f30),
          'page 30 evicted and listed on disk');
      final before = loaderCalls;
      final stubs = await b.canvas.findStubs();
      expect(loaderCalls, before,
          reason: 'the evicted page comes from the cache, not the disk');
      expect(stubs.containsKey(f30), isTrue,
          reason: 'page 30 is still covered after eviction');
      expect(hasZebra(stubs[f30]!), isTrue);
    });
  });

  test('the find controller matches over stubs and resident pages', () async {
    final id = await create60Text();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final st = b.state!;
      // The window holds page 3 (with "zebra"); 30 and 55 are on disk only.
      expect(st.pages.containsKey(pageFile(b, 3)), isTrue);
      final c = NotebookFindController()..open();
      c.setQuery('zebra', st.document, st.pages, 0);
      expect([for (final m in c.matches) m.pageIndex], [3],
          reason: 'without stubs only the resident page matches');
      final stubs = await b.canvas.findStubs();
      c.setStubs(stubs);
      expect([for (final m in c.matches) m.pageIndex], [3, 30, 55]);
      // Same doc/pages into sync: the inputs are unchanged, the stubs stay.
      c.sync(st.document, st.pages);
      expect(c.matches, hasLength(3));
      c.close();
      expect(c.matches, isEmpty);

      // Empty stubs: only the resident page's match.
      final c2 = NotebookFindController()..open();
      c2.setQuery('zebra', st.document, st.pages, 0);
      expect([for (final m in c2.matches) m.pageIndex], [3]);
      c2.setStubs(const {});
      expect([for (final m in c2.matches) m.pageIndex], [3]);
    });
  });

  test('findStubs hands out a stable snapshot that a change replaces',
      () async {
    final id = await create60Text();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final first = await b.canvas.findStubs();
      final second = await b.canvas.findStubs();
      expect(identical(first, second), isTrue,
          reason: 'unchanged cache: the same snapshot instance');

      // A word on page 30 (disk-only) that exists nowhere else: load the
      // page, type the word in, then evict it with the residency test hook
      // (a navigation-driven eviction would refuse the dirty page until it
      // is pushed) and navigate far away.
      final f30 = pageFile(b, 30);
      b.canvas.goToPage(30);
      await until(b, () => b.state!.pages.containsKey(f30), 'page 30 loaded');
      writeText(b, 'tiger-30', 30, 'tiger on page 30');
      b.canvas.debugEvictPage(f30);
      expect(b.canvas.pagesOnDisk.contains(f30), isTrue);
      b.canvas.goToPage(0);
      await until(b, () => !b.state!.pages.containsKey(f30),
          'page 30 evicted after navigating away');

      final updated = await b.canvas.findStubs();
      expect(identical(first, updated), isFalse,
          reason: 'a changed cache returns a new snapshot instance');
      expect(updated.containsKey(f30), isTrue);
      expect(
          updated[f30]!
              .layers
              .content
              .whereType<TextElement>()
              .any((e) => e.data.content.contains('tiger')),
          isTrue,
          reason: 'the fresh stub carries the typed word');

      // The controller: with the stale snapshot the word is nowhere; the
      // new snapshot updates the matches.
      final st = b.state!;
      final c = NotebookFindController()..open();
      c.setQuery('tiger', st.document, st.pages, 0);
      c.setStubs(first);
      expect(c.matches, isEmpty,
          reason: 'the stale snapshot has no tiger anywhere');
      c.setStubs(updated);
      expect([for (final m in c.matches) m.pageIndex], [30],
          reason: 'the new snapshot surfaces the evicted page');
      c.close();
    });
  });
}
