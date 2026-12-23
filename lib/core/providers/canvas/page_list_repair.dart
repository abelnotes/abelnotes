import 'package:abelnotes/core/notebook/page_transfer.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/disk_pages.dart';
import 'package:abelnotes/core/providers/canvas/sync_records.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Pages with data that the document forgot to list: listed again.
class PageListRepair {
  PageListRepair(this._core, this._records, this._disk);

  final CanvasCore _core;
  final SyncRecords _records;
  final DiskPages _disk;

  /// Repair the current `state.document` when it references fewer pages
  /// than `state.pages` holds data for.  This is the in-memory mirror of
  /// the server-side heal in `_pullFromDeltaDownload`: it catches the case
  /// where a previous buggy session wrote a stale 1-entry document.json
  /// locally, so on open the user would see only that one entry in the
  /// navigator even though dozens of page files are sitting in the local
  /// ZIP, unreachable.
  ///
  /// Reconstructs the missing PageEntries:
  ///   • chapterId is recovered from `metadata.chapters[i].pageIds` so
  ///     orphan pages keep their chapter membership instead of being
  ///     dropped into "no chapter" — that bug is what corrupted every
  ///     notebook on the server during the previous heal cycle.
  ///   • Sort key is the numeric suffix of the filename (page_001 …
  ///     page_NNN), not the `pageNumber` field, which has been observed
  ///     duplicated/corrupt and produced random navigation order.
  ///   • Marks dirty so `save()` pushes the repaired document back to
  ///     the server, breaking the corruption cycle permanently.
  void inState() {
    final s = _core.state;
    if (s != null) _listOrphanPages(s, s.pages);
  }

  /// The same repair for page files on disk the document does not list (the
  /// app died between writing a page and the page list). Read, listed, and
  /// left on disk; one that cannot be read stays unlisted, never deleted.
  Future<void> unlistedOnDisk() async {
    final start = _core.state;
    if (start == null) return;
    final listed = {for (final p in start.document.pages) p.fileName};
    final orphans = _disk.onDisk.where((fn) => !listed.contains(fn)).toList();
    if (orphans.isEmpty) return;
    _disk.unlisted.addAll(orphans);
    // Deleted here, the server not told yet: the file is a leftover.
    final deleted = await _records.pendingPageDeletes(start.metadata.id);
    _disk.unlisted.removeAll(deleted);
    for (var i = 0; i < orphans.length; i += 20) {
      final batch = [
        for (final fn in orphans.skip(i).take(20))
          if (_disk.unlisted.contains(fn)) fn,
      ];
      if (batch.isEmpty) continue;
      final gen = _core.openGeneration;
      final loaded = await _disk.loadFromStore(start.metadata.id, batch);
      final s = _core.state;
      if (_core.isDisposed || s == null || _core.openGeneration != gen) return;
      _listOrphanPages(s, loaded);
      _disk.unlisted.removeAll(loaded.keys);
    }
  }

  void _listOrphanPages(CanvasState s, Map<String, PageData> pages) {
    final docFileNames = s.document.pages.map((p) => p.fileName).toSet();
    final pageIdToChapter = chapterByPageId(s.metadata);

    final orphans = <PageEntry>[];
    int recoveredChapter = 0;
    int unmappedChapter = 0;
    for (final entry in pages.entries) {
      if (docFileNames.contains(entry.key)) continue;
      final pid = entry.value.pageId;
      final ch = pageIdToChapter[pid];
      if (ch != null) {
        recoveredChapter++;
      } else {
        unmappedChapter++;
      }
      orphans.add(PageEntry(
        pageId: pid,
        pageNumber: entry.value.pageNumber,
        fileName: entry.key,
        lastModified: entry.value.modifiedAt,
        chapterId: ch,
      ));
    }
    if (orphans.isEmpty) return;

    print('[Canvas] HEAL (in-state): document has ${s.document.pages.length} '
        'entries, ${pages.length} pages with data — synthesising '
        '${orphans.length} PageEntries '
        '(chapter recovered: $recoveredChapter, unmapped: $unmappedChapter). '
        'Notebook marked dirty so save() pushes the repaired document.');

    // Append orphans AFTER the existing document order: the user's
    // page-manager reorder lives in `s.document.pages` and must survive
    // the heal. Sorting the whole combined list by filename was wiping a
    // local reorder every time the heal fired on open or pre-save. Sort
    // only orphans among themselves so their relative order is
    // deterministic across devices when a heal actually recovers files.
    orphans.sort(
        (a, b) => pageFileNumber(a.fileName).compareTo(pageFileNumber(b.fileName)));
    final combined = [...s.document.pages, ...orphans];
    for (var i = 0; i < combined.length; i++) {
      combined[i] = combined[i].copyWith(pageNumber: i + 1);
    }
    final repairedDoc = DocumentStructure(
      notebookId: s.document.notebookId,
      formatVersion: s.document.formatVersion,
      pages: combined,
    );
    _core.state = s.copyWith(
      document: repairedDoc,
      metadata: s.metadata.copyWith(pageCount: combined.length),
      isDirty: true,
    );
  }
}
