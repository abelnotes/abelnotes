import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:abelnotes/core/providers/canvas/asset_cache.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/disk_page_thumbs.dart';
import 'package:abelnotes/core/providers/canvas/notebook_save.dart';
import 'package:abelnotes/core/providers/canvas/page_encoder.dart';
import 'package:abelnotes/core/providers/canvas/page_residency.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart'
    show syncServiceProvider;
import 'package:abelnotes/core/providers/offline_providers.dart'
    show fileServiceProvider;
import 'package:abelnotes/core/render/render_engine.dart'
    show CanvasRenderEngine;
import 'package:abelnotes/core/render/thumbnail_simplify.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

typedef PageLoader = Future<Map<String, PageData>> Function(
    String notebookId, List<String> fileNames);

/// The pages of the open notebook that are in the local store and not in
/// memory (README.md, "Page residency"): which they are, reading them, and
/// what may leave memory.
class DiskPages {
  DiskPages(this._core, this._sync, this._save, this._assets, this._encoder);

  final CanvasCore _core;
  final SyncSession _sync;
  final NotebookSave _save;
  final AssetCache _assets;
  final PageEncoder _encoder;

  /// Keep only the pages near the viewed one in memory. Off: every page stays
  /// in memory and [onDisk] is always empty.
  static bool enabled = false;

  /// Loads pages of a notebook from the local store; tests replace it.
  static PageLoader? debugPageLoader;

  /// Pages that left memory but are known to be in the local store (page
  /// residency). Empty while nothing is ever evicted.
  final Set<String> onDisk = <String>{};

  /// Page files on disk the document does not list yet: a pull wrote them
  /// before the page list arrived, or the app died in between. Absent from the
  /// document they look deleted; they never are.
  final Set<String> unlisted = <String>{};

  /// How often a pull rewrote each stored page: a load that started before
  /// the last rewrite holds an old copy.
  final Map<String, int> _storeRevision = <String, int>{};

  /// Text-only copies (strokes removed) of the pages that are on disk and not
  /// in memory, keyed by file name, for find in notebook (page residency,
  /// [findStubs]). A page merged into memory or deleted leaves the cache; a
  /// page evicted from memory is cached right away. Replaced (new map
  /// instance) whenever a stub is added or dropped, kept stable between.
  final Map<String, PageData> _findStubs = {};

  /// Unmodifiable snapshot of [_findStubs] handed out by [findStubs]; null
  /// whenever [_findStubs] changes (set null in [_cacheFindStub],
  /// [_dropFindStub] and at the clears), rebuilt on the next [findStubs].
  /// Callers may hold the instance (identity guards in find), so it must
  /// never be the live mutable map.
  Map<String, PageData>? _findStubsSnapshot;

  /// Asset keys of the pages kept on disk (not in memory), keyed by file
  /// name (page residency): the asset GC must know what the pages it cannot
  /// see reference. Same lifecycle as [_findStubs]: written when a page
  /// leaves memory ([_cacheFindStub]), dropped when it is loaded into memory
  /// or deleted ([_dropFindStub]), cleared at open and close. A name without
  /// an entry means "refs unknown": [OrphanAssets] then returns
  /// null and the prune refuses to prune until the scan lands.
  final Map<String, Set<String>> _diskAssetRefs = {};

  /// Window/pin bookkeeping of the open notebook (README: page residency).
  /// A fresh instance at open and close.
  PageResidency _residency = PageResidency();

  /// The document [_residency.setOrder] was last given (tick step 1).
  DocumentStructure? _residencyOrderDoc;

  /// True while a residency tick is queued: many state writes in one frame
  /// give one tick.
  bool _tickScheduled = false;

  /// File names the store loader already reported as unreadable: logged once.
  final Set<String> _unreadableLogged = <String>{};

  /// Raster thumbnails of the pages on disk and not in memory (page
  /// residency), lazily built on the first [thumbs] access. Never holds
  /// a PageData; cleared at open/close, forgotten per page transition.
  DiskPageThumbs? _diskThumbs;

  /// Page writes that must fail: the pull keeps the old ETag and retries.
  final Set<String> debugStoreWriteFailures = <String>{};

  /// Another notebook opens, or this one closed.
  void reset() {
    onDisk.clear();
    unlisted.clear();
    _storeRevision.clear();
    _diskThumbs?.clear();
    _findStubsSnapshot = null;
    _findStubs.clear();
    _diskAssetRefs.clear();
    _residency = PageResidency();
    _residencyOrderDoc = null;
    _unreadableLogged.clear();
    _mirrorStamps = const {};
  }

