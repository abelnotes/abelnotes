import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:abelnotes/core/providers/canvas/asset_cache.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/store_open.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/features/canvas/presentation/canvas_screen.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/ui/primitives/hw_progress.dart';

/// Notebook shown read-only beside the editor, by id. Reset when the editor
/// route goes away (nothing watches it any more).
final referenceNotebookProvider =
    StateProvider.autoDispose<String?>((ref) => null);

/// Share of the editor area the side notebook takes, kept while the app runs.
final _referenceFractionProvider = StateProvider<double>((ref) => 0.4);

/// Side notebook on the left (or on top when stacked), saved across runs.
final referencePaneFirstProvider =
    StateNotifierProvider<ReferencePaneFirst, bool>((ref) => ReferencePaneFirst());

class ReferencePaneFirst extends StateNotifier<bool> {
  static const _key = 'reference_pane_first';

  ReferencePaneFirst() : super(false) {
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) state = prefs.getBool(_key) ?? state;
    });
  }

  Future<void> swap() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, state);
  }
}

class _NotAvailable implements Exception {
  @override
  String toString() => 'notebook not on this device and app offline';
}

/// What the side pane shows: the page list up front (metadata + document),
/// page data and images loaded on demand for the pages near the visible ones.
class ReferenceSource {
  ReferenceSource({
    required this.metadata,
    required this.document,
    required Future<PageData?> Function(String fileName) loadPage,
    required Future<Uint8List?> Function(String key) loadAsset,
  })  : _loadPage = loadPage,
        _loadAsset = loadAsset;

  final NotebookMetadata metadata;
  final DocumentStructure document;
  final Future<PageData?> Function(String fileName) _loadPage;
  final Future<Uint8List?> Function(String key) _loadAsset;

  static const _pageCap = 12;
  static const _assetCap = 24;

  // LinkedHashMap: order is the LRU order, a touched entry moves to the end,
  // eviction takes from the front.
  final Map<String, PageData> _pages = {};
  final Map<String, Uint8List> _assets = {};

  /// The page [fileName]: from the cache or loaded once from the store.
  Future<PageData?> page(String fileName) async {
    final hit = _pages.remove(fileName);
    if (hit != null) {
      _pages[fileName] = hit;
      return hit;
    }
    final pg = await _loadPage(fileName);
    if (pg != null) _keep(_pages, fileName, pg, _pageCap);
    return pg;
  }

  /// The bytes of asset [key]: from the cache or read once.
  Future<Uint8List?> asset(String key) async {
    final hit = _assets.remove(key);
    if (hit != null) {
      _assets[key] = hit;
      return hit;
    }
    final b = await _loadAsset(key);
    if (b != null) _keep(_assets, key, b, _assetCap);
    return b;
  }

  /// Synchronous peek: the cached page of [fileName], null when not loaded.
  PageData? cachedPage(String fileName) => _pages[fileName];

  static void _keep<V>(Map<String, V> cache, String key, V value, int cap) {
    cache[key] = value;
    while (cache.length > cap) {
      cache.remove(cache.keys.first);
    }
  }
}

/// The side notebook as a [ReferenceSource]: a loose store contributes its
/// index (the page list with sizes) with nothing decoded, pages and images
/// load on demand; a legacy package or an unreadable store falls back to the
/// whole-notebook read.
Future<ReferenceSource> openReferenceSource(
    FileService files, SyncService? sync, String id) async {
  if (sync == null) throw _NotAvailable();
  if (await files.hasLooseStore(id)) {
    final dir = files.notebookStoreDir(id);
    final idx = await sync.loadLooseStoreIndex(dir);
    if (idx != null) {
      return ReferenceSource(
        metadata: idx.metadata,
        document: idx.document,
        loadPage: (fn) async =>
            (await sync.loadStorePages(dir, [fn])).pages[fn],
        loadAsset: (k) => files.readStoreAsset(id, k),
      );
    }
  }
  final c = await readNotebookReadOnly(files, sync, id);
  return ReferenceSource(
    metadata: c.metadata,
    document: c.document,
    loadPage: (fn) async => c.pages[fn],
    loadAsset: (k) async => c.assets[k],
  );
}

