// After a sync the user stays on their page and in their chapter.

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas/pages_and_chapters.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

void main() {
  final now = DateTime(2026);
  NotebookMetadata meta(List<String> chapters) => NotebookMetadata(
          id: 'nb', title: 't', createdAt: now, modifiedAt: now, chapters: [
        for (final c in chapters) Chapter(id: c, title: c),
      ]);
  // 'A1' is page A1.json of chapter A; '-1' has no chapter.
  DocumentStructure doc(String names) =>
      DocumentStructure(notebookId: 'nb', pages: [
        for (final (i, n) in names.split(' ').where((n) => n != '').indexed)
          PageEntry(
              pageId: n,
              pageNumber: i + 1,
              fileName: '$n.json',
              chapterId: n[0] == '-' ? null : n[0]),
      ]);
  (String?, String?) land(String before, int at, String? chapter, String after,
      {List<String> chapters = const ['A', 'B', 'C'],
      List<String>? chaptersBefore,
      Set<String> missing = const {}}) {
    final d = doc(after);
    final l = PagesAndChapters.landAfterMerge(
        CanvasState(
            metadata: meta(chaptersBefore ?? chapters),
            document: doc(before),
            pages: const {},
            currentPageIndex: at,
            activeChapterId: chapter,
            remotePath: ''),
        meta(chapters),
        d,
        (fn) => !missing.contains(fn));
    return (
      d.pages.isEmpty ? null : d.pages[l.pageIndex].pageId,
      l.chapterId
    );
  }

  test('new pages before mine: same page, same chapter', () {
    expect(land('A1 B1 B2', 2, 'B', 'A1 A2 A3 B1 B2 C1'), ('B2', 'B'));
  });

  test('my page not received yet: I stay on it', () {
    expect(land('A1 B1 B2', 1, 'B', 'A1 A2 B1 B2', missing: {'B1.json'}),
        ('B1', 'B'));
  });

  test('my page deleted: the nearest of the same chapter', () {
    expect(land('A1 A2 B1 B2 C1', 2, 'B', 'A1 A2 B2 C1'), ('B2', 'B'));
    expect(land('A1 A2 B1 B2 C1', 3, 'B', 'A1 A2 B1 C1'), ('B1', 'B'));
    expect(land('A1 B1 C1', 1, 'B', 'A1 C1'), ('C1', 'C'));
  });

  test('an empty chapter I opened gets its pages under my eyes', () {
    expect(land('A1 A2', 1, 'C', 'A1 A2 C1 C2'), ('C1', 'C'));
    expect(land('A1 A2', 1, 'C', 'A0 A1 A2'), ('A2', 'C'));
  });

  test('a page opened outside the chosen chapter stays open', () {
    expect(land('A1 B1 B2', 2, 'A', 'A1 A2 B1 B2'), ('B2', 'A'));
    expect(land('A1 B1 B2', 2, 'A', 'A1 A2 B1'), ('B1', 'B'));
  });

  test('all pages stays all pages', () {
    expect(land('A1 B1', 1, null, 'A1 A2 B1'), ('B1', null));
  });

  test('a notebook that had no chapters takes them', () {
    expect(land('-1', 0, null, '-1 A1', chaptersBefore: []), ('-1', null));
    expect(land('A1', 0, null, 'A1 B1', chaptersBefore: []), ('A1', 'A'));
  });

  test('my page moved to another chapter: I follow it', () {
    final before = doc('A1 B1');
    final after = DocumentStructure(notebookId: 'nb', pages: [
      before.pages[0].copyWith(chapterId: 'B'),
      before.pages[1],
    ]);
    final l = PagesAndChapters.landAfterMerge(
        CanvasState(
            metadata: meta(['A', 'B']),
            document: before,
            pages: const {},
            activeChapterId: 'A',
            remotePath: ''),
        meta(['A', 'B']),
        after,
        (_) => true);
    expect((l.pageIndex, l.chapterId), (0, 'B'));
  });

  test('a deleted chapter and an emptied notebook', () {
    expect(land('A1 B1', 1, 'B', 'A1', chapters: ['A']), ('A1', 'A'));
    expect(land('A1', 0, 'A', '', chapters: ['A']), (null, 'A'));
  });

  test('the way back to the page before follows it too', () {
    int? back(String after) => PagesAndChapters.landAfterMerge(
            CanvasState(
                metadata: meta(['A', 'B']),
                document: doc('A1 A2 B1'),
                pages: const {},
                currentPageIndex: 2,
                previousPageIndex: 0,
                activeChapterId: 'B',
                remotePath: ''),
            meta(['A', 'B']),
            doc(after),
            (_) => true)
        .previous;
    expect(back('A0 A1 A2 B1'), 1);
    expect(back('A2 B1'), isNull);
  });
}
