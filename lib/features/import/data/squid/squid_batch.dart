import 'package:flutter/foundation.dart';

import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/import_service.dart';
import 'package:abelnotes/features/import/data/onenote_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';
import 'package:abelnotes/features/import/data/squid/squid_pdf_backgrounds.dart';

/// Outcome of one picked file: a [report] when it became a notebook, an
/// [error] when it was refused, neither when the batch was cancelled during
/// that file.
typedef SquidBatchResult = ({
  String name,
  ImportReport? report,
  ImportErrorCode? error
});

/// Title for a note without a name: the file name without its `.zip` and
/// `.squidnote` suffixes, keeping a copy number (`x.squidnote(3).zip` -> `x(3)`).
String squidFileStem(String name) {
  var stem = name;
  if (stem.toLowerCase().endsWith('.zip')) {
    stem = stem.substring(0, stem.length - 4);
  }
  return stem.replaceFirst(
      RegExp(r'\.squidnote(?=(\(\d+\))?$)', caseSensitive: false), '');
}

/// Imports a set of picked Squid files, one notebook per note. A
/// `notes.manifest` among them is not a note: it gives each note its folders
/// as tags. Notes are parsed in a background isolate, rendered and packaged
/// here, one at a time. A file that fails yields an [ImportErrorCode] and the
/// batch goes on; [isCancelled] stops it between files and inside one.
///
/// Titles already in [existingTitles] (lower case) or imported earlier in the
/// batch are passed through [dedupe].
Future<List<SquidBatchResult>> importSquidFiles(
  List<({String name, Uint8List bytes})> files, {
  required ImportService service,
  required Set<String> existingTitles,
  required String Function(String) dedupe,
  void Function(ImportProgress)? onProgress,
  bool Function()? isCancelled,
}) async {
  bool cancelled() => isCancelled?.call() ?? false;
  SquidManifest? manifest;
  final notes = <({String name, Uint8List bytes, int index})>[];
  for (var i = 0; i < files.length; i++) {
    final f = files[i];
    final m = readSquidManifest(f.bytes);
    if (m != null) {
      manifest ??= m;
    } else {
      notes.add((name: f.name, bytes: f.bytes, index: i));
    }
  }

  final taken = {...existingTitles};
  final results = <SquidBatchResult>[];
  for (final f in notes) {
    if (cancelled()) break;
    onProgress?.call(ImportProgress(
        phase: ImportPhase.parsing,
        current: f.index,
        total: files.length,
        detail: f.name));
    try {
      final note =
          await compute(parseSquidNote, (f.bytes, squidFileStem(f.name)));
      final pdfIssues = <ImportIssue>[];
      final pdfs = await SquidPdfBackgrounds.open(note.docs,
          // Reported per document id; the report names the note instead.
          onIssue: (i) => pdfIssues.add(ImportIssue(
              source: note.title, code: i.code, arg: i.arg, count: i.count)));
      final OneNoteParsed built;
      try {
        built = await buildSquidNotebook(note, pdfs,
            tags: manifest?.tagsFor(note.id) ?? const [],
            onProgress: onProgress,
            isCancelled: isCancelled);
      } finally {
        await pdfs.dispose();
      }
      var title = built.title;
      for (var n = 0; n < 10 && taken.contains(title.toLowerCase()); n++) {
        title = dedupe(title);
      }
      final report = await service.importOneNote(
        OneNoteParsed(
          title: built.title,
          chapters: built.chapters,
          assets: built.assets,
          issues: [...built.issues, ...pdfIssues],
          tags: built.tags,
          pdfSources: built.pdfSources,
        ),
        resolvedTitle: title,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
      if (report != null) taken.add(title.toLowerCase());
      results.add((name: f.name, report: report, error: null));
    } on ImportException catch (e) {
      results.add((name: f.name, report: null, error: e.code));
    } catch (e) {
      debugPrint('[Import] Squid note ${f.name} failed: $e');
      results.add(
          (name: f.name, report: null, error: ImportErrorCode.zipUnreadable));
    }
  }
  return results;
}