/// Read-only copy of a notebook: from its folder on disk, the legacy file,
/// or straight from the server for one this device doesn't hold. Never
/// written back, never added to the library.
final _referenceContentsProvider = FutureProvider.autoDispose
    .family<ReferenceSource, String>((ref, id) => openReferenceSource(
        ref.read(fileServiceProvider), ref.read(syncServiceProvider), id));

/// A notebook's contents, read without touching it: from its folder on disk,
/// the legacy package, or the server for one this device doesn't hold.
Future<LooseStoreContents> readNotebookReadOnly(
    FileService files, SyncService? sync, String id) async {
  if (sync == null) throw _NotAvailable();
  if (await files.hasLooseStore(id)) {
    final c = await sync.loadLooseStoreFromDisk(files.notebookStoreDir(id));
    if (c != null) return c;
  }
  final bytes = await files.readNotebookFile(id);
  if (bytes != null) return sync.parsePackage(bytes);
  if (sync.isOffline) throw _NotAvailable();
  final r = await sync.downloadWhileReachable(id);
  return (
    metadata: r.metadata,
    document: r.document,
    pages: r.pages,
    assets: r.assets,
    symbolLibraries: r.symbolLibraries,
  );
}

/// Shows [id], which another window writes, read-only under the id [as] with
/// [page] in view. Its pages are read from its folder as they are needed; one
/// without a folder yet is read whole.
Future<void> showMirror(CanvasNotifier canvas, FileService files,
    SyncService? sync, String id,
    {required String as, required int page, String? chapter}) async {
  if (sync == null ||
      !CanvasNotifier.pageResidency ||
      !await files.hasLooseStore(id) ||
      !await openStoreWindowed(canvas, sync, files, id,
          remotePath: '',
          savedChapter: chapter,
          savedPage: page,
          mirrorAs: as)) {
    final c = await readNotebookReadOnly(files, sync, id);
    await canvas.openNotebook(
      metadata: c.metadata.copyWith(id: as),
      document: c.document.copyWith(notebookId: as),
      pages: c.pages,
      remotePath: '',
      assets: c.assets,
      symbolLibraries:
          c.symbolLibraries.map((j) => SymbolLibrary.fromJson(j)).toList(),
      preview: true,
    );
  }
  final CanvasCore core = canvas;
  final pages = core.state?.document.pages ?? const <PageEntry>[];
  if (pages.isEmpty) return;
  await canvas.goToPage(page.clamp(0, pages.length - 1));
}

/// The editor, plus the side notebook when one is open: beside it on wide
/// screens, below it on narrow ones, or before it when swapped.
class EditorWithReference extends ConsumerStatefulWidget {
  const EditorWithReference({super.key});

  @override
  ConsumerState<EditorWithReference> createState() =>
      _EditorWithReferenceState();
}

class _EditorWithReferenceState extends ConsumerState<EditorWithReference> {
  // Keeps the editor's state when the layout around it changes: rebuilding
  // it would close the notebook.
  final _editorKey = GlobalKey();

  static const _divider = 8.0;