  void dispose() => _diskThumbs?.dispose();

  /// The open notebook is on screen: [stored] names the pages the store holds;
  /// those not in memory are kept on disk.
  void opened(CanvasState st, Set<String> stored) {
    onDisk.addAll(stored.difference(st.pages.keys.toSet()));
    _residency.setOrder(st.document.pages.map((e) => e.fileName).toList());
    _residency.view(st.currentPageIndex);
    for (final e in st.pages.entries) {
      _residency.loaded(e.key, pagePointCount(e.value));
    }
  }

  /// Keeps [fileName] in memory until [unpin]: an edit is about to touch it.
  void pin(String fileName) => _residency.pin(fileName, 'edit');
  void unpin(String fileName) => _residency.unpin(fileName, 'edit');

  /// Asset keys of a page on disk; null when nobody read them yet.
  Set<String>? assetRefs(String fileName) => _diskAssetRefs[fileName];

  /// The page is deleted: nothing of it is kept here any more.
  void forget(String fileName) {
    onDisk.remove(fileName);
    _dropFindStub(fileName);
    _diskThumbs?.forget(fileName);
  }

  /// Small rendered images of the on-disk pages, for the Pages grid and the
  /// page strip (see [DiskPageThumbs]). Tiles rebuild on its [version].
  DiskPageThumbs get thumbs => _diskThumbs ??= DiskPageThumbs(
        load: (names) async {
          final store = _core.storeId;
          if (store == null) return const {};
          return loadFromStore(store, names);
        },
        render: _renderDiskThumb,
      );

  bool hasPage(String fileName) =>
      (_core.state?.pages.containsKey(fileName) ?? false) ||
      onDisk.contains(fileName);

  /// ensurePage calls in flight, one per file name: concurrent asks for the
  /// same page share a single store load.
  final Map<String, Future<PageData?>> _pageEnsures =
      <String, Future<PageData?>>{};

  Future<PageData?> ensurePage(String fileName) {
    final resident = _core.state?.pages[fileName];
    if (resident != null) return Future.value(resident);
    // The async path is taken ONLY for a page that left memory (page
    // residency); never while residency keeps everything in memory.
    if (!onDisk.contains(fileName)) return Future.value(null);
    final existing = _pageEnsures[fileName];
    if (existing != null) return existing;
    final future = _loadPageFromStore(fileName);
    _pageEnsures[fileName] = future;
    unawaited(future.whenComplete(() => _pageEnsures.remove(fileName)));
    return future;
  }

  /// A text-only copy of [page] for [_findStubs]: every stroke element
  /// removed, everything [findInNotebook] reads kept (ids, size, PDF text
  /// layer). Never painted, never merged into state.
  static PageData _findStubOf(PageData page) => PageData(
        pageId: page.pageId,
        pageNumber: page.pageNumber,
        width: page.width,
        height: page.height,
        layers: RenderingLayers(
          background: page.layers.background,
          content: [
            for (final e in page.layers.content)
              if (e is! StrokeElement) e,
          ],
        ),
        assetReferences: page.assetReferences,
        createdAt: page.createdAt,
        modifiedAt: page.modifiedAt,
        pdfTextLayer: page.pdfTextLayer,
      );

  /// Asset keys [page] references: its [PageData.assetReferences] plus the
  /// asset path of every image element. The one rule behind
  /// [OrphanAssets] and the [_diskAssetRefs] cache (the find stub
  /// keeps both, so a stub gives the same refs as the full page).
  static Set<String> assetRefsOf(PageData page) {
    final refs = <String>{};
    refs.addAll(page.assetReferences);
    for (final el in page.layers.content) {
      if (el is ImageElement) {
        final p = el.data.assetPath;
        if (p.isNotEmpty) refs.add(p);
      }
    }
    return refs;
  }
  /// Paints [page] into a small raster for [thumbs]: the same painter
  /// the grid tiles draw live pages with (simplified, preview strokes), at
  /// [widthPx] device pixels wide. Its image assets come from
  /// [imagesForPage] (store reads included); the temporary decodes are
  /// disposed when done and the PageData is never merged into state. Null
  /// when the page cannot be shown or the notebook changed mid-render.
  Future<ui.Image?> _renderDiskThumb(PageData page, int widthPx) async {
    if (widthPx <= 0 || page.width <= 0 || page.height <= 0) return null;
    final heightPx = max(1, (widthPx * page.height / page.width).round());
    final gen = _core.openGeneration;
    final id = _core.state?.metadata.id;
    final decoded = await _assets.imagesForPage(page);
    if (_core.isDisposed ||
        _core.state == null ||
        _core.state!.metadata.id != id ||
        _core.openGeneration != gen) {
      for (final t in decoded.temporary) {
        t.dispose();
      }
      return null;
    }
    try {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      CanvasRenderEngine(
        pageData: simplifyForPreview(page, widthPx / page.width),
        zoom: 1.0,
        panOffset: Offset.zero,
        imageCache: {..._core.state!.imageCache, ...decoded.images},
        previewStrokes: true,
      ).paint(canvas, Size(widthPx.toDouble(), heightPx.toDouble()));
      final pic = rec.endRecording();
      try {
        return await pic.toImage(widthPx, heightPx);
      } finally {
        pic.dispose();
      }
    } finally {
      for (final t in decoded.temporary) {
        t.dispose();
      }
    }
  }

