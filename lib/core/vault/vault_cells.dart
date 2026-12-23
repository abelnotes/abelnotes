import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:abelnotes/core/vault/local_vault.dart';

/// A text value as the database keeps it: text, or a sealed blob. The type
/// tells them apart, so rows of both kinds can stand side by side.
Object sealCell(String text) => LocalVault.sealing && text.isNotEmpty
    ? LocalVault.sealAlways(utf8.encode(text))
    : text;

/// What [sealCell] was given. A damaged cell reads as empty: everything in
/// them can be had again from the notebook.
String? openCell(Object? cell) {
  if (cell is! List<int>) return cell as String?;
  try {
    return utf8.decode(LocalVault.open(
        cell is Uint8List ? cell : Uint8List.fromList(cell)));
  } on LocalVaultDamagedException {
    return '';
  }
}

const _columns = {
  'notebooks': ['title', 'remote_path'],
  'page_text': ['folded', 'raw', 'ink', 'guess', 'stamp'],
};

/// Brings every text cell to the form [LocalVault.sealing] asks for, then
/// rewrites the file so no readable copy stays in its free pages. Returns
/// whether anything changed.
Future<bool> convertCells(Database db) async {
  final seal = LocalVault.sealing;
  var changed = false;
  // Freed cells are overwritten rather than only forgotten. Answers a row.
  await db.rawQuery('PRAGMA secure_delete = ON');
  for (final MapEntry(key: table, value: columns) in _columns.entries) {
    final stale = [
      for (final c in columns)
        seal ? "(typeof($c) = 'text' AND $c != '')" : "typeof($c) = 'blob'"
    ].join(' OR ');
    while (LocalVault.sealing == seal) {
      final n = await db.transaction((txn) async {
        final rows = await txn.rawQuery(
            'SELECT rowid AS rid, ${columns.join(', ')} FROM $table '
            'WHERE $stale LIMIT 100');
        final b = txn.batch();
        for (final r in rows) {
          b.update(
              table,
              {
                for (final c in columns)
                  if (r[c] != null) c: sealCell(openCell(r[c])!),
              },
              where: 'rowid = ?',
              whereArgs: [r['rid']]);
        }
        await b.commit(noResult: true);
        return rows.length;
      });
      if (n == 0) break;
      changed = true;
      await Future<void>.delayed(Duration.zero);
    }
  }
  for (final r in await db.rawQuery(
      "SELECT rowid AS rid, page_id FROM dirty_pages WHERE page_id LIKE 'asset:%'")) {
    final now = r['page_id'] as String;
    final next = seal ? sealDirtyKey(openDirtyKey(now)) : openDirtyKey(now);
    if (next == now) continue;
    await db.update('dirty_pages', {'page_id': next},
        where: 'rowid = ?',
        whereArgs: [r['rid']],
        conflictAlgorithm: ConflictAlgorithm.replace);
    changed = true;
  }
  if (changed) {
    await db.execute('VACUUM');
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
  }
  return changed;
}

/// File names as a preference keeps them: each sealed while files are.
List<String> sealNames(Iterable<String> names) => [
      for (final n in names) LocalVault.sealing ? LocalVault.sealName(n) : n
    ];
List<String> openNames(Iterable<String> names) =>
    [for (final n in names) LocalVault.openName(n)];

const _asset = 'asset:';

/// A key of `dirty_pages`: an asset's carries its file name. The same key
/// always gives the same result, as a primary key must.
String sealDirtyKey(String key) => LocalVault.sealing && key.startsWith(_asset)
    ? '$_asset${LocalVault.sealName(key.substring(_asset.length))}'
    : key;
String openDirtyKey(String key) => key.startsWith(_asset)
    ? '$_asset${LocalVault.openName(key.substring(_asset.length))}'
    : key;
