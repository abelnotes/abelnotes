part of '../library_screen.dart';

// ─── Body ─────────────────────────────────────────────────────────
class _Body extends StatelessWidget {
  final ScrollController controller;
  /// Title, folder chips and notices: scroll with the content.
  final List<Widget> headerSlivers;
  final double hPad;
  final List<NotebookEntry> entries;
  final List<NotebookEntry> sketches;
  final bool gridView;
  final String searchQuery;
  final List<SearchHit> hits;
  final bool indexing;
  final Map<String, NotebookEntry> allNotebooks;
  final ValueChanged<SearchHit> onOpenHit;
  final Set<String> favoriteIds;
  final void Function(NotebookEntry entry, {Rect? origin}) onOpen;
  final VoidCallback onCreate;
  final ValueChanged<NotebookEntry> onLongPress;
  final ValueChanged<NotebookEntry> onToggleFavorite;

  /// Notebook a pending move comes from, tagged on its cover.
  final String? movingFromId;
  final int movingCount;
  final Widget? importInvite;

  const _Body({
    required this.controller,
    required this.headerSlivers,
    required this.hPad,
    required this.entries,
    required this.sketches,
    required this.gridView,
    required this.searchQuery,
    required this.hits,
    required this.indexing,
    required this.allNotebooks,
    required this.onOpenHit,
    required this.favoriteIds,
    required this.onOpen,
    required this.onCreate,
    required this.onLongPress,
    required this.onToggleFavorite,
    required this.movingFromId,
    required this.movingCount,
    this.importInvite,
  });

  @override
  Widget build(BuildContext context) {
    // Grid width from the box, not a SliverLayoutBuilder: sliver constraints
    // change on every scroll frame, which rebuilt every visible tile.
    return LayoutBuilder(
        builder: (context, box) =>
            _scrollView(context, box.maxWidth - 2 * hPad));
  }

  /// A search that matches no notebook title: only the matches inside notes
  /// are worth showing, not an empty shelf.
  bool get notebooksHidden =>
      searchQuery.length >= 2 &&
      entries.isEmpty &&
      sketches.isEmpty &&
      (hits.isNotEmpty || indexing);