  /// Pages of [notebookId] from the local store (page residency): the default
  /// loader behind [debugPageLoader]. Unreadable pages are simply not loaded
  /// and logged once.
  Future<Map<String, PageData>> loadFromStore(
      String notebookId, List<String> fileNames, {bool ink = true}) async {
    final loader = debugPageLoader;
    if (loader != null) return loader(notebookId, fileNames);
    final sync = _core.ref.read(syncServiceProvider);
    if (sync == null) return const {};
    final fileService = _core.ref.read(fileServiceProvider);
    try {
      final result = await sync.loadStorePages(
          fileService.notebookStoreDir(notebookId), fileNames, ink: ink);
      for (final fn in result.unreadable) {
        if (_unreadableLogged.add(fn)) {
          unawaited(CrashLogger.append(
              '[Canvas] $notebookId residency: page $fn unreadable, not loaded'));
        }
      }
      return result.pages;
    } catch (e) {
      unawaited(CrashLogger.append(
          '[Canvas] $notebookId residency: store load failed: $e'));
      return const {};
    }
  }

  /// Loads [fileName] from the store and merges it like the load step of
  /// [tick]. Returns null when the page cannot be shown: no such
  /// page, unreadable copy, or the notebook / open generation changed.
  Future<PageData?> _loadPageFromStore(String fileName) async {
    final gen = _core.openGeneration;
    final start = _core.state;
    final store = _core.storeId;
    if (_core.isDisposed || start == null || store == null) return null;
    final id = start.metadata.id;
    // Again when a pull rewrote the page while it was being read.
    for (var attempt = 0; attempt < 4; attempt++) {
      final revisions = Map.of(_storeRevision);
      final loaded = await loadFromStore(store, [fileName]);
      if (_core.isDisposed || _core.state == null) return null;
      if (_core.state!.metadata.id != id || _core.openGeneration != gen) return null;
      final there = _core.state!.pages[fileName];
      if (there != null) return there;
      if (loaded[fileName] == null) return null;
      await _mergeLoadedPages(_core.state!, loaded, gen, revisions);
      if (_core.isDisposed || _core.state == null) return null;
      if (_core.state!.metadata.id != id || _core.openGeneration != gen) return null;
      final page = _core.state!.pages[fileName];
      if (page != null) return page;
      if (_storeRevision[fileName] == revisions[fileName]) return null;
    }
    return null;
  }

  /// The local copy of [fileName] cannot be read: no longer listed as on disk,
  /// so the page counts as missing and the next pull downloads it.
  void forgetUnreadablePage(String fileName) {
    if (_core.state?.pages.containsKey(fileName) ?? true) return;
    onDisk.remove(fileName);
    unawaited(CrashLogger.append('[Canvas] page $fileName unreadable, now missing'));
  }

  /// Visits the pages named by [fileNames] in that order, reading from disk
  /// the ones not in memory, a few at a time, WITHOUT keeping them resident
  /// (page residency): the loaded batch is handed to [visit] and never merged
  /// into state. Names with no data (unreadable, deleted) are skipped.
  /// Whole-notebook readers (export) stream through this so at most one
  /// batch of [PageData] is alive at a time. Bails out (stops visiting) when
  /// the notebook id or the open generation changes mid-way: false then.
  /// [ink] false: pages come without their strokes, see [decodePageBytes].
  Future<bool> forEachPage(Iterable<String> fileNames,
      Future<void> Function(String fileName, PageData page) visit,
      {int batch = 8, bool ink = true}) async {
    final start = _core.state;
    if (_core.isDisposed || start == null) return false;
    final id = start.metadata.id;
    final gen = _core.openGeneration;
    var pending = <String>[];
    for (final fn in fileNames) {
      if (_core.isDisposed || _core.state == null) return false;
      if (_core.state!.metadata.id != id || _core.openGeneration != gen) return false;
      final resident = _core.state!.pages[fn];
      if (resident != null) {
        await visit(fn, resident);
        continue;
      }
      pending.add(fn);
      if (pending.length >= batch) {
        if (!await _forEachBatch(pending, visit, id, gen, ink)) return false;
        pending = <String>[];
      }
    }
    return pending.isEmpty || await _forEachBatch(pending, visit, id, gen, ink);
  }

