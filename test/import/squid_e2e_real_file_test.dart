import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/onenote_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_layout.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';
import 'package:abelnotes/features/import/data/squid/squid_page.dart';
import 'package:abelnotes/features/import/data/squid/squid_pdf_backgrounds.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// The bounds Squid stores in field 5 of each stroke (min x, max x, min y,
/// max y in cm), in page order, for strokes that have a start point. Read
/// here with a separate minimal walker, so that a decoding mistake in
/// squid_page.dart shows up as samples outside the bounds Squid computed.
List<List<double>> _storedBounds(Uint8List page) {
  List<(int, int, Uint8List?)> fields(Uint8List b) {
    final out = <(int, int, Uint8List?)>[];
    var pos = 0;
    int varint() {
      var r = 0, shift = 0;
      while (true) {
        final x = b[pos++];
        r |= (x & 0x7f) << shift;
        shift += 7;
        if (x & 0x80 == 0) return r;
      }
    }

    while (pos < b.length) {
      final tag = varint();
      switch (tag & 7) {
        case 0:
          out.add((tag >> 3, varint(), null));
        case 1:
          pos += 8;
        case 5:
          out.add((
            tag >> 3,
            ByteData.sublistView(b, pos, pos + 4).getUint32(0, Endian.little),
            null
          ));
          pos += 4;
        case 2:
          final len = varint();
          out.add((tag >> 3, 0, Uint8List.sublistView(b, pos, pos + len)));
          pos += len;
        default:
          throw FormatException('wire type ${tag & 7}');
      }
    }
    return out;
  }

  double f32(int bits) => (ByteData(4)..setUint32(0, bits)).getFloat32(0);
  final bounds = <List<double>>[];
  for (final content in fields(page).where((f) => f.$1 == 3)) {
    for (final item in fields(content.$3!).where((f) => f.$1 == 1)) {
      if (item.$3 == null) continue;
      for (final stroke in fields(item.$3!).where((f) => f.$1 == 1000)) {
        final sf = fields(stroke.$3!);
        if (!sf.any((f) => f.$1 == 3)) continue;
        final box = sf.where((f) => f.$1 == 5).firstOrNull;
        bounds.add(box == null
            ? const []
            : [for (final c in fields(box.$3!)) f32(c.$2)]);
      }
    }
  }
  return bounds;
}

