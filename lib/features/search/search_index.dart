import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import 'package:abelnotes/features/search/ink_guess.dart';
import 'package:abelnotes/features/search/ink_text.dart';
import 'package:abelnotes/features/search/page_text.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_cells.dart';

/// One indexed unit: a page, or a chapter title (`page_file` `#chapter:<id>`).
class PageRow {
  final String notebookId;
  final String pageFile;
  final String? pageId;
  final int pageIndex;
  final String? chapterId;
  final PageText text;
  final String stamp;
  const PageRow({
    required this.notebookId,
    required this.pageFile,
    required this.pageId,
    required this.pageIndex,
    required this.chapterId,
    required this.text,
    required this.stamp,
  });
}

/// What the index holds for a row, to decide whether it is current.
typedef StoredRow = ({String stamp, int pageIndex, String? chapterId});

/// A row that matched a query, with the notebook fields the results need.
class RawMatch {
  final String notebookId;
  final String notebookTitle;
  final String modifiedAt;
  final String pageFile;
  final String? pageId;
  final int pageIndex;
  final String? chapterId;
  final String folded;
  final String raw;
  final int sources;
  final String parts;
  const RawMatch({
    required this.notebookId,
    required this.notebookTitle,
    required this.modifiedAt,
    required this.pageFile,
    required this.pageId,
    required this.pageIndex,
    required this.chapterId,
    required this.folded,
    required this.raw,
    required this.sources,
    required this.parts,
  });
}

/// A row that may match, with its handwriting.
typedef LikelyMatch = ({RawMatch row, List<InkLine> ink});

const chapterFilePrefix = '#chapter:';

/// The `page_text` table. Matching is a LIKE scan over folded text, kept in
/// [match] so a full-text engine can replace it without touching callers.
class SearchIndex {
  final Database db;
  SearchIndex(this.db);

