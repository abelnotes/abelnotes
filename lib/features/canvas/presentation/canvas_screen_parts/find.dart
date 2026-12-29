part of '../canvas_screen.dart';

extension _CanvasScreenFind on _CanvasScreenState {
  /// Handwriting of this notebook from the search index (lines and where
  /// each character is), refreshed while find is open and the index moves.
  Future<void> _loadFindInk() async {
    final s = ref.read(canvasProvider);
    if (s == null) return;
    try {
      final ink =
          await ref.read(searchIndexerProvider).index.inkLines(s.metadata.id);
      if (!mounted || !_find.isOpen) return;
      final cur = ref.read(canvasProvider);
      if (_find.setInk(ink, fromPage: cur?.currentPageIndex ?? 0))
        _revealFindMatch();
    } catch (e) {
      debugPrint('[Find] handwriting not loaded: $e');
    }
  }

  /// Text-only stubs of the pages that are on disk and not in memory (page
  /// residency): find covers pages findInNotebook reads without loading them.
  /// Cached in the notifier, so it is cheap to call again whenever the
  /// residency tick drops pages. Flag off: never called, behaviour unchanged.
  void _refreshFindStubs() {
    if (!CanvasNotifier.pageResidency || !_find.isOpen) return;
    final notifier = ref.read(canvasProvider.notifier);
    unawaited(notifier.findStubs().then((m) {
      if (mounted && _find.isOpen) _find.setStubs(m);
    }));
  }

