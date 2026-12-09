import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:abelnotes/features/import/data/squid/sqlite_lite.dart';

Uint8List _noteDb() {
  final bytes =
      File('test/import/fixtures/squid/mini.squidnote').readAsBytesSync();
  final zip = ZipDecoder().decodeBytes(bytes);
  return Uint8List.fromList(zip.findFile('note.db')!.content as List<int>);
}

void main() {
  final db = _noteDb();

  test('reads the note table', () {
    final rows = SqliteLite(db).table('note');
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Mini');
  });

  test('reads the page table', () {
    final rows = SqliteLite(db).table('page');
    expect(rows, hasLength(3));
    expect(rows.map((r) => r['pageNum']).toList(), [0, 1, 2]);
    expect(rows[2]['documentId'], isNull);
  });

  test('unknown table is empty', () {
    expect(SqliteLite(db).table('nope'), isEmpty);
  });

  test('non-SQLite input throws FormatException', () {
    expect(() => SqliteLite(Uint8List(10)), throwsFormatException);
    expect(() => SqliteLite(Uint8List(2000)), throwsFormatException);
  });

  test('a page claiming more cells than fit is rejected', () {
    final copy = Uint8List.fromList(db);
    copy[103] = 0xFF; // page 1 cell count (header at offset 100, +3)
    copy[104] = 0xFF;
    expect(
        () => SqliteLite(copy),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('Cell count'))));
  });

  test('a table with more rows than the cap is rejected', () {
    expect(SqliteLite(db, maxRows: 50).table('page'), hasLength(3));
    expect(
        () => SqliteLite(db, maxRows: 2).table('page'), throwsFormatException);
  });

  test('every truncated prefix parses or throws FormatException', () {
    for (var n = 0; n < db.length; n += 16) {
      final prefix = Uint8List.sublistView(db, 0, n);
      try {
        final s = SqliteLite(prefix);
        s.table('note');
        s.table('page');
      } on FormatException {
        // expected
      }
    }
  });

  test('corrupted bytes only ever throw FormatException', () {
    for (var i = 0; i < db.length; i += 7) {
      final copy = Uint8List.fromList(db)..[i] = 0xFF;
      try {
        final s = SqliteLite(copy);
        s.table('note');
        s.table('page');
      } on FormatException {
        // expected
      }
    }
  });
}
