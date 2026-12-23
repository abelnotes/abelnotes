// Page residency exports (stage 7a): with CanvasNotifier.pageResidency on,
// whole-notebook readers stream pages off disk instead of loading the
// notebook into memory — forEachPage visits every page in order without
// making it resident, the export scope helpers collect the same pages and
// order the flag-off paths collect, and the .abelnote package export reads
// the loose store instead of the in-memory state. Flag off, every export
// keeps its old behavior (the new code paths only run under the flag).

@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/features/canvas/presentation/editor/export_flow.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

/// 1x1 transparent PNG, the smallest decodable image asset.
final Uint8List tinyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

/// The fileName of the document page at [index] (page 40 -> index 39).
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

  Uint8List? remotePage(String id, String fileName) =>
      server.files['${deltaDir(id)}pages/$fileName'];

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

  /// A 14-page notebook in two chapters on device a: pages 0-11 are the
  /// created ones, chapters A and B add one page each (12, 13). Chapter A
  /// owns indices 0-5, chapter B owns indices 6-13. Every page drawn once.
  Future<String> createChaptered() => a.run(() async {
        final e = await a.library.createNotebook(title: 'Chaptered');
        await until(
            a,
            () => server.files.keys
                .any((k) => k.endsWith(AppConfig.storageExtension)),
            'the notebook reached the server');
        await a.open(e);
        for (var i = 0; i < 11; i++) {
          a.canvas.addPage();
        }
        a.canvas.addChapter('A');
        a.canvas.addChapter('B');
        final st = a.state!;
        final idA = st.metadata.chapters.firstWhere((c) => c.title == 'A').id;
        final idB = st.metadata.chapters.firstWhere((c) => c.title == 'B').id;
        a.canvas.assignPagesToChapter([0, 1, 2, 3, 4, 5], idA);
        a.canvas.assignPagesToChapter([6, 7, 8, 9, 10, 11, 12, 13], idB);
        a.canvas.state = a.state!.copyWith(activeChapterId: idB);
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
        await until(b, () => b.state!.pages.isNotEmpty, 'pages arrived on b');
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

  test('forEachPage visits every page in order without making it resident',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      expect(b.state!.pages.length, lessThan(20),
          reason: 'only the window is in memory to begin with');
      final expected = [for (var i = 0; i < 60; i++) pageFile(b, i)];
      final seen = <String>[];
      await b.canvas.forEachPage([...expected, 'page_999.json'],
          (fn, page) async {
        seen.add(fn);
        expect(idsOf(page), contains('base-$fn'),
            reason: 'the streamed page carries its stored content');
      }, batch: 8);
      expect(seen, expected, reason: 'all 60 pages, in document order');
      expect(seen, isNot(contains('page_999.json')),
          reason: 'a name with no data is skipped, not an error');
      expect(loaderCalls, greaterThan(0),
          reason: 'the non-resident pages came from the store loader');
      expect(b.state!.pages.length, lessThan(20),
          reason: 'streamed pages never merge into state');
    });
  });

  test('entire-notebook export collection yields 60 pages in document order',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final expected = [for (var i = 0; i < 60; i++) pageFile(b, i)];
      // The scope helper (what the PDF export iterates under the flag) ...
      final fns = selectionPageFileNames(
          b.state!, const ExportSelection(scope: ExportScope.entireNotebook));
      expect(fns, expected, reason: 'every page, in document order');
      // ... and streaming that collection yields the same 60 pages.
      final visited = <String>[];
      await b.canvas.forEachPage(fns, (fn, page) async {
        visited.add(fn);
        expect(idsOf(page), contains('base-$fn'));
      });
      expect(visited, fns);
      expect(b.state!.pages.length, lessThan(20),
          reason: 'the export never loads the whole notebook');
      // Chapter grouping (separators path) covers the same pages in order.
      final groups = chapterGroupFileNames(b.state!);
      expect(groups, hasLength(1),
          reason: 'one group under the default chapter');
      expect(groups.single.chapterTitle, isNotNull);
      expect(groups.single.fileNames, expected);
    });
  });

  test('chapter export collects exactly the chapter pages', () async {
    final id = await createChaptered();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      final idB =
          b.state!.metadata.chapters.firstWhere((c) => c.title == 'B').id;
      b.canvas.state = b.state!.copyWith(activeChapterId: idB);
      final fns = selectionPageFileNames(
          b.state!, const ExportSelection(scope: ExportScope.currentChapter));
      final expected = [for (var i = 6; i <= 13; i++) pageFile(b, i)];
      expect(fns, expected,
          reason: 'chapter B owns indices 6-13, in document order');
      final visited = <String>[];
      await b.canvas.forEachPage(fns, (fn, page) async {
        visited.add(fn);
        expect(idsOf(page), contains('base-$fn'));
      });
      expect(visited, expected, reason: 'exactly the chapter pages');
      expect(b.state!.pages.length, lessThan(14),
          reason: 'the notebook was never fully loaded');
      // The first chapter exports its own pages, no more.
      final idA =
          b.state!.metadata.chapters.firstWhere((c) => c.title == 'A').id;
      b.canvas.state = b.state!.copyWith(activeChapterId: idA);
      final fnsA = selectionPageFileNames(
          b.state!, const ExportSelection(scope: ExportScope.currentChapter));
      expect(fnsA, [for (var i = 0; i <= 5; i++) pageFile(b, i)],
          reason: 'chapter A owns indices 0-5');
    });
  });

  test('package export under the flag reads the store: 60 pages unchanged',
      () async {
    final id = await create60();
    await seedBStore(id);
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      expect(b.state!.pages.length, lessThan(20),
          reason: 'the export starts from a windowed open');
      final bytes = await exportNotebookBytes(b.state!, b.canvas);
      expect(bytes, isNotEmpty, reason: 'the package was assembled');
      final contents = b.sync.extractNotebookContents(bytes);
      expect(contents.pages, hasLength(60),
          reason: 'every page is in the package, none held in memory');
      for (var i = 0; i < 60; i++) {
        final fn = pageFile(b, i);
        final fromStore = contents.pages[fn];
        expect(fromStore, isNotNull, reason: 'page $i in the package');
        final original = remotePage(id, fn);
        expect(original, isNotNull, reason: 'page $i on the server');
        expect(normPage(fromStore!), normPage(decodePageBytes(original!)),
            reason: 'page $i matches the original content');
      }
      expect(b.state!.pages.length, lessThan(20),
          reason: 'the package export never made the pages resident');
    });
  });

  test('imagesForPage decodes an image asset of a page outside the window',
      () async {
    final id = await create60();
    await seedBStore(id);
    NotebookEntry? be;
    await b.run(() async {
      be = await entryOn(b, id);
      await openWindowed(b, be!);
      final f10 = pageFile(b, 10);
      b.canvas.goToPage(10);
      await until(b, () => b.state!.pages.containsKey(f10), 'page 10 loaded');
      final assetId =
          b.canvas.addImageElement(const Offset(20, 20), f10, tinyPng, 20, 20);
      expect(assetId, isNotNull, reason: 'the image was stored');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left the state clean');
      await until(
          b, () => !b.canvas.remoteSaveInFlight.value, 'the push finished');
    });
    // The app is killed: page 10 and its image are only on disk now. The
    // store goes offline for the reopen so the pull loop's orphan-page
    // hydration cannot pull pages back into memory behind the test's back.
    await b.crash();
    b.store.offline = true;
    await b.run(() async {
      // The app persists the viewed page on every save; drop the saved
      // position so the reopen restores view 0 and the residency window
      // (0..3) does NOT load page 10 back into memory.
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_page_$id');
      await prefs.remove('last_chapter_$id');
      await openWindowed(b, be!);
      final f10 = pageFile(b, 10);
      expect(b.state!.pages.containsKey(f10), isFalse,
          reason: 'page 10 is outside the window');
      PageData? streamed;
      await b.canvas.forEachPage([f10], (fn, page) async {
        streamed = page;
      });
      final page = streamed;
      expect(page, isNotNull, reason: 'the page streamed off disk');
      final imgEl = page!.layers.content.whereType<ImageElement>().single;
      expect(b.state!.assetBytes, isNot(contains(imgEl.data.assetPath)),
          reason: 'the image bytes are not in memory');
      final res = await b.canvas.imagesForPage(page);
      expect(res.images, contains(imgEl.data.assetPath),
          reason: 'the image asset was decoded from the store');
      expect(res.temporary, hasLength(1),
          reason: 'exactly one freshly decoded image, to dispose');
      expect(res.images[imgEl.data.assetPath]!.width, 1);
      expect(b.state!.imageCache, isNot(contains(imgEl.data.assetPath)),
          reason: 'the temporary image never enters the live cache');
      for (final img in res.temporary) {
        img.dispose();
      }
    });
    b.store.offline = false;
  });
}