  void _openFind({String? query, bool focus = true}) {
    if (ref.read(canvasProvider) == null) return;
    if (!_find.isOpen) {
      unawaited(_loadFindInk());
      _findIndexRevision = ref.read(searchIndexerProvider).revision
        ..addListener(_onFindIndexChanged);
    }
    _find.open();
    _refreshFindStubs();
    if (query != null) {
      _findText.text = query;
      _onFindChanged(query);
    }
    if (!focus) return;
    void take() {
      if (!mounted || !_find.isOpen) return;
      _findFocus.requestFocus();
      _findText.selection =
          TextSelection(baseOffset: 0, extentOffset: _findText.text.length);
    }

    // Field already on screen: now, so the next key is typed into it. A new
    // bar exists from the next frame on.
    if (_findFocus.context != null) {
      take();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => take());
    }
  }

  void _onFindIndexChanged() => unawaited(_loadFindInk());

  void _closeFind() {
    _findIndexRevision?.removeListener(_onFindIndexChanged);
    _findIndexRevision = null;
    _find.close();
    _findText.clear();
    _focusNode.requestFocus();
  }

  void _onFindChanged(String query) {
    final s = ref.read(canvasProvider);
    if (s == null) return;
    _find.setQuery(query, s.document, s.pages, s.currentPageIndex);
    _refreshFindStubs();
    _revealFindMatch();
  }

  void _findStep(int by) {
    final s = ref.read(canvasProvider);
    if (s != null) _find.sync(s.document, s.pages);
    _find.step(by);
    _revealFindMatch();
  }

  /// Turns to the current match's page and pans it into view when hidden.
  void _revealFindMatch() {
    final m = _find.currentMatch;
    final notifier = ref.read(canvasProvider.notifier);
    final before = ref.read(canvasProvider);
    if (m == null || before == null || m.pageIndex >= before.pageCount) return;
    final chapter = before.document.pages[m.pageIndex].chapterId;
    if (before.activeChapterId != null && before.activeChapterId != chapter) {
      notifier.setActiveChapter(chapter);
    }
    if (ref.read(canvasProvider)?.currentPageIndex != m.pageIndex) {
      notifier.goToPage(m.pageIndex);
    }
    final s = ref.read(canvasProvider);
    final vp = notifier.viewportSize;
    final page = s?.currentPage;
    if (s == null || vp == null || page == null) return;
    final rects = _find.rectsOf(page, m);
    if (rects.isEmpty) return;
    final box = rects.reduce((a, b) => a.expandToInclude(b));
    final rs = _ptr.getRenderScale(s, vp);
    final center = _ptr.getCenterOffset(s, vp);
    Offset toScreen(Offset pt, double zoom, Offset pan) =>
        (pt * rs + center) * zoom + pan;
    final visible = Rect.fromLTRB(
        24, _findBarTop + _CanvasScreenState._findBarHeight + 12, vp.width - 24, vp.height - 72);
    if (visible.width <= 0 || visible.height <= 0) return;
    final tl = toScreen(box.topLeft, s.zoom, s.panOffset);
    final br = toScreen(box.bottomRight, s.zoom, s.panOffset);
    if (visible.contains(tl) && visible.contains(br)) return;
    final w = br.dx - tl.dx, h = br.dy - tl.dy;
    if (w > visible.width || h > visible.height) {
      final zoom = (s.zoom * min(visible.width / w, visible.height / h))
          .clamp(0.25, 5.0)
          .toDouble();
      notifier.setZoomAndPan(
          zoom, visible.center - (box.center * rs + center) * zoom);
      return;
    }
    // Only the axis it is hidden on moves; vertically it lands a third down.
    var pan = s.panOffset;
    if (tl.dx < visible.left || br.dx > visible.right) {
      pan += Offset(visible.center.dx - (tl.dx + br.dx) / 2, 0);
    }
    if (tl.dy < visible.top || br.dy > visible.bottom) {
      var dy = visible.top + visible.height / 3 - (tl.dy + br.dy) / 2;
      // No empty band above or below the sheet when the match is near an edge.
      if (!s.isScratch) {
        final top = center.dy * s.zoom + s.panOffset.dy + dy;
        final bottom = top + page.height * rs * s.zoom;
        if (dy > 0 && top > 0) dy = max(visible.top - tl.dy, dy - top);
        if (dy < 0 && bottom < vp.height) {
          dy = min(visible.bottom - br.dy, dy + vp.height - bottom);
        }
      }
      pan += Offset(0, dy);
    }
    notifier.setPanOffset(pan);
  }

  /// A library search hit was opened: show its words found on the page.
  void _takePendingFind() {
    if (_pendingFindTaken || !mounted) return;
    final s = ref.read(canvasProvider);
    final notifier = ref.read(canvasProvider.notifier);
    final pending = ref.read(pendingFindProvider);
    if (s == null || pending == null) return;
    if (pending.notebookId != s.metadata.id) {
      // Left over from an open that never got here.
      _pendingFindTaken = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(pendingFindProvider) == pending) {
          ref.read(pendingFindProvider.notifier).state = null;
        }
      });
      return;
    }
    if (notifier.pagesLoading.value) {
      if (_findWaitsOn == null) {
        final loading = notifier.pagesLoading;
        loading.addListener(_onPagesLoadedForFind);
        _findWaitsOn = loading;
      }
      return;
    }
    _pendingFindTaken = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(pendingFindProvider.notifier).state = null;
      _openFind(query: pending.query, focus: false);
    });
  }

  void _onPagesLoadedForFind() {
    final loading = _findWaitsOn;
    if (loading == null || loading.value) return;
    loading.removeListener(_onPagesLoadedForFind);
    _findWaitsOn = null;
    _takePendingFind();
  }

  void _showShortcutHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.keyboard_rounded, size: 20),
              const SizedBox(width: 8),
              Text(l10n.csShortcutsTitle),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShortcutGroup(l10n.csShortcutGroupGeneral, [
                    ('Ctrl+S', l10n.csSaveNow),
                    ('Ctrl+F', l10n.findInNotebook),
                    ('Ctrl+Z', l10n.csShortcutUndo),
                    ('Ctrl+Shift+Z / Ctrl+Y', l10n.csShortcutRedo),
                    ('Ctrl+A', l10n.csSelectAll),
                    ('Ctrl+0', l10n.csShortcutResetZoom),
                    if (DesktopWindow.canFullScreen) ('F11', l10n.csShortcutFullScreen),
                    ('Esc', l10n.csShortcutDeselect),
                    ('?', l10n.csShortcutThisGuide),
                  ]),
                  const SizedBox(height: 12),
                  ShortcutGroup(l10n.csShortcutGroupClipboard, [
                    ('Ctrl+C', l10n.csShortcutCopySelection),
                    ('Ctrl+X', l10n.csShortcutCutSelection),
                    ('Ctrl+V', l10n.csPaste),
                    ('Ctrl+D', l10n.csShortcutDuplicateSelection),
                    (
                      l10n.csShortcutKeyDeleteBackspace,
                      l10n.csShortcutDeleteElementOrSelection
                    ),
                  ]),
                  const SizedBox(height: 12),
                  ShortcutGroup(l10n.csShortcutGroupTools, [
                    ('P', l10n.csToolPen),
                    ('B', l10n.csToolBrush),
                    ('E', l10n.csToolEraser),
                    ('L', l10n.csToolLasso),
                    ('H', l10n.csToolHand),
                    ('T', l10n.csToolText),
                    ('S', l10n.csToolShape),
                  ]),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.csClose),
            ),
          ],
        );
      },
    );
  }
}
