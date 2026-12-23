// Stage 1 of page residency: the loose store index (metadata/document + the
// page files and asset keys present on disk, nothing decoded) and targeted
// page loads (decode only the requested pages). Same setup style as
// loose_store_test.dart — real FileService against a temp dir.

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

Uint8List _buildZip({
  Map<String, dynamic> metadata = const {'id': 'nb', 'title': 'T'},
  Map<String, dynamic> document = const {'pages': []},
  Map<String, Uint8List> pages = const {},
  Map<String, Uint8List> assets = const {},
  List<dynamic>? symbols,
}) {
  final a = Archive();
  void add(String name, List<int> b) => a.addFile(ArchiveFile(name, b.length, b));
  add(AppConfig.metadataFile, utf8.encode(jsonEncode(metadata)));
  add(AppConfig.documentFile, utf8.encode(jsonEncode(document)));
  pages.forEach((k, v) => add('${AppConfig.pagesDir}/$k', v));
  assets.forEach((k, v) => add('${AppConfig.assetsDir}/$k', v));
  if (symbols != null) add('symbols.json', utf8.encode(jsonEncode(symbols)));
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}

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

void main() {
  late Directory tmp;
  late FileService fs;
  late SyncService sync;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('loose_store_index_test');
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

  // A 30-page store with two assets and a symbol library.
  Future<void> writeStore({int pages = 30}) => fs.explodeZipToLooseStore(
      'nb',
      _buildZip(
        metadata: NotebookMetadata(
                id: 'nb',
                title: 'T',
                createdAt: DateTime.utc(2020),
                modifiedAt: DateTime.utc(2020))
            .toJson(),
        document: DocumentStructure(notebookId: 'nb', pages: [
          for (var i = 1; i <= pages; i++)
            PageEntry(pageId: 'pg-$i', pageNumber: i, fileName: name(i)),
        ]).toJson(),
        pages: {
          for (var i = 1; i <= pages; i++)
            name(i): _u(jsonEncode(page(i).toJson())),
        },
        assets: {
          'img_1.png': Uint8List.fromList([1, 2, 3, 4]),
          'nested/img_2.png': Uint8List.fromList([5, 6]),
        },
        symbols: [
          {'name': 'lib'}
        ],
      ));

  group('loadLooseStoreIndex', () {
    test('lists every page file and asset key, parses document and metadata',
        () async {
      await writeStore();
      final idx = (await sync.loadLooseStoreIndex(fs.notebookStoreDir('nb')))!;
      expect(idx.metadata.id, 'nb');
      expect(idx.metadata.title, 'T');
      expect(idx.document.pages.length, 30);
      expect(idx.document.pages.map((e) => e.fileName),
          [for (var i = 1; i <= 30; i++) name(i)]);
      expect(idx.pageFiles, {for (var i = 1; i <= 30; i++) name(i)});
      expect(idx.assetKeys, {'img_1.png', 'nested/img_2.png'});
      expect(idx.symbolLibraries, [
        {'name': 'lib'}
      ]);
    });

    test('succeeds with a corrupt page file: pages are not decoded', () async {
      await writeStore();
      await File(p.join(fs.notebookStoreDir('nb'), AppConfig.pagesDir, name(13)))
          .writeAsString('{"pageId": "pg-13", "lay');
      final idx = (await sync.loadLooseStoreIndex(fs.notebookStoreDir('nb')))!;
      expect(idx.pageFiles, contains(name(13)));
      expect(idx.pageFiles.length, 30);
      expect(idx.document.pages.length, 30);
      // The same store would make the full load fail.
      expect(await sync.loadLooseStoreFromDisk(fs.notebookStoreDir('nb')),
          isNull);
    });

    test('is null when the store dir does not exist', () async {
      expect(await sync.loadLooseStoreIndex(fs.notebookStoreDir('missing')),
          isNull);
    });

    test('is null when document.json is garbage', () async {
      await writeStore();
      await File(p.join(fs.notebookStoreDir('nb'), AppConfig.documentFile))
          .writeAsString('{"pages": [not json');
      expect(await sync.loadLooseStoreIndex(fs.notebookStoreDir('nb')), isNull);
    });
  });

  group('loadStorePages', () {
    test('returns exactly the requested pages, keyed by file name', () async {
      await writeStore();
      final dir = fs.notebookStoreDir('nb');
      final r = await sync.loadStorePages(dir, [name(3), name(7), name(20)]);
      expect(r.pages.keys, {name(3), name(7), name(20)});
      expect(r.unreadable, isEmpty);
      // Same pages the full load decodes for those keys.
      final full = (await sync.loadLooseStoreFromDisk(dir))!;
      for (final i in [3, 7, 20]) {
        expect(r.pages[name(i)], full.pages[name(i)]);
        expect(r.pages[name(i)], page(i));
      }
    });

    test('missing names are skipped, corrupt and escaping names are unreadable',
        () async {
      await writeStore();
      final dir = fs.notebookStoreDir('nb');
      await File(p.join(dir, AppConfig.pagesDir, name(5)))
          .writeAsString('{"pageId": "pg-5", "lay');
      final r = await sync.loadStorePages(
          dir, [name(5), 'page_999.json', '../x.json', name(9)]);
      expect(r.pages.keys, {name(9)});
      expect(r.unreadable, {name(5), '../x.json'});
      expect(r.pages, isNot(contains('page_999.json')));
      expect(r.pages[name(9)], page(9));
    });
  });
}
