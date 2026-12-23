part of '../canvas_screen.dart';

extension _CanvasScreenSelection on _CanvasScreenState {
  /// Quick color picker for an existing lasso selection — restores the
  /// "select stroke → tap colour to recolour" workflow that the previous
  /// UI had via the toolbar palette.
  Future<void> _showSelectionColorPicker() async {
    final presets = ref.read(presetColorsProvider);
    final recents = [
      for (final c in ref.read(recentColorsProvider))
        if (!presets.contains(c)) c,
    ];
    if (!mounted) return;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
            child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(ctx).csChangeSelectionColor,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in [...presets, ...recents])
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(c),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0x1A000000), width: 1),
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: () async {
                      final c =
                          await showHwColorPicker(ctx, Color(presets.first));
                      if (c != null && ctx.mounted) {
                        Navigator.of(ctx).pop(c.toARGB32());
                      }
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(colors: [
                          Colors.red,
                          Colors.yellow,
                          Colors.green,
                          Colors.cyan,
                          Colors.blue,
                          Colors.purple,
                          Colors.red,
                        ]),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        )),
      ),
    );
    if (picked != null) {
      ref.read(canvasProvider.notifier).changeSelectionColor(picked);
      ref.read(recentColorsProvider.notifier).use(picked, presets);
    }
  }

  /// Stroke/shape width shared by the current selection, or null when it
  /// has no stroke/shape to adjust (e.g. a pure text or image selection).
  /// Used both to seed the width-picker slider and to decide whether the
  /// "Spessore" action makes sense to show at all.
  double? _selectionCurrentWidth(CanvasState state) {
    final sel = state.lassoSelection;
    final page = state.currentPage;
    if (sel == null || page == null) return null;
    for (final element in page.layers.content) {
      final id = element.id;
      if (!sel.selectedIds.contains(id)) continue;
      final width = element.map(
        unknown: (_) => -1.0,
        stroke: (e) => e.data.baseWidth,
        text: (_) => -1.0,
        image: (_) => -1.0,
        shape: (e) => e.data.strokeWidth,
        math: (_) => -1.0,
      );
      if (width >= 0) return width;
    }
    return null;
  }

  /// Clean single-purpose UI for adjusting the thickness of ink that's
  /// already on the page: lasso-select it, tap "Spessore", drag the
  /// slider. Every tick writes the real width to the selected strokes/
  /// shapes so the canvas updates live; the whole drag coalesces into a
  /// single undo step (CanvasNotifier.changeSelectionStrokeWidth).
  Future<void> _showSelectionWidthPicker(CanvasState state) async {
    final notifier = ref.read(canvasProvider.notifier);
    final p = HwThemeScope.of(context);
    var width = _selectionCurrentWidth(state) ?? 2.0;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
              child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(AppLocalizations.of(ctx).csSelectionThickness,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text(
                        AppLocalizations.of(ctx).csWidthPx(width
                            .toStringAsFixed(2)
                            .replaceFirst(RegExp(r'0$'), '')),
                        style: TextStyle(fontSize: 12, color: p.ink1)),
                  ],
                ),
                const SizedBox(height: 8),
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8, elevation: 1),
                    activeTrackColor: p.ink0,
                    inactiveTrackColor: p.paper3,
                    thumbColor: p.ink0,
                  ),
                  child: Slider(
                    min: 0.5,
                    max: 20.0,
                    divisions: 78,
                    value: width.clamp(0.5, 20.0),
                    onChanged: (v) {
                      setSheetState(() => width = v);
                      notifier.changeSelectionStrokeWidth(v);
                    },
                  ),
                ),
              ],
            ),
          )),
        ),
      ),
    );
    notifier.endSelectionWidthEdit();
  }

  /// "Altro" menu for lass selection — surfaces the less-used actions
  /// (flip H/V, screenshot to clipboard, paste into another notebook).
  Future<void> _showSelectionMoreMenu(CanvasState state, bool compact) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            // Module actions: only ready, enabled modules contribute.
            Consumer(builder: (ctx, ref, _) {
              final summary = SelectionSummary(
                  hasInk: ref.read(canvasProvider.notifier).selectionHasInk);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final a in ref.watch(selectionActionsProvider))
                    if (a.appliesTo(summary) && !_CanvasScreenState._isRecognizer(a))
                      ListTile(
                        leading: Icon(a.icon),
                        title: Text(a.label(AppLocalizations.of(ctx))),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _runSelectionAction(a);
                        },
                      ),
                ],
              );
            }),
            if (compact)
              ListTile(
                leading: const Icon(Icons.copy_all_rounded),
                title: Text(AppLocalizations.of(ctx).csDuplicate),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ref.read(canvasProvider.notifier).duplicateSelection();
                  _toast(AppLocalizations.of(ctx).csSelectionDuplicated);
                },
              ),
            ListTile(
              leading: const Icon(Icons.flip_rounded),
              title: Text(AppLocalizations.of(ctx).csFlipHorizontal),
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(canvasProvider.notifier).flipSelectionHorizontal();
              },
            ),
            ListTile(
              leading: Transform.rotate(
                angle: 1.5708,
                child: const Icon(Icons.flip_rounded),
              ),
              title: Text(AppLocalizations.of(ctx).csFlipVertical),
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(canvasProvider.notifier).flipSelectionVertical();
              },
            ),
            ListTile(
              leading: const Icon(Icons.screenshot_rounded),
              title: Text(AppLocalizations.of(ctx).csCopyAsImage),
              onTap: () {
                Navigator.of(ctx).pop();
                _clipboard.copySelectionAsScreenshot();
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(AppLocalizations.of(ctx).csCreateSymbol),
              onTap: () {
                Navigator.of(ctx).pop();
                _promptCreateSymbolFromSelection();
              },
            ),
            if (state.clipboard != null)
              ListTile(
                leading: const Icon(Icons.drive_file_move_outlined),
                title: Text(AppLocalizations.of(ctx).csPasteInAnotherNotebook),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pasteInAnotherNotebook(context, state.clipboard!);
                },
              ),
          ],
        )),
      ),
    );
  }

  /// Runs a module's lasso action and applies its outcome in one undo step.
  /// A miss is a toast: recognisers fail often and undo is the safety net.
  /// Returns the ids of the replaced ink, null when nothing changed.
  Future<Set<String>?> _runSelectionAction(SelectionAction action) async {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(canvasProvider.notifier);
    // A selection moved but not committed yet is read where it now is.
    notifier.applySelectionTransform();
    final s = ref.read(canvasProvider);
    final page = s?.currentPage;
    if (s == null || page == null) return null;
    final fileName = s.currentPageFileName;

    _busy(action.busyLabel(l10n));
    SelectionOutcome outcome;
    try {
      outcome = await action.run(SelectionRequest(
          ink: notifier.selectedInk,
          mathInk: notifier.selectedMathInk,
          // A sketch sheet is far wider than anything drawn on it: its ink is
          // sized like a regular page's.
          pageWidth: s.isScratch ? AppConfig.defaultPageWidth : page.width));
    } catch (e, st) {
      outcome = ActionFailed('$e\n$st', reason: ActionFailReason.error);
    }
    if (!mounted) return null;
    switch (outcome) {
      case ActionFailed(:final debug, :final reason):
        CrashLogger.append(
            '[module] ${action.id} failed (${reason.name}): $debug');
        _note(switch (reason) {
          ActionFailReason.notRecognized => action.failedLabel(l10n),
          ActionFailReason.modelMissing => l10n.csRecognizeModelMissing,
          ActionFailReason.noInk => l10n.csRecognizeNoInk,
          ActionFailReason.error => l10n.csRecognizeError,
        });
        return null;
      case ReplaceInk(:final removedIds, :final added):
        _endBusy();
        notifier.replaceStrokesWithDrawing(fileName, removedIds, added);
        return removedIds;
      case InsertMath(:final removedIds, :final latex):
        _endBusy();
        await notifier.replaceInkWithMath(fileName, removedIds, latex);
        return removedIds;
      case InsertRead(:final parts):
        _endBusy();
        await notifier.replaceInkWithRead(fileName, parts);
        return {for (final p in parts) ...p.ids};
    }
  }

  /// Snapshot the live transform from [_ptr.lassoTransform] back into
  /// Riverpod and clear the notifier. Called from drag/rotate/scale
  /// onPanEnd / onPanCancel + the drag-selection branch of _ptr.onPointerUp.
  /// Riverpod fires exactly once per gesture instead of once per
  /// pointer-move event.
  void _commitLassoTransform() {
    if (!_ptr.lassoTransform.isActive) return;
    final snap = _ptr.lassoTransform.snapshot();
    ref.read(canvasProvider.notifier).commitSelectionTransform(
          dragOffset: snap.dragOffset,
          rotation: snap.rotation,
          scale: snap.scale,
        );
    _ptr.lassoTransform.end();
  }

  // ── Context menu (right-click) ──

  void _showContextMenu(
      Offset globalPos, Offset localPos, CanvasState state, Size canvasSize) {
    final pagePos = _ptr.toPageCoords(localPos, state, canvasSize);
    final sel = state.lassoSelection;
    // On the selection the menu is about it; anywhere else drops the selection.
    final hasLassoSelection = sel != null &&
        Rect.fromCenter(
          center: sel.bounds.center,
          width: sel.bounds.width * sel.scale,
          height: sel.bounds.height * sel.scale,
        )
            .translate(sel.dragOffset.dx, sel.dragOffset.dy)
            .inflate(12)
            .contains(pagePos);
    if (sel != null && !hasLassoSelection) {
      ref.read(canvasProvider.notifier).clearSelection();
    }
    final tappedElement = hasLassoSelection
        ? null
        : ElementHitTest.findElementAt(
            ref.read(canvasProvider) ?? state, pagePos);
    final tappedMath = tappedElement == null
        ? null
        : state.currentPage?.layers.content
            .whereType<MathElement>()
            .where((e) => e.id == tappedElement)
            .firstOrNull;
    // Page-wide entries belong to the empty canvas, not to a menu on an element.
    final onCanvas = !hasLassoSelection && tappedElement == null;
    final l10n = AppLocalizations.of(context);
    final summary = SelectionSummary(
        hasInk: ref.read(canvasProvider.notifier).selectionHasInk);
    final moduleActions = hasLassoSelection
        ? [
            for (final a in ref.read(selectionActionsProvider))
              if (a.appliesTo(summary) && !_CanvasScreenState._isRecognizer(a)) a,
          ]
        : const <SelectionAction>[];
    final recognize = hasLassoSelection &&
        summary.hasInk &&
        ref.read(selectionActionsProvider).any(_CanvasScreenState._isRecognizer);

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
          globalPos.dx, globalPos.dy, globalPos.dx + 1, globalPos.dy + 1),
      elevation: 8,
      shape: hwEinkShape(context,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      items: [
        // Selection operations
        if (hasLassoSelection) ...[
          PopupMenuItem(
              value: 'copy',
              child: MenuRow(Icons.copy_rounded, l10n.csCopy, 'Ctrl+C')),
          PopupMenuItem(
              value: 'copy_screenshot',
              child:
                  MenuRow(Icons.screenshot_rounded, l10n.csCopyAsImage, null)),
          PopupMenuItem(
              value: 'cut',
              child: MenuRow(Icons.content_cut_rounded, l10n.csCut, 'Ctrl+X')),
          PopupMenuItem(
              value: 'duplicate_sel',
              child:
                  MenuRow(Icons.copy_all_rounded, l10n.csDuplicate, 'Ctrl+D')),
          PopupMenuItem(
              value: 'delete_sel',
              child: MenuRow(Icons.delete_outline_rounded, l10n.csDelete,
                  l10n.csKeyDelete)),
          const PopupMenuDivider(),
          PopupMenuItem(
              value: 'create_symbol',
              child: MenuRow(
                  Icons.star_outline_rounded, l10n.csCreateSymbol, null)),
          if (recognize)
            PopupMenuItem(
                value: 'recognize',
                child: MenuRow(
                    Icons.auto_fix_high_rounded, l10n.csRecognize, null)),
          for (final a in moduleActions)
            PopupMenuItem(
                value: 'module:${a.id}',
                child: MenuRow(a.icon, a.label(l10n), null)),
        ],
        // Single element operations
        if (tappedElement != null) ...[
          PopupMenuItem(
              value: 'select_element',
              child: MenuRow(Icons.touch_app_outlined, l10n.csSelect, null)),
          if (tappedMath != null)
            PopupMenuItem(
                value: 'copy_latex',
                child: MenuRow(Icons.copy_rounded, l10n.mathCopyLatex, null)),
          PopupMenuItem(
              value: 'duplicate_element',
              child: MenuRow(Icons.copy_all_rounded, l10n.csDuplicate, null)),
          PopupMenuItem(
              value: 'delete_element',
              child:
                  MenuRow(Icons.delete_outline_rounded, l10n.csDelete, null)),
          const PopupMenuDivider(),
          PopupMenuItem(
              value: 'create_symbol_element',
              child: MenuRow(
                  Icons.star_outline_rounded, l10n.csCreateSymbol, null)),
        ],
        if (onCanvas) ...[
          // Paste: single entry — _pasteFromClipboard resolves what the user
          // most recently copied (fresh system image/text wins over a stale
          // in-app selection, and vice versa).
          for (final e in _insertEntries(state))
            PopupMenuItem(value: e.id, child: MenuRow(e.icon, e.label, e.keys)),
          const PopupMenuDivider(),
          // Page operations
          PopupMenuItem(
              value: 'select_all',
              child: MenuRow(
                  Icons.select_all_rounded, l10n.csSelectAll, 'Ctrl+A')),
          PopupMenuItem(
              value: 'clear_page',
              child: MenuRow(
                  Icons.cleaning_services_rounded, l10n.csClearPage, null)),
          const PopupMenuDivider(),
          PopupMenuItem(
              value: 'export_png',
              child: MenuRow(Icons.image_outlined, l10n.csExportPng, null)),
          PopupMenuItem(
              value: 'export_pdf',
              child: MenuRow(
                  Icons.picture_as_pdf_rounded, l10n.csExportPdf, null)),
        ],
      ],
    ).then((value) {
      if (value == null || !mounted) return;
      final notifier = ref.read(canvasProvider.notifier);
      for (final a in moduleActions) {
        if (value == 'module:${a.id}') {
          _runSelectionAction(a);
          return;
        }
      }
      if (_runInsert(value, localPos, state, canvasSize)) return;
      switch (value) {
        case 'recognize':
          _recognizeSelection();
          break;
        case 'copy':
          notifier.copySelection();
          _toast(AppLocalizations.of(context).csSelectionCopied);
          break;
        case 'copy_screenshot':
          _clipboard.copySelectionAsScreenshot();
          break;
        case 'cut':
          notifier.cutSelection();
          _toast(AppLocalizations.of(context).csSelectionCut);
          break;
        case 'duplicate_sel':
          notifier.duplicateSelection();
          _toast(l10n.csSelectionDuplicated);
          break;
        case 'delete_sel':
          notifier.deleteSelection();
          break;
        case 'select_all':
          notifier.selectAll();
          break;
        case 'clear_page':
          _confirmClearPage();
          break;
        case 'select_element':
          if (tappedElement != null) notifier.selectElement(tappedElement);
          break;
        case 'copy_latex':
          if (tappedMath != null) _copyMath(tappedMath);
          break;
        case 'duplicate_element':
          if (tappedElement != null) notifier.duplicateElement(tappedElement);
          break;
        case 'delete_element':
          if (tappedElement != null) notifier.deleteElement(tappedElement);
          break;
        case 'create_symbol':
          _promptCreateSymbolFromSelection();
          break;
        case 'create_symbol_element':
          if (tappedElement != null)
            _promptCreateSymbolFromElement(tappedElement);
          break;
        case 'export_png':
          _export.exportAsPng();
          break;
        case 'export_pdf':
          _export.exportAsPdf();
          break;
      }
    });
  }

  void _promptCreateSymbolFromSelection() async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final libs = state.symbolLibraries;
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    String? selectedLibId = libs.isNotEmpty ? libs.first.id : null;

    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (ctx) => TextControllerScope(
          builder: (_, controller) => StatefulBuilder(
                builder: (ctx, setS) => AlertDialog(
                  title: Text(l10n.csCreateSymbolTitle),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: controller,
                        autofocus: true,
                        decoration: InputDecoration(
                            labelText: l10n.csSymbolNameLabel,
                            border: const OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      if (libs.isNotEmpty) ...[
                        Text(l10n.csLibraryLabel,
                            style: TextStyle(fontSize: 12, color: p.ink2)),
                        const SizedBox(height: 4),
                        DropdownButton<String>(
                          value: selectedLibId,
                          isExpanded: true,
                          items: libs
                              .map((l) => DropdownMenuItem(
                                  value: l.id, child: Text(l.name)))
                              .toList(),
                          onChanged: (v) => setS(() => selectedLibId = v),
                        ),
                      ] else
                        Text(l10n.csNoLibraryNotice,
                            style: TextStyle(fontSize: 11, color: p.ink2)),
                    ],
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(l10n.csCancel)),
                    FilledButton(
                      onPressed: () =>
                          Navigator.pop(ctx, (controller.text, selectedLibId)),
                      child: Text(l10n.csCreate),
                    ),
                  ],
                ),
              )),
    );
    if (result != null && result.$1.isNotEmpty && mounted) {
      ref.read(canvasProvider.notifier).createSymbolFromSelection(result.$1,
          targetLibId: result.$2, defaultLibraryName: l10n.chromeSymbols);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n.csSymbolCreated(result.$1)),
              duration: const Duration(seconds: 2)),
        );
      }
    }
  }

  void _promptCreateSymbolFromElement(String elementId) async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final libs = state.symbolLibraries;
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    String? selectedLibId = libs.isNotEmpty ? libs.first.id : null;

    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (ctx) => TextControllerScope(
          builder: (_, controller) => StatefulBuilder(
                builder: (ctx, setS) => AlertDialog(
                  title: Text(l10n.csCreateSymbolTitle),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: controller,
                        autofocus: true,
                        decoration: InputDecoration(
                            labelText: l10n.csSymbolNameLabel,
                            border: const OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      if (libs.isNotEmpty) ...[
                        Text(l10n.csLibraryLabel,
                            style: TextStyle(fontSize: 12, color: p.ink2)),
                        const SizedBox(height: 4),
                        DropdownButton<String>(
                          value: selectedLibId,
                          isExpanded: true,
                          items: libs
                              .map((l) => DropdownMenuItem(
                                  value: l.id, child: Text(l.name)))
                              .toList(),
                          onChanged: (v) => setS(() => selectedLibId = v),
                        ),
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(l10n.csCancel)),
                    FilledButton(
                      onPressed: () =>
                          Navigator.pop(ctx, (controller.text, selectedLibId)),
                      child: Text(l10n.csCreate),
                    ),
                  ],
                ),
              )),
    );
    if (result != null && result.$1.isNotEmpty && mounted) {
      ref.read(canvasProvider.notifier).createSymbolFromElement(
          elementId, result.$1,
          defaultLibraryName: l10n.chromeSymbols);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n.csSymbolCreated(result.$1)),
              duration: const Duration(seconds: 2)),
        );
      }
    }
  }

  void _showSymbolsDialog(Offset insertPos) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: SymbolLibraryPanel(
          insertPos: insertPos,
          onClose: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  /// Small inline confirmation toast. Keeps a short duration so it doesn't
  /// obscure the canvas.
  Future<void> _pasteInAnotherNotebook(
      BuildContext ctx, CanvasClipboard clip) async {
    // Persist the clipboard globally so the target notebook can pick it up
    ref.read(crossNotebookClipboardProvider.notifier).state = clip;

    // Navigate back to library (pop canvas)
    Navigator.of(ctx).pop();
    // The library will show a banner; user taps a notebook to open it.
    // The cross-notebook clipboard is consumed by _restoreLastPosition.
  }
}