  @override
  Widget build(BuildContext context) {
    final refId = ref.watch(referenceNotebookProvider);
    final editor = KeyedSubtree(key: _editorKey, child: const CanvasScreen());
    if (refId == null) return editor;
    final p = HwThemeScope.of(context);
    final fraction = ref.watch(_referenceFractionProvider);
    final first = ref.watch(referencePaneFirstProvider);
    return LayoutBuilder(builder: (context, c) {
      final mq = MediaQuery.of(context);
      final wide = c.maxWidth >= 720 && c.maxWidth >= c.maxHeight * 0.9;
      final total = wide ? c.maxWidth : c.maxHeight;
      final minEditor = wide ? 360.0 : 280.0;
      final paneSize = (total * fraction)
          .clamp(math.min(220.0, total / 3), math.max(220.0, total - minEditor))
          .toDouble();
      final editorSize = total - paneSize - _divider;
      final editorBox = MediaQuery(
        data: mq
            // The editor keeps only the insets on its own sides.
            .removePadding(
              removeLeft: first && wide,
              removeRight: !first && wide,
              removeTop: first && !wide,
              removeBottom: !first && !wide,
            )
            .copyWith(
              size: wide
                  ? Size(editorSize, mq.size.height)
                  : Size(mq.size.width, editorSize),
            ),
        child: editor,
      );
      final handle = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: wide
            ? (d) => _resize((first ? 1 : -1) * d.delta.dx / total, total)
            : null,
        onVerticalDragUpdate: wide
            ? null
            : (d) => _resize((first ? 1 : -1) * d.delta.dy / total, total),
        child: MouseRegion(
          cursor: wide
              ? SystemMouseCursors.resizeColumn
              : SystemMouseCursors.resizeRow,
          child: Container(
            color: p.paper2,
            alignment: Alignment.center,
            child: Container(
              width: wide ? 3 : 36,
              height: wide ? 36 : 3,
              decoration: BoxDecoration(
                color: p.ink3,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      );
      final pane = SafeArea(
        left: !wide || first,
        right: !wide || !first,
        top: wide || first,
        bottom: wide || !first,
        child: ReferencePane(notebookId: refId, wide: wide),
      );
      final editorPart = SizedBox(
        width: wide ? editorSize : null,
        height: wide ? null : editorSize,
        child: editorBox,
      );
      final handlePart = SizedBox(
        width: wide ? _divider : null,
        height: wide ? null : _divider,
        child: handle,
      );
      return Material(
        color: p.paper1,
        child: Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // The editor stays the first child either way: its GlobalKey
          // keeps it alive when the sides swap.
          textDirection: first ? TextDirection.rtl : TextDirection.ltr,
          verticalDirection:
              first ? VerticalDirection.up : VerticalDirection.down,
          children: [editorPart, handlePart, Expanded(child: pane)],
        ),
      );
    });
  }

  void _resize(double delta, double total) {
    final n = ref.read(_referenceFractionProvider.notifier);
    n.state = (n.state + delta).clamp(0.2, 0.7);
  }
}

/// Pages of a notebook, read-only, fitted to the pane width.
class ReferencePane extends ConsumerStatefulWidget {
  final String notebookId;
  final bool wide;
  const ReferencePane({super.key, required this.notebookId, this.wide = true});

  @override
  ConsumerState<ReferencePane> createState() => _ReferencePaneState();
}

class _ReferencePaneState extends ConsumerState<ReferencePane> {
  final _scroll = ScrollController();
  final _hscroll = ScrollController();
  final _viewportKey = GlobalKey();
  double? _pendingY, _pendingX;
  final _images = _ImageCache();
  final _current = ValueNotifier<int>(0);
  double _zoom = 1;
  final Map<int, Offset> _pointers = {};
  double? _pinchStart;
  double _pinchZoom = 1;
  List<double> _pageTops = const [];

  static const _gap = 12.0;
  static const _pad = 12.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_trackPage);
  }

