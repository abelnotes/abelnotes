import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';

import 'squid_test_helpers.dart';

const _dir = 'test/import/fixtures/squid';

Uint8List _fixture(String name) => File('$_dir/$name').readAsBytesSync();

/// Rebuilds [source] with [replace] applied: a null value drops the entry.
Uint8List _rewrite(
  Uint8List source,
  Map<String, Uint8List?> Function(Archive) replace,
) {
  final zip = ZipDecoder().decodeBytes(source);
  final changes = replace(zip);
  final out = Archive();
  for (final f in zip.files) {
    if (!f.isFile) continue;
    final data = changes.containsKey(f.name)
        ? changes[f.name]
        : Uint8List.fromList(f.content as List<int>);
    if (data != null) out.addFile(ArchiveFile(f.name, data.length, data));
  }
  final existing = zip.files.map((f) => f.name).toSet();
  changes.forEach((name, data) {
    if (data != null && !existing.contains(name)) {
      out.addFile(ArchiveFile(name, data.length, data));
    }
  });
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}

/// Mini plus 400 KB of incompressible padding, so that a declared 64 MiB
/// entry stays under the zip-bomb ratio and only the per-entry cap applies.
Uint8List _padded(Uint8List zip) {
  var x = 12345;
  final pad = Uint8List.fromList(List.generate(400 << 10, (_) {
    x = (x * 1103515245 + 12345) & 0x7FFFFFFF;
    return x >> 16 & 0xFF;
  }));
  return _rewrite(zip, (_) => {'data/imgs/pad': pad});
}

Uint8List _garbage() => Uint8List.fromList(List.filled(24, 0xFF));

String _pagePath(Archive zip, int index) => zip.files
    .where((f) => f.name.startsWith('data/pages/'))
    .map((f) => f.name)
    .toList()
    .elementAt(index);

Uint8List _zipOf(Map<String, String> files) {
  final out = Archive();
  files.forEach((name, text) {
    final data = utf8.encode(text);
    out.addFile(ArchiveFile(name, data.length, data));
  });
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}

int _u32(Uint8List b, int o) =>
    ByteData.sublistView(b).getUint32(o, Endian.little);

/// Index of the zip header with [sig] whose entry name is [name].
int _header(Uint8List zip, int sig, String name) {
  final nameBytes = utf8.encode(name);
  final nameAt = sig == 0x04034b50 ? 30 : 46;
  for (var i = 0; i + nameAt + nameBytes.length <= zip.length; i++) {
    if (_u32(zip, i) != sig) continue;
    var ok = true;
    for (var j = 0; j < nameBytes.length && ok; j++) {
      ok = zip[i + nameAt + j] == nameBytes[j];
    }
    if (ok) return i;
  }
  throw StateError('no header for $name');
}

/// Makes the deflate stream of [name] invalid (reserved block type).
Uint8List _corruptEntry(Uint8List zip, String name) {
  final out = Uint8List.fromList(zip);
  final h = _header(out, 0x04034b50, name);
  final nameLen = out[h + 26] | out[h + 27] << 8;
  final extraLen = out[h + 28] | out[h + 29] << 8;
  out[h + 30 + nameLen + extraLen] = 0x07;
  return out;
}

/// Declares [size] uncompressed bytes for [name] in both zip headers.
Uint8List _declareSize(Uint8List zip, String name, int size) {
  final out = Uint8List.fromList(zip);
  final bd = ByteData.sublistView(out);
  bd.setUint32(_header(out, 0x04034b50, name) + 22, size, Endian.little);
  bd.setUint32(_header(out, 0x02014b50, name) + 24, size, Endian.little);
  return out;
}

String _pageName(Uint8List zip, int index) =>
    _pagePath(ZipDecoder().decodeBytes(zip), index);

