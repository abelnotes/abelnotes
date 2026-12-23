// Paper sheet "All pages": spacing and paper type reach every ruled page,
// PDF and image pages keep theirs, one undo step, every page saved.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Rect;
import 'dart:ui' show Offset;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';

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

const _id = '0b5e1c2a-paper-all-pages';

PageData _page(String id, int n, BackgroundLayer bg,
        {List<ContentElement> content = const []}) =>
    PageData(
      pageId: id,
      pageNumber: n,
      width: 595,
      height: 842,
      layers: RenderingLayers(background: bg, content: content),
    );

ContentElement _line(String id) => ContentElement.stroke(
      id: id,
      zIndex: 0,
      data: const StrokeData(
          points: [StrokePoint(x: 10, y: 10), StrokePoint(x: 90, y: 10)]),
    );

const _grid = BackgroundLayer(type: 'grid', lineSpacing: 20);
const _lined = BackgroundLayer(type: 'lined', lineSpacing: 30);
const _pdf = BackgroundLayer(type: 'blank', pdfAsset: 'doc.pdf', lineSpacing: 30);

/// p1 grid, p2 lined, p3 PDF, p4 full-page image, p5 grid.
Map<String, PageData> _pages() => {
      'p1.json': _page('p1', 1, _grid),
      'p2.json': _page('p2', 2, _lined, content: [_line('s2')]),
      'p3.json': _page('p3', 3, _pdf),
      'p4.json': _page('p4', 4, _lined, content: [
        const ContentElement.image(
          id: 'img',
          zIndex: 0,
          data: ImageData(
              x: 0, y: 0, width: 595, height: 842,
              assetPath: 'scan.png', locked: true),
        ),
      ]),
      'p5.json': _page('p5', 5, _grid),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late FileService fs;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('paper_all_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    fs = FileService();
    await fs.init();
  });

  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  Future<CanvasNotifier> open(
      {Map<String, PageData>? pages,
      FakeRemoteStore? remote,
      String paperType = 'grid'}) async {
    final c = ProviderContainer(overrides: [
      fileServiceProvider.overrideWithValue(fs),
      remoteStoreProvider.overrideWithValue(remote),
    ]);
    addTearDown(c.dispose);
    final pg = pages ?? _pages();
    final n = c.read(canvasProvider.notifier);
    final now = DateTime(2026);
    await n.openNotebook(
      metadata: NotebookMetadata(
          id: _id, title: 't', createdAt: now, modifiedAt: now,
          paperType: paperType),
      document: DocumentStructure(notebookId: _id, pages: [
        for (final (i, f) in pg.keys.indexed)
          PageEntry(
              pageId: pg[f]!.pageId,
              pageNumber: i + 1,
              fileName: f,
              width: pg[f]!.width,
              height: pg[f]!.height),
      ]),
      pages: pg,
      remotePath: '/AbelNotes/nb.abelnote',
    );
    n.goToPage(0);
    return n;
  }

  BackgroundLayer bg(CanvasNotifier n, String f) =>
      n.state!.pages[f]!.layers.background;

  Future<CanvasNotifier> openSketch({String background = 'dotted'}) => open(
        paperType: AppConfig.infinitePaperType,
        pages: {
          'p1.json': PageData(
            pageId: 'p1',
            pageNumber: 1,
            width: AppConfig.scratchPageSize,
            height: AppConfig.scratchPageSize,
            layers: RenderingLayers(
              background: BackgroundLayer(type: background, lineSpacing: 25),
              content: const [
                ContentElement.stroke(
                  id: 'outside',
                  zIndex: 0,
                  data: StrokeData(points: [
                    StrokePoint(x: -100, y: 7000),
                    StrokePoint(x: -50, y: 7100),
                  ]),
                ),
              ],
            ),
          ),
        },
      );

  for (final allPages in [false, true]) {
    test('changing sketch paper keeps infinite mode (allPages: $allPages)',
        () async {
      final n = await openSketch();
      n.setZoomAndPan(2.0, const Offset(-300, 400));
      final original = n.state!.currentPage!;

      void check(PaperType paper) {
        final s = n.state!;
        expect(s.isScratch, isTrue);
        expect(s.metadata.paperType, AppConfig.infinitePaperType);
        expect(s.currentPaperType, paper);
        expect(s.currentPage!.width, original.width);
        expect(s.currentPage!.height, original.height);
        expect(s.currentPage!.layers.content, original.layers.content);
        expect(s.pageCount, 1);
        expect(s.zoom, 2.0);
        expect(s.panOffset, const Offset(-300, 400));
      }

      check(PaperType.dotted);
      for (final paper in const [
        PaperType.blank,
        PaperType.linedNarrow,
        PaperType.linedWide,
        PaperType.grid,
        PaperType.dotted,
        PaperType.isometric,
      ]) {
        final previous = n.state!.currentPaperType;
        n.setPaperType(paper, allPages: allPages);
        check(paper);
        n.undo();
        check(previous);
        n.redo();
        check(paper);
      }
    });
  }

  for (final allPages in [false, true]) {
    test('sketch rejects paged templates (allPages: $allPages)', () async {
      final n = await openSketch();
      final original = n.state;
      for (final paper in [PaperType.cornell, PaperType.music]) {
        n.setPaperType(paper, allPages: allPages);
        expect(n.state, same(original));
      }
    });
  }

  for (final background in ['cornell', 'music']) {
    test('legacy sketch with $background can change to isometric', () async {
      final n = await openSketch(background: background);
      expect(n.state!.isScratch, isTrue);
      expect(n.state!.currentPage!.layers.background.type, background);
      n.setPaperType(PaperType.isometric);
      expect(n.state!.isScratch, isTrue);
      expect(n.state!.currentPaperType, PaperType.isometric);
      expect(n.state!.currentPage!.layers.content.single.id, 'outside');
    });
  }

  test('paged notebooks still accept Cornell and music staff', () async {
    final n = await open();
    for (final paper in [PaperType.cornell, PaperType.music]) {
      n.setPaperType(paper, allPages: true);
      expect(n.state!.isScratch, isFalse);
      expect(n.state!.metadata.paperType, paperTypeToString(paper));
      expect(bg(n, 'p1.json').type, paperTypeToString(paper));
    }
  });

  test('sketch background and infinite marker survive saving and reopening',
      () async {
    final n = await openSketch();
    n.setPaperType(PaperType.isometric);
    expect(await n.persistLocalNow(), isTrue);

    final dir = fs.notebookStoreDir(_id);
    final metadataJson =
        await File(p.join(dir, AppConfig.metadataFile)).readAsString();
    final documentJson =
        await File(p.join(dir, AppConfig.documentFile)).readAsString();
    final metadata = NotebookMetadata.fromJson(
        jsonDecode(metadataJson) as Map<String, dynamic>);
    final document = DocumentStructure.fromJson(
        jsonDecode(documentJson) as Map<String, dynamic>);
    final page = decodePageBytes(
        await File(p.join(dir, AppConfig.pagesDir, 'p1.json')).readAsBytes());

    expect(metadata.paperType, AppConfig.infinitePaperType);
    expect((await fs.getNotebookMeta(_id))!['paper_type'],
        AppConfig.infinitePaperType);
    expect(page.layers.background.type, 'isometric');
    expect(page.layers.content.single.id, 'outside');

    await n.closeNotebook();
    await n.openNotebook(
      metadata: metadata,
      document: document,
      pages: {'p1.json': page},
      remotePath: '/AbelNotes/nb.abelnote',
    );
    expect(n.state!.isScratch, isTrue);
    expect(n.state!.currentPaperType, PaperType.isometric);
    expect(n.state!.currentPage!.layers.content.single.id, 'outside');
    await n.closeNotebook();
  });

  test('changing the first page still updates a paged notebook default',
      () async {
    final n = await open();
    n.setPaperType(PaperType.dotted);
    expect(n.state!.isScratch, isFalse);
    expect(n.state!.metadata.paperType, 'dotted');
    expect(bg(n, 'p1.json').type, 'dotted');
    expect(bg(n, 'p2.json').type, 'lined');
  });

  test('the scope defaults to all pages', () async {
    final n = await open();
    expect(n.paperAllPages, isTrue);
  });

  test('all-pages spacing reaches every ruled page, not PDF or image pages',
      () async {
    final n = await open();
    n.setLineSpacing(42, allPages: true);
    for (final f in ['p1.json', 'p2.json', 'p5.json']) {
      expect(bg(n, f).lineSpacing, 42, reason: f);
    }
    expect(bg(n, 'p2.json').type, 'lined', reason: 'type is kept');
    expect(n.state!.pages['p2.json']!.layers.content, hasLength(1));
    expect(bg(n, 'p3.json'), _pdf, reason: 'PDF page untouched');
    expect(bg(n, 'p4.json'), _lined, reason: 'image page untouched');
    expect(n.state!.isDirty, isTrue);
  });

  test('a moved selection is kept when the page changes', () async {
    for (final leave in <void Function(CanvasNotifier)>[
      (n) => n.goToPage(0),
      (n) => n.addPage(),
      (n) => n.insertPageAt(0),
    ]) {
      final n = await open();
      n.goToPage(1);
      double x() => (n.state!.pages['p2.json']!.layers.content.single
              as StrokeElement)
          .data
          .points
          .first
          .x;
      final before = x();
      n.state = n.state!.copyWith(
          lassoSelection: const LassoSelection(
              selectedIds: ['s2'],
              bounds: Rect.fromLTRB(10, 10, 90, 10),
              dragOffset: Offset(25, 0)));
      leave(n);
      expect(x(), before + 25);
      expect(n.state!.lassoSelection, isNull);
    }
  });

  test('all-pages paper type changes ruled pages and the notebook default',
      () async {
    final n = await open();
    n.setPaperType(PaperType.dotted, allPages: true);
    for (final f in ['p1.json', 'p2.json', 'p5.json']) {
      expect(bg(n, f).type, 'dotted', reason: f);
      expect(bg(n, f).lineSpacing, paperTypeLineSpacing(PaperType.dotted));
    }
    expect(bg(n, 'p3.json'), _pdf);
    expect(bg(n, 'p4.json'), _lined);
    expect(n.state!.metadata.paperType, 'dotted');
  });

  test('this page still changes only the current page', () async {
    final n = await open();
    n.goToPage(1);
    n.setLineSpacing(42);
    expect(bg(n, 'p2.json').lineSpacing, 42);
    expect(bg(n, 'p1.json').lineSpacing, 20);
    expect(bg(n, 'p5.json').lineSpacing, 20);
    n.setPaperType(PaperType.grid);
    expect(bg(n, 'p2.json').type, 'grid');
    expect(bg(n, 'p1.json').type, 'grid');
    expect(bg(n, 'p5.json').type, 'grid');
    expect(n.state!.metadata.paperType, 'grid', reason: 'page 2 is not the cover');
  });

  test('all-pages undo is one step on every page, redo brings it back',
      () async {
    final n = await open();
    n.setLineSpacing(42, allPages: true);
    n.undo();
    expect(bg(n, 'p1.json').lineSpacing, 20);
    expect(bg(n, 'p2.json').lineSpacing, 30);
    expect(bg(n, 'p5.json').lineSpacing, 20);
    expect(n.canUndo, isFalse);
    n.redo();
    for (final f in ['p1.json', 'p2.json', 'p5.json']) {
      expect(bg(n, f).lineSpacing, 42, reason: f);
    }
    // Undo works from any page of the group.
    n.goToPage(4);
    n.undo();
    expect(bg(n, 'p1.json').lineSpacing, 20);
    expect(bg(n, 'p5.json').lineSpacing, 20);
  });

  test('a page edited after the change keeps its later stroke on undo',
      () async {
    final n = await open();
    n.setLineSpacing(42, allPages: true);
    n.goToPage(1);
    final s = n.state!;
    n.commitPageEdit(
        s,
        'p2.json',
        s.pages['p2.json']!.copyWith(layers: s.pages['p2.json']!.layers
            .copyWith(content: [_line('s2'), _line('late')])),
        undoOf: s.pages['p2.json']);
    n.goToPage(0);
    n.undo();
    expect(bg(n, 'p1.json').lineSpacing, 20);
    expect(bg(n, 'p5.json').lineSpacing, 20);
    // p2 has a newer step: its spacing waits for its own undo.
    expect(n.state!.pages['p2.json']!.layers.content, hasLength(2));
    expect(bg(n, 'p2.json').lineSpacing, 42);
    n.goToPage(1);
    n.undo(); // the stroke
    n.undo(); // the spacing
    expect(n.state!.pages['p2.json']!.layers.content, hasLength(1));
    expect(bg(n, 'p2.json').lineSpacing, 30);
  });

  test('a grouped step counts once against the undo cap', () async {
    final pages = {
      for (var i = 1; i <= 40; i++) 'p$i.json': _page('p$i', i, _grid),
    };
    final n = await open(pages: pages);
    n.setLineSpacing(25); // a single step before the group
    n.setLineSpacing(42, allPages: true);
    expect(n.state!.undoStack, hasLength(41));
    n.undo();
    expect(bg(n, 'p40.json').lineSpacing, 20);
    expect(bg(n, 'p1.json').lineSpacing, 25);
    n.undo();
    expect(bg(n, 'p1.json').lineSpacing, 20);
  });

  test('saving uploads every changed page and only those', () async {
    final remote = FakeRemoteStore();
    final n = await open(remote: remote);
    await n.flushPendingWork(); // first push: the whole notebook
    remote.calls.clear();
    n.setLineSpacing(42, allPages: true);
    await n.flushPendingWork();
    final uploaded = remote.calls.where((c) => c.startsWith('upload ')).join('\n');
    for (final f in ['p1.json', 'p2.json', 'p5.json']) {
      expect(uploaded, contains(f), reason: uploaded);
    }
    expect(uploaded, isNot(contains('p3.json')));
    expect(uploaded, isNot(contains('p4.json')));
    expect(await fs.dirtyPagesOf(_id), isEmpty);
    await n.closeNotebook();
  });
}