  static Future<void> createTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS page_text (
        notebook_id TEXT NOT NULL,
        page_file TEXT NOT NULL,
        page_id TEXT,
        page_index INTEGER NOT NULL DEFAULT 0,
        chapter_id TEXT,
        folded TEXT NOT NULL,
        raw TEXT NOT NULL,
        sources INTEGER NOT NULL,
        parts TEXT NOT NULL DEFAULT '0,0,0',
        ink TEXT NOT NULL DEFAULT '',
        guess TEXT NOT NULL DEFAULT '',
        stamp TEXT NOT NULL,
        PRIMARY KEY (notebook_id, page_file)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS page_text_nb '
        'ON page_text(notebook_id)');
  }

  Future<Map<String, StoredRow>> stored(String notebookId) async {
    final rows = await db.query('page_text',
        columns: ['page_file', 'stamp', 'page_index', 'chapter_id'],
        where: 'notebook_id = ?',
        whereArgs: [notebookId]);
    return {
      for (final r in rows)
        r['page_file'] as String: (
          stamp: openCell(r['stamp']) ?? '',
          pageIndex: r['page_index'] as int,
          chapterId: r['chapter_id'] as String?,
        ),
    };
  }

  Future<List<String>> notebookIds() async {
    final rows =
        await db.rawQuery('SELECT DISTINCT notebook_id FROM page_text');
    return [for (final r in rows) r['notebook_id'] as String];
  }

  Future<int> rowCount() async =>
      Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM page_text')) ??
      0;

  /// Writes [upsert], drops [delete] and moves [moved] rows to their new
  /// position, all in one transaction.
  Future<void> apply(
    String notebookId, {
    Iterable<PageRow> upsert = const [],
    Iterable<String> delete = const [],
    Map<String, ({int pageIndex, String? chapterId, String? pageId})> moved =
        const {},
  }) async {
    await db.transaction((txn) async {
      final b = txn.batch();
      for (final f in delete) {
        b.delete('page_text',
            where: 'notebook_id = ? AND page_file = ?',
            whereArgs: [notebookId, f]);
      }
      for (final r in upsert) {
        b.insert(
            'page_text',
            {
              'notebook_id': r.notebookId,
              'page_file': r.pageFile,
              'page_id': r.pageId,
              'page_index': r.pageIndex,
              'chapter_id': r.chapterId,
              'folded': sealCell(r.text.folded),
              'raw': sealCell(r.text.raw),
              'sources': r.text.sources,
              'parts': r.text.parts,
              'ink': sealCell(r.text.ink),
              'guess': sealCell(r.text.guess),
              'stamp': sealCell(r.stamp),
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final e in moved.entries) {
        b.rawUpdate(
            'UPDATE page_text SET page_index = ?, chapter_id = ?, page_id = ? '
            'WHERE notebook_id = ? AND page_file = ?',
            [
              e.value.pageIndex,
              e.value.chapterId,
              e.value.pageId,
              notebookId,
              e.key
            ]);
      }
      await b.commit(noResult: true);
    });
  }

  /// Recognised handwriting per page file of one notebook.
  Future<Map<String, List<InkLine>>> inkLines(String notebookId) async {
    final rows = await db.query('page_text',
        columns: ['page_file', 'ink', 'guess'],
        where: "notebook_id = ? AND ink != ''",
        whereArgs: [notebookId]);
    return {
      for (final r in rows)
        r['page_file'] as String: _lines(r),
    };
  }

  /// The saved lines of a row, each with what else it may say.
  static List<InkLine> _lines(Map<String, Object?> row) {
    final guess = (openCell(row['guess']) ?? '').split('\n');
    var k = 0;
    return [
      for (final l in InkLine.decodeAll(openCell(row['ink'])))
        l.alt || k >= guess.length ? l : l.withGuess(guess[k++])
    ];
  }

  Future<void> deleteNotebook(String notebookId) =>
      db.delete('page_text', where: 'notebook_id = ?', whereArgs: [notebookId]);

  static String _like(String token) =>
      '%${token.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%';

  /// Rows whose folded text contains every one of [foldedTokens]: those of
  /// [firstNotebooks] first, then newest notebook first, then page order.
  /// Rows of notebooks gone from the library are left out by the join.
  Future<List<RawMatch>> match(List<String> foldedTokens,
      {int limit = 100, Set<String> firstNotebooks = const {}}) async {
    if (foldedTokens.isEmpty) return const [];
    final where =
        List.filled(foldedTokens.length, r"p.folded LIKE ? ESCAPE '\'")
            .join(' AND ');
    final first = firstNotebooks.take(500).toList();
    final rank = first.isEmpty
        ? ''
        : 'p.notebook_id IN (${List.filled(first.length, '?').join(',')}) DESC, ';
    if (LocalVault.hasKey) return _matchSealed(foldedTokens, limit, first);
    // Sort and limit on small keys first; the text columns are read for the
    // winners only.
    const order = 'ORDER BY';
    final rows = await db.rawQuery('''
      SELECT p.notebook_id, p.page_file, p.page_id, p.page_index, p.chapter_id,
             p.folded, p.raw, p.sources, p.parts,
             n.title, n.local_modified_at
      FROM page_text p JOIN notebooks n ON n.id = p.notebook_id
      WHERE p.rowid IN (
        SELECT p.rowid
        FROM page_text p JOIN notebooks n ON n.id = p.notebook_id
        WHERE $where
        $order ${rank}n.local_modified_at DESC, p.notebook_id, p.page_index
        LIMIT ?)
      $order ${rank}n.local_modified_at DESC, p.notebook_id, p.page_index
    ''', [for (final t in foldedTokens) _like(t), ...first, limit, ...first]);
    return [for (final r in rows) _toMatch(r)];
  }

  static RawMatch _toMatch(Map<String, Object?> r) => RawMatch(
        notebookId: r['notebook_id'] as String,
        notebookTitle: openCell(r['title']) ?? '',
        modifiedAt: r['local_modified_at'] as String? ?? '',
        pageFile: r['page_file'] as String,
        pageId: r['page_id'] as String?,
        pageIndex: r['page_index'] as int,
        chapterId: r['chapter_id'] as String?,
        folded: openCell(r['folded']) ?? '',
        raw: openCell(r['raw']) ?? '',
        sources: r['sources'] as int,
        parts: r['parts'] as String,
      );

  static const _scan = 256;

  /// [match] over sealed rows: SQL can only order them, the text is opened
  /// and searched here, a few hundred rows at a time, in the same order and
  /// only until [limit] are found.
  Future<List<RawMatch>> _matchSealed(
      List<String> tokens, int limit, List<String> first) async {
    final order = await db.rawQuery('''
      SELECT p.rowid AS rid FROM page_text p JOIN notebooks n ON n.id = p.notebook_id
      ORDER BY ${first.isEmpty ? '' : 'p.notebook_id IN (${List.filled(first.length, '?').join(',')}) DESC, '}
        n.local_modified_at DESC, p.notebook_id, p.page_index
    ''', first);
    final out = <RawMatch>[];
    for (var i = 0; i < order.length && out.length < limit; i += _scan) {
      final ids = [for (final r in order.skip(i).take(_scan)) r['rid'] as int];
      final marks = List.filled(ids.length, '?').join(',');
      final texts = await db.rawQuery(
          'SELECT rowid AS rid, folded FROM page_text WHERE rowid IN ($marks)',
          ids);
      final hits = <int>{
        for (final r in texts)
          if (_holds(openCell(r['folded']) ?? '', tokens)) r['rid'] as int
      };
      if (hits.isEmpty) continue;
      final rows = await db.rawQuery('''
        SELECT p.rowid AS rid, p.notebook_id, p.page_file, p.page_id,
               p.page_index, p.chapter_id, p.folded, p.raw, p.sources, p.parts,
               n.title, n.local_modified_at
        FROM page_text p JOIN notebooks n ON n.id = p.notebook_id
        WHERE p.rowid IN (${List.filled(hits.length, '?').join(',')})
      ''', hits.toList());
      final byId = {for (final r in rows) r['rid'] as int: r};
      for (final id in ids) {
        final r = byId[id];
        if (r != null && out.length < limit) out.add(_toMatch(r));
      }
    }
    return out;
  }

  /// Rows whose handwriting may hold every one of [foldedTokens] though it
  /// was read otherwise, likeliest first; [skip] are the rows [match] found,
  /// as `notebook/page file`. Null when [stop] says so on the way.
  Future<List<LikelyMatch>?> likely(List<String> foldedTokens,
      {int limit = 50, Set<String> skip = const {}, bool Function()? stop}) async {
    final words = [for (final t in foldedTokens) LikelyWords.of([t])];
    if (words.every((w) => w == null)) return const [];
    final found = <({int rid, double cost})>[];
    final ids = [
      for (final r in await db.rawQuery('''
        SELECT p.rowid AS rid, p.notebook_id, p.page_file
        FROM page_text p JOIN notebooks n ON n.id = p.notebook_id
        WHERE p.guess != ''
        ORDER BY n.local_modified_at DESC, p.notebook_id, p.page_index'''))
        if (!skip.contains('${r['notebook_id']}/${r['page_file']}')) r['rid'] as int
    ];
    for (var i = 0; i < ids.length; i += _guessScan) {
      if (stop?.call() ?? false) return null;
      final part = ids.sublist(i, math.min(i + _guessScan, ids.length));
      final rows = await db.rawQuery(
          'SELECT rowid AS rid, folded, guess FROM page_text WHERE rowid IN (${List.filled(part.length, '?').join(',')})',
          part);
      for (final r in rows) {
        final text = openCell(r['folded']) ?? '';
        final lines = (openCell(r['guess']) ?? '').split('\n');
        var worst = 0.0;
        for (var k = 0; k < words.length && worst <= 1; k++) {
          if (text.contains(foldedTokens[k])) continue;
          var best = 2.0;
          for (final l in lines) {
            best = math.min(best, words[k]?.find(l)?.cost ?? 2);
          }
          worst = math.max(worst, best);
        }
        if (worst <= 1) found.add((rid: r['rid'] as int, cost: worst));
      }
    }
    // Stable on ties: rows came newest notebook first.
    final order = {for (final (i, f) in found.indexed) f.rid: i};
    found.sort((a, b) {
      final c = a.cost.compareTo(b.cost);
      return c != 0 ? c : order[a.rid]!.compareTo(order[b.rid]!);
    });
    final win = [for (final f in found.take(limit)) f.rid];
    if (win.isEmpty) return const [];
    final rows = await db.rawQuery('''
      SELECT p.rowid AS rid, p.notebook_id, p.page_file, p.page_id,
             p.page_index, p.chapter_id, p.folded, p.raw, p.sources, p.parts,
             p.ink, p.guess, n.title, n.local_modified_at
      FROM page_text p JOIN notebooks n ON n.id = p.notebook_id
      WHERE p.rowid IN (${List.filled(win.length, '?').join(',')})
    ''', win);
    final byId = {for (final r in rows) r['rid'] as int: r};
    return [
      for (final id in win)
        if (byId[id] case final r?) (row: _toMatch(r), ink: _lines(r))
    ];
  }

  static const _guessScan = 64;

  static bool _holds(String text, List<String> tokens) {
    for (final t in tokens) {
      if (!text.contains(t)) return false;
    }
    return true;
  }
}
