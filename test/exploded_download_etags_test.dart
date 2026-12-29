// Opening a notebook this device never held downloads it whole; the pull
// that follows used to fetch every page again because it had no baseline.
// The download now hands back the version of each page it received.

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';

void main() {
  test('downloadExplodedFull reports the version of every page it got',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    PageData page(int n) => PageData(
          pageId: 'p$n',
          pageNumber: n,
          width: 595,
          height: 842,
          layers: const RenderingLayers(
              background: BackgroundLayer(type: 'blank'), content: []),
          createdAt: DateTime.utc(2026),
          modifiedAt: DateTime.utc(2026),
        );
    final document = DocumentStructure(notebookId: 'nb', pages: [
      for (var n = 1; n <= 3; n++)
        PageEntry(pageId: 'p$n', pageNumber: n, fileName: 'page_00$n.json'),
    ]);
    await sync.syncDelta(
      notebookId: 'nb',
      metadata: NotebookMetadata(
        id: 'nb',
        title: 'T',
        createdAt: DateTime.utc(2026),
        modifiedAt: DateTime.utc(2026),
        pageCount: 3,
      ),
      document: document,
      dirtyPages: {for (var n = 1; n <= 3; n++) 'page_00$n.json': page(n)},
    );

    final heard = <(int, int)>[];
    final r = await sync.downloadExplodedFull('nb',
        onProgress: (done, total) => heard.add((done, total)));
    expect(heard.last, (3, 3));
    expect(r.pages.keys.toSet(), r.pageEtags.keys.toSet());
    expect(r.pageEtags, hasLength(3));
    for (final e in r.pageEtags.entries) {
      expect(e.value,
          await store.getVersion('/AbelNotes/_delta/nb/pages/${e.key}'));
    }
  });

  test('a notebook never edited since its upload comes from its package',
      () async {
    final store = FakeRemoteStore();
    final sync = SyncService(store);
    final now = DateTime(2026);
    final bytes = await SyncService.buildPackageBytes(
      metadata: NotebookMetadata(
          id: 'nb', title: 't', createdAt: now, modifiedAt: now),
      document: const DocumentStructure(notebookId: 'nb', pages: [
        PageEntry(pageId: 'p1', pageNumber: 1, fileName: 'p1.json'),
      ]),
      pages: {
        'p1.json': const PageData(
            pageId: 'p1',
            pageNumber: 1,
            width: 595,
            height: 842,
            layers: RenderingLayers(content: [])),
      },
    );
    await store.uploadFile('/AbelNotes/t_nb.abelnote', bytes);

    final r = await sync.downloadWhole('nb', '/AbelNotes/t_nb.abelnote');
    expect(r.pages.keys, ['p1.json']);
    await expectLater(
        sync.downloadWhole('other', '/AbelNotes/t_nb.abelnote'),
        throwsA(isA<RemoteStoreException>()));
    await expectLater(sync.downloadWhole('nb', ''),
        throwsA(isA<RemoteStoreException>()));
  });
}