  /// One [forEachPage] batch: loads [names] from the store and visits the
  /// ones that came back (a name that became resident meanwhile is visited
  /// too). False when the notifier is disposed or the notebook / open
  /// generation changed while loading: the caller must stop visiting.
  Future<bool> _forEachBatch(
      List<String> names,
      Future<void> Function(String fileName, PageData page) visit,
      String id,
      int gen,
      bool ink) async {
    final store = _core.storeId;
    if (store == null) return true; // no folder: every page is in memory
    final loaded = await loadFromStore(store, names, ink: ink);
    if (_core.isDisposed || _core.state == null) return false;
    if (_core.state!.metadata.id != id || _core.openGeneration != gen) return false;
    for (final fn in names) {
      final page = loaded[fn] ?? _core.state!.pages[fn];
      if (page == null) continue;
      await visit(fn, page);
    }
    return true;
  }

  /// Text-only copies (strokes removed) of the pages that are on disk and not
  /// in memory, for find in notebook (page residency). Built once per page
  /// and cached by file name ([_findStubs]); a page loaded into memory or
  /// deleted leaves the cache, an evicted page is cached right away. Empty
  /// when [enabled] is off. Find searches over {...stubs, ...state.pages}
  /// (resident pages win), so the stubs only need what [findInNotebook]
  /// reads: text and math elements and the PDF text layer, never strokes.
  Future<Map<String, PageData>> findStubs() async {
    if (!enabled) return const {};
    final start = _core.state;
    if (_core.isDisposed || start == null) return const {};
    final missing =
        onDisk.where((fn) => !_findStubs.containsKey(fn)).toList();
    if (missing.isNotEmpty) {
      await forEachPage(missing, (fn, page) async {
        // A page merged into memory mid-load keeps its real copy.
        if (!onDisk.contains(fn)) return;
        _cacheFindStub(fn, page);
      }, batch: 24, ink: false);
    }
    // Unmodifiable snapshot: the same instance while nothing changed (the
    // callers' identity guards save work), a new one after any change.
    return _findStubsSnapshot ??= Map.unmodifiable(Map.of(_findStubs));
  }

  void _cacheFindStub(String fileName, PageData page) {
    _findStubsSnapshot = null;
    _findStubs[fileName] = _findStubOf(page);
    // Page residency: every stub is a page on disk, so its asset refs are
    // known here too (the asset GC reads them from [_diskAssetRefs]).
    if (enabled) _diskAssetRefs[fileName] = assetRefsOf(page);
  }

  void _dropFindStub(String fileName) {
    // The refs go BEFORE the early return: a page can have a disk-refs
    // entry without a find stub (filled by [ensureAssetRefs]).
    _diskAssetRefs.remove(fileName);
    if (_findStubs.remove(fileName) != null) _findStubsSnapshot = null;
  }

  /// Page residency: fills [_diskAssetRefs] for every page kept on disk,
  /// reading them from the local store a batch at a time WITHOUT keeping
  /// them resident. True only when, at the end, every name in
  /// [onDisk] has an entry AND the notebook id and the open
  /// generation never changed: an unreadable page leaves a gap and no
  /// prune may trust the refs while one is missing.
  Future<bool> ensureAssetRefs() async {
    final start = _core.state;
    if (_core.isDisposed || start == null) return false;
    final id = start.metadata.id;
    final gen = _core.openGeneration;
    final missing =
        onDisk.where((fn) => !_diskAssetRefs.containsKey(fn)).toList();
    if (missing.isNotEmpty) {
      await forEachPage(missing, (fn, page) async {
        if (_core.openGeneration != gen) return;
        // A page merged into memory mid-load keeps its real copy.
        if (!onDisk.contains(fn)) return;
        _diskAssetRefs[fn] = assetRefsOf(page);
      }, batch: 24, ink: false);
    }
    if (_core.isDisposed || _core.state == null) return false;
    if (_core.state!.metadata.id != id || _core.openGeneration != gen) return false;
    return onDisk.every((fn) => _diskAssetRefs.containsKey(fn));
  }

