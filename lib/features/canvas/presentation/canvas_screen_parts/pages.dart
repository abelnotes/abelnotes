part of '../canvas_screen.dart';

extension _CanvasScreenPages on _CanvasScreenState {
  // ── Drag-left/right page navigation ──

  /// [panOverride] lets the caller pass the post-update pan without
  /// allocating a `state.copyWith(panOffset: ...)` per pointer-move
  /// just to read it back. CanvasState's copyWith touches every field
  /// (215 PageData refs, lists, etc.) which is real GC pressure at the
  /// 60–120 Hz pan rate.
  void _checkPageDrag(CanvasState state, Size canvasSize,
      {Offset? panOverride}) {
    // Scratch is a single infinite canvas — no page-to-page swipe.
    if (state.isScratch) return;
    final t = PageViewTransform.of(state, canvasSize);

    final pan = panOverride ?? state.panOffset;
    // Right edge of the page in screen coords
    final pageRightScreen = t.pageRightScreen(pan.dx);
    // Left edge of the page in screen coords
    final pageLeftScreen = t.pageLeftScreen(pan.dx);

    final filtered = state.filteredPageIndices;
    final pos = filtered.indexOf(state.currentPageIndex);
    final hasNext = pos >= 0 && pos + 1 < filtered.length;
    final hasPrev = pos > 0;
    final isLastPage = pos >= 0 && pos == filtered.length - 1;

    // ─ Swipe LEFT: show next page or new page preview ─
    if (pageRightScreen < canvasSize.width * 0.68) {
      if (_pageHint.value == PageHint.prevPage) _pageHint.value = PageHint.none;
      if (isLastPage) {
        _pageHint.value = PageHint.newPage;
      } else if (hasNext) {
        _pageHint.value = PageHint.nextPage;
      }
    }
    // ─ Swipe RIGHT: show previous page preview ─
    else if (pageLeftScreen > canvasSize.width * 0.32 && hasPrev) {
      _pageHint.value = PageHint.prevPage;
    } else {
      _clearPageHints();
    }
  }

  /// Commit page navigation on pointer-up if page edge is past the commit
  /// threshold (50% of screen), otherwise just dismiss the preview.
  void _commitOrCancelPageDrag(CanvasState state, Size canvasSize) {
    if (state.isScratch) return;
    final t = PageViewTransform.of(state, canvasSize);

    final pageRightScreen = t.pageRightScreen(state.panOffset.dx);
    final pageLeftScreen = t.pageLeftScreen(state.panOffset.dx);

    final filtered = state.filteredPageIndices;
    final pos = filtered.indexOf(state.currentPageIndex);
    final hasNext = pos >= 0 && pos + 1 < filtered.length;
    final hasPrev = pos > 0;
    final isLastPage = pos >= 0 && pos == filtered.length - 1;

    // Commit threshold: page edge must be past 50% of screen
    if (pageRightScreen < canvasSize.width * 0.50) {
      if (isLastPage) {
        HapticFeedback.mediumImpact();
        ref.read(canvasProvider.notifier).addPage();
      } else if (hasNext) {
        // Swipe commit: reset zoom/pan so the next page opens centered.
        HapticFeedback.selectionClick();
        ref.read(canvasProvider.notifier).nextPage(resetViewport: true);
      }
    } else if (pageLeftScreen > canvasSize.width * 0.50 && hasPrev) {
      // Swipe commit: reset zoom/pan so the prev page opens centered.
      HapticFeedback.selectionClick();
      ref.read(canvasProvider.notifier).prevPage(resetViewport: true);
    } else {
      ref.read(canvasProvider.notifier).settlePan();
    }

    _clearPageHints();
  }

  void _clearPageHints() {
    _pageHint.value = PageHint.none;
  }

