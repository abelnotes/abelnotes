// A page upload must land only over the server version the edit started
// from. A blind PUT replaced strokes another device had just pushed, and that
// device's next pull then read them as deleted and dropped them too.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';

PageData _page(String id, int strokes) => PageData(
      pageId: id,
      pageNumber: 1,
      width: 595,
      height: 842,
      layers: RenderingLayers(content: [
        for (var i = 0; i < strokes; i++)
          ContentElement.stroke(
            id: '$id-$i',
            zIndex: i,
            data: StrokeData(points: [
              StrokePoint(x: 0, y: i.toDouble()),
              StrokePoint(x: 10, y: i.toDouble()),
            ]),
          ),
      ]),
    );

/// A server that answers every If-Match with 412, even for its own version.
class _IfMatchBlindStore extends FakeRemoteStore {
  @override
  Future<String?> uploadFileAtomic(String remotePath, Uint8List data,
      {String? ifMatchVersion, bool ifAbsent = false, int? timeoutSeconds}) async {
    if (ifMatchVersion == null) {
      return super.uploadFileAtomic(remotePath, data, ifAbsent: ifAbsent);
    }
    calls.add('upload-atomic-if $remotePath');
    throw RemoteStoreException('precondition failed', 412);
  }
}

void main() {
  final now = DateTime(2026);
  final meta =
      NotebookMetadata(id: 'nb', title: 't', createdAt: now, modifiedAt: now);
  const doc = DocumentStructure(notebookId: 'nb', pages: [
    PageEntry(pageId: 'a', pageNumber: 1, fileName: 'a.json'),
    PageEntry(pageId: 'b', pageNumber: 2, fileName: 'b.json'),
  ]);

  Future<Map<String, String>> firstPush(FakeRemoteStore store, SyncService sync) async {
    final r = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 1), 'b.json': _page('b', 1)},
    );
    return r.pageEtags;
  }

  String pagePath(FakeRemoteStore store, String fn) =>
      store.files.keys.singleWhere((k) => k.endsWith('/pages/$fn'));

  test('a page edited from the current server version goes up', () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    final etags = await firstPush(store, sync);

    final r = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 2)},
      pageBaseVersions: {'a.json': etags['a.json']!},
    );

    expect(r.pageEtags.keys, ['a.json']);
    expect(store.calls.where((c) => c.startsWith('upload-atomic-if')), hasLength(1));
  });

  test('another device wrote the page: nothing lands over it, nothing commits',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    final etags = await firstPush(store, sync);
    final aPath = pagePath(store, 'a.json');
    final theirs = Uint8List.fromList([9, 9, 9]);
    store.files[aPath] = theirs;
    store.bumpVersion(aPath);
    store.calls.clear();

    await expectLater(
      sync.syncDelta(
        notebookId: 'nb',
        metadata: meta,
        document: doc,
        dirtyPages: {'a.json': _page('a', 2), 'b.json': _page('b', 2)},
        pageBaseVersions: {
          'a.json': etags['a.json']!,
          'b.json': etags['b.json']!,
        },
      ),
      throwsA(isA<RemotePagesChangedException>()
          .having((e) => e.fileNames, 'fileNames', ['a.json'])
          .having((e) => e.uploadedEtags.keys, 'uploaded', ['b.json'])),
    );

    expect(store.files[aPath], same(theirs), reason: 'their strokes stay');
    expect(store.calls.any((c) => c.startsWith('upload') && c.endsWith('document.json')), isFalse);
    expect(store.calls.any((c) => c.endsWith('metadata.json')), isFalse);
  });

  test('another device changed the page list: it is merged, not overwritten',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    final first = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 1), 'b.json': _page('b', 1)},
    );
    expect(first.docVersion, isNotNull);
    final docPath = store.files.keys.singleWhere((k) => k.endsWith('/document.json'));
    final theirs = Uint8List.fromList([7]);
    store.files[docPath] = theirs; // they added a page
    store.bumpVersion(docPath);
    store.calls.clear();

    await expectLater(
      sync.syncDelta(
        notebookId: 'nb',
        metadata: meta,
        document: doc,
        dirtyPages: const {},
        documentBaseVersion: first.docVersion,
      ),
      throwsA(isA<RemotePagesChangedException>()
          .having((e) => e.fileNames, 'fileNames', ['document.json'])),
    );
    expect(store.files[docPath], same(theirs), reason: 'their page stays listed');
    expect(store.calls.any((c) => c.endsWith('metadata.json')), isFalse);
  });

  test('an unchanged page list stays put and keeps its version', () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    final first = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 1)},
    );
    final second = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: const {},
      documentBaseVersion: first.docVersion,
    );
    expect(second.docVersion, first.docVersion);
    expect(
        store.calls.where(
            (c) => c.startsWith('upload ') && c.endsWith('document.json')),
        hasLength(1));
  });

  test('a page file lost on the server is restored, not retried forever',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store)..lostPageGrace = Duration.zero;
    final etags = await firstPush(store, sync);
    final aPath = pagePath(store, 'a.json');
    store.files.remove(aPath); // still listed in document.json

    final r = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 2)},
      pageBaseVersions: {'a.json': etags['a.json']!},
    );

    expect(store.files[aPath], isNotNull, reason: 'the only copy goes back');
    expect(r.pageEtags.keys, ['a.json']);
  });

  test('a page another device deleted is not brought back', () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store)..lostPageGrace = Duration.zero;
    final etags = await firstPush(store, sync);
    final aPath = pagePath(store, 'a.json');
    store.files.remove(aPath);
    // The other device's page list no longer names it.
    await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: const DocumentStructure(notebookId: 'nb', pages: [
        PageEntry(pageId: 'b', pageNumber: 1, fileName: 'b.json'),
      ]),
      dirtyPages: const {},
    );

    await expectLater(
      sync.syncDelta(
        notebookId: 'nb',
        metadata: meta,
        document: doc,
        dirtyPages: {'a.json': _page('a', 2)},
        pageBaseVersions: {'a.json': etags['a.json']!},
      ),
      throwsA(isA<RemotePagesChangedException>()),
    );
    expect(store.files[aPath], isNull);
  });

  test('a page deleted on the server is not resurrected by the push',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    final etags = await firstPush(store, sync);
    final aPath = pagePath(store, 'a.json');
    await store.delete(aPath);

    await expectLater(
      sync.syncDelta(
        notebookId: 'nb',
        metadata: meta,
        document: doc,
        dirtyPages: {'a.json': _page('a', 2)},
        pageBaseVersions: {'a.json': etags['a.json']!},
      ),
      throwsA(isA<RemotePagesChangedException>()),
    );
    expect(store.files.containsKey(aPath), isFalse);
  });

  test('a page with no known server version still goes up atomically',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    await firstPush(store, sync);
    store.calls.clear();

    await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 3)},
    );
    expect(store.calls.any((c) => c.startsWith('upload-atomic-if')), isFalse);
    expect(store.calls.where((c) => c.startsWith('upload-atomic ')),
        hasLength(1));
  });

  test('a server that never honours If-Match falls back to plain uploads',
      () async {
    final store = _IfMatchBlindStore();
    final sync = SyncService(store);
    final etags = await firstPush(store, sync);

    final r = await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 2)},
      pageBaseVersions: {'a.json': etags['a.json']!},
    );
    expect(r.pageEtags.keys, ['a.json']);

    // Learned once: the next push does not ask again.
    store.calls.clear();
    await sync.syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 3)},
      pageBaseVersions: {'a.json': r.pageEtags['a.json']!},
    );
    expect(store.calls.any((c) => c.startsWith('upload-atomic-if')), isFalse);
  });

  test('a create-only push never replaces a page or page list it did not see',
      () async {
    final store = FakeRemoteStore();
    await firstPush(store, SyncService(store));
    final before = Map.of(store.files);

    final fresh = SyncService(store);
    await expectLater(
      fresh.syncDelta(
        notebookId: 'nb',
        metadata: meta,
        document: doc,
        dirtyPages: {'a.json': _page('a', 5)},
        createOnly: true,
      ),
      throwsA(isA<RemotePagesChangedException>()
          .having((e) => e.fileNames, 'fileNames', ['a.json'])),
    );
    expect(store.files[pagePath(store, 'a.json')],
        before[pagePath(store, 'a.json')]);

    // A new page goes up, but the page list it did not see stays.
    const more = DocumentStructure(notebookId: 'nb', pages: [
      PageEntry(pageId: 'c', pageNumber: 1, fileName: 'c.json'),
    ]);
    await expectLater(
      fresh.syncDelta(
        notebookId: 'nb',
        metadata: meta,
        document: more,
        dirtyPages: {'c.json': _page('c', 1)},
        createOnly: true,
      ),
      throwsA(isA<RemotePagesChangedException>().having(
          (e) => e.fileNames, 'fileNames', [AppConfig.documentFile])),
    );
    final docPath = store.files.keys.singleWhere((k) => k.endsWith('/document.json'));
    expect(store.files[docPath], before[docPath]);
  });

  test('a create-only push of a new notebook goes up', () async {
    final store = FakeRemoteStore();
    final r = await SyncService(store).syncDelta(
      notebookId: 'nb',
      metadata: meta,
      document: doc,
      dirtyPages: {'a.json': _page('a', 1), 'b.json': _page('b', 1)},
      createOnly: true,
    );
    expect(r.pageEtags.keys, unorderedEquals(['a.json', 'b.json']));
    expect(r.docVersion, isNotNull);
  });
}