  @override
  void didUpdateWidget(ReferencePane old) {
    super.didUpdateWidget(old);
    if (old.notebookId != widget.notebookId) {
      _images.clear();
      _current.value = 0;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _hscroll.dispose();
    _images.clear();
    _current.dispose();
    super.dispose();
  }

  void _trackPage() {
    final y = _scroll.offset + 1;
    var i = 0;
    while (i + 1 < _pageTops.length && _pageTops[i + 1] <= y) {
      i++;
    }
    _current.value = i;
  }

  /// Zooms around [focal] (global position; default the pane centre), so
  /// what is under the fingers stays there.
  void _setZoom(double z, {Offset? focal}) {
    final next = z.clamp(1.0, 4.0);
    if (next == _zoom) return;
    final ratio = next / _zoom;
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final local = box == null
        ? Offset.zero
        : (focal == null
            ? box.size.center(Offset.zero)
            : box.globalToLocal(focal));
    // Several pointer moves land between two frames: build on the offset
    // still waiting to be applied, not the stale one.
    final y = _pendingY ?? (_scroll.hasClients ? _scroll.offset : 0.0);
    final x = _pendingX ?? (_hscroll.hasClients ? _hscroll.offset : 0.0);
    final firstInFrame = _pendingY == null;
    _pendingY = (y + local.dy) * ratio - local.dy;
    _pendingX = (x + local.dx) * ratio - local.dx;
    setState(() => _zoom = next);
    if (!firstInFrame) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ty = _pendingY ?? 0, tx = _pendingX ?? 0;
      _pendingY = _pendingX = null;
      if (_scroll.hasClients) {
        _scroll.jumpTo(ty.clamp(0.0, _scroll.position.maxScrollExtent).toDouble());
      }
      if (_hscroll.hasClients) {
        _hscroll.jumpTo(tx.clamp(0.0, _hscroll.position.maxScrollExtent).toDouble());
      }
    });
  }

  // Two fingers anywhere on the pane zoom it; one scrolls as usual.
  void _pointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _pinchStart = _spread();
      _pinchZoom = _zoom;
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    final start = _pinchStart;
    if (_pointers.length == 2 && start != null && start > 0) {
      final pts = _pointers.values.toList();
      _setZoom(_pinchZoom * _spread() / start,
          focal: (pts[0] + pts[1]) / 2);
    }
  }

  void _pointerUp(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2) _pinchStart = null;
  }

  double _spread() {
    final pts = _pointers.values.toList();
    return (pts[0] - pts[1]).distance;
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final contents =
        ref.watch(_referenceContentsProvider(widget.notebookId));
    final title = contents.valueOrNull?.metadata.title ??
        _titleFromLibrary(ref, widget.notebookId);
    final pages = contents.valueOrNull?.document.pages ?? const <PageEntry>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 44,
          padding: const EdgeInsets.only(left: 14, right: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.paper3)),
          ),
          child: Row(children: [
            HwIcon('book', size: 16, color: p.ink2),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HwType.callout
                      .copyWith(color: p.ink0, fontWeight: FontWeight.w600)),
            ),
            if (pages.isNotEmpty)
              ValueListenableBuilder<int>(
                valueListenable: _current,
                builder: (_, i, __) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('${i + 1} / ${pages.length}',
                      style: HwType.footnote.copyWith(color: p.ink2)),
                ),
              ),
            _HeaderButton(
              icon: 'minus',
              tooltip: l10n.refZoomOut,
              onTap: _zoom > 1 ? () => _setZoom(_zoom / 1.25) : null,
            ),
            _HeaderButton(
              icon: 'plus',
              tooltip: l10n.refZoomIn,
              onTap: _zoom < 4 ? () => _setZoom(_zoom * 1.25) : null,
            ),
            RotatedBox(
              quarterTurns: widget.wide ? 0 : 1,
              child: _HeaderButton(
                icon: 'flip',
                tooltip: l10n.refSwapSides,
                onTap: () => ref.read(referencePaneFirstProvider.notifier).swap(),
              ),
            ),
            _HeaderButton(
              icon: 'x',
              tooltip: l10n.csClose,
              onTap: () =>
                  ref.read(referenceNotebookProvider.notifier).state = null,
            ),
          ]),
        ),
        Expanded(
          child: contents.when(
            loading: () => const Center(
                child: SizedBox(
                    width: 22,
                    height: 22,
                    child: HwSpinner(strokeWidth: 2))),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.refLoadFailed,
                    textAlign: TextAlign.center,
                    style: HwType.callout.copyWith(color: p.ink2)),
              ),
            ),
            data: (c) => _pagesView(c, pages, p),
          ),
        ),
      ],
    );
  }

  Widget _pagesView(ReferenceSource source, List<PageEntry> pages,
      HwPalette p) {
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth * _zoom;
      final pageWidth = math.max(1.0, width - 2 * _pad);
      final tops = <double>[];
      var y = _pad;
      for (final page in pages) {
        tops.add(y);
        y += pageWidth * page.height / page.width + _gap;
      }
      _pageTops = tops;
      final list = ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.all(_pad),
        itemCount: pages.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: _gap),
          child: _LazyReferencePage(
            source: source,
            entry: pages[i],
            images: _images,
            paperEdge: p.paper3,
          ),
        ),
      );
      final body = _zoom == 1
          ? list
          : SingleChildScrollView(
              controller: _hscroll,
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: width, child: list),
            );
      return Listener(
        key: _viewportKey,
        onPointerDown: _pointerDown,
        onPointerMove: _pointerMove,
        onPointerUp: _pointerUp,
        onPointerCancel: _pointerUp,
        child: body,
      );
    });
  }

  static String _titleFromLibrary(WidgetRef ref, String id) {
    final list = ref.read(notebookListProvider).valueOrNull ?? const [];
    for (final e in list) {
      if (e.metadata.id == id) return e.metadata.title;
    }
    return '';
  }
}