  /// Asset keys drawn on [pages], PDF backgrounds included.
  static Set<String> _assetsShownBy(Iterable<PageData> pages) => {
        for (final page in pages) ...[
          ...assetRefsOf(page),
          if (page.layers.background.pdfAsset != null)
            page.layers.background.pdfAsset!,
        ],
      };

  /// The one place residency pages enter memory (tick step 2, [ensurePage]):
  /// [loaded] pages the document knows and memory lacks are merged with their
  /// missing assets in ONE state write, then the sync/save
  /// baselines, [onDisk] and the residency bookkeeping catch up.
  /// Returns the merged pages; bails without writing when the notifier is
  /// disposed or the notebook / open generation changed mid-load. A page that
  /// became resident meanwhile, or that a pull rewrote since [revisions] was
  /// taken (before the read), is left alone: this copy is the older one.
  Future<Map<String, PageData>> _mergeLoadedPages(
      CanvasState st, Map<String, PageData> loaded, int gen,
      Map<String, int> revisions) async {
    final id = st.metadata.id;
    final store = _core.storeId;
    if (store == null) return const {};
    final docFns = st.document.pages.map((e) => e.fileName).toSet();
    final merged = <String, PageData>{};
    for (final e in loaded.entries) {
      if (st.pages.containsKey(e.key) || !docFns.contains(e.key)) continue;
      merged[e.key] = e.value;
    }
    if (merged.isEmpty) return const {};
    final fileService = _core.ref.read(fileServiceProvider);
    final newAssets = <String, Uint8List>{};
    for (final key in _assetsShownBy(merged.values)) {
      if (st.assetBytes.containsKey(key)) continue;
      final bytes = await fileService.readStoreAsset(store, key);
      if (bytes != null) newAssets[key] = bytes;
    }
    if (_core.isDisposed || _core.state == null) return const {};
    if (_core.state!.metadata.id != id || _core.openGeneration != gen) return const {};
    final st2 = _core.state!;
    merged.removeWhere((fn, _) =>
        st2.pages.containsKey(fn) || _storeRevision[fn] != revisions[fn]);
    if (merged.isEmpty) return const {};
    for (final k in newAssets.keys) {
      _save.storedAssets.add(k);
    }
    _core.state = st2.copyWith(
      pages: {...st2.pages, ...merged},
      assetBytes: newAssets.isEmpty
          ? st2.assetBytes
          : {...st2.assetBytes, ...newAssets},
    );
    for (final e in merged.entries) {
      _sync.lastSyncedPages[e.key] = e.value;
      _save.storedPages[e.key] = e.value;
      onDisk.remove(e.key);
      _dropFindStub(e.key);
      _diskThumbs?.forget(e.key);
      _residency.loaded(e.key, pagePointCount(e.value));
    }
    // Their pictures: without this they stayed placeholders until the next
    // page turn decoded the window.
    _assets.ensureForCurrentWindow();
    return merged;
  }

  /// Page residency (README): a pull brought a page this device does not
  /// keep in memory (evicted, or new outside the window). The received
  /// PageData — stroke chunks already folded by the download — is written
  /// straight to the store, never into memory. Durability comes first: the
  /// baselines, [onDisk] and the caches update only AFTER the store
  /// write landed, so compaction / corrupt heal never upload a store copy
  /// that does not match [SyncSession.lastPageEtags]. Returns false when
  /// the write did not land; the pull then keeps the old ETag and retries.
  Future<bool> storePulled(String fileName, PageData page) async {
    final st = _core.state;
    if (st == null || _core.isDisposed) return false;
    final id = st.metadata.id;
    if (debugStoreWriteFailures.contains(fileName)) {
      throw StateError('debug: store write for $fileName failed');
    }
    final encoded =
        await _encoder.encode({fileName: page}, evictMissing: false);
    final bytes = encoded[fileName];
    if (bytes == null) return false;
    final fileService = _core.ref.read(fileServiceProvider);
    // Page-file-only write: metadataJson/documentJson stay null, so the
    // store document.json is not touched here (the merge persists it).
    await fileService.saveNotebookIncremental(id, changedPages: {fileName: bytes});
    _storeRevision[fileName] = (_storeRevision[fileName] ?? 0) + 1;
    if (_core.isDisposed || _core.state == null || _core.state!.metadata.id != id) return false;
    // The page may have become resident while it downloaded (the user went
    // to it, the tick loaded the old store copy). Clean: show the remote
    // version. Edited meanwhile: keep the user's copy and report failure,
    // so the ETag stays old and the next pull 3-way merges it; recording the
    // new ETag here would let the next save overwrite the remote edit.
    final resident = _core.state!.pages[fileName];
    if (resident != null) {
      final base = _sync.lastSyncedPages[fileName];
      if (base == null || !identical(resident, base) && resident != base) {
        return false;
      }
      _core.state = _core.state!.copyWith(pages: {..._core.state!.pages, fileName: page});
      _residency.loaded(fileName, pagePointCount(page));
    }
    // Both baselines: the tick evicts only when both match, and the dirty
    // pin fires when either differs — same pair [_mergeLoadedPages] sets.
    _sync.lastSyncedPages[fileName] = page;
    _save.storedPages[fileName] = page;
    if (resident == null) onDisk.add(fileName);
    if (!_core.state!.document.pages.any((e) => e.fileName == fileName)) {
      unlisted.add(fileName);
    }
    // Stub + asset refs of the NEW version: an asset only the new version
    // references must never look orphaned to the prune.
    _dropFindStub(fileName);
    _cacheFindStub(fileName, page);
    _diskThumbs?.forget(fileName);
    return true;
  }

