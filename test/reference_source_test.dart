// Stage 34: the side notebook ("open beside") reads the store INDEX only and
// loads page data and images on demand for the visible pages, so a notebook
// with thousands of pages no longer needs them all in memory to be shown.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/services/webdav_service.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
  @override
  Future<String?> getTemporaryPath() async => dir;
}

Uint8List _u(String s) => Uint8List.fromList(utf8.encode(s));

PageData page(int i) => PageData(
      pageId: 'pg-$i',
      pageNumber: i,
      width: 595,
      height: 842,
      layers: RenderingLayers(content: [
        ContentElement.stroke(
          id: 's$i',
          zIndex: 0,
          data: StrokeData(points: [
            StrokePoint(x: i.toDouble(), y: 2, pressure: 0.7),
            const StrokePoint(x: 3, y: 4),
          ]),
        ),
      ]),
    );
String name(int i) => 'page_${i.toString().padLeft(3, '0')}.json';

NotebookMetadata meta(String id) => NotebookMetadata(
    id: id,
    title: 'T',
    createdAt: DateTime.utc(2020),
    modifiedAt: DateTime.utc(2020));

DocumentStructure doc(String id, int pages) => DocumentStructure(
    notebookId: id,
    pages: [
      for (var i = 1; i <= pages; i++)
        PageEntry(pageId: 'pg-$i', pageNumber: i, fileName: name(i)),
    ]);

void main() {
  late Directory tmp;
  late FileService fs;
  late SyncService sync;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('reference_source_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    fs = FileService();
    await fs.init();
    sync = SyncService(WebDavService(
        serverUrl: 'https://example.invalid', username: 'u', password: 'p'));
  });

  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  // A 40-page loose store with one asset, written file by file the way a
  // big download builds it (beginStoreBuild / addPage / finish).
  Future<void> writeStore() async {
    final build = fs.beginStoreBuild('nb');
    for (var i = 1; i <= 40; i++) {
      await build.addPage(name(i), _u(jsonEncode(page(i).toJson())));
    }
    await build.addAsset('img_1.png', _u('asset-bytes'));
    await build.finish(
      metadataJson: _u(jsonEncode(meta('nb').toJson())),
      documentJson: _u(jsonEncode(doc('nb', 40).toJson())),
    );
  }

  int cachedCount(ReferenceSource s) => [
        for (var i = 1; i <= 40; i++)
          if (s.cachedPage(name(i)) != null) i
      ].length;

  test('the index lists every page with nothing loaded', () async {
    await writeStore();
    final s = await openReferenceSource(fs, sync, 'nb');
    expect(s.metadata.id, 'nb');
    expect(s.document.pages.length, 40);
    expect(s.document.pages.map((e) => e.fileName),
        [for (var i = 1; i <= 40; i++) name(i)]);
    for (var i = 1; i <= 40; i++) {
      expect(s.cachedPage(name(i)), isNull);
    }
  });

  test('pages load on demand and land in the cache', () async {
    await writeStore();
    final s = await openReferenceSource(fs, sync, 'nb');
    for (final i in [1, 5, 9]) {
      expect(await s.page(name(i)), page(i));
      expect(s.cachedPage(name(i)), isNotNull);
    }
    expect(cachedCount(s), 3);
    // A second call answers from the cache, the very same object.
    expect(await s.page(name(5)), same(s.cachedPage(name(5))));
    // Assets read through to the store, then from the cache.
    expect(await s.asset('img_1.png'), _u('asset-bytes'));
    expect(await s.asset('img_1.png'), _u('asset-bytes'));
    expect(await s.asset('missing.png'), isNull);
  });

  test('the page cache holds at most 12 pages', () async {
    await writeStore();
    final s = await openReferenceSource(fs, sync, 'nb');
    for (var i = 1; i <= 20; i++) {
      expect(await s.page(name(i)), isNotNull);
    }
    expect(cachedCount(s), lessThanOrEqualTo(12));
    expect(cachedCount(s), 12, reason: '20 loads fill the LRU up to the cap');
    expect(s.cachedPage(name(1)), isNull, reason: 'the oldest is evicted');
    expect(s.cachedPage(name(20)), isNotNull);
  });

  test('a notebook without a loose store falls back to the whole read',
      () async {
    // The legacy .abelnote on disk and no store dir. saveNotebookFile would
    // also build a store, so the file goes where the legacy read looks.
    final archive = Archive();
    void add(String entry, List<int> b) =>
        archive.addFile(ArchiveFile(entry, b.length, b));
    add(AppConfig.metadataFile, _u(jsonEncode(meta('legacy').toJson())));
    add(AppConfig.documentFile, _u(jsonEncode(doc('legacy', 2).toJson())));
    for (var i = 1; i <= 2; i++) {
      add(p.join(AppConfig.pagesDir, name(i)),
          _u(jsonEncode(page(i).toJson())));
    }
    add(p.join(AppConfig.assetsDir, 'img_l.png'), _u('legacy-bytes'));
    await File(fs.localPath('legacy'))
        .writeAsBytes(Uint8List.fromList(ZipEncoder().encode(archive)!));

    final s = await openReferenceSource(fs, sync, 'legacy');
    expect(s.metadata.id, 'legacy');
    expect(s.document.pages.length, 2);
    expect(s.cachedPage(name(1)), isNull,
        reason: 'the fallback loads on demand too');
    expect(await s.page(name(1)), page(1));
    expect(s.cachedPage(name(1)), isNotNull);
    expect(await s.asset('img_l.png'), _u('legacy-bytes'));
  });
}