class _HeaderButton extends StatelessWidget {
  final String icon;
  final String tooltip;
  final VoidCallback? onTap;
  const _HeaderButton(
      {required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: HwIcon(icon, size: 18, color: onTap == null ? p.ink3 : p.ink1),
    );
  }
}

/// One page of the side notebook, loaded on demand: an empty box of the
/// document entry's aspect ratio until the page and its pictures are in
/// memory, then the painted [_ReferencePage].
class _LazyReferencePage extends StatefulWidget {
  final ReferenceSource source;
  final PageEntry entry;
  final _ImageCache images;
  final Color paperEdge;
  const _LazyReferencePage({
    required this.source,
    required this.entry,
    required this.images,
    required this.paperEdge,
  });

  @override
  State<_LazyReferencePage> createState() => _LazyReferencePageState();
}

class _LazyReferencePageState extends State<_LazyReferencePage> {
  PageData? _page;
  Map<String, Uint8List> _assets = const {};
  // Bumped on every load: a result of a stale one (entry swapped mid-load)
  // is dropped instead of painted.
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_LazyReferencePage old) {
    super.didUpdateWidget(old);
    if (!identical(old.source, widget.source) ||
        old.entry.fileName != widget.entry.fileName) {
      // The list recycles states: a new entry shows the box while it loads.
      _page = null;
      _assets = const {};
      _load();
    }
  }

  Future<void> _load() async {
    final id = ++_loadId;
    final fn = widget.entry.fileName;
    // Already in the LRU: no store round trip, draws at once.
    final page = widget.source.cachedPage(fn) ?? await widget.source.page(fn);
    final assets = <String, Uint8List>{};
    if (page != null) {
      for (final k in _imageKeys(page)) {
        final b = await widget.source.asset(k);
        if (b != null) assets[k] = b;
      }
    }
    if (!mounted || id != _loadId) return;
    setState(() {
      _page = page;
      _assets = assets;
    });
  }

  /// The picture keys the page shows, as [_ReferencePageState._decode]
  /// collects them.
  static Set<String> _imageKeys(PageData page) {
    final refs = <String>{};
    for (final el in page.layers.content) {
      el.mapOrNull(image: (img) {
        if (img.data.assetPath.isNotEmpty) refs.add(img.data.assetPath);
      });
    }
    return refs;
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    if (page == null) {
      return AspectRatio(
        aspectRatio: widget.entry.width > 0 && widget.entry.height > 0
            ? widget.entry.width / widget.entry.height
            : 1 / math.sqrt2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: HwThemeScope.of(context).paper1,
            border: Border.all(color: widget.paperEdge),
          ),
        ),
      );
    }
    return _ReferencePage(
      page: page,
      assets: _assets,
      images: widget.images,
      paperEdge: widget.paperEdge,
    );
  }
}