  void _confirmClearPage() async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.csClearPage),
        content: Text(l10n.csClearPageConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.csCancel)),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: HwTheme.syncConflict),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.csClear),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      ref.read(canvasProvider.notifier).clearPage();
    }
  }

  String _currentChapterLabel(CanvasState state) {
    // Resolve with the same fallback the collector uses so the dialog
    // count stays in sync with the number of pages the PDF will contain
    // (and so "all pages" view still shows a chapter name).
    final ch = resolveActiveChapter(state);
    if (ch == null) return '';
    final count = chapterPageEntries(state, ch).length;
    return AppLocalizations.of(context).csChapterLabelWithCount(
        chapterDisplayTitle(AppLocalizations.of(context), ch.title), count);
  }

  String? _currentChapterTitle(CanvasState state) {
    final ch = resolveActiveChapter(state);
    return ch == null
        ? null
        : chapterDisplayTitle(AppLocalizations.of(context), ch.title);
  }

  /// Pull-down from the page strip's chapter button: every chapter with its
  /// page count, the current one ticked, and a way to start a new one.
  Future<void> _showChapterMenu(Rect anchor) async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final l10n = AppLocalizations.of(context);
    final p = HwThemeScope.of(context);
    final active = resolveActiveChapter(state)?.id;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    const newChapter = '\u0000new';
    // Open above the button, not over it: the strip sits at the bottom, and
    // a menu shifted up to fit would hide what was tapped.
    final menuH = state.metadata.chapters.length * 48.0 + 16 + 48 + 16;
    final top = (anchor.top - menuH - 6).clamp(8.0, anchor.top);
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
          Rect.fromLTWH(anchor.left, top, anchor.width, 1),
          Offset.zero & overlay.size),
      color: p.paper0,
      elevation: 8,
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
      shape: hwEinkShape(context,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      items: [
        for (final ch in state.metadata.chapters)
          PopupMenuItem(
            value: ch.id,
            child: Row(children: [
              SizedBox(
                width: 20,
                child: ch.id == active
                    ? HwIcon('check', size: 14, color: p.accent)
                    : null,
              ),
              Expanded(
                child: Text(chapterDisplayTitle(l10n, ch.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: p.ink0)),
              ),
              const SizedBox(width: 16),
              Text(l10n.csPagesCount(chapterPageEntries(state, ch).length),
                  style: TextStyle(fontSize: 12, color: p.ink2)),
            ]),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: newChapter,
          child: Row(children: [
            SizedBox(width: 20, child: HwIcon('plus', size: 14, color: p.ink1)),
            Text(l10n.pmNewChapter,
                style: TextStyle(fontSize: 14, color: p.ink0)),
          ]),
        ),
      ],
    );
    if (picked == null || !mounted) return;
    final notifier = ref.read(canvasProvider.notifier);
    if (picked != newChapter) {
      notifier.setActiveChapter(picked);
      return;
    }
    var title = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.pmNewChapter),
        content: TextField(
          autofocus: true,
          decoration: InputDecoration(hintText: l10n.pmChapterNameHint),
          onChanged: (v) => title = v,
          onSubmitted: (_) => Navigator.pop(dCtx, true),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(l10n.pmCancel)),
          FilledButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(l10n.pmOk)),
        ],
      ),
    );
    if (ok == true && title.trim().isNotEmpty && mounted) {
      notifier.addChapter(title.trim());
    }
  }

  void _showPageStripContextMenu(int pageNumber, Offset pos) async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final pageIndex = pageNumber - 1;
    if (pageIndex < 0 || pageIndex >= state.document.pages.length) return;
    final pageId = state.document.pages[pageIndex].pageId;
    final l10n = AppLocalizations.of(context);

    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
      elevation: 8,
      shape: hwEinkShape(context,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      items: [
        PopupMenuItem(
          value: 'goto',
          child: Row(children: [
            const Icon(Icons.open_in_new_rounded, size: 18),
            const SizedBox(width: 12),
            Text(l10n.csGoToPage),
          ]),
        ),
        PopupMenuItem(
          value: 'duplicate',
          child: Row(children: [
            const Icon(Icons.content_copy_rounded, size: 18),
            const SizedBox(width: 12),
            Text(l10n.csDuplicatePage),
          ]),
        ),
        PopupMenuItem(
          value: 'add_after',
          child: Row(children: [
            const Icon(Icons.add_circle_outline_rounded, size: 18),
            const SizedBox(width: 12),
            Text(l10n.csNewPageAfter),
          ]),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'delete',
          child: Row(children: [
            const Icon(Icons.delete_outline_rounded,
                size: 18, color: HwTheme.syncConflict),
            const SizedBox(width: 12),
            Text(l10n.csDeletePage,
                style: const TextStyle(color: HwTheme.syncConflict)),
          ]),
        ),
      ],
    );

    if (!mounted || action == null) return;
    final notifier = ref.read(canvasProvider.notifier);
    // A pull may have moved the pages while the menu or dialog was open.
    int indexNow() =>
        ref
            .read(canvasProvider)
            ?.document
            .pages
            .indexWhere((p) => p.pageId == pageId) ??
        -1;
    final at = indexNow();
    if (at < 0) return;
    switch (action) {
      case 'goto':
        notifier.goToPage(at);
        break;
      case 'duplicate':
        notifier.duplicatePage(at);
        break;
      case 'add_after':
        notifier.insertPageAt(at + 1);
        break;
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text(l10n.csDeletePageConfirmTitle),
            content: Text(l10n.csDeletePageConfirmBody(pageNumber)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(l10n.csCancel)),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.csDelete),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        final now = indexNow();
        if (now >= 0) notifier.deletePage(now);
        break;
    }
  }

  void _showPageManager(CanvasState canvasState) {
    // Capture the canvas-screen messenger up front so SnackBars triggered
    // inside the sheet (delete page, paste, etc.) live in this screen's
    // scope and respect their duration timer even after the sheet closes.
    final parentMessenger = ScaffoldMessenger.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 1000),
      backgroundColor: Colors.transparent,
      builder: (ctx) => PageManagerSheet(
        initialState: canvasState,
        parentMessenger: parentMessenger,
        onGoTo: _goToNotebook,
      ),
    );
  }

  /// Leaves this notebook for [id] (null = the library) and, for a notebook,
  /// has the library open it on its Pages.
  Future<void> _goToNotebook(String? id) async {
    final container = ProviderScope.containerOf(context);
    final route = ModalRoute.of(context);
    await _onWillPop();
    // Still here: the user stayed (unsaved-changes dialog).
    if (route == null || route.isActive || id == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    container.read(pagesTrayNavProvider.notifier).state = TrayNavRequest(id);
  }

  /// A tray action asked for this notebook's Pages, or for another notebook.
  void _onTrayNav(TrayNavRequest req) {
    final s = ref.read(canvasProvider);
    if (s == null || !mounted) return;
    ref.read(pagesTrayNavProvider.notifier).state = null;
    if (req.notebookId == s.metadata.id) {
      if (req.landing.isNotEmpty) {
        ref.read(canvasProvider.notifier).setActiveChapter(null);
        ref.read(pagesTrayProvider.notifier).landPages(req.landing);
      }
      _showPageManager(ref.read(canvasProvider) ?? s);
    } else {
      unawaited(_goToNotebook(req.notebookId));
    }
  }

  /// Center of the visible viewport mapped to page coordinates.
  Offset _visibleCenterPagePos(CanvasState state) {
    // Use the CANVAS size (screen minus top bar / page strip): _ptr.toPageCoords
    // expects canvas-local coordinates, and the render scale is computed on
    // the canvas area, not the full screen.
    final size = _ptr.lastCanvasSize == Size.zero
        ? MediaQuery.of(context).size
        : _ptr.lastCanvasSize;
    final center = Offset(size.width / 2, size.height / 2);
    final p = _ptr.toPageCoords(center, state, size);
    // Infinite canvas has no page bounds — drop content wherever the user
    // is looking. A4 pages clamp so pastes/symbols land on-page.
    if (state.isScratch) return p;
    final pageW = state.currentPage?.width ?? 595;
    final pageH = state.currentPage?.height ?? 842;
    return Offset(p.dx.clamp(50, pageW - 50), p.dy.clamp(50, pageH - 50));
  }
}
