// Duplicate notebook: with a loose store the copy is streamed through a
// StoreBuild a batch of pages at a time, never the whole notebook in memory.
// The copy gets fresh ids everywhere, the same strokes, the assets under
// their own names, and a page that cannot be read aborts the copy leaving
// nothing behind for any new id.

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
import 'package:abelnotes/core/sync/stroke_ops.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

final Uint8List tinyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

Future<void> until(SyncDevice d, bool Function() cond, String what) async {
  expect(await d.waitFor(cond), isTrue, reason: 'timed out waiting: $what');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a;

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
    a = SyncDevice('dup', DeviceStore(server));
    syncDevices.add(a);
    await a.init();
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    StrokeOps.restoreDefaults();
  });

  Future<NotebookEntry> entryOn(String id) async {
    await a.library.refresh();
    return (a.c.read(notebookListProvider).valueOrNull ?? [])
        .singleWhere((x) => x.metadata.id == id);
  }

  Set<String> notebooksDirEntries() {
    final d = Directory(a.fs.notebooksDir);
    if (!d.existsSync()) return const {};
    return d.listSync().map((e) => p.basename(e.path)).toSet();
  }

  /// A 30-page notebook on the device, every page drawn, page 3 with an
  /// image, two chapters (the second opens with its own page).
  Future<({String id, List<String> fns, String asset})> create30() async {
    late String id, asset;
    late List<String> fns;
    await a.run(() async {
      final e = await a.library.createNotebook(title: 'Duplicate30');
      await until(
          a,
          () => server.files.keys
              .any((k) => k.endsWith(AppConfig.storageExtension)),
          'the notebook reached the server');
      await a.open(e);
      a.canvas.addChapter('Two'); // chapter 2 with its own page
      for (var i = 0; i < 28; i++) {
        a.canvas.addPage();
      }
      a.drawAll('base');
      fns = [for (final pg in a.state!.document.pages) pg.fileName];
      expect(fns.length, 30);
      a.canvas.goToPage(2); // the image goes on page 3
      asset = a.canvas
              .addImageElement(const Offset(20, 20), fns[2], tinyPng, 20, 20) ??
          '';
      expect(asset, isNotEmpty);
      await a.canvas.save();
      await until(a, () => !a.state!.isDirty, 'the save landed');
      await until(a, () => !a.canvas.remoteSaveInFlight.value, 'push done');
      id = e.metadata.id;
      await a.canvas.closeNotebook();
    });
    return (id: id, fns: fns, asset: asset);
  }

  test('duplicate streams the loose store with fresh ids and same strokes',
      () async {
    final c = await create30();
    await a.run(() async {
      // Off the cloud: the copy must not start a background upload the test
      // would have to wait for.
      await a.fs.setNotebookLocalOnly(c.id, true);
      final entry = await entryOn(c.id);
      final srcDir = a.fs.notebookStoreDir(c.id);
      final srcMaybe = await a.sync.loadLooseStoreIndex(srcDir);
      expect(srcMaybe, isNotNull, reason: 'the source is a loose store');
      final src = srcMaybe!;
      final dirBefore = notebooksDirEntries();

      final copyMaybe = await a.library.duplicateNotebook(entry, 'CopyOf30');
      expect(copyMaybe, isNotNull);
      final copy = copyMaybe!;
      final newId = copy.metadata.id;
      expect(newId, isNot(c.id));
      expect(copy.metadata.title, 'CopyOf30');
      expect(copy.localOnly, isTrue);

      // The store path ran: the copy is a loose store and NO package file,
      // which the old path would always write via saveNotebookFile.
      expect(await a.fs.hasLooseStore(newId), isTrue);
      expect(File(a.fs.localPath(newId)).existsSync(), isFalse,
          reason: 'the package path would have written a whole .abelnote');
      final sideFolders = Directory(p.dirname(a.fs.notebooksDir))
          .listSync()
          .where((e) =>
              p.basename(e.path).endsWith('.tmpdir') ||
              p.basename(e.path).endsWith('.olddir'))
          .toList();
      expect(sideFolders, isEmpty, reason: 'no build folder left behind');

      final dstMaybe =
          await a.sync.loadLooseStoreIndex(a.fs.notebookStoreDir(newId));
      expect(dstMaybe, isNotNull);
      final dst = dstMaybe!;
      expect(dst.pageFiles, src.pageFiles,
          reason: 'every page copied under its own file name');
      expect(dst.assetKeys, contains(c.asset),
          reason: 'the image copied under its own asset name');

      // Fresh page ids everywhere: none shared with the source.
      final srcPageIds = src.document.pages.map((e) => e.pageId).toSet();
      final dstPageIds = dst.document.pages.map((e) => e.pageId).toSet();
      expect(dstPageIds.length, 30);
      expect(dstPageIds.intersection(srcPageIds), isEmpty);

      // Same strokes per page, and the new page id inside the page data.
      final srcPages = (await a.sync.loadStorePages(srcDir, c.fns)).pages;
      final dstPages =
          (await a.sync.loadStorePages(a.fs.notebookStoreDir(newId), c.fns))
              .pages;
      for (var i = 0; i < c.fns.length; i++) {
        final fn = c.fns[i];
        expect(dstPages[fn], isNotNull, reason: 'page $fn copied');
        expect(normPage(dstPages[fn]!), normPage(srcPages[fn]!),
            reason: 'strokes of $fn');
        expect(dstPages[fn]!.pageId, dst.document.pages[i].pageId,
            reason: 'page $fn carries its new id');
      }

      // The asset bytes are there on both sides.
      expect(await a.fs.readStoreAsset(newId, c.asset), tinyPng);
      expect(await a.fs.readStoreAsset(c.id, c.asset), tinyPng);

      // Chapters: two, fresh ids, their pages mapped to the new page ids.
      expect(copy.metadata.chapters.length, 2);
      final oldToNew = <String, String>{
        for (var i = 0; i < src.document.pages.length; i++)
          src.document.pages[i].pageId: dst.document.pages[i].pageId,
      };
      for (var i = 0; i < src.metadata.chapters.length; i++) {
        final srcCh = src.metadata.chapters[i];
        final dstCh = copy.metadata.chapters[i];
        expect(dstCh.id, isNot(srcCh.id));
        expect(dstCh.title, srcCh.title);
        expect(dstCh.pageIds.toSet(),
            srcCh.pageIds.map((pid) => oldToNew[pid]!).toSet(),
            reason: 'chapter ${srcCh.title} points at the copied pages');
      }

      // The source store is untouched: same files, same document.
      final srcAfter = await a.sync.loadLooseStoreIndex(srcDir);
      expect(srcAfter, isNotNull);
      expect(srcAfter!.pageFiles, src.pageFiles);
      expect(srcAfter.assetKeys, src.assetKeys);
      expect(jsonEncode(srcAfter.document.toJson()),
          jsonEncode(src.document.toJson()));
      // Only the copy's store appeared in the notebooks dir.
      expect(notebooksDirEntries().difference(dirBefore), {newId});

      // The library list gained the copy at the top.
      expect(
          (a.c.read(notebookListProvider).valueOrNull ?? []).first.metadata.id,
          newId);
    });
  });

  test('a page that cannot be read aborts the copy, leaving nothing behind',
      () async {
    final c = await create30();
    await a.run(() async {
      await a.fs.setNotebookLocalOnly(c.id, true);
      final entry = await entryOn(c.id);
      final bad = File(
          p.join(a.fs.notebookStoreDir(c.id), AppConfig.pagesDir, c.fns[9]));
      await bad.writeAsBytes(utf8.encode('this is not a page'));
      final dirBefore = notebooksDirEntries();
      final listBefore =
          (a.c.read(notebookListProvider).valueOrNull ?? []).length;

      await expectLater(
          a.library.duplicateNotebook(entry, 'Broken'), throwsA(anything));

      // No store, no package, no side folder for any new id.
      expect(notebooksDirEntries(), dirBefore);
      expect(
          (a.c.read(notebookListProvider).valueOrNull ?? []).length, listBefore,
          reason: 'the list did not gain a copy');
      // The source itself is still readable, minus the garbage page.
      expect(await a.fs.hasLooseStore(c.id), isTrue);
    });
  });
}