  /// Page residency (README): the server deleted a page kept on disk.
  /// Store copy and the three caches go; the merge prunes the document
  /// entry like the resident path. Best effort on the store write: the
  /// caches always clear, a leftover file is retried by the next pull
  /// (the ETag of a deleted page is gone, so it never comes back).
  Future<void> removePulled(String fileName) async {
    final st = _core.state;
    if (st == null || _core.isDisposed) return;
    final id = st.metadata.id;
    final fileService = _core.ref.read(fileServiceProvider);
    try {
      await fileService.saveNotebookIncremental(id, deletedPages: [fileName]);
    } catch (e) {
      print('[Canvas] Pulled delete: store removal failed for $fileName: $e');
      unawaited(CrashLogger.append('[Pull] store delete failed: $e'));
    }
    if (_core.state?.metadata.id == id) {
      _save.storedPages.remove(fileName);
      // Loaded meanwhile: the merge compares it with its baseline to tell
      // whether the user wrote on it.
      if (!_core.state!.pages.containsKey(fileName)) {
        _sync.lastSyncedPages.remove(fileName);
      }
    }
    _storeRevision[fileName] = (_storeRevision[fileName] ?? 0) + 1;
    onDisk.remove(fileName);
    unlisted.remove(fileName);
    _dropFindStub(fileName);
    _diskThumbs?.forget(fileName);
  }

  /// What every page file of the mirrored notebook looked like when last read
  /// ([refreshMirror] reads only the ones that changed since).
  Map<String, String> _mirrorStamps = const {};

  /// [stamps] were taken before the pages of the mirror were read.
  void mirrorOpened(Map<String, String> stamps) => _mirrorStamps = stamps;

  /// A read-only mirror catches up with its folder, which another window
  /// writes: page list, names, and the pages whose file changed. The view and
  /// every other page stay as they are. False when this mirror was not opened
  /// from a folder.
  Future<bool> refreshMirror() => _mirrorQueue =
      _mirrorQueue.catchError((Object _) => false).then((_) => _refreshMirror());

  /// One at a time: a slow one must not land an older list over a newer one.
  Future<bool> _mirrorQueue = Future.value(true);

