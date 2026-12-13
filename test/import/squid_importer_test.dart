import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:abelnotes/features/canvas/data/pdf_import_support.dart';
import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/onenote_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';
import 'package:abelnotes/features/import/data/squid/squid_page.dart';
import 'package:abelnotes/features/import/data/squid/squid_pdf_backgrounds.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

SquidNote _mini() => readSquidNote(
    File('test/import/fixtures/squid/mini.squidnote').readAsBytesSync(),
    fallbackTitle: 'x');

SquidNote _withDocs(SquidNote n, Map<String, Uint8List> docs,
        {List<ImportIssue>? issues}) =>
    SquidNote(
        id: n.id,
        title: n.title,
        pages: n.pages,
        docs: docs,
        images: n.images,
        issues: issues ?? n.issues);

/// The mini note's PDF page has no PDF when the test runs without PDFium.
List<ImportIssue> _withoutPdfIssue(List<ImportIssue> issues) => [
      for (final i in issues)
        if (i.code != ImportIssueCode.squidPdfUnavailable) i
    ];

List<ImageData> _images(OneNotePageDraft p) => [
      for (final e in p.elements)
        if (e is ImageElement) e.data
    ];

List<StrokeElement> _strokes(OneNotePageDraft p) =>
    p.elements.whereType<StrokeElement>().toList();

