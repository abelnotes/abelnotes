// Page residency + pull: with CanvasNotifier.pageResidency on, a pull that
// brings a changed version of a page this device does not keep in memory
// writes the received PageData straight to the local store (chunks folded,
// caches invalidated, ETag recorded only after the write lands) instead of
// loading it into RAM. A remote deletion reaches the store copy, a brand-new
// remote page joins document and disk without becoming resident, a failed
// store write keeps the old ETag so the next pull retries, and with the flag
// off the old memory path is unchanged.
//
// The residency setup is copied from test/page_residency_editor_test.dart.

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
import 'package:abelnotes/features/search/notebook_find.dart';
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

/// Edits the document page at [index] of [d], saves, and waits until the
/// local write and the push are both done.
Future<void> editSavePush(
    SyncDevice d, int index, void Function() edit) async {
  final fn = pageFile(d, index);
  d.canvas.goToPage(index);
  await until(d, () => d.state!.pages.containsKey(fn), 'page $fn loaded');
  edit();
  await d.canvas.save();
  await until(d, () => !d.state!.isDirty, 'save left the state clean');
  await until(d, () => !d.canvas.remoteSaveInFlight.value, 'push finished');
}

/// Edits page 7 of [d] twice, saving in between, so the strokes of the
/// second edit reach the server as a chunk. Strokes named c7-1 / c7-2.
Future<void> chunkPage7(SyncDevice d, String f7) async {
  d.canvas.goToPage(7);
  await until(d, () => d.state!.pages.containsKey(f7), 'page 7 loaded');
  d.draw('c7-1', file: f7, y: 100);
  await d.canvas.save();
  await until(d, () => !d.state!.isDirty, 'the first edit synced');
  await until(d, () => !d.canvas.remoteSaveInFlight.value, 'its push finished');
  // A tick may have dropped the clean page: make it current again.
  d.canvas.goToPage(7);
  await until(d, () => d.state!.pages.containsKey(f7), 'page 7 loaded again');
  d.draw('c7-2', file: f7, y: 200);
  await d.canvas.save();
  await until(d, () => !d.state!.isDirty, 'the second edit synced');
  await until(d, () => !d.canvas.remoteSaveInFlight.value, 'its push finished');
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;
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

  String deltaDir(String id) => '${server.basePath}${AppConfig.deltaSyncDir}$id/';

  /// The remote chunk files of notebook [id].
  List<String> chunkKeys(String id) => server.files.keys
      .where((k) => k.startsWith(deltaDir(id)) && k.contains(StrokeOps.folder))
      .toList();

  /// The file of page [fn] inside the local store of [d].
  String storePagePath(SyncDevice d, String id, String fn) =>
      p.join(d.fs.notebookStoreDir(id), AppConfig.pagesDir, fn);

  /// The page [fn] as stored on [d].
  String localPage(SyncDevice d, String id, String fn) =>
      pageFileText(File(storePagePath(d, id, fn)));

  /// The ETags the device persisted for the notebook, via the baselines file.
  Future<Map<String, String>> persistedEtags(SyncDevice d, String id) async {
    final identity = await SyncBaselines.identityOf(server);
    final base =
        await SyncBaselines.read(d.fs.notebookStoreDir(id), id, identity);
    return base.pageEtags;
  }

  /// The server-side version (ETag) of the remote copy of page [fn].
  Future<String?> serverPageEtag(String id, String fn) =>
      server.getVersion('${deltaDir(id)}pages/$fn');

  /// The full server version of page [fn]: the page-file ETag plus the ids of
  /// the live chunk files that belong to it (what the pull records for a
  /// chunked page, not the bare page ETag).
  Future<String?> serverChunkedVersion(String id, String fn) async {
    final ids = chunkKeys(id)
        .map((k) => parseChunkFileName(p.basename(k)))
        .whereType<({String pageFile, ChunkId id})>()
        .where((c) => c.pageFile == fn)
        .map((c) => c.id);
    final snapshot = await serverPageEtag(id, fn);
    if (snapshot == null) return null;
    return pageVersion(snapshot, ids);
  }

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

  test('a pull writes a changed page that is not resident straight to the store',
      () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    // B edits page 7 and pushes.
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      await editSavePush(b, 7, () => b.draw('b-edit', file: f7, y: 150));
      await b.canvas.closeNotebook();
    });

    // A holds page 7 on disk (outside the window) and pulls.
    await a.run(() async {
      final ae = await entryOn(a, id);
      final oldEtag = (await persistedEtags(a, id))[f7];
      await openWindowed(a, ae);
      // The pull writes the store copy directly; nothing enters memory.
      await until(
          a, () => localPage(a, id, f7).contains('b-edit'),
          'the store copy holds the remote edit');
      expect(a.state!.pages.containsKey(f7), isFalse,
          reason: 'a non-resident changed page must not enter state.pages');
      expect(a.canvas.pagesOnDisk.contains(f7), isTrue,
          reason: 'the page stays flagged as on disk');
      final etags = await persistedEtags(a, id);
      expect(etags[f7], await serverPageEtag(id, f7),
          reason: 'the new ETag is recorded after the write');
      if (oldEtag != null) {
        expect(etags[f7], isNot(oldEtag),
            reason: 'the recorded ETag moved off the old one');
      }
    });
  });

  test('a chunked remote page reaches the store copy folded', () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    // B edits page 7 in two saves: the server holds a chunk file. B stays
    // OPEN on purpose: closing compacts the live chunks back into whole
    // pages and deletes the remote chunk files (run()'s flush does not
    // compact); A must pull while the chunks are still live. dispose()
    // closes B after the test body.
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      await chunkPage7(b, f7);
    });
    expect(chunkKeys(id), isNotEmpty,
        reason: 'the server should hold a chunk file');

    await a.run(() async {
      final ae = await entryOn(a, id);
      await openWindowed(a, ae);
      await until(
          a,
          () =>
              localPage(a, id, f7).contains('c7-1') &&
              localPage(a, id, f7).contains('c7-2'),
          'both strokes folded into the store copy');
      final etags = await persistedEtags(a, id);
      // A chunked page's server version is the page ETag + chunk ids; the
      // bare page-file ETag is only half of it.
      expect(etags[f7], await serverChunkedVersion(id, f7),
          reason: 'the chunked version is recorded after the write');
    });
  });

  test(
      'opening a pulled page shows the remote edit; find stubs and thumbs follow',
      () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      await editSavePush(b, 7, () => writeText(b, 'tiger', 7, 'tiger on page 7'));
      await b.canvas.closeNotebook();
    });

    loaderDevice = a; // A loads its own store copy from now on.
    await a.run(() async {
      final ae = await entryOn(a, id);
      await openWindowed(a, ae);
      await until(
          a, () => localPage(a, id, f7).contains('tiger'),
          'the store copy holds the remote text');

      // The find stub for the page is rebuilt from the new copy.
      final stubs = await a.canvas.findStubs();
      final stub = stubs[f7];
      expect(stub, isNotNull, reason: 'the pulled page should have a find stub');
      expect(
          stub!.layers.content
              .whereType<TextElement>()
              .any((e) => e.data.content.contains('tiger')),
          isTrue,
          reason: 'the stub carries the remote text');
      expect(stub.layers.content.whereType<StrokeElement>(), isEmpty,
          reason: 'stubs stay text-only');

      // The disk thumbnail is re-rendered from the new copy.
      a.canvas.diskThumbs.request(f7, 60);
      await until(
          a, () => a.canvas.diskThumbs.imageFor(f7) != null,
          'the thumbnail re-rendered');

      // Opening the page loads the pulled copy into memory.
      a.canvas.goToPage(7);
      await until(
          a, () => a.state!.pages.containsKey(f7), 'page 7 loaded');
      expect(
          a.state!.pages[f7]!
              .layers
              .content
              .whereType<TextElement>()
              .any((e) => e.data.content.contains('tiger')),
          isTrue,
          reason: 'the resident copy shows the remote edit');
      final matches =
          findInNotebook(a.state!.document, {...stubs, ...a.state!.pages}, 'tiger');
      expect([for (final m in matches) m.pageIndex], [7],
          reason: 'find reaches the pulled page');
    });
  });

  test('the image of a pulled page is never pruned as orphan', () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    String assetId = '';
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      b.canvas.goToPage(7);
      await until(b, () => b.state!.pages.containsKey(f7), 'page 7 loaded');
      final added =
          b.canvas.addImageElement(const Offset(20, 20), f7, tinyPng, 20, 20);
      assetId = added ?? '';
      expect(assetId, isNotEmpty, reason: 'the image was stored');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value, 'push finished');
      await b.canvas.closeNotebook();
    });

    loaderDevice = a; // the prune scan reads a's store.
    await a.run(() async {
      final ae = await entryOn(a, id);
      await openWindowed(a, ae);
      // The image of the pulled page arrives in the background.
      await until(
          a, () => a.state!.assetBytes.containsKey(assetId),
          'the image asset landed');
      expect(a.state!.pages.containsKey(f7), isFalse,
          reason: 'the page stayed out of memory');
      // An orphan nobody references, plus the pulled image.
      final s = a.state!;
      a.canvas.state =
          s.copyWith(assetBytes: {...s.assetBytes, 'orph': tinyPng});
      a.canvas.debugPruneOrphanAssets();
      await until(
          a, () => !a.state!.assetBytes.containsKey('orph'),
          'the disk-refs scan landed and the sweep pruned');
      expect(a.state!.assetBytes, contains(assetId),
          reason: 'the image of a pulled page is kept');
    });
  });

  test('a remote page deletion reaches the copy on disk', () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      b.canvas.deletePage(7);
      await until(
          b, () => b.state!.document.pages.length == 19, 'the page is gone');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'delete save left clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value, 'push finished');
      await b.canvas.closeNotebook();
    });

    await a.run(() async {
      final ae = await entryOn(a, id);
      await openWindowed(a, ae);
      await until(
          a,
          () => !a.state!.document.pages.any((pg) => pg.fileName == f7),
          'the document dropped the page');
      expect(a.state!.document.pages.length, 19,
          reason: 'one page was removed');
      expect(File(storePagePath(a, id, f7)).existsSync(), isFalse,
          reason: 'the store copy was removed');
      expect(a.canvas.pagesOnDisk.contains(f7), isFalse,
          reason: 'the disk flag was dropped');
      expect(a.state!.pages.containsKey(f7), isFalse,
          reason: 'the page never entered memory');
    });
  });

  test(
      'a brand-new remote page joins document and disk without becoming resident',
      () async {
    final created = await create20();
    final id = created.id;
    await seedStoreOn(b, id, 20);

    String fNew = '';
    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      // The new page must land OUTSIDE A's window: A reopens at the saved
      // position (page 19, the last page create20 ended on), so its window
      // is pages 16..22. Inserting at the front (index 1) keeps it out.
      b.canvas.goToPage(0);
      await until(
          b, () => b.state!.currentPageIndex == 0, 'first page open');
      final before = b.state!.document.pages.map((pg) => pg.fileName).toSet();
      b.canvas.addPage();
      await until(
          b, () => b.state!.document.pages.length == 21, 'the new page joined');
      // addPage inserts after the current page and makes it current + loaded.
      fNew = b.state!.document.pages
          .firstWhere((pg) => !before.contains(pg.fileName))
          .fileName;
      await until(b, () => b.state!.pages.containsKey(fNew), 'the new page loaded');
      b.draw('new-page', file: fNew, y: 150);
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'save left clean');
      await until(b, () => !b.canvas.remoteSaveInFlight.value, 'push finished');
      await b.canvas.closeNotebook();
    });

    await a.run(() async {
      final ae = await entryOn(a, id);
      await openWindowed(a, ae);
      await until(
          a,
          () {
            final f = File(storePagePath(a, id, fNew));
            return f.existsSync() && pageFileText(f).contains('new-page');
          },
          'the new page reached the store');
      await until(
          a, () => a.state!.document.pages.length == 21, 'the document grew');
      expect(a.canvas.pagesOnDisk.contains(fNew), isTrue,
          reason: 'the new page is flagged as on disk');
      expect(a.state!.pages.containsKey(fNew), isFalse,
          reason: 'the new page did not enter memory');
    });
  });

  test('81 changed pages with a 7-page window never exceed maxResident',
      () async {
    String id81 = '';

    // B creates the 81-page notebook and draws 'base' everywhere.
    await b.run(() async {
      final e = await b.library.createNotebook(title: 'Residency81');
      await until(
          b,
          () => server.files.keys
              .any((k) => k.endsWith(AppConfig.storageExtension)),
          'the notebook reached the server');
      await b.open(e);
      for (var i = 0; i < 80; i++) {
        b.canvas.addPage();
      }
      // No await between addPage and drawAll (create60 pattern): a tick here
      // would drop the never-dirtied first page.
      b.drawAll('base');
      await b.canvas.save();
      await until(b, () => !b.state!.isDirty, 'the initial save synced');
      id81 = e.metadata.id;
      await b.canvas.closeNotebook();
    });

    // A seeds a full local copy (flag off, everything resident once).
    await seedStoreOn(a, id81, 81);

    // B edits every page ('r2') and pushes all of them.
    await b.run(() async {
      CanvasNotifier.pageResidency = false;
      try {
        final be = await entryOn(b, id81);
        await b.open(be);
        await until(b, () => b.state!.pages.length == 81, 'all pages resident');
        b.drawAll('r2');
        await b.canvas.save();
        await until(b, () => !b.state!.isDirty, 'the edit save synced');
        await until(b, () => !b.canvas.remoteSaveInFlight.value, 'push landed');
        await b.canvas.closeNotebook();
      } finally {
        CanvasNotifier.pageResidency = true;
      }
    });

    // A opens with a 7-page window and pulls everything.
    await a.run(() async {
      final ae = await entryOn(a, id81);
      await openWindowed(a, ae, from: 0, count: 7);
      final fns = [for (final pg in a.state!.document.pages) pg.fileName];

      // The pull is done when one ETag outside the window flips to the new
      // server version: the baselines persist is one whole-map write, so a
      // flipped entry means the whole pull landed.
      final doneEtag = await serverPageEtag(id81, fns[40]);
      final deadline = DateTime.now().add(const Duration(minutes: 3));
      Map<String, String> etags = {};
      while (DateTime.now().isBefore(deadline)) {
        etags = await persistedEtags(a, id81);
        if (etags[fns[40]] == doneEtag) break;
        await Future.delayed(const Duration(milliseconds: 250));
      }
      expect(etags[fns[40]], doneEtag, reason: 'the pull recorded the new ETags');
      expect(etags.length, 81, reason: 'every page has an ETag');

      // The window holds the pages; the rest stayed on disk.
      expect(a.state!.pages.length, lessThanOrEqualTo(24),
          reason: 'the residency window is respected');
      expect(a.state!.pages.length, greaterThanOrEqualTo(1),
          reason: 'the window is not empty');
      expect(a.canvas.pagesOnDisk.contains(fns[40]), isTrue,
          reason: 'the changed page outside the window is on disk');
      expect(a.state!.pages.containsKey(fns[40]), isFalse,
          reason: 'the changed page did not enter memory');
      expect(localPage(a, id81, fns[40]).contains('r2'), isTrue,
          reason: 'the store copy holds the new edit');
    });
  });

  test('a failed store write keeps the ETag old so the next pull retries',
      () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      await editSavePush(b, 7, () => b.draw('b-late', file: f7, y: 150));
      await b.canvas.closeNotebook();
    });

    await a.run(() async {
      final ae = await entryOn(a, id);
      // The baseline must already carry the create-push ETag of page 7.
      Map<String, String> before = {};
      final preDeadline = DateTime.now().add(const Duration(seconds: 10));
      while (!before.containsKey(f7) && DateTime.now().isBefore(preDeadline)) {
        before = await persistedEtags(a, id);
        await Future.delayed(const Duration(milliseconds: 100));
      }
      expect(before.containsKey(f7), isTrue,
          reason: 'the create push recorded the ETag');

      // The hook is in place BEFORE the open: the pull it starts hits it.
      a.canvas.debugStoreWriteFailures.add(f7);
      await openWindowed(a, ae);

      // The write fails, the page is dropped from the ETag map, and the
      // baselines persist without it.
      final dropDeadline = DateTime.now().add(const Duration(seconds: 60));
      Map<String, String>? seen;
      while (DateTime.now().isBefore(dropDeadline)) {
        seen = await persistedEtags(a, id);
        if (!seen.containsKey(f7)) break;
        await Future.delayed(const Duration(milliseconds: 200));
      }
      expect(seen?.containsKey(f7) ?? true, isFalse,
          reason: 'the failed write left no new ETag');
      expect(localPage(a, id, f7).contains('base'), isTrue,
          reason: 'the store copy is still the old one');
      expect(localPage(a, id, f7).contains('b-late'), isFalse,
          reason: 'the failed edit never landed');

      // With the hook removed, the next pull tick retries and succeeds.
      a.canvas.debugStoreWriteFailures.remove(f7);
      await a.canvas.debugPullNow();
      await until(
          a, () => localPage(a, id, f7).contains('b-late'),
          'the retry wrote the store copy');
      final etags = await persistedEtags(a, id);
      expect(etags[f7], await serverPageEtag(id, f7),
          reason: 'the retry recorded the ETag');
      a.canvas.debugStoreWriteFailures.clear();
    });
  });

  test('a page that became resident during its download is not overwritten',
      () async {
    final created = await create20();
    final id = created.id;
    final f1 = created.fns[1];
    await seedStoreOn(b, id, 20);
    await a.run(() async {
      final ae = await entryOn(a, id);
      await openWindowed(a, ae);
      a.canvas.goToPage(1);
      await until(a, () => a.state!.pages.containsKey(f1), 'page 1 resident');
      expect(a.state!.isDirty, isFalse);
      PageData withText(PageData pg, String tid) => pg.copyWith(
          layers: pg.layers.copyWith(content: [
            ...pg.layers.content,
            ContentElement.text(
                id: tid,
                zIndex: 0,
                data: TextData(
                    x: 10, y: 10, width: 100, height: 20, content: tid, fontSize: 12)),
          ]));
      // Clean resident copy: the remote version replaces it in memory.
      final remote = withText(a.state!.pages[f1]!, 'remote-v2');
      expect(await a.canvas.debugStorePulledPage(f1, remote), isTrue);
      expect(identical(a.state!.pages[f1], remote), isTrue,
          reason: 'a clean resident page shows the pulled version');
      expect(a.canvas.pagesOnDisk.contains(f1), isFalse,
          reason: 'a resident page is not listed as on disk');
      // Edited resident copy: the user's edit stays, the write reports
      // failure so the ETag stays old and the next pull merges.
      writeText(a, 'mine', 1, 'local edit');
      final mine = a.state!.pages[f1]!;
      final remote3 = withText(remote, 'remote-v3');
      expect(await a.canvas.debugStorePulledPage(f1, remote3), isFalse);
      expect(identical(a.state!.pages[f1], mine), isTrue,
          reason: 'the local edit is never replaced by the pulled copy');
      await a.canvas.closeNotebook();
    });
  });

  test('flag off: the changed page takes the old memory path', () async {
    final created = await create20();
    final id = created.id;
    final f7 = created.fns[7];
    await seedStoreOn(b, id, 20);

    await b.run(() async {
      final be = await entryOn(b, id);
      await openWindowed(b, be);
      await editSavePush(b, 7, () => b.draw('off-edit', file: f7, y: 150));
      await b.canvas.closeNotebook();
    });

    await a.run(() async {
      final ae = await entryOn(a, id);
      CanvasNotifier.pageResidency = false;
      try {
        await openWindowed(a, ae);
        await until(
            a, () => a.state!.pages.containsKey(f7),
            'the page became resident (old path)');
        final page = a.state!.pages[f7]!;
        expect(
            page.layers.content.any((e) => e.id == 'off-edit'), isTrue,
            reason: 'the resident copy carries the remote stroke');
        expect(a.canvas.pagesOnDisk, isEmpty,
            reason: 'flag off: the disk set stays empty');
      } finally {
        CanvasNotifier.pageResidency = true;
      }
    });
  });
}