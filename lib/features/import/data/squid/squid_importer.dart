import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/onenote_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_layout.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';
import 'package:abelnotes/features/import/data/squid/squid_page.dart';
import 'package:abelnotes/features/import/data/squid/squid_pdf_backgrounds.dart';
import 'package:abelnotes/features/import/data/squid/squid_templates.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

const _uuid = Uuid();

/// Assembles one Squid note into a notebook for
/// [ImportService.importOneNote]: one chapter named after the note, one
/// fixed-size page per Squid page. A PDF or template background becomes a
/// locked image at zIndex 0 with the ink above it; a background that cannot
/// be shown leaves the ink on blank paper, so a page never fails the build.
/// A PDF page left blank that no per-document report from [pdfs] covers
/// (missing, oversized or unknown document, bad page index) adds one
/// `squidPdfUnavailable` issue for the note.
///
/// [pdfs] must be open on `note.docs`; its PDF issues reach the caller
/// through its own `onIssue`. Pages are rendered one at a time on the main
/// isolate. When [isCancelled] turns true the pages built so far are
/// returned: the caller checks it again before registering the notebook.
Future<OneNoteParsed> buildSquidNotebook(
  SquidNote note,
  SquidPdfBackgrounds pdfs, {
  required List<String> tags,
  void Function(ImportProgress)? onProgress,
  bool Function()? isCancelled,
}) async {
  // Capped so that `assets/<key>` stays far below the file name limit.
  final ascii = note.title.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  final slug = ascii.length > 40 ? ascii.substring(0, 40) : ascii;
  final keyPrefix = '${_uuid.v4()}_${slug.isEmpty ? 'note' : slug}_p';
  final assets = <String, Uint8List>{};
  final pages = <OneNotePageDraft>[];
  final templates = <String, SquidTemplate?>{};
  final imageKeys = <String, String>{};
  var templateFailed = false;
  var pdfFailed = false;

  for (var i = 0; i < note.pages.length; i++) {
    if (isCancelled?.call() ?? false) break;
    onProgress?.call(ImportProgress(
        phase: ImportPhase.parsing,
        current: i,
        total: note.pages.length,
        detail: note.title));
    final ref = note.pages[i];
    final page = ref.page;
    final docId = ref.documentId;
    final key = '$keyPrefix${i + 1}.png';

    var layout = squidLayout(page);
    ImageData? background;
    Uint8List? png;
    if (page.kind == SquidBackgroundKind.pdf &&
        docId != null &&
        page.pdfPageIndex != null) {
      // The PDF page has the Squid page's size; the rendered page says so.
      final cmSize = (w: page.widthCm * kPtPerCm, h: page.heightCm * kPtPerCm);
      final guess = squidLayout(page, pdfSizePt: cmSize);
      final rendered = await pdfs.render(docId, page.pdfPageIndex!,
          logicalW: guess.width, logicalH: guess.height);
      if (rendered != null) {
        layout = squidLayout(page,
            pdfSizePt: (w: rendered.widthPt, h: rendered.heightPt));
        png = rendered.png;
        background = ImageData(
            x: 0,
            y: 0,
            width: layout.width,
            height: layout.height,
            assetPath: key,
            locked: true,
            pdfWidthPt: rendered.widthPt,
            pdfHeightPt: rendered.heightPt);
        pdfs.registerPage(docId, page.pdfPageIndex!, key);
      } else if (!pdfs.hasReported(docId)) {
        pdfFailed = true; // no per-document issue covers this page
      }
    } else if (page.kind == SquidBackgroundKind.pdf) {
      pdfFailed = true; // no document or page index to render
    } else if (page.kind == SquidBackgroundKind.template) {
      final doc = docId == null ? null : note.docs[docId];
      final template = docId == null
          ? null
          : templates.putIfAbsent(
              docId, () => doc == null ? null : readSquidTemplate(doc));
      png = template == null
          ? null
          : await renderSquidTemplate(template,
              widthPt: layout.width, heightPt: layout.height);
      if (png == null) {
        templateFailed = true;
      } else {
        background = ImageData(
            x: 0,
            y: 0,
            width: layout.width,
            height: layout.height,
            assetPath: key,
            locked: true);
      }
    }

    final elements = <ContentElement>[
      if (background != null)
        ContentElement.image(id: _uuid.v4(), zIndex: 0, data: background),
    ];
    final refs = {if (background != null) key};
    // Pictures sit under the ink and the text, as a pasted picture would.
    for (final img in page.images) {
      final bytes = note.images[img.hash];
      final ext = bytes == null ? null : squidImageExtension(bytes);
      if (bytes == null || ext == null) continue;
      final imageKey = imageKeys.putIfAbsent(img.hash, () {
        final k = '$keyPrefix${i + 1}_${imageKeys.length}.$ext';
        assets[k] = bytes;
        return k;
      });
      refs.add(imageKey);
      elements.add(squidImageElement(img, layout,
          assetPath: imageKey, zIndex: elements.length));
    }
    for (final e in page.ellipses) {
      elements.add(squidEllipseElement(e, layout, zIndex: elements.length));
    }
    for (final s in page.strokes) {
      final e = squidStrokeElement(s, layout, zIndex: elements.length);
      if (e != null) elements.add(e);
    }
    for (final t in page.texts) {
      elements.add(squidTextElement(t, layout, zIndex: elements.length));
    }
    if (background != null) assets[key] = png!;
    pages.add(OneNotePageDraft(
      title: null,
      elements: elements,
      assetRefs: refs,
      width: layout.width,
      height: layout.height,
    ));
  }

  return OneNoteParsed(
    title: note.title,
    chapters: [OneNoteChapter(title: note.title, pages: pages)],
    assets: assets,
    issues: [
      ...note.issues,
      if (pdfFailed)
        ImportIssue(
            source: note.title, code: ImportIssueCode.squidPdfUnavailable),
      if (templateFailed)
        ImportIssue(
            source: note.title, code: ImportIssueCode.squidTemplateUnavailable),
    ],
    tags: tags,
    pdfSources: await pdfs.sources(),
  );
}