String _kind(ContentElement e) => e is ImageElement
    ? 'image'
    : e is StrokeElement
        ? 'stroke'
        : 'other';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mini = _mini();
  final templateId = mini.pages[1].documentId!;

  /// Backgrounds without any PDF: the runner ships no PDFium.
  Future<SquidPdfBackgrounds> noPdfs() => SquidPdfBackgrounds.open(const {});

  test('one chapter of three pages named after the note, tagged', () async {
    final parsed =
        await buildSquidNotebook(mini, await noPdfs(), tags: const ['Maths']);
    expect(parsed.title, 'Mini');
    expect(parsed.tags, ['Maths']);
    expect(parsed.chapters.single.title, 'Mini');
    expect(parsed.chapters.single.pages, hasLength(3));
  });

  test('the template page shows the rendered template under nothing else',
      () async {
    final parsed =
        await buildSquidNotebook(mini, await noPdfs(), tags: const []);
    final page = parsed.chapters.single.pages[1];
    // 27.94 x 21.59 cm, stored as float32.
    expect(page.width, closeTo(792, 0.01));
    expect(page.height, closeTo(612, 0.01));
    final img = _images(page).single;
    expect(img.locked, isTrue);
    expect(img.pdfWidthPt, isNull);
    expect((img.x, img.y, img.width, img.height),
        (0.0, 0.0, page.width, page.height));
    expect(img.assetPath, matches(RegExp(r'^[0-9a-f-]{36}_Mini_p2\.png$')));
    expect(page.assetRefs, {img.assetPath});
    final png = parsed.assets[img.assetPath]!;
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    expect(parsed.pdfSources, isEmpty);
    expect(_withoutPdfIssue(parsed.issues), isEmpty);
  });

  test('a long title keeps the asset name within a file name', () async {
    final long = SquidNote(
        id: mini.id,
        title: 'A' * 300,
        pages: mini.pages,
        docs: mini.docs,
        issues: mini.issues);
    final parsed =
        await buildSquidNotebook(long, await noPdfs(), tags: const []);
    final key = parsed.assets.keys.single;
    expect(key, matches(RegExp(r'^[0-9a-f-]{36}_A{40}_p2\.png$')));
  });

  test('a garbage template gives blank paper and one issue per note', () async {
    final note = _withDocs(mini, {
      ...mini.docs,
      templateId: Uint8List.fromList([0x50, 0x4B, 1, 2, 3]),
    });
    final parsed =
        await buildSquidNotebook(note, await noPdfs(), tags: const []);
    expect(_images(parsed.chapters.single.pages[1]), isEmpty);
    expect(parsed.chapters.single.pages[1].assetRefs, isEmpty);
    expect(_withoutPdfIssue(parsed.issues).map((i) => (i.source, i.code)),
        [('Mini', ImportIssueCode.squidTemplateUnavailable)]);
  });

  test('a PDF that cannot be shown leaves the ink on blank paper', () async {
    final parsed =
        await buildSquidNotebook(mini, await noPdfs(), tags: const []);
    final page = parsed.chapters.single.pages[0];
    expect(_images(page), isEmpty);
    expect(_strokes(page), hasLength(1));
    // 7.0556 x 10.5833 cm.
    expect(page.width, closeTo(200, 0.01));
    expect(page.height, closeTo(300, 0.01));
  });

  test('the blank unbounded page holds only its stroke, wrapped', () async {
    final parsed =
        await buildSquidNotebook(mini, await noPdfs(), tags: const []);
    final page = parsed.chapters.single.pages[2];
    expect(_kind(page.elements.single), 'stroke');
    expect((page.width, page.height), (595.0, 842.0));
  });

  test('reader issues are carried once, progress per page', () async {
    const skipped = ImportIssue(
        source: 'Mini', code: ImportIssueCode.squidElementsSkipped, count: 2);
    final progress = <ImportProgress>[];
    final parsed = await buildSquidNotebook(
        _withDocs(mini, mini.docs, issues: [skipped]), await noPdfs(),
        tags: const [], onProgress: progress.add);
    expect(_withoutPdfIssue(parsed.issues), [skipped]);
    expect(progress.map((p) => (p.phase, p.current, p.total, p.detail)), [
      for (var i = 0; i < 3; i++) (ImportPhase.parsing, i, 3, 'Mini'),
    ]);
  });

  test('a PDF page whose document is missing reports one issue per note',
      () async {
    final parsed = await buildSquidNotebook(
        _withDocs(mini, {templateId: mini.docs[templateId]!}), await noPdfs(),
        tags: const []);
    expect(
        parsed.issues
            .where((i) => i.code == ImportIssueCode.squidPdfUnavailable)
            .map((i) => i.source),
        ['Mini']);
    expect(_images(parsed.chapters.single.pages[0]), isEmpty);
    expect(_strokes(parsed.chapters.single.pages[0]), isNotEmpty);
  });

  test('a PDF page without a page index reports the issue', () async {
    final ref = mini.pages[0];
    final p = ref.page;
    final broken = SquidNote(
        id: mini.id,
        title: mini.title,
        docs: mini.docs,
        issues: mini.issues,
        pages: [
          SquidPageRef(
              pageId: ref.pageId,
              pageNum: ref.pageNum,
              documentId: ref.documentId,
              page: SquidPage(
                  widthCm: p.widthCm,
                  heightCm: p.heightCm,
                  kind: p.kind,
                  pdfPageIndex: null,
                  strokes: p.strokes,
                  skippedItems: 0)),
        ]);
    final parsed =
        await buildSquidNotebook(broken, await noPdfs(), tags: const []);
    expect(parsed.issues.map((i) => i.code),
        [ImportIssueCode.squidPdfUnavailable]);
  });

  test('images and text are placed under and over the ink', () async {
    final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4]);
    const box = SquidRect(1, 5, 1, 3);
    final note = SquidNote(
        id: 'n',
        title: 'Pics',
        docs: const {},
        issues: const [],
        images: {
          'hash1': png
        },
        pages: [
          SquidPageRef(
              pageId: 'p',
              pageNum: 0,
              documentId: null,
              page: SquidPage(
                  widthCm: 21,
                  heightCm: 29.7,
                  kind: SquidBackgroundKind.blank,
                  pdfPageIndex: null,
                  strokes: const [
                    SquidStroke(0xFF000000, 0.05, [SquidPoint(1, 1, 1)])
                  ],
                  ellipses: const [
                    SquidEllipse(
                        colorArgb: 0xFF000000,
                        widthCm: 0.1,
                        cx: 3,
                        cy: 2,
                        rx: 1,
                        ry: 1,
                        startDeg: 0,
                        sweepDeg: 360)
                  ],
                  texts: const [SquidText('Hello', 0xFF000000, 12, box)],
                  images: const [
                    SquidImage(hash: 'hash1', rect: box, flipX: false),
                    SquidImage(hash: 'gone', rect: box, flipX: false),
                  ],
                  skippedItems: 0)),
        ]);
    final parsed =
        await buildSquidNotebook(note, await noPdfs(), tags: const []);
    final page = parsed.chapters.single.pages.single;
    expect(
        page.elements.map((e) => e.map(
            stroke: (_) => 'stroke',
            text: (_) => 'text',
            image: (_) => 'image',
            shape: (_) => 'shape',
            math: (_) => 'math',
            unknown: (_) => 'unknown')),
        ['image', 'shape', 'stroke', 'text']);
    final img = _images(page).single;
    expect(img.assetPath, endsWith('.png'));
    expect(page.assetRefs, {img.assetPath});
    expect(parsed.assets[img.assetPath], png);
  });

  test('cancelling stops between pages', () async {
    var built = 0;
    final parsed = await buildSquidNotebook(mini, await noPdfs(),
        tags: const [],
        onProgress: (_) => built++,
        isCancelled: () => built >= 1);
    expect(parsed.chapters.single.pages, hasLength(1));
  });

  // PDFium is a native library the test runner doesn't ship: point
  // ABELNOTES_PDFIUM at a built bundle's lib/libpdfium.so to run these.
  final pdfium = Platform.environment['ABELNOTES_PDFIUM'];
  group('with PDFium', () {
    setUpAll(() async {
      Pdfrx.cacheDirectoryPath =
          Directory.systemTemp.createTempSync('pdfrx').path;
      Pdfrx.pdfiumModulePath = pdfium;
      await pdfrxFlutterInitialize();
    });

    test('the PDF page is a locked background under its ink, kept as source',
        () async {
      final pdfs = await SquidPdfBackgrounds.open(mini.docs);
      final parsed = await buildSquidNotebook(mini, pdfs, tags: const []);
      await pdfs.dispose();
      final page = parsed.chapters.single.pages[0];
      final logical = pdfPageLogicalSize(200, 300);
      expect((page.width, page.height), (logical.w, logical.h));
      expect(page.elements.map((e) => (_kind(e), e.zIndex)),
          [('image', 0), ('stroke', 1)]);
      final img = _images(page).single;
      expect(img.locked, isTrue);
      expect((img.pdfWidthPt, img.pdfHeightPt), (200.0, 300.0));
      expect((img.x, img.y, img.width, img.height),
          (0.0, 0.0, logical.w, logical.h));
      expect(img.assetPath, matches(RegExp(r'_Mini_p1\.png$')));
      expect(page.assetRefs, {img.assetPath});
      expect(parsed.assets[img.assetPath]!.sublist(1, 4), 'PNG'.codeUnits);
      // First sample: start 1 cm + offset 1 cm, scaled with the page.
      final first = _strokes(page).single.data.points.first;
      expect(first.x, closeTo(2 * kPtPerCm * logical.w / 200, 0.01));
      expect(parsed.pdfSources.single.index.pages, {img.assetPath: 0});
    });
  }, skip: pdfium == null ? 'set ABELNOTES_PDFIUM to run' : null);
}