  Widget _scrollView(BuildContext context, double gridWidth) {
    final p = HwThemeScope.of(context);
    return CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: _TopBar.height)),
        ...headerSlivers,
        SliverToBoxAdapter(
          child: RepaintBoundary(
            child: _SketchSection(
              hPad: hPad,
              sketches: sketches,
              onOpen: onOpen,
              onLongPress: onLongPress,
            ),
          ),
        ),
        if (!notebooksHidden)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  // Both groups yield on a narrow phone: the heading and its
                  // count together are wider than a 412dp row once text scales.
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                              AppLocalizations.of(context).libYourNotebooks,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HwType.title
                                  .copyWith(color: p.ink0, fontSize: 17)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (searchQuery.isNotEmpty &&
            entries.isEmpty &&
            sketches.isEmpty &&
            hits.isEmpty &&
            !indexing)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 16),
              child: Text(
                  searchQuery.length >= 2
                      ? AppLocalizations.of(context).srchNoMatch(searchQuery)
                      : AppLocalizations.of(context)
                          .qlSearchNoResults(searchQuery),
                  style: TextStyle(fontSize: 14, color: p.ink2)),
            ),
          ),
        if (notebooksHidden)
          const SliverToBoxAdapter(child: SizedBox.shrink())
        else if (gridView)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            sliver: _grid(context, gridWidth),
          )
        else
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: hPad - 8),
            sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (_, i) => _ListRow(
                entry: entries[i],
                favorite: favoriteIds.contains(entries[i].metadata.id),
                onTap: () => onOpen(entries[i]),
                onLongPress: () => onLongPress(entries[i]),
              ),
            ),
          ),
        if (importInvite != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 28, hPad, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: importInvite),
              ),
            ),
          ),
        if (searchQuery.length >= 2 && (hits.isNotEmpty || indexing))
          SliverToBoxAdapter(
            child: LibrarySearchResults(
              hits: hits,
              indexing: indexing,
              hPad: hPad - 8,
              topGap: notebooksHidden ? 4 : 28,
              notebooks: allNotebooks,
              onOpen: onOpenHit,
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: movingCount > 0 ? 190 : 80)),
      ],
    );
  }

  Widget _grid(BuildContext context, double width) {
    // Adapt cover-tile sizing to the available width so the
    // grid doesn't stay locked to tablet proportions on phones
    // or waste space on very wide desktops. mainExtent is
    // derived from maxExtent via the cover's aspect ratio plus
    // the text block below it, so the cover height always
    // tracks its actual width instead of the two drifting
    // apart on narrow screens (which read as the cover being
    // stretched tall and clipping into the row below).
    final double maxExtent;
    if (width < 480) {
      maxExtent = 160;
    } else if (width > 1100) {
      maxExtent = 280;
    } else {
      maxExtent = 232;
    }
    // The delegate shrinks cells below maxExtent to fill the row: size the
    // height on the real cell, or every row keeps an empty band below it.
    final spacing = width < 480 ? 16.0 : 28.0;
    final columns = (width / (maxExtent + spacing)).ceil().clamp(1, 1000);
    final cell = (width - spacing * (columns - 1)) / columns;
    final mainExtent =
        _CoverTile.coverWidthFor(cell) / _CoverTile.aspectRatio +
            _CoverTile.textBlockHeightFor(context);
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: maxExtent,
        mainAxisExtent: mainExtent,
        crossAxisSpacing: spacing,
        mainAxisSpacing: width < 480 ? 24 : 36,
      ),
      delegate: SliverChildBuilderDelegate(
        (ctx, i) {
          // The dashed tile is the empty state only; the header button
          // creates notebooks once there are some.
          if (entries.isEmpty) return _NewTile(onTap: onCreate);
          final e = entries[i];
          final tile = _CoverTile(
            entry: e,
            favorite: favoriteIds.contains(e.metadata.id),
            onTap: (r) => onOpen(e, origin: r),
            onLongPress: () => onLongPress(e),
            onToggleFavorite: () => onToggleFavorite(e),
          );
          if (e.metadata.id != movingFromId) return tile;
          return Stack(clipBehavior: Clip.none, children: [
            tile,
            Positioned(
              left: -6,
              bottom: _CoverTile.textBlockHeightFor(ctx) + 56,
              child: _MovingBadge(count: movingCount),
            ),
          ]);
        },
        childCount: entries.isEmpty ? 1 : entries.length,
      ),
    );
  }
}

// ─── Sketch (infinite canvas) section ─────────────────────────────
class _SketchSection extends StatefulWidget {
  final double hPad;
  final List<NotebookEntry> sketches;
  final void Function(NotebookEntry entry, {Rect? origin}) onOpen;
  final ValueChanged<NotebookEntry> onLongPress;
  const _SketchSection({
    required this.hPad,
    required this.sketches,
    required this.onOpen,
    required this.onLongPress,
  });

  @override
  State<_SketchSection> createState() => _SketchSectionState();
}

/// Sketches sit on a shelf, App Store style: it stops on whole tiles, the
/// next one peeks in, a mouse can drag or wheel it, arrows appear on hover,
/// and "Show all" lays them out as a grid instead.
class _SketchSectionState extends State<_SketchSection> {
  static const double _tileW = 220;
  static const double _gap = 16;
  static const double _tileH = 128;

