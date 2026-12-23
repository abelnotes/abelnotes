// A notebook opened while another device's pages come down: every page that
// arrived is there, none is fetched twice, and the chapter does not change.
@Timeout(Duration(minutes: 2))
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/residency_races.dart' show HoldStore, openWindowed;
import 'support/sync_devices.dart';

Future<void> until(SyncDevice d, bool Function() cond, String what) async =>
    expect(await d.waitFor(cond, timeout: const Duration(seconds: 12)), isTrue,
        reason: 'timed out waiting: $what');

const _id = '5a1b9c7e-pull-keeps-pages';
const _path = '/AbelNotes/$_id.abelnote';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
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

  test('pages from another device all arrive, once, and I stay in my chapter',
      () async {
    StrokeOps.readersHold = Duration.zero;
    final server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    final HoldStore store;
    final writer = SyncDevice('w', DeviceStore(server));
    final reader = SyncDevice('r', store = HoldStore(server));
    syncDevices
      ..clear()
      ..addAll([writer, reader]);
    for (final d in syncDevices) {
      await d.init();
    }
    final now = DateTime(2026);
    PageData page(String id, int n) => PageData(
        pageId: id,
        pageNumber: n,
        width: 595,
        height: 842,
        layers: const RenderingLayers());
    PageEntry entry(String id, int n, String chapter) => PageEntry(
        pageId: id, pageNumber: n, fileName: '$id.json', chapterId: chapter);
    final meta = NotebookMetadata(
        id: _id,
        title: 'Two chapters',
        createdAt: now,
        modifiedAt: now,
        chapters: const [Chapter(id: 'A', title: 'A'), Chapter(id: 'B', title: 'B')]);
    final e = NotebookEntry(remotePath: _path, metadata: meta);

    await writer.run(() async {
      await writer.canvas.openNotebook(
          metadata: meta,
          remotePath: _path,
          document: DocumentStructure(notebookId: _id, pages: [
            for (var i = 1; i <= 10; i++) entry('a$i', i, 'A'),
            for (var i = 1; i <= 10; i++) entry('b$i', 10 + i, 'B'),
          ]),
          pages: {
            for (var i = 1; i <= 10; i++) 'a$i.json': page('a$i', i),
            for (var i = 1; i <= 10; i++) 'b$i.json': page('b$i', 10 + i),
          });
      writer.drawAll('first');
      expect(await writer.settle(), isTrue);
    });
    await reader.run(() async {
      await reader.open(e);
      await reader.settle();
      await reader.canvas.save();
      await reader.canvas.closeNotebook();
    });
    // Ten pages rewritten and eight new ones, in both chapters.
    await writer.run(() async {
      for (var i = 1; i <= 5; i++) {
        writer.draw('more-a$i', file: 'a$i.json');
        writer.draw('more-b$i', file: 'b$i.json');
      }
      final s = writer.state!;
      final pages = [...s.document.pages];
      pages.insertAll(10, [for (var i = 11; i <= 14; i++) entry('a$i', i, 'A')]);
      pages.addAll([for (var i = 11; i <= 14; i++) entry('b$i', i, 'B')]);
      writer.canvas.state = s.copyWith(
          isDirty: true,
          document: s.document.copyWith(pages: [
            for (final (i, p) in pages.indexed) p.copyWith(pageNumber: i + 1),
          ]),
          pages: {
            ...s.pages,
            for (var i = 11; i <= 14; i++) ...{
              'a$i.json': page('a$i', i),
              'b$i.json': page('b$i', i),
            },
          });
      expect(await writer.settle(), isTrue);
    });

    CanvasNotifier.pageResidency = true;
    CanvasNotifier.debugPageLoader = (id, names) async => (await reader.sync
            .loadStorePages(reader.fs.notebookStoreDir(id), names))
        .pages;
    await reader.run(() async {
      // The pages land first; the page list is slow.
      final list = store.holdGet = Completer<void>();
      store.getsByPath.clear();
      await openWindowed(reader, e, from: 10, count: 1);
      reader.canvas.setActiveChapter('B');
      await until(reader, () => reader.state!.currentPageFileName == 'b1.json',
          'the chapter opened');
      await until(
          reader,
          () => [
                for (var i = 11; i <= 14; i++) ...['a$i.json', 'b$i.json'],
              ].every(reader.canvas.hasPage),
          'the pages downloaded');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      // Meanwhile I turn to a page that just came down.
      reader.canvas.goToPage(12);
      await until(reader, () => reader.state!.currentPageFileName == 'b3.json',
          'the turned page');
      store.holdGet = null;
      list.complete();
      await until(reader, () => reader.state!.document.pages.length == 28,
          'the new page list');

      final s = reader.state!;
      expect(
          [
            for (final p in s.document.pages)
              if (!reader.canvas.hasPage(p.fileName)) p.fileName,
          ],
          isEmpty,
          reason: 'shown as not downloaded yet');
      expect(s.currentPageFileName, 'b3.json');
      expect(s.activeChapterId, 'B');
      for (final fn in ['a11.json', 'b14.json', 'a2.json', 'b3.json']) {
        final i = reader.state!.document.pages
            .indexWhere((p) => p.fileName == fn);
        reader.canvas.goToPage(i);
        await until(reader, () => reader.state!.currentPageIndex == i, fn);
        expect(reader.state!.currentPage, isNotNull, reason: fn);
      }
      await reader.canvas.debugPullNow();
      expect(
          store.getsByPath.entries
              .where((g) => g.key.contains('/pages/') && g.value > 1),
          isEmpty,
          reason: 'fetched twice');
    });
  });
}