/// One page, painted by the editor's engine, with its pictures decoded on
/// first show.
class _ReferencePage extends StatefulWidget {
  final PageData page;
  final Map<String, Uint8List> assets;
  final _ImageCache images;
  final Color paperEdge;
  const _ReferencePage({
    required this.page,
    required this.assets,
    required this.images,
    required this.paperEdge,
  });

  @override
  State<_ReferencePage> createState() => _ReferencePageState();
}

class _ReferencePageState extends State<_ReferencePage> {
  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(_ReferencePage old) {
    super.didUpdateWidget(old);
    if (!identical(old.page, widget.page)) _decode();
  }

  void _decode() {
    final refs = <String>{};
    for (final el in widget.page.layers.content) {
      el.mapOrNull(image: (img) {
        if (img.data.assetPath.isNotEmpty) refs.add(img.data.assetPath);
      });
    }
    if (refs.isEmpty) return;
    widget.images.ensure(refs, widget.assets).then((changed) {
      if (changed && mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    return AspectRatio(
      aspectRatio: page.width / page.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(page.layers.background.color),
          border: Border.all(color: widget.paperEdge),
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: CanvasRenderEngine(
              pageData: page,
              // A copy: the painter repaints only when the image set differs
              // from its previous one, which the same mutated map never does.
              imageCache: Map.of(widget.images.map),
              devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// Decoded pictures of the side notebook, newest kept: a PDF of hundreds of
/// page images would otherwise stay in memory as the user scrolls.
class _ImageCache {
  static const _cap = 24;
  final Map<String, ui.Image> map = {};
  final Map<String, Future<void>> _pending = {};
  final List<String> _order = [];

  /// Decodes what is missing; true when anything new became available.
  Future<bool> ensure(Set<String> refs, Map<String, Uint8List> assets) async {
    var changed = false;
    for (final r in refs) {
      _order
        ..remove(r)
        ..add(r);
      if (map.containsKey(r)) continue;
      final bytes = assets[r];
      if (bytes == null) continue;
      final job = _pending[r] ??= () async {
        try {
          map[r] = await AssetCache.decodeImageBytes(bytes,
              maxSide: kIsWeb ? AssetCache.kWebImageMaxSide : null);
        } catch (_) {/* shown as a missing picture */}
      }();
      await job;
      _pending.remove(r);
      changed = true;
    }
    while (_order.length > _cap) {
      final old = _order.removeAt(0);
      if (refs.contains(old)) break;
      map.remove(old)?.dispose();
    }
    return changed;
  }

  void clear() {
    for (final img in map.values) {
      img.dispose();
    }
    map.clear();
    _order.clear();
  }
}

/// Lists the other notebooks; picking one opens it beside the editor.
Future<void> showReferencePicker(
    BuildContext context, WidgetRef ref, String currentId) {
  final l10n = AppLocalizations.of(context);
  final p = HwThemeScope.of(context);
  final entries = [
    for (final e in ref.read(notebookListProvider).valueOrNull ?? const [])
      if (e.metadata.id != currentId) e,
  ]..sort((a, b) => b.metadata.modifiedAt.compareTo(a.metadata.modifiedAt));
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.paper0,
    shape: hwEinkShape(context, const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    )),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(l10n.refPickTitle,
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Text(l10n.refNoOthers,
                    style: HwType.callout.copyWith(color: p.ink2)),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return ListTile(
                      leading: Container(
                        width: 22,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Color(e.metadata.coverColor),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      title: Text(e.metadata.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: e.notOnDevice
                          ? HwIcon('cloud-download', size: 18, color: p.ink2)
                          : null,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        ref.read(referenceNotebookProvider.notifier).state =
                            e.metadata.id;
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
