// Opening a notebook from its loose store with page residency: the shared
// half of the library card's open path, also used by the dev scenarios.
import 'dart:typed_data';

import 'package:abelnotes/core/notebook/start_position.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Page residency: opens a notebook from its loose store with only the pages
/// around the start position in memory; the rest stays on disk and loads on
/// navigation. False when the store cannot be read. With [mirrorAs] it is
/// shown read-only under that id, while another window writes it.
Future<bool> openStoreWindowed(CanvasNotifier notifier, SyncService sync,
    FileService files, String notebookId,
    {required String remotePath,
    String? savedChapter,
    int savedPage = 0,
    String? mirrorAs,
    void Function(String phase, int ms)? timing}) async {
  final sw = Stopwatch()..start();
  void mark(String phase) {
    timing?.call(phase, sw.elapsedMilliseconds);
    sw.reset();
  }

  final dir = files.notebookStoreDir(notebookId);
  // Before the pages: a write that lands while they are read is seen later.
  final stamps =
      mirrorAs == null ? null : await sync.storePageStamps(dir);
  final idx = await sync.loadLooseStoreIndex(dir);
  if (idx == null) return false;
  mark('index');
  final fns = idx.document.pages.map((e) => e.fileName).toList();
  final start = startPosition(
      idx.metadata, idx.document, savedChapter, savedPage);
  const radius = 3; // PageResidency's default: the tick keeps it after open
  final from = (start.pageIndex - radius).clamp(0, fns.length);
  final to = (start.pageIndex + radius + 1).clamp(0, fns.length);
  final loaded = await sync.loadStorePages(dir, fns.sublist(from, to));
  if (fns.isNotEmpty && loaded.pages.isEmpty) return false;
  mark('pages');
  // Images and PDF backgrounds of the window; pages loaded later fetch theirs.
  final assets = <String, Uint8List>{};
  for (final page in loaded.pages.values) {
    final keys = {
      ...page.assetReferences,
      if (page.layers.background.pdfAsset != null)
        page.layers.background.pdfAsset!,
      for (final el in page.layers.content)
        if (el is ImageElement && el.data.assetPath.isNotEmpty)
          el.data.assetPath,
    };
    for (final k in keys) {
      if (assets.containsKey(k)) continue;
      final b = await files.readStoreAsset(notebookId, k);
      if (b != null) assets[k] = b;
    }
  }
  mark('assets');
  await notifier.openNotebook(
    metadata: mirrorAs == null
        ? idx.metadata
        : idx.metadata.copyWith(id: mirrorAs),
    document: mirrorAs == null
        ? idx.document
        : idx.document.copyWith(notebookId: mirrorAs),
    pages: loaded.pages,
    remotePath: remotePath,
    preview: mirrorAs != null,
    mirrorOf: mirrorAs == null ? null : notebookId,
    assets: assets,
    symbolLibraries: idx.symbolLibraries.isNotEmpty
        ? idx.symbolLibraries.map((j) => SymbolLibrary.fromJson(j)).toList()
        : null,
    pagesOnDisk: idx.pageFiles,
  );
  if (stamps != null) notifier.mirrorOpened(stamps);
  mark('open');
  return true;
}