/// End-to-end smoke test against real Squid exports. Skips where no sample
/// paths are configured or the files are absent (CI, other machines); the
/// format itself is covered by the synthetic squid_*_test.dart files.
///
/// Set SQUID_E2E_SAMPLES to a `:`-separated list of local .squidnote files,
/// and ABELNOTES_PDFIUM to a libpdfium.so to also build the notebooks:
///   SQUID_E2E_SAMPLES=/path/a.squidnote:/path/b.squidnote.zip flutter test \
///       test/import/squid_e2e_real_file_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final samples = Platform.environment['SQUID_E2E_SAMPLES']
          ?.split(':')
          .where((p) => p.isNotEmpty)
          .toList() ??
      const <String>[];
  final pdfium = Platform.environment['ABELNOTES_PDFIUM'];

  var parsed = 0, empty = 0, totalPages = 0, totalStrokes = 0;

  setUpAll(() async {
    if (pdfium == null || samples.isEmpty) return;
    Pdfrx.cacheDirectoryPath =
        Directory.systemTemp.createTempSync('pdfrx').path;
    Pdfrx.pdfiumModulePath = pdfium;
    await pdfrxFlutterInitialize();
  });

  tearDownAll(() {
    if (samples.isEmpty) return;
    // ignore: avoid_print
    print('[squid e2e] parsed $parsed, nothing importable $empty, '
        'pages $totalPages, strokes $totalStrokes');
  });

  if (samples.isEmpty) {
    test('e2e: real .squidnote files', () {
      markTestSkipped('SQUID_E2E_SAMPLES not set');
    });
    return;
  }

  for (final path in samples) {
    final name = path.split('/').last;
    test('e2e: $name', () async {
      final file = File(path);
      if (!file.existsSync()) {
        markTestSkipped('sample not found: $name');
        return;
      }
      final bytes = file.readAsBytesSync();
      final SquidNote note;
      try {
        note = readSquidNote(bytes, fallbackTitle: 'sample');
      } on ImportException catch (e) {
        expect(e.code, ImportErrorCode.nothingImportable, reason: name);
        empty++;
        // ignore: avoid_print
        print('[squid e2e] $name: nothing importable');
        return;
      }
      parsed++;
      expect(note.pages, isNotEmpty, reason: name);

      final zip = ZipDecoder().decodeBytes(bytes);
      var strokes = 0;
      for (final ref in note.pages) {
        final page = ref.page;
        final where = '$name page ${ref.pageNum}';
        // Every decoded sample lies within the bounds Squid stored for its
        // stroke (2 mm slack for float rounding and pen width).
        final raw = zip.findFile('data/pages/${ref.pageId}.page')!;
        final bounds = _storedBounds(Uint8List.fromList(raw.content));
        expect(bounds, hasLength(page.strokes.length), reason: where);
        for (var i = 0; i < bounds.length; i++) {
          final b = bounds[i];
          if (b.length != 4) continue;
          for (final p in page.strokes[i].points) {
            expect(
                p.x >= b[0] - 0.2 &&
                    p.x <= b[1] + 0.2 &&
                    p.y >= b[2] - 0.2 &&
                    p.y <= b[3] + 0.2,
                isTrue,
                reason: '$where stroke $i: sample (${p.x}, ${p.y}) cm '
                    'outside stored bounds $b');
          }
        }
        for (final s in page.strokes) {
          for (final p in s.points) {
            expect(p.x.isFinite && p.y.isFinite && p.pressure.isFinite, isTrue,
                reason: '$where: non-finite point');
          }
        }
        final layout = squidLayout(page);
        for (final v in [layout.width, layout.height]) {
          expect(v.isFinite && v >= 40 && v <= 4000, isTrue,
              reason: '$where: page side $v pt');
        }
        expect([layout.scale, layout.dx, layout.dy].every((v) => v.isFinite),
            isTrue,
            reason: '$where: transform');
        for (final s in page.strokes) {
          final e = squidStrokeElement(s, layout, zIndex: 0);
          if (e == null) continue;
          strokes++;
          final d = (e as StrokeElement).data;
          expect(d.baseWidth.isFinite, isTrue, reason: where);
          for (final p in d.points) {
            expect(p.x.isFinite && p.y.isFinite, isTrue,
                reason: '$where: converted point');
          }
        }
      }
      totalPages += note.pages.length;
      totalStrokes += strokes;
      final skipped = note.issues
          .where((i) => i.code == ImportIssueCode.squidElementsSkipped)
          .fold(0, (n, i) => n + (i.count ?? 0));

      var summary = '[squid e2e] $name: pages ${note.pages.length}, '
          'strokes $strokes, skipped $skipped, '
          'issues ${note.issues.map((i) => i.code.name).toList()}';

      if (pdfium != null) {
        final unreadable = <String>{};
        final pdfIssues = <ImportIssue>[];
        final watch = Stopwatch()..start();
        final pdfs = await SquidPdfBackgrounds.open(note.docs, onIssue: (i) {
          pdfIssues.add(i);
          unreadable.add(i.source);
        });
        final OneNoteParsed built;
        try {
          built = await buildSquidNotebook(note, pdfs, tags: const []);
        } finally {
          await pdfs.dispose();
        }
        watch.stop();
        expect(watch.elapsed, lessThan(const Duration(minutes: 1)),
            reason: '$name took ${watch.elapsed}');
        final drafts = built.chapters.single.pages;
        expect(drafts, hasLength(note.pages.length), reason: name);
        var withPdf = 0;
        for (var i = 0; i < note.pages.length; i++) {
          final ref = note.pages[i];
          final doc = ref.documentId == null ? null : note.docs[ref.documentId];
          final isPdf = ref.page.kind == SquidBackgroundKind.pdf &&
              doc != null &&
              doc.length > 4 &&
              String.fromCharCodes(doc.sublist(0, 4)) == '%PDF' &&
              !unreadable.contains(ref.documentId);
          if (!isPdf) continue;
          withPdf++;
          expect(drafts[i].elements.whereType<ImageElement>(), hasLength(1),
              reason: '$name page ${ref.pageNum}: PDF background missing');
        }
        summary += ', pdf pages $withPdf, '
            'pdf issues ${pdfIssues.length}, build ${watch.elapsedMilliseconds} ms';
      }
      // ignore: avoid_print
      print(summary);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
