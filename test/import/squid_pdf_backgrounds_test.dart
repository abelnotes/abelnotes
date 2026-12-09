import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' as gen;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

import 'package:abelnotes/features/canvas/data/pdf_import_support.dart';
import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';
import 'package:abelnotes/features/import/data/squid/squid_pdf_backgrounds.dart';

/// [n] A4 pages, each with a small black bar at the top left.
Future<Uint8List> _pages(int n) {
  final doc = pw.Document();
  for (var i = 0; i < n; i++) {
    doc.addPage(pw.Page(
      pageFormat: gen.PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.Align(
        alignment: pw.Alignment.topLeft,
        child: pw.Container(
            width: 10.0 * (i + 1), height: 10, color: gen.PdfColors.black),
      ),
    ));
  }
  return doc.save();
}

bool _isPng(Uint8List b) =>
    b.length > 8 &&
    b[0] == 0x89 &&
    b[1] == 0x50 &&
    b[2] == 0x4E &&
    b[3] == 0x47;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mini = readSquidNote(
      File('test/import/fixtures/squid/mini.squidnote').readAsBytesSync(),
      fallbackTitle: 'x');
  final miniDocId = mini.pages.first.documentId!;

  test('a document that is not a PDF is reported once and renders nothing',
      () async {
    final issues = <ImportIssue>[];
    final bg = await SquidPdfBackgrounds.open(
        {'junk': Uint8List.fromList(List.filled(64, 7))},
        onIssue: issues.add);
    expect(issues, hasLength(1));
    expect(issues.single.code, ImportIssueCode.squidPdfUnavailable);
    expect(issues.single.source, 'junk');
    expect(await bg.render('junk', 0, logicalW: 100, logicalH: 100), isNull);
    bg.registerPage('junk', 0, 'a.png');
    expect(await bg.sources(), isEmpty);
    await bg.dispose();
  });

  test('a template document is not a PDF to report', () async {
    final issues = <ImportIssue>[];
    final bg = await SquidPdfBackgrounds.open({
      'tpl': Uint8List.fromList([0x50, 0x4B, 3, 4, 0, 0, 0, 0])
    }, onIssue: issues.add);
    expect(issues, isEmpty);
    expect(await bg.render('tpl', 0, logicalW: 100, logicalH: 100), isNull);
    await bg.dispose();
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

    test('renders the fixture page as an opaque PNG with its size in pt',
        () async {
      final issues = <ImportIssue>[];
      final bg = await SquidPdfBackgrounds.open(mini.docs, onIssue: issues.add);
      expect(issues, isEmpty);
      final page = await bg.render(miniDocId, 0, logicalW: 200, logicalH: 300);
      expect(page, isNotNull);
      expect(_isPng(page!.png), isTrue);
      expect(page.widthPt, 200);
      expect(page.heightPt, 300);
      expect(
          await bg.render(miniDocId, 5, logicalW: 200, logicalH: 300), isNull);
      expect(
          await bg.render('unknown', 0, logicalW: 200, logicalH: 300), isNull);
      await bg.dispose();
    });

    test('a corrupt PDF is reported once', () async {
      final issues = <ImportIssue>[];
      final bg = await SquidPdfBackgrounds.open(
          {'bad': Uint8List.fromList('%PDF-1.7\nnot really'.codeUnits)},
          onIssue: issues.add);
      expect(issues.map((i) => (i.source, i.code)),
          [('bad', ImportIssueCode.squidPdfUnavailable)]);
      expect(await bg.render('bad', 0, logicalW: 10, logicalH: 10), isNull);
      await bg.dispose();
    });

    test('a page that fails to render gives null, reported once per doc',
        () async {
      final issues = <ImportIssue>[];
      final bg = await SquidPdfBackgrounds.open(
        {'bad': await _pages(2), 'good': await _pages(1)},
        onIssue: issues.add,
        // Only 'bad' has two pages: its renders throw, as PDFium might.
        renderPage: (page, w, h) async {
          if (page.document.pages.length == 2) {
            throw StateError('PDFium failed');
          }
          return page.render(
              fullWidth: w, fullHeight: h, backgroundColor: 0xFFFFFFFF);
        },
      );
      expect(await bg.render('bad', 0, logicalW: 50, logicalH: 50), isNull);
      expect(await bg.render('bad', 1, logicalW: 50, logicalH: 50), isNull);
      expect(issues.map((i) => (i.source, i.code)),
          [('bad', ImportIssueCode.squidPdfUnavailable)]);
      expect(await bg.render('good', 0, logicalW: 50, logicalH: 50), isNotNull);
      expect(issues, hasLength(1));
      await bg.dispose();
    });

    test('renders at 150 dpi of the logical size, white where blank', () async {
      final bg = await SquidPdfBackgrounds.open({'d': await _pages(2)});
      final page = (await bg.render('d', 1, logicalW: 144, logicalH: 72))!;
      final codec = await ui.instantiateImageCodec(page.png);
      final img = (await codec.getNextFrame()).image;
      expect(img.width, 300);
      expect(img.height, 150);
      final px = (await img.toByteData())!;
      expect(
          px.getUint8(((img.height - 1) * img.width + img.width - 1) * 4), 255,
          reason: 'blank paper is white');
      expect(
          px.getUint8(((img.height - 1) * img.width + img.width - 1) * 4 + 3),
          255,
          reason: 'opaque');
      img.dispose();
      expect(page.widthPt, closeTo(595.28, 0.01));
      await bg.dispose();
    });

    test('sources keep the registered pages, indexed in a subset PDF',
        () async {
      final bg = await SquidPdfBackgrounds.open(
          {'d': await _pages(3), 'e': await _pages(1), 'f': await _pages(1)});
      bg.registerPage('d', 2, 'p1.png');
      bg.registerPage('d', 0, 'p2.png');
      bg.registerPage('d', 2, 'p3.png');
      bg.registerPage('d', 9, 'out.png');
      bg.registerPage('e', 0, 'p4.png');
      final sources = await bg.sources();
      expect(sources, hasLength(2), reason: 'f has no page');
      final d = sources.firstWhere((s) => s.index.pages.containsKey('p1.png'));
      expect(d.index.pages, {'p1.png': 0, 'p2.png': 1, 'p3.png': 0});
      expect(d.index.pdf, '${d.index.id}.pdf');
      final subset =
          await openPdfForImport(d.pdf, askPassword: (_) async => null);
      expect(subset.pages, hasLength(2));
      for (final i in d.index.pages.values) {
        expect(i, lessThan(subset.pages.length));
      }
      await subset.dispose();
      final e = sources.firstWhere((s) => s.index.pages.containsKey('p4.png'));
      expect(e.index.id, isNot(d.index.id));
      await bg.dispose();
    });
  }, skip: pdfium == null ? 'set ABELNOTES_PDFIUM to run' : null);
}
