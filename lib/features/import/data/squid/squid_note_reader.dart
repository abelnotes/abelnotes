import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../../../core/services/zip_guard.dart';
import 'package:abelnotes/core/services/import_limits.dart';
import '../import_models.dart';
import 'sqlite_lite.dart';
import 'squid_page.dart';

/// One decoded page of a Squid note, in reading order.
class SquidPageRef {
  const SquidPageRef({
    required this.pageId,
    required this.pageNum,
    required this.documentId,
    required this.page,
  });

  final String pageId;
  final int pageNum;

  /// Key into [SquidNote.docs] (a PDF or a template), or null for a blank page.
  final String? documentId;
  final SquidPage page;
}

class SquidNote {
  const SquidNote({
    required this.id,
    required this.title,
    required this.pages,
    required this.docs,
    required this.issues,
    this.images = const {},
  });

  final String id, title;
  final List<SquidPageRef> pages;

  /// Raw `data/docs/<documentId>` files referenced by [pages].
  final Map<String, Uint8List> docs;
  final List<ImportIssue> issues;

  /// Picture files of the pages' images, by the hash their items name.
  final Map<String, Uint8List> images;
}

/// File extension for a picture the app can show, or null for anything else.
String? squidImageExtension(Uint8List b) {
  bool at(int i, List<int> m) =>
      b.length >= i + m.length &&
      [for (var k = 0; k < m.length; k++) b[i + k] == m[k]].every((e) => e);
  if (at(0, [0x89, 0x50, 0x4E, 0x47])) return 'png';
  if (at(0, [0xFF, 0xD8, 0xFF])) return 'jpg';
  if (at(0, [0x47, 0x49, 0x46, 0x38])) return 'gif';
  if (at(0, [0x52, 0x49, 0x46, 0x46]) && at(8, [0x57, 0x45, 0x42, 0x50])) {
    return 'webp';
  }
  return null;
}

/// Folder chain of every note, read from a `notes.manifest` archive.
class SquidManifest {
  SquidManifest._(this._folders, this._noteParent);

  final Map<String, ({String name, String? parent})> _folders;
  final Map<String, String?> _noteParent;

  /// Folder names containing [noteId], outermost first, without duplicates.
  /// Empty when the note is unknown or sits at the root.
  List<String> tagsFor(String noteId) {
    final names = <String>[];
    final seen = <String>{};
    var id = _noteParent[noteId];
    while (id != null && seen.add(id)) {
      final folder = _folders[id];
      if (folder == null) break;
      names.add(folder.name);
      id = folder.parent;
    }
    final out = <String>[];
    for (final n in names.reversed) {
      if (!out.contains(n)) out.add(n);
    }
    return out;
  }
}

Archive? _unzip(Uint8List bytes) {
  try {
    return decodeNotebookArchive(bytes);
  } catch (_) {
    return null;
  }
}

/// Bytes of entry [name], or null when it is missing, declares more than
/// [limit] bytes (checked before inflating) or cannot be inflated.
Uint8List? _file(Archive zip, String name,
    {int limit = ImportLimits.maxZipEntryBytes}) {
  final f = zip.findFile(name);
  if (f == null || !f.isFile || f.size > limit) return null;
  try {
    return Uint8List.fromList(f.content as List<int>);
  } catch (_) {
    return null;
  }
}

/// True when [bytes] is a zip with `note.db` at its root; the extension is
/// irrelevant (`x.squidnote.zip` and `x.squidnote(3).zip` occur).
bool looksLikeSquidNote(Uint8List bytes) {
  final zip = _unzip(bytes);
  return zip != null && zip.findFile('note.db') != null;
}

