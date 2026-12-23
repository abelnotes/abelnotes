// What one stroke costs on the wire in a notebook with many pages: the page
// list must not travel again when it did not change.
@Timeout(Duration(minutes: 3))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/core/providers/canvas/sync_pull.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

const _pages = 1490;
const _id = '0c2d9a4e-big-notebook-test';
String _fn(int i) => 'page_${'$i'.padLeft(4, '0')}_x.json';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late FakeRemoteStore server;
  late SyncDevice a, b;

  setUp(() async {
    StrokeOps.readersHold = Duration.zero;
    server = FakeRemoteStore();
    a = SyncDevice('a', DeviceStore(server));
    b = SyncDevice('b', DeviceStore(server));
    syncDevices
      ..clear()
      ..addAll([a, b]);
    await a.init();
    await b.init();
  });

  tearDown(() async {
    StrokeOps.restoreDefaults();
    await a.dispose();
    await b.dispose();
  });

  test('a stroke sends and fetches the stroke, not the page list', () async {
    final now = DateTime(2026);
    final meta = NotebookMetadata(
        id: _id, title: 'Big', createdAt: now, modifiedAt: now);
    const remotePath = '/AbelNotes/$_id.abelnote';
    await a.run(() async {
      await a.canvas.openNotebook(
        metadata: meta,
        document: DocumentStructure(notebookId: _id, pages: [
          for (var i = 1; i <= _pages; i++)
            PageEntry(pageId: 'p$i', pageNumber: i, fileName: _fn(i)),
        ]),
        pages: {
          for (var i = 1; i <= _pages; i++)
            _fn(i): PageData(pageId: 'p$i', pageNumber: i, width: 595, height: 842,
                layers: const RenderingLayers()),
        },
        remotePath: remotePath,
      );
      a.drawAll('first');
      expect(await a.settle(timeout: const Duration(seconds: 60)), isTrue);
    });
    final entry = NotebookEntry(remotePath: remotePath, metadata: meta);
    await b.run(() async {
      await b.open(entry);
      await b.waitFor(() => !b.canvas.isPullingFromRemote.value);
      await b.settle();
    });

    Iterable<String> since(int from, String kind, String part) => server.calls
        .sublist(from)
        .where((c) => c.startsWith(kind) && c.contains(part));

    for (var i = 0; i < 2; i++) {
      final from = server.calls.length;
      a.store.bytesUp = 0;
      await a.run(() async {
        a.draw('stroke-$i', file: _fn(1));
        await a.canvas.save();
        await a.canvas.flushPendingWork();
      });
      expect(since(from, 'upload', 'document.json'), isEmpty);
      expect(a.store.bytesUp, lessThan(5000), reason: 'was 228 KB');
    }
    final from = server.calls.length;
    await b.run(() async {
      expect(
          await b.waitFor(() => idsOf(b.state!.pages[_fn(1)]).contains('stroke-1')),
          isTrue);
    });
    expect(since(from, 'download', 'document.json'), isEmpty);
    expect(since(from, 'list', '/pages/').length, 1);
  });

  test('a page list someone else moved is still merged', () async {
    final now = DateTime(2026);
    final meta = NotebookMetadata(
        id: _id, title: 'Two', createdAt: now, modifiedAt: now);
    const remotePath = '/AbelNotes/$_id.abelnote';
    PageData page(int i) => PageData(
        pageId: 'p$i',
        pageNumber: i,
        width: 595,
        height: 842,
        layers: const RenderingLayers());
    await a.run(() async {
      await a.canvas.openNotebook(
        metadata: meta,
        document: DocumentStructure(notebookId: _id, pages: [
          PageEntry(pageId: 'p1', pageNumber: 1, fileName: _fn(1)),
        ]),
        pages: {_fn(1): page(1)},
        remotePath: remotePath,
      );
      a.drawAll('first');
      expect(await a.settle(), isTrue);
    });
    await b.run(() async {
      await b.open(NotebookEntry(remotePath: remotePath, metadata: meta));
      await b.settle();
      b.canvas.addPage();
      expect(await b.settle(), isTrue);
    });
    await a.run(() async {
      a.draw('mine', file: _fn(1));
      expect(await a.settle(), isTrue);
      expect(await a.waitFor(() => a.state!.document.pages.length == 2), isTrue);
    });
    await b.run(() async {
      expect(await b.waitFor(() => idsOf(b.state!.pages[_fn(1)]).contains('mine')),
          isTrue);
      expect(b.state!.document.pages.length, 2);
    });
  });

  test('an untouched folder is not listed again', () async {
    server.versionsFolders = true;
    final now = DateTime(2026);
    final meta = NotebookMetadata(
        id: _id, title: 'Quiet', createdAt: now, modifiedAt: now);
    int lists(int from) => server.calls
        .sublist(from)
        .where((c) => c.startsWith('list') && c.contains('/pages/'))
        .length;
    Future<void> listNow() async {
      a.canvas.debugSync.lastFullPropfindAt = DateTime(2000);
      await a.canvas.debugPullNow();
    }

    await a.run(() async {
      await a.canvas.openNotebook(
        metadata: meta,
        document: DocumentStructure(notebookId: _id, pages: [
          PageEntry(pageId: 'p1', pageNumber: 1, fileName: _fn(1)),
        ]),
        pages: {
          _fn(1): const PageData(pageId: 'p1', pageNumber: 1, width: 595,
              height: 842, layers: RenderingLayers()),
        },
        remotePath: '/AbelNotes/$_id.abelnote',
      );
      a.drawAll('first');
      expect(await a.settle(), isTrue);
      await listNow();
      var from = server.calls.length;
      await listNow();
      expect(lists(from), 0);

      // Pages written by a device that died before its metadata.json.
      final page = server.files.keys.firstWhere((k) => k.endsWith(_fn(1)));
      await server.uploadFile(page, server.files[page]!);
      from = server.calls.length;
      await listNow();
      expect(lists(from), greaterThan(0));

      // A server whose folder version never moves only delays the listing.
      await listNow();
      a.canvas.debugSync.folderListedAt = DateTime(2000);
      from = server.calls.length;
      await listNow();
      expect(lists(from), 1);
    });
  });

  test('listings wait longer the more pages there are', () {
    expect(SyncPull.safetyNetMinAge(10), const Duration(seconds: 2));
    expect(SyncPull.safetyNetMinAge(100), const Duration(seconds: 20));
    expect(SyncPull.safetyNetMinAge(1490).inMinutes, lessThanOrEqualTo(5));
    expect(SyncPull.safetyNetMinAge(9000), const Duration(minutes: 5));
  });
}
