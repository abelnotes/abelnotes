import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/pdf/pdf_sources.dart';
import 'package:abelnotes/core/services/import_limits.dart';
import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/import_service.dart';
import 'package:abelnotes/features/import/data/onenote_importer.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/core/notebook/page_codec.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ImportedNotebookDraft draft() => ImportedNotebookDraft(
        title: 'Vault',
        tags: const ['uni'],
        chapters: [
          const ImportedChapterDraft(title: 'Cap 1', blocks: [
            TextBlock(
                spans: [TextSpanData(text: 'ciao', bold: true)],
                plain: 'ciao',
                kind: BlockKind.heading1),
            ImageBlock(assetKey: 'k_a.png', pxW: 10, pxH: 10),
          ]),
          const ImportedChapterDraft(title: 'Cap 2 (vuoto)', blocks: []),
        ],
        assets: {
          'k_a.png': Uint8List.fromList([1, 2, 3]),
          'k_orfano.png': Uint8List.fromList([9]), // must be dropped
        },
      );

  test('assembleDraft: truncation warning names the source file', () async {
    final blocks = [
      for (var i = 0; i < ImportLimits.maxPagesPerNote * 40; i++)
        TextBlock(
            spans: [TextSpanData(text: 'riga $i')],
            plain: 'riga $i',
            kind: BlockKind.heading1),
    ];
    final a = await ImportService.assembleDraft(
        ImportedNotebookDraft(
          title: 'V',
          tags: const [],
          chapters: [
            ImportedChapterDraft(
                title: 'Huge', blocks: blocks, sourceName: 'Huge.md'),
          ],
          assets: const {},
        ),
        resolvedTitle: 'V');
    final issue =
        a!.issues.firstWhere((i) => i.code == ImportIssueCode.pagesTruncated);
    expect(issue.source, 'Huge.md');
  });

  test('assembleDraft: chapters/pages/assets coherent, orphan asset dropped',
      () async {
    final a = await ImportService.assembleDraft(draft(),
        resolvedTitle: 'Vault (importato)');
    expect(a, isNotNull);
    expect(a!.metadata.title, 'Vault (importato)');
    expect(a.metadata.paperType, 'blank');
    expect(a.metadata.tags, ['uni']);
    expect(a.metadata.chapters, hasLength(2));
    // Empty chapter still gets one blank page.
    expect(a.metadata.chapters[1].pageIds, hasLength(1));
    expect(a.metadata.pageCount, a.pages.length);
    // Every chapter pageId exists in the document and in the pages map.
    final entryIds = a.document.pages.map((p) => p.pageId).toSet();
    for (final ch in a.metadata.chapters) {
      for (final id in ch.pageIds) {
        expect(entryIds, contains(id));
      }
    }
    // Referenced-only assets survive.
    expect(a.assets.keys, ['k_a.png']);
    for (final page in a.pages.values) {
      for (final ref in page.assetReferences) {
        expect(a.assets, contains(ref));
      }
    }
  });

  test('package round-trip: buildPackageBytes → valid zip, pages parse back',
      () async {
    final a =
        await ImportService.assembleDraft(draft(), resolvedTitle: 'Vault');
    final bytes = await SyncService.buildPackageBytes(
      metadata: a!.metadata,
      document: a.document,
      pages: a.pages,
      assets: a.assets,
    );
    SyncService.validateNotebookArchive(bytes, context: 'test');
    final zip = ZipDecoder().decodeBytes(bytes);
    final names = zip.files.map((f) => f.name).toSet();
    expect(names, contains('metadata.json'));
    expect(names, contains('document.json'));
    var parsedPages = 0;
    for (final f in zip.files) {
      if (!f.name.startsWith('pages/')) continue;
      final pd =
          decodePageBytes(f.content as List<int>);
      expect(pd.width, 595.0);
      parsedPages++;
    }
    expect(parsedPages, a.pages.length);
    expect(names.any((n) => n.contains('k_a.png')), isTrue);
  });

  test('cancellation before packaging returns null', () async {
    final a = await ImportService.assembleDraft(draft(),
        resolvedTitle: 'X', isCancelled: () => true);
    expect(a, isNull);
  });

  group('importOneNote', () {
    late Directory tmp;
    late FileService fs;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('import_service_test');
      PathProviderPlatform.instance = _FakePathProvider(tmp.path);
      fs = FileService();
      await fs.init();
    });

    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    Map<String, dynamic> stored(String id, String name) => jsonDecode(
            File(p.join(fs.notebookStoreDir(id), name)).readAsStringSync())
        as Map<String, dynamic>;

    OneNotePageDraft page({double? width, double? height}) => OneNotePageDraft(
        title: null,
        elements: const [],
        assetRefs: const {},
        width: width,
        height: height);

    test('pages keep their own size and the tags reach the metadata', () async {
      final report = await ImportService(fs).importOneNote(
        OneNoteParsed(
          title: 'Squid',
          chapters: [
            OneNoteChapter(title: 'Squid', pages: [
              page(width: 200, height: 300),
              page(width: 792, height: 612),
            ]),
          ],
          assets: const {},
          issues: const [],
          tags: const ['Courses', 'Maths'],
        ),
        resolvedTitle: 'Squid',
      );
      final id = report!.notebookId;
      final doc =
          DocumentStructure.fromJson(stored(id, AppConfig.documentFile));
      expect(doc.pages.map((e) => (e.width, e.height)),
          [(200.0, 300.0), (792.0, 612.0)]);
      for (final e in doc.pages) {
        final page = decodePageBytes(File(p.join(
                fs.notebookStoreDir(id), AppConfig.pagesDir, e.fileName))
            .readAsBytesSync());
        expect((page.width, page.height), (e.width, e.height));
        expect(page.layers.background.type, 'blank');
      }
      final meta =
          NotebookMetadata.fromJson(stored(id, AppConfig.metadataFile));
      expect(meta.tags, ['Courses', 'Maths']);
      expect(meta.paperType, 'blank');
    });

    test('pages without a size stay infinite canvas pages', () async {
      final report = await ImportService(fs).importOneNote(
        OneNoteParsed(
          title: 'One',
          chapters: [
            OneNoteChapter(title: 'S', pages: [page()])
          ],
          assets: const {},
          issues: const [],
        ),
        resolvedTitle: 'One',
      );
      final id = report!.notebookId;
      final doc =
          DocumentStructure.fromJson(stored(id, AppConfig.documentFile));
      expect(doc.pages.single.width, AppConfig.scratchPageSize);
      final meta =
          NotebookMetadata.fromJson(stored(id, AppConfig.metadataFile));
      expect(meta.paperType, AppConfig.infinitePaperType);
      expect(meta.tags, isEmpty);
    });

    test('pdf sources are stored with the notebook', () async {
      final pdf = Uint8List.fromList('%PDF-1.7 synthetic'.codeUnits);
      const index =
          PdfSourceIndex(id: 'imp1', pdf: 'imp1.pdf', pages: {'a_p1.png': 0});
      final report = await ImportService(fs).importOneNote(
        OneNoteParsed(
          title: 'Squid',
          chapters: [
            OneNoteChapter(title: 'Squid', pages: [page(width: 10, height: 10)])
          ],
          assets: const {},
          issues: const [],
          pdfSources: [(index: index, pdf: pdf)],
        ),
        resolvedTitle: 'Squid',
      );
      final store = PdfSourceStore(fs.notebookStoreDir(report!.notebookId));
      final indexes = await store.loadIndexes();
      expect(indexes.single.pages, {'a_p1.png': 0});
      expect(await store.read('imp1.pdf'), pdf);
      // Packed with the notebook, so the first upload carries them.
      final zip = await fs.assembleZipFromLooseStore(report.notebookId);
      final names = ZipDecoder().decodeBytes(zip!).files.map((f) => f.name);
      expect(names, containsAll(['sources/imp1.pdf', 'sources/imp1.json']));
      expect(await fs.listSnapshots(report.notebookId), isEmpty);
    });
  });
}