  final _ctrl = ScrollController();
  bool _expanded = false;
  bool _hover = false;
  bool _atStart = true;
  bool _atEnd = true;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_syncEnds);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _syncEnds() {
    if (!_ctrl.hasClients) return;
    final pos = _ctrl.position;
    final atStart = pos.pixels <= pos.minScrollExtent + 1;
    final atEnd = pos.pixels >= pos.maxScrollExtent - 1;
    if (atStart != _atStart || atEnd != _atEnd) {
      setState(() {
        _atStart = atStart;
        _atEnd = atEnd;
      });
    }
  }

  void _page(int dir) {
    if (!_ctrl.hasClients) return;
    final pos = _ctrl.position;
    const stride = _tileW + _gap;
    final perView = (pos.viewportDimension / stride).floor().clamp(1, 99);
    final target = ((pos.pixels / stride).round() + dir * perView) * stride;
    _ctrl.animateTo(target.clamp(pos.minScrollExtent, pos.maxScrollExtent),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic);
  }

  Widget _tile(NotebookEntry e) => _SketchTile(
        entry: e,
        onTap: () => widget.onOpen(e),
        onLongPress: () => widget.onLongPress(e),
      );

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final sketches = widget.sketches;
    // No sketches: no section. New sketch lives in the top bar's New menu.
    if (sketches.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.hPad, 14, widget.hPad, 4),
      child: LayoutBuilder(builder: (context, c) {
        final fit = ((c.maxWidth + _gap) / (_tileW + _gap)).floor();
        final overflows = sketches.length > fit;
        // Phone width: title, "Show all" and a plus, like an iOS section.
        final compact = c.maxWidth < 600;
        if (!overflows && _expanded) _expanded = false;
        WidgetsBinding.instance.addPostFrameCallback((_) => _syncEnds());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(l10n.libSketches,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HwType.title
                                .copyWith(color: p.ink0, fontSize: 17)),
                      ),
                      if (!compact) ...[
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(l10n.libInfiniteSpace,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: p.ink2)),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (overflows) ...[
                  TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    style: TextButton.styleFrom(foregroundColor: p.accent),
                    child: Text(_expanded ? l10n.libShowLess : l10n.libShowAll),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topLeft,
              child: _expanded
                      ? Wrap(
                          spacing: _gap,
                          runSpacing: _gap,
                          children: [
                            for (final e in sketches)
                              SizedBox(height: _tileH, child: _tile(e)),
                          ],
                        )
                      : _shelf(p),
            ),
          ],
        );
      }),
    );
  }

  Widget _shelf(HwPalette p) {
    final list = ScrollConfiguration(
      // A mouse drags the shelf like a finger; the wheel scrolls it sideways.
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
      child: Listener(
        onPointerSignal: (signal) {
          if (signal is! PointerScrollEvent || !_ctrl.hasClients) return;
          final d = signal.scrollDelta;
          final delta = d.dy.abs() > d.dx.abs() ? d.dy : d.dx;
          final pos = _ctrl.position;
          _ctrl.jumpTo((pos.pixels + delta)
              .clamp(pos.minScrollExtent, pos.maxScrollExtent));
        },
        child: ListView.separated(
          controller: _ctrl,
          scrollDirection: Axis.horizontal,
          physics: const _TileSnapPhysics(extent: _tileW + _gap),
          itemCount: widget.sketches.length,
          separatorBuilder: (_, __) => const SizedBox(width: _gap),
          itemBuilder: (_, i) =>
              SizedBox(width: _tileW, child: _tile(widget.sketches[i])),
        ),
      ),
    );
    // Fade the edge that has more behind it, so the shelf reads as one.
    final faded = ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => LinearGradient(
        colors: [
          _atStart ? Colors.black : Colors.transparent,
          Colors.black,
          Colors.black,
          _atEnd ? Colors.black : Colors.transparent,
        ],
        stops: const [0, 0.04, 0.96, 1],
      ).createShader(r),
      child: list,
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: SizedBox(
        height: _tileH,
        child: Stack(children: [
          Positioned.fill(child: faded),
          if (_hover && !_atStart)
            Positioned(
                left: 6,
                top: (_tileH - 34) / 2,
                child: _ShelfArrow(icon: 'chevron-left', onTap: () => _page(-1))),
          if (_hover && !_atEnd)
            Positioned(
                right: 6,
                top: (_tileH - 34) / 2,
                child: _ShelfArrow(icon: 'chevron-right', onTap: () => _page(1))),
        ]),
      ),
    );
  }
}