  Future<bool> _refreshMirror() async {
    final start = _core.state;
    final store = _core.storeId;
    final sync = _core.ref.read(syncServiceProvider);
    if (_core.isDisposed || start == null || store == null || sync == null) {
      return false;
    }
    final gen = _core.openGeneration;
    final files = _core.ref.read(fileServiceProvider);
    final dir = files.notebookStoreDir(store);
    // Before reading anything: a write that lands meanwhile counts as changed
    // the next time.
    final stamps = await sync.storePageStamps(dir);
    final idx = await sync.loadLooseStoreIndex(dir);
    // Unreadable just now: what is shown stays until the next save.
    if (idx == null) return true;
    bool stale() =>
        _core.isDisposed || _core.state == null || _core.openGeneration != gen;
    if (stale()) return true;
    final changed = {
      for (final fn in {...stamps.keys, ..._mirrorStamps.keys})
        if (stamps[fn] != _mirrorStamps[fn]) fn,
    };
    _mirrorStamps = stamps;
    for (final fn in changed) {
      // A load that started before this holds the old copy.
      _storeRevision[fn] = (_storeRevision[fn] ?? 0) + 1;
      _dropFindStub(fn);
      _diskThumbs?.forget(fn);
    }
    final order = [for (final e in idx.document.pages) e.fileName];
    final listed = order.toSet();
    final fresh = await loadFromStore(store, [
      for (final fn in changed)
        if (listed.contains(fn) && _core.state!.pages.containsKey(fn)) fn,
    ]);
    final freshAssets = <String, Uint8List>{};
    for (final key in _assetsShownBy(fresh.values)) {
      final bytes = await files.readStoreAsset(store, key);
      if (bytes != null) freshAssets[key] = bytes;
    }
    if (stale()) return true;
    final s = _core.state!;
    // A cropped picture keeps its key.
    freshAssets.removeWhere((key, bytes) {
      final had = s.assetBytes[key];
      return had != null && AssetCache.bytesEqual(had, bytes);
    });
    final pages = {
      for (final e in s.pages.entries)
        if (listed.contains(e.key)) e.key: fresh[e.key] ?? e.value,
    };
    for (final fn in changed) {
      // Unreadable just now: again at the next save.
      if (pages.containsKey(fn) && !fresh.containsKey(fn)) {
        _mirrorStamps = Map.of(_mirrorStamps)..remove(fn);
      }
    }
    for (final fn in s.pages.keys) {
      if (pages.containsKey(fn)) continue;
      _sync.lastSyncedPages.remove(fn);
      _save.storedPages.remove(fn);
      _residency.dropped(fn);
    }
    for (final e in fresh.entries) {
      if (!pages.containsKey(e.key)) continue;
      _sync.lastSyncedPages[e.key] = e.value;
      _save.storedPages[e.key] = e.value;
      _residency.loaded(e.key, pagePointCount(e.value));
    }
    onDisk
      ..clear()
      ..addAll(idx.pageFiles.difference(pages.keys.toSet()));
    // The same page as before, wherever it is now.
    final was = s.document.pages.isEmpty
        ? -1
        : order.indexOf(s.currentPageFileName);
    final at = was >= 0
        ? was
        : max(0, min(s.currentPageIndex, order.length - 1));
    final inChapter = s.activeChapterId != null && order.isNotEmpty;
    final chapter =
        inChapter ? idx.document.pages[at].chapterId : null;
    _core.state = s.copyWith(
      metadata: idx.metadata.copyWith(id: s.metadata.id),
      document: idx.document.copyWith(notebookId: s.metadata.id),
      pages: pages,
      currentPageIndex: at,
      activeChapterId: chapter,
      clearActiveChapter: inChapter && chapter == null,
      assetBytes: freshAssets.isEmpty
          ? s.assetBytes
          : {...s.assetBytes, ...freshAssets},
    );
    for (final e in freshAssets.entries) {
      if (s.imageCache.containsKey(e.key)) {
        unawaited(_assets.decodeAndCache(e.key, e.value));
      }
    }
    _assets.ensureForCurrentWindow();
    return true;
  }

  /// Schedules one residency tick, coalescing many state writes in one frame.
  void scheduleTick() {
    if (_tickScheduled || !enabled) return;
    _tickScheduled = true;
    scheduleMicrotask(() {
      _tickScheduled = false;
      unawaited(tick());
    });
  }

  /// One residency tick (README: page residency): order + view, pins, load
  /// the window from disk, drop what left it. Bails out when the notifier is
  /// disposed, the state is null, or the notebook / open generation changed
  /// while it waited on the store.
  Future<void> tick() async {
    if (!enabled) return;
    final gen = _core.openGeneration;
    final start = _core.state;
    final store = _core.storeId;
    // No folder to read a page back from: nothing may leave memory.
    if (_core.isDisposed || start == null || store == null) return;
    final id = start.metadata.id;
    // 1. Order and view.
    if (!identical(start.document, _residencyOrderDoc)) {
      _residency.setOrder(start.document.pages.map((e) => e.fileName).toList());
      _residencyOrderDoc = start.document;
    }
    _residency.view(start.currentPageIndex);
    _updateResidencyPins(start);

    // 2. Load: the window pages that are still on disk.
    final want = _residency.toLoad().where(onDisk.contains).toList();
    if (want.isNotEmpty) {
      final revisions = Map.of(_storeRevision);
      final loaded = await loadFromStore(store, want);
      if (_core.isDisposed || _core.state == null) return;
      if (_core.state!.metadata.id != id || _core.openGeneration != gen) return;
      await _mergeLoadedPages(_core.state!, loaded, gen, revisions);
    }

    // 3. Drop: resident pages that left the window, are not pinned and match
    // both dirty-detection baselines (nothing to push or write).
    final s = _core.state;
    if (_core.isDisposed || s == null) return;
    if (s.metadata.id != id || _core.openGeneration != gen) return;
    final toRemove = <String>[];
    for (final fn in _residency.toDrop()) {
      final page = s.pages[fn];
      if (page == null || _residency.isPinned(fn)) continue;
      if (!identical(page, _sync.lastSyncedPages[fn]) ||
          !identical(page, _save.storedPages[fn])) {
        continue;
      }
      toRemove.add(fn);
    }
    if (toRemove.isEmpty) return;
    final pages = Map.of(s.pages);
    for (final fn in toRemove) {
      pages.remove(fn);
    }
    _core.state = s.copyWith(pages: pages);
    for (final fn in toRemove) {
      // The stub is cheap right here (the page is still in memory), so the
      // find cache stays complete without a disk read later.
      _cacheFindStub(fn, s.pages[fn]!);
      _sync.lastSyncedPages.remove(fn);
      _save.storedPages.remove(fn);
      onDisk.add(fn);
      // The disk thumbnail must not keep showing a copy older than the
      // memory copy just evicted; the next tile build requests it again.
      _diskThumbs?.forget(fn);
      _residency.dropped(fn);
    }
  }