void main() {
  final mini = _fixture('mini.squidnote');

  group('readSquidNote', () {
    test('reads title, ordered pages and documents', () {
      final note = readSquidNote(mini, fallbackTitle: 'fallback');
      expect(note.title, 'Mini');
      expect(note.id, '00000000-0000-4000-8000-000000000001');
      expect(note.pages, hasLength(3));
      expect(note.pages.map((p) => p.pageNum).toList(), [0, 1, 2]);
      expect(note.issues, isEmpty);
      final first = note.pages.first;
      expect(first.page.strokes, hasLength(1));
      final pdf = note.docs[first.documentId]!;
      expect(String.fromCharCodes(pdf.sublist(0, 4)), '%PDF');
      expect(note.pages[2].documentId, isNull);
    });

    test('uses the fallback title when the note name is blank', () {
      final zip = ZipDecoder().decodeBytes(mini);
      final db =
          Uint8List.fromList(zip.findFile('note.db')!.content as List<int>);
      // Same length, so the b-tree stays valid: blank out "Mini".
      final at = _indexOf(db, utf8.encode('Mini'));
      final empty = Uint8List.fromList(db)..fillRange(at, at + 4, 0x20);
      final bytes = _rewrite(mini, (_) => {'note.db': empty});
      final note = readSquidNote(bytes, fallbackTitle: 'fallback');
      expect(note.title, 'fallback');
    });

    test('rejects bytes that are not a zip', () {
      expect(
        () => readSquidNote(Uint8List.fromList([1, 2, 3]), fallbackTitle: 'x'),
        throwsA(isA<ImportException>()
            .having((e) => e.code, 'code', ImportErrorCode.zipUnreadable)),
      );
    });

    test('rejects a zip without note.db', () {
      final bytes = _zipOf({'readme.txt': 'hi'});
      expect(looksLikeSquidNote(bytes), isFalse);
      expect(
        () => readSquidNote(bytes, fallbackTitle: 'x'),
        throwsA(isA<ImportException>()
            .having((e) => e.code, 'code', ImportErrorCode.nothingImportable)),
      );
    });

    test('skips an unreadable page and reports it once', () {
      late String path;
      final bytes = _rewrite(mini, (zip) {
        path = _pagePath(zip, 0);
        return {path: _garbage()};
      });
      final note = readSquidNote(bytes, fallbackTitle: 'x');
      final bad = path.substring('data/pages/'.length, path.length - 5);
      expect(note.pages, hasLength(2));
      expect(note.pages.map((p) => p.pageId), isNot(contains(bad)));
      expect(note.issues, hasLength(1));
      final issue = note.issues.single;
      expect(issue.code, ImportIssueCode.squidPageUnreadable);
      expect(issue.source, 'Mini');
      expect(issue.arg, bad);
    });

    test('a missing page file counts as unreadable', () {
      final bytes = _rewrite(mini, (zip) => {_pagePath(zip, 1): null});
      final note = readSquidNote(bytes, fallbackTitle: 'x');
      expect(note.pages, hasLength(2));
      expect(note.issues.single.code, ImportIssueCode.squidPageUnreadable);
    });

    test('fails when every page is unreadable', () {
      final bytes = _rewrite(
          mini,
          (zip) => {
                for (var i = 0; i < 3; i++) _pagePath(zip, i): _garbage(),
              });
      expect(
        () => readSquidNote(bytes, fallbackTitle: 'x'),
        throwsA(isA<ImportException>()
            .having((e) => e.code, 'code', ImportErrorCode.nothingImportable)),
      );
    });

    test('sums skipped items into one issue', () {
      Uint8List withSkipped(int n) {
        final content = ProtoWriter();
        for (var i = 0; i < n; i++) {
          content.msg(1, ProtoWriter()..msg(1001, ProtoWriter()..varint(1, 1)));
        }
        return (ProtoWriter()
              ..msg(1, ProtoWriter()..varint(1, 1))
              ..msg(3, content))
            .bytes();
      }

      final bytes = _rewrite(
          mini,
          (zip) => {
                _pagePath(zip, 0): withSkipped(2),
                _pagePath(zip, 1): withSkipped(3),
              });
      final note = readSquidNote(bytes, fallbackTitle: 'x');
      expect(note.pages, hasLength(3));
      expect(note.issues, hasLength(1));
      expect(note.issues.single.code, ImportIssueCode.squidElementsSkipped);
      expect(note.issues.single.count, 5);
      expect(note.issues.single.source, 'Mini');
    });

    test('reads a database with an interior b-tree page', () {
      final note =
          readSquidNote(_fixture('many-pages.squidnote'), fallbackTitle: 'x');
      expect(note.title, 'Many');
      expect(note.pages, hasLength(120));
      expect(note.pages.map((p) => p.pageNum).toList(),
          List.generate(120, (i) => i));
      expect(note.issues, isEmpty);
    });

    test('a corrupt page entry is one unreadable page, the note imports', () {
      final name = _pageName(mini, 0);
      final note = readSquidNote(_corruptEntry(mini, name), fallbackTitle: 'x');
      expect(note.pages, hasLength(2));
      expect(note.issues.single.code, ImportIssueCode.squidPageUnreadable);
    });

    test('a corrupt note.db entry refuses the note', () {
      expect(
        () => readSquidNote(_corruptEntry(mini, 'note.db'), fallbackTitle: 'x'),
        throwsA(isA<ImportException>()
            .having((e) => e.code, 'code', ImportErrorCode.nothingImportable)),
      );
    });

    test('a page declaring too much is an issue and is not inflated', () {
      final name = _pageName(mini, 0);
      final bytes = _declareSize(_padded(mini), name, (64 << 20) + 1);
      final note = readSquidNote(bytes, fallbackTitle: 'x');
      expect(note.pages, hasLength(2));
      expect(note.issues.single.code, ImportIssueCode.squidPageUnreadable);
    });

    test('an oversized note.db refuses the note', () {
      final bytes = _declareSize(_padded(mini), 'note.db', (64 << 20) + 1);
      expect(
        () => readSquidNote(bytes, fallbackTitle: 'x'),
        throwsA(isA<ImportException>()
            .having((e) => e.code, 'code', ImportErrorCode.nothingImportable)),
      );
    });

    test('an archive declaring a zip bomb is refused', () {
      var bytes = mini;
      final name = _pageName(mini, 0);
      bytes = _declareSize(bytes, name, 64 << 20);
      bytes = _declareSize(bytes, 'note.db', 64 << 20);
      final doc = ZipDecoder()
          .decodeBytes(mini)
          .files
          .firstWhere((f) => f.name.startsWith('data/docs/'))
          .name;
      bytes = _declareSize(bytes, doc, 64 << 20);
      expect(
        () => readSquidNote(bytes, fallbackTitle: 'x'),
        throwsA(isA<ImportException>()
            .having((e) => e.code, 'code', ImportErrorCode.zipUnreadable)),
      );
    });

    test('pages beyond the cap are dropped with one issue', () {
      final note = readSquidNote(_fixture('many-pages.squidnote'),
          fallbackTitle: 'x', maxPages: 100);
      expect(note.pages, hasLength(100));
      expect(note.pages.last.pageNum, 99);
      final issue = note.issues.single;
      expect(issue.code, ImportIssueCode.pagesTruncated);
      expect(issue.count, 100);
      expect(issue.source, 'Many');
    });

    test('a referenced document missing from the zip is absent', () {
      final zip = ZipDecoder().decodeBytes(mini);
      final doc =
          zip.files.firstWhere((f) => f.name.startsWith('data/docs/')).name;
      final note =
          readSquidNote(_rewrite(mini, (_) => {doc: null}), fallbackTitle: 'x');
      expect(note.pages, hasLength(3));
      expect(
          note.docs.containsKey(doc.substring('data/docs/'.length)), isFalse);
      expect(note.docs, hasLength(1));
    });

    test('parseSquidNote is the compute entry point', () {
      expect(parseSquidNote((mini, 'x')).title, 'Mini');
    });
  });

  group('looksLikeSquidNote', () {
    test('accepts a note and rejects other input', () {
      expect(looksLikeSquidNote(mini), isTrue);
      expect(looksLikeSquidNote(Uint8List.fromList([1, 2, 3])), isFalse);
    });
  });

  group('SquidManifest', () {
    Uint8List manifest(Object json) =>
        _zipOf({'manifest.json': jsonEncode(json)});

    test('builds the folder chain, root first', () {
      final m = readSquidManifest(manifest({
        'folders': [
          {'id': 'f3', 'name': 'sample', 'parentId': 'f2'},
          {'id': 'f1', 'name': 'notes', 'parentId': null},
          {'id': 'f2', 'name': 'projects', 'parentId': 'f1'},
        ],
        'notes': [
          {'id': 'n1', 'name': 'Bob', 'parentId': 'f3'},
          {'id': 'n2', 'name': 'Loose', 'parentId': null},
        ],
        'version': 1,
      }))!;
      expect(m.tagsFor('n1'), ['notes', 'projects', 'sample']);
      expect(m.tagsFor('n2'), isEmpty);
      expect(m.tagsFor('unknown'), isEmpty);
    });

    test('terminates on cyclic parents and dedupes names', () {
      final m = readSquidManifest(manifest({
        'folders': [
          {'id': 'a', 'name': 'x', 'parentId': 'b'},
          {'id': 'b', 'name': 'x', 'parentId': 'a'},
        ],
        'notes': [
          {'id': 'n', 'name': 'N', 'parentId': 'a'},
        ],
      }))!;
      expect(m.tagsFor('n'), ['x']);
    });

    test('missing folders or notes keys give an empty manifest', () {
      final m = readSquidManifest(manifest({'version': 1}))!;
      expect(m.tagsFor('n'), isEmpty);
    });

    test('a corrupt manifest entry returns null', () {
      final bytes = _corruptEntry(
          _zipOf({
            'manifest.json': jsonEncode({'folders': [], 'notes': []})
          }),
          'manifest.json');
      expect(readSquidManifest(bytes), isNull);
    });

    test('returns null when the input is not a manifest', () {
      expect(readSquidManifest(Uint8List.fromList([1, 2, 3])), isNull);
      expect(readSquidManifest(mini), isNull);
      expect(readSquidManifest(_zipOf({'manifest.json': 'nope'})), isNull);
    });
  });
}

int _indexOf(Uint8List hay, List<int> needle) {
  for (var i = 0; i <= hay.length - needle.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}