/// Reads one `.squidnote`. Unreadable pages become issues; throws
/// [ImportException] when the archive is not a note or nothing is readable.
SquidNote readSquidNote(
  Uint8List bytes, {
  required String fallbackTitle,
  int maxPages = ImportLimits.maxPagesPerNote,
}) {
  final zip = _unzip(bytes);
  if (zip == null) throw const ImportException(ImportErrorCode.zipUnreadable);
  var declared = 0;
  for (final f in zip) {
    declared += f.size;
  }
  if (declared > ImportLimits.maxZipTotalBytes) {
    throw const ImportException(ImportErrorCode.zipUnreadable);
  }
  final dbBytes = _file(zip, 'note.db');
  if (dbBytes == null) {
    throw const ImportException(ImportErrorCode.nothingImportable);
  }

  final List<Map<String, Object?>> notes, pageRows;
  try {
    final db = SqliteLite(dbBytes);
    notes = db.table('note');
    pageRows = db.table('page');
  } on FormatException {
    throw const ImportException(ImportErrorCode.nothingImportable);
  }

  final noteRow = notes.isEmpty ? const <String, Object?>{} : notes.first;
  final name = noteRow['name'];
  final title =
      name is String && name.trim().isNotEmpty ? name.trim() : fallbackTitle;
  final noteId = noteRow['id'];

  final rows = [
    for (final r in pageRows)
      if (r['id'] is String && r['pageNum'] is int) r,
  ]..sort((a, b) => (a['pageNum'] as int).compareTo(b['pageNum'] as int));

  final truncated = rows.length > maxPages;
  if (truncated) rows.removeRange(maxPages, rows.length);

  final pages = <SquidPageRef>[];
  final docs = <String, Uint8List>{};
  final images = <String, Uint8List>{};
  final issues = <ImportIssue>[];
  var skipped = 0;
  for (final r in rows) {
    final id = r['id'] as String;
    final data = _file(zip, 'data/pages/$id.page');
    SquidPage? page;
    if (data != null) {
      try {
        page = decodeSquidPage(data);
      } on FormatException {
        page = null;
      }
    }
    if (page == null) {
      issues.add(ImportIssue(
        source: title,
        code: ImportIssueCode.squidPageUnreadable,
        arg: id,
      ));
      continue;
    }
    skipped += page.skippedItems;
    for (final img in page.images) {
      if (images.containsKey(img.hash)) continue;
      final bytes = _file(zip, 'data/imgs/${img.hash}',
          limit: ImportLimits.maxImageBytes);
      if (bytes != null && squidImageExtension(bytes) != null) {
        images[img.hash] = bytes;
      } else {
        skipped++;
      }
    }
    final docId = r['documentId'];
    final documentId = docId is String && docId.isNotEmpty ? docId : null;
    if (documentId != null && !docs.containsKey(documentId)) {
      final doc = _file(zip, 'data/docs/$documentId');
      if (doc != null) docs[documentId] = doc;
    }
    pages.add(SquidPageRef(
      pageId: id,
      pageNum: r['pageNum'] as int,
      documentId: documentId,
      page: page,
    ));
  }
  if (pages.isEmpty) {
    throw const ImportException(ImportErrorCode.nothingImportable);
  }
  if (truncated) {
    issues.add(ImportIssue(
      source: title,
      code: ImportIssueCode.pagesTruncated,
      count: maxPages,
    ));
  }
  if (skipped > 0) {
    issues.add(ImportIssue(
      source: title,
      code: ImportIssueCode.squidElementsSkipped,
      count: skipped,
    ));
  }
  return SquidNote(
    id: noteId is String ? noteId : '',
    title: title,
    pages: pages,
    docs: docs,
    issues: issues,
    images: images,
  );
}

/// [readSquidNote] with a single record argument, for `compute`.
SquidNote parseSquidNote((Uint8List, String) args) =>
    readSquidNote(args.$1, fallbackTitle: args.$2);

/// Reads `notes.manifest` (a zip holding `manifest.json`); null when [bytes]
/// is anything else.
SquidManifest? readSquidManifest(Uint8List bytes) {
  final zip = _unzip(bytes);
  final json = zip == null ? null : _file(zip, 'manifest.json');
  if (json == null) return null;
  try {
    final root = jsonDecode(utf8.decode(json));
    if (root is! Map) return null;
    final folders = <String, ({String name, String? parent})>{};
    for (final f in (root['folders'] as List? ?? const [])) {
      if (f is Map && f['id'] is String && f['name'] is String) {
        final p = f['parentId'];
        folders[f['id'] as String] =
            (name: f['name'] as String, parent: p is String ? p : null);
      }
    }
    final notes = <String, String?>{};
    for (final n in (root['notes'] as List? ?? const [])) {
      if (n is Map && n['id'] is String) {
        final p = n['parentId'];
        notes[n['id'] as String] = p is String ? p : null;
      }
    }
    return SquidManifest._(folders, notes);
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}