  /// Pins recomputed every tick for RESIDENT pages only: 'dirty' (not yet
  /// saved or pushed), 'undo' (an undo/redo step touches it) and 'conflict'
  /// (a pending conflict names it).
  void _updateResidencyPins(CanvasState s) {
    final undo = <String>{
      for (final e in s.undoStack) e.pageFileName,
      for (final e in s.redoStack) e.pageFileName,
    };
    final conflicts = <String>{
      for (final c in s.pendingConflicts) c.fileName,
      if (s.pendingRemoteChanges != null)
        for (final c in s.pendingRemoteChanges!.changedPages) c.fileName,
    };
    for (final fn in _residency.resident.toList()) {
      final page = s.pages[fn];
      final dirty = page != null &&
          (!identical(page, _sync.lastSyncedPages[fn]) ||
              !identical(page, _save.storedPages[fn]));
      if (dirty) {
        _residency.pin(fn, 'dirty');
      } else {
        _residency.unpin(fn, 'dirty');
      }
      if (undo.contains(fn)) {
        _residency.pin(fn, 'undo');
      } else {
        _residency.unpin(fn, 'undo');
      }
      if (conflicts.contains(fn)) {
        _residency.pin(fn, 'conflict');
      } else {
        _residency.unpin(fn, 'conflict');
      }
    }
  }

  /// Page residency: persisted dirty page keys that live on disk are loaded
  /// back into memory BEFORE [_restoreUnpushed] builds its baseline, so a
  /// page edited offline behaves exactly as it does when it stayed in memory.
  Future<Map<String, PageData>> loadUnpushed(String notebookId,
      Map<String, PageData> pages, Set<String> onDisk) async {
    final Set<String> keys;
    try {
      keys = await _core.ref.read(fileServiceProvider).dirtyPagesOf(notebookId);
    } catch (_) {
      return pages;
    }
    final want = keys
        .where((k) => !k.startsWith('asset:') && onDisk.contains(k))
        .toList();
    if (want.isEmpty) return pages;
    final loaded = await loadFromStore(notebookId, want);
    if (_core.isDisposed || _core.state == null || _core.state!.metadata.id != notebookId) {
      return pages;
    }
    final merged = <String, PageData>{};
    for (final e in loaded.entries) {
      if (!_core.state!.pages.containsKey(e.key)) merged[e.key] = e.value;
    }
    if (merged.isEmpty) return pages;
    final s = _core.state!;
    _core.state = s.copyWith(pages: {...s.pages, ...merged});
    for (final e in merged.entries) {
      _sync.lastSyncedPages[e.key] = e.value;
      _save.storedPages[e.key] = e.value;
      onDisk.remove(e.key);
      _dropFindStub(e.key);
      _diskThumbs?.forget(e.key);
      _residency.loaded(e.key, pagePointCount(e.value));
    }
    return {...pages, ...merged};
  }

  /// Test hook for page residency: [fileName] leaves memory but stays on
  /// disk. The dirty-detection baselines forget it too, so later saves look
  /// like a real eviction. Never marks the notebook dirty.
  void debugEvict(String fileName) {
    final s = _core.state;
    if (s == null || !s.pages.containsKey(fileName)) return;
    _cacheFindStub(fileName, s.pages[fileName]!);
    _diskThumbs?.forget(fileName);
    onDisk.add(fileName);
    final pages = Map<String, PageData>.from(s.pages)..remove(fileName);
    _core.state = s.copyWith(pages: pages);
    _sync.lastSyncedPages.remove(fileName);
    _save.storedPages.remove(fileName);
  }
}