class _ShelfArrow extends StatelessWidget {
  final String icon;
  final VoidCallback onTap;
  const _ShelfArrow({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return HwGlass(
      borderRadius: BorderRadius.circular(17),
      strong: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(child: HwIcon(icon, size: 16, color: p.ink0)),
        ),
      ),
    );
  }
}

/// Lets a fling travel, then settles on a whole tile.
class _TileSnapPhysics extends ScrollPhysics {
  final double extent;
  const _TileSnapPhysics({required this.extent, super.parent});

  @override
  _TileSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _TileSnapPhysics(extent: extent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final projected = position.pixels + velocity * 0.25;
    final target = ((projected / extent).roundToDouble() * extent)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity,
        tolerance: tolerance);
  }
}

class _SketchTile extends StatelessWidget {
  final NotebookEntry entry;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _SketchTile({
    required this.entry,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return SizedBox(
      width: 220,
      child: Material(
        color: p.paper0,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          // Desktop affordance: right click = long-press actions menu.
          onSecondaryTap: onLongPress,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.paper3),
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SketchPreview(entry: entry, dots: p.paperEdge),
                  ),
                ),
                const SizedBox(height: 8),
                Text(entry.metadata.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.ink0,
                    )),
                const SizedBox(height: 1),
                // Sketches sync exactly like notebooks, so they need the same
                // badge: without it a sketch kept off the cloud, waiting to
                // upload, or not held on this device looks identical to one
                // that is fully synced.
                Row(
                  children: [
                    Expanded(
                      child: Text(
                          relativeTime(AppLocalizations.of(context),
                              entry.metadata.modifiedAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: p.ink2)),
                    ),
                    SyncBadge(
                        state: _syncStateOf(entry),
                        size: 13,
                        onTap: _syncTap(context, entry)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The sketch's own ink (its saved thumbnail, framed on the content), or
/// the dotted placeholder while there is none.
@visibleForTesting
class SketchPreview extends ConsumerStatefulWidget {
  final NotebookEntry entry;
  final Color dots;
  const SketchPreview({super.key, required this.entry, required this.dots});

  @override
  ConsumerState<SketchPreview> createState() => SketchPreviewState();
}

class SketchPreviewState extends ConsumerState<SketchPreview> {
  Uint8List? _png;
  DateTime? _loadedFor;
  bool? _loadedStub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SketchPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entry.metadata.modifiedAt != _loadedFor ||
        widget.entry.notOnDevice != _loadedStub) {
      _load();
    }
  }

  /// The saved thumbnail when it is the landscape sketch framing; older
  /// sketch thumbnails framed the whole sheet (portrait, ink a speck).
  Future<Uint8List?> _landscapeThumb(ThumbnailService thumbs, String id) async {
    if (!await thumbs.hasThumbnail(id)) return null;
    final bytes = await File(thumbs.thumbnailPath(id)).openBytes();
    if (bytes.length < 24) return null;
    final d = ByteData.sublistView(bytes);
    return d.getUint32(16) > d.getUint32(20) ? bytes : null;
  }

  Future<void> _load() async {
    if (kIsWeb) return;
    final at = widget.entry.metadata.modifiedAt;
    final stub = widget.entry.notOnDevice;
    _loadedFor = at;
    _loadedStub = stub;
    final id = widget.entry.metadata.id;
    final thumbs = ref.read(thumbnailServiceProvider);
    final files = ref.read(fileServiceProvider);
    try {
      var bytes = await _landscapeThumb(thumbs, id);
      // Thumbnails are per device: a sketch drawn elsewhere, or saved before
      // the landscape framing, is rendered here from its own data.
      if (bytes == null && !stub && await files.ensureLooseStore(id)) {
        if (await thumbs.renderSketchFromStore(id, files.notebookStoreDir(id))) {
          bytes = await _landscapeThumb(thumbs, id);
        }
      }
      if (bytes != null && mounted && _loadedFor == at) {
        setState(() => _png = bytes);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final png = _png;
    if (png == null) {
      return CustomPaint(
        painter: _SketchDotsPainter(widget.dots),
        child: const SizedBox.expand(),
      );
    }
    return SizedBox.expand(
      child: Image.memory(png,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium),
    );
  }
}

class _SketchDotsPainter extends CustomPainter {
  final Color color;
  _SketchDotsPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0;
    const spacing = 16.0;
    final pts = <Offset>[];
    for (double y = spacing / 2; y < size.height; y += spacing) {
      for (double x = spacing / 2; x < size.width; x += spacing) {
        pts.add(Offset(x, y));
      }
    }
    if (pts.isNotEmpty) {
      canvas.drawPoints(ui.PointMode.points, pts, dot);
    }
  }

  @override
  bool shouldRepaint(_SketchDotsPainter old) => old.color != color;
}

class _NewTile extends StatelessWidget {
  final VoidCallback onTap;
  const _NewTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _CoverTile.coverWidthFor(constraints.maxWidth);
        final height = width / _CoverTile.aspectRatio;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: width,
              height: height,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    bottomLeft: Radius.circular(4),
                    topRight: Radius.circular(10),
                    bottomRight: Radius.circular(10),
                  ),
                  child: DottedBorderBox(
                    color: p.paperEdge,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        HwIcon('plus', size: 28, color: p.ink2),
                        const SizedBox(height: 8),
                        Text(AppLocalizations.of(context).libNew,
                            style: TextStyle(
                                fontSize: 13,
                                color: p.ink2,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class DottedBorderBox extends StatelessWidget {
  final Color color;
  final Widget child;
  const DottedBorderBox({super.key, required this.color, required this.child});
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DottedBorderPainter(color),
      child: child,
    );
  }
}

class _DottedBorderPainter extends CustomPainter {
  final Color color;
  _DottedBorderPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final r = const BorderRadius.only(
      topLeft: Radius.circular(4),
      bottomLeft: Radius.circular(4),
      topRight: Radius.circular(10),
      bottomRight: Radius.circular(10),
    ).toRRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(r);
    final metric = path.computeMetrics().first;
    const dash = 6.0, gap = 5.0;
    var dist = 0.0;
    while (dist < metric.length) {
      final next = (dist + dash).clamp(0, metric.length).toDouble();
      canvas.drawPath(metric.extractPath(dist, next), paint);
      dist += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DottedBorderPainter old) => old.color != color;
}

class _CoverTile extends StatelessWidget {
  final NotebookEntry entry;
  final bool favorite;
  /// Receives the cover's global rect, for the open transition.
  final ValueChanged<Rect?> onTap;
  final VoidCallback onLongPress;
  final VoidCallback onToggleFavorite;
  const _CoverTile({
    required this.entry,
    required this.favorite,
    required this.onTap,
    required this.onLongPress,
    required this.onToggleFavorite,
  });

  // Design proportions of the cover art itself (width / height). The grid's
  // mainAxisExtent is derived from this so cover height always tracks
  // whatever width the grid actually hands the tile, on any screen size.
  static const double aspectRatio = 200 / 260;
  // The cover never grows past its original design size — on wide
  // desktop columns it just stays 200 wide with room to spare, rather
  // than blowing up to fill the whole cell. On narrow phone columns it
  // shrinks below this, which is the case the aspect ratio above exists
  // to handle cleanly.
  static const double designMaxWidth = 200;
  // Space below the cover reserved for title + meta row, incl. the 12px
  // gap between cover and text. Keep in sync with the text block below.
  static const double textBlockHeight = 56;

  /// [textBlockHeight] assumes the default font scale; a phone set to large
  /// text needs more room or the meta row is clipped out of the grid cell.
  static double textBlockHeightFor(BuildContext context) {
    final t = MediaQuery.textScalerOf(context);
    final scaled = 12 + t.scale(14) * 1.4 + 2 + t.scale(12) * 1.4 + 4;
    return scaled > textBlockHeight ? scaled : textBlockHeight;
  }

  static double coverWidthFor(double cellWidth) =>
      cellWidth < designMaxWidth ? cellWidth : designMaxWidth;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final coverWidth = coverWidthFor(constraints.maxWidth);
        final coverHeight = coverWidth / aspectRatio;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Star overlay sits ABOVE the cover via Stack so its tap can be
            // intercepted before NotebookCover's onTap fires (the cover-wide
            // InkWell would otherwise swallow it). One-tap favorite was a
            // three-tap action via the long-press sheet pre-fix.
            SizedBox(
              width: coverWidth,
              height: coverHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onLongPress: onLongPress,
                      // Desktop affordance: right click opens the same actions
                      // menu as long-press.
                      onSecondaryTap: onLongPress,
                      behavior: HitTestBehavior.translucent,
                      child: Builder(builder: (coverCtx) => NotebookCover(
                        color: Color(entry.metadata.coverColor),
                        title: entry.metadata.title,
                        style: CoverStyle.fromKey(entry.metadata.coverStyle),
                        // Hide the cover's built-in star — we render our own
                        // tappable one above.
                        favorite: false,
                        texture: coverTextureFor(entry.metadata.paperType),
                        width: coverWidth,
                        height: coverHeight,
                        onTap: () {
                          final box = coverCtx.findRenderObject() as RenderBox?;
                          onTap(box == null || !box.hasSize
                              ? null
                              : box.localToGlobal(Offset.zero) & box.size);
                        },
                      )),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onToggleFavorite,
                        customBorder: const CircleBorder(),
                        child: Tooltip(
                          message: favorite
                              ? AppLocalizations.of(context).libRemoveFromFavorites
                              : AppLocalizations.of(context).libAddToFavorites,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: HwIcon(
                              favorite ? 'star-filled' : 'star',
                              size: 18,
                              color: favorite
                                  ? HwTheme.favoriteGold
                                  : p.paper0.withValues(alpha: 0.80),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: coverWidth,
              child: Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(entry.metadata.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.ink0,
                        )),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        // Flexible: on a 160px tile the page count, the
                        // separator and the sync badge together leave the
                        // date nothing, and the row spills past the tile.
                        Flexible(
                          child: Text(
                              AppLocalizations.of(context)
                                  .libPagesAbbrev(entry.metadata.pageCount),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: p.ink2)),
                        ),
                        Text(' · ',
                            style: TextStyle(fontSize: 12, color: p.ink3)),
                        Expanded(
                          child: Text(
                            relativeTime(AppLocalizations.of(context),
                                entry.metadata.modifiedAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: p.ink2),
                          ),
                        ),
                        SyncBadge(
                            state: _syncStateOf(entry),
                            onTap: _syncTap(context, entry)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ListRow extends StatelessWidget {
  final NotebookEntry entry;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _ListRow({
    required this.entry,
    required this.favorite,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        // Desktop affordance: right click = long-press actions menu.
        onSecondaryTap: onLongPress,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 42,
                decoration: BoxDecoration(
                  color: Color(entry.metadata.coverColor),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(2),
                    bottomLeft: Radius.circular(2),
                    topRight: Radius.circular(4),
                    bottomRight: Radius.circular(4),
                  ),
                  boxShadow: hwShadow1(p),
                ),
                clipBehavior: Clip.antiAlias,
                child: CustomPaint(
                  painter: CoverPatternPainter(
                      CoverStyle.fromKey(entry.metadata.coverStyle)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.metadata.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.ink0)),
                    Text(
                        AppLocalizations.of(context)
                            .libPagesCount(entry.metadata.pageCount),
                        style: TextStyle(fontSize: 12, color: p.ink2)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 120,
                child: Text(
                    relativeTime(AppLocalizations.of(context),
                        entry.metadata.modifiedAt),
                    style: TextStyle(fontSize: 12, color: p.ink2)),
              ),
              SyncBadge(
                state: _syncStateOf(entry),
                onTap: _syncTap(context, entry)),
              if (favorite) ...[
                const SizedBox(width: 8),
                HwIcon('star-filled', size: 14, color: p.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
