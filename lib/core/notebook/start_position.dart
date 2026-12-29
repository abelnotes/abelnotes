import 'package:abelnotes/shared/models/notebook_format.dart';

/// Chapter and page a notebook opens on: the saved position when it still
/// fits the document, else the first chapter that has pages.
({String? chapterId, int pageIndex}) startPosition(
  NotebookMetadata metadata,
  DocumentStructure document,
  String? savedChapter,
  int savedPage,
) {
  // Validate saved chapter still exists AND has at least one page that
  // matches its id in document.pages. If metadata.chapters[].pageIds is
  // stale (references a pageId no longer present in any page_*.json),
  // restoring activeChapterId to that chapter would leave the user
  // stuck on "— / 0" with all other pages hidden by the chapter filter.
  bool hasPagesIn(String cid) =>
      document.pages.any((p) => p.chapterId == cid);
  if (savedChapter != null &&
      metadata.chapters.any((c) => c.id == savedChapter) &&
      hasPagesIn(savedChapter)) {
    // Validate saved page index is within range AND belongs to this chapter.
    // After a pull/merge the document may be reordered, so savedPage might
    // now point to a page in a different chapter → shows "—/N" in the nav.
    if (savedPage >= 0 &&
        savedPage < document.pages.length &&
        document.pages[savedPage].chapterId == savedChapter) {
      return (chapterId: savedChapter, pageIndex: savedPage);
    }
    // Page out of range or in wrong chapter: find first page of the chapter
    final idx = document.pages.indexWhere((p) => p.chapterId == savedChapter);
    return (chapterId: savedChapter, pageIndex: idx >= 0 ? idx : 0);
  }
  // No valid saved chapter — default to the first chapter that
  // actually has pages, or to null (all-pages view) if none qualifies.
  final firstWithPages = metadata.chapters
      .map((c) => c.id)
      .firstWhere(hasPagesIn, orElse: () => '');
  if (firstWithPages.isEmpty) {
    final there = savedPage >= 0 && savedPage < document.pages.length;
    return (chapterId: null, pageIndex: there ? savedPage : 0);
  }
  final idx = document.pages.indexWhere((p) => p.chapterId == firstWithPages);
  return (chapterId: firstWithPages, pageIndex: idx >= 0 ? idx : 0);
}
