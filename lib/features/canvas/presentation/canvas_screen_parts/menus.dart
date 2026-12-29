part of '../canvas_screen.dart';

extension _CanvasScreenMenus on _CanvasScreenState {
  void _showMoreSheet(CanvasState state) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(canvasProvider.notifier);
    final darkPage = ref.read(appSettingsProvider).darkPage;
    // A phone's sheet keeps to one line per entry.
    final phone = isPhoneLayout(context);
    final quiet = HwThemeScope.of(context).ink2;
    ListTile tile(Widget icon, String title, String? sub, VoidCallback run,
            {bool subIsValue = false}) =>
        ListTile(
          dense: true,
          leading: icon,
          title: Text(title),
          subtitle: sub == null || phone ? null : Text(sub),
          trailing: phone && subIsValue
              ? Text(sub!, style: TextStyle(fontSize: 13, color: quiet))
              : null,
          onTap: () {
            Navigator.of(context).pop();
            run();
          },
        );
    // Same breakpoint as the top bar, which hides its Import button there.
    final compact = phone || MediaQuery.of(context).size.width < 720;
    // Groups: show, insert, page, notebook, device. Empty groups vanish.
    final groups = <List<Widget>>[
      [
        // Wide windows have it in the top bar.
        if (compact && !phone)
          tile(const HwIcon('search', size: 22), l10n.findInNotebook,
              l10n.findInNotebookSub, () => _openFind()),
        if (!state.isScratch)
          tile(const Icon(Icons.slideshow_outlined), l10n.csPresentationMode,
              l10n.csPresentationModeSub, _enterPresentationMode),
        tile(const HwIcon('laser', size: 22), l10n.chromeToolLaser,
            l10n.csLaserSub, () => _pickTool(CanvasTool.laser)),
        tile(
            Icon(darkPage
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined),
            l10n.csDarkPage,
            l10n.csDarkPageSub,
            () => ref.read(appSettingsProvider.notifier).setDarkPage(!darkPage)),
        // A side pane has no room on a phone; closing a leftover one stays.
        if (!state.isScratch &&
            (!phone || ref.read(referenceNotebookProvider) != null))
          ref.read(referenceNotebookProvider) == null
              ? tile(
                  const Icon(Icons.vertical_split_outlined),
                  l10n.csOpenBeside,
                  l10n.csOpenBesideSub,
                  () => showReferencePicker(context, ref, state.metadata.id))
              : tile(
                  const Icon(Icons.vertical_split_outlined),
                  l10n.csCloseBeside,
                  null,
                  () => ref.read(referenceNotebookProvider.notifier).state =
                      null),
        if (AppWindows.supported && !phone && !state.isScratch)
          tile(const Icon(Icons.open_in_new_rounded), l10n.winOpenNewWindow,
              l10n.winOpenNewWindowSub, () async {
            await notifier.rememberPosition();
            await AppWindows.openInNewWindow(state.metadata.id);
          }),
      ],
      [
        if (compact && !phone)
          tile(
              const Icon(Icons.attach_file_rounded),
              l10n.csImportFile,
              l10n.csImageOrPdf,
              () => _pickAndInsertImage(_visibleCenterPagePos(state))),
        if (!notifier.editBlocked && !phone)
          tile(
              const Icon(Icons.document_scanner_outlined),
              l10n.scanNotes,
              l10n.scanNotesSub,
              () => _scanNotes(_visibleCenterPagePos(state))),
        if (!notifier.editBlocked && !phone)
          tile(const HwIcon('symbol', size: 22), l10n.chromeSymbols, null,
              () => _showSymbolsDialog(_visibleCenterPagePos(state))),
      ],
      [
        tile(
            const Icon(Icons.dashboard_customize_outlined),
            l10n.csChangePaperType,
            _paperTypeLabel(l10n, state.currentPaperType),
            () => _showPaperTypePicker(state),
            subIsValue: true),
      ],
      [
        if (_ocr.isSupported)
          tile(
              const Icon(Icons.text_fields_rounded),
              l10n.csRecognizeHandwriting,
              l10n.csRecognizeHandwritingSub,
              () => _recognizeHandwriting(state)),
        tile(const HwIcon('export', size: 22), l10n.chromeExport, null,
            _export.showExportSheet),
        if (!state.isScratch && ref.read(nextcloudShareServiceProvider) != null)
          tile(const Icon(Icons.link_rounded), l10n.csShareLink,
              l10n.csShareLinkSub, () => _export.shareNotebookLink(state)),
      ],
      [
        if (PenMonitorService.isSupported)
          tile(const Icon(Icons.cast_outlined), l10n.csPenToMonitor,
              l10n.csPenToMonitorSubtitle, _showPenMonitorPicker),
        if (state.isDirty)
          tile(const Icon(Icons.save_outlined), l10n.csSaveNow, null, _save),
      ],
    ].where((g) => g.isNotEmpty).toList();
    showModalBottomSheet(
      context: context,
      // Tall enough for every entry on a 720px window; scrolls below that.
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxWidth: 640, maxHeight: MediaQuery.of(context).size.height * 0.85),
      backgroundColor: HwThemeScope.of(context).paper0,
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
            if (phone) ...[
              PhoneQuickActions(onFind: _openFind, onPickTool: _pickTool),
              const Divider(height: 9, indent: 16, endIndent: 16),
            ] else ...[
              const SizedBox(height: 12),
              Text(l10n.csMore, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
            ],
            for (var i = 0; i < groups.length; i++) ...[
              if (i > 0) const Divider(height: 9, indent: 16, endIndent: 16),
              ...groups[i],
            ],
            const SizedBox(height: 8),
          ],
        )),
      ),
    );
  }

  void _showPaperTypePicker(CanvasState state) {
    final l10n = AppLocalizations.of(context);
    // Spacing while the slider is being dragged; the page only takes it
    // when the drag ends, so a drag is one undo step.
    double? dragSpacingMm;
    showModalBottomSheet(
      context: context,
      backgroundColor: HwThemeScope.of(context).paper0,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
            builder: (ctx, setSheetState) => Consumer(
                  builder: (ctx, ref, _) {
                    final live = ref.watch(canvasProvider) ?? state;
                    final page = live.currentPage;
                    final bg = page?.layers.background;
                    final isPdf = bg?.pdfAsset != null ||
                        (page != null && hasFullPageBackground(page));
                    final paper = live.currentPaperType;
                    final notifier = ref.read(canvasProvider.notifier);
                    final allPages =
                        notifier.paperAllPages && live.pageCount > 1;
                    final spacingPt = bg != null && bg.lineSpacing > 0
                        ? bg.lineSpacing
                        : paperTypeLineSpacing(paper);
                    final spacingMm = (dragSpacingMm ?? spacingPt / ptPerMm)
                        .clamp(minLineSpacingMm, maxLineSpacingMm);
                    final p = HwThemeScope.of(ctx);
                    return SingleChildScrollView(
                        child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 12),
                        Text(l10n.csPaperType,
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        if (live.pageCount > 1)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                            child: Row(
                              children: [
                                Text(l10n.csPaperApplyTo,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: HwSegmented<bool>(
                                      key: const Key('paperScope'),
                                      segments: [
                                        HwSegment(false, l10n.csPaperThisPage),
                                        HwSegment(true, l10n.csPaperAllPages),
                                      ],
                                      selected: allPages,
                                      onChanged: (v) => setSheetState(
                                          () => notifier.paperAllPages = v),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        for (final t in PaperType.values.where((t) =>
                            isPaperTypeAvailable(t, isScratch: live.isScratch)))
                          ListTile(
                            leading: Icon(
                              paper == t
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              color: paper == t
                                  ? Theme.of(ctx).colorScheme.primary
                                  : null,
                            ),
                            title: Text(_paperTypeLabel(l10n, t)),
                            onTap: () =>
                                notifier.setPaperType(t, allPages: allPages),
                          ),
                        if (paper != PaperType.blank &&
                            !isPdf &&
                            isPaperTypeAvailable(paper,
                                isScratch: live.isScratch))
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(l10n.csLineSpacing,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600)),
                                    const Spacer(),
                                    Text(
                                        l10n.csLineSpacingMm(
                                            spacingMm.toStringAsFixed(1)),
                                        style: TextStyle(
                                            fontSize: 12, color: p.ink1)),
                                  ],
                                ),
                                Slider(
                                  min: minLineSpacingMm,
                                  max: maxLineSpacingMm,
                                  divisions:
                                      ((maxLineSpacingMm - minLineSpacingMm) *
                                              2)
                                          .round(),
                                  value: spacingMm,
                                  onChanged: (v) =>
                                      setSheetState(() => dragSpacingMm = v),
                                  onChangeEnd: (v) {
                                    notifier.setLineSpacing(v * ptPerMm,
                                        allPages: allPages);
                                    setSheetState(() => dragSpacingMm = null);
                                  },
                                ),
                              ],
                            ),
                          ),
                        // Page size stays per page: set apart from the scoped rows.
                        if (page != null &&
                            !live.isScratch &&
                            !isPdf &&
                            live.pageCount > 1)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: Divider(height: 1),
                          ),
                        if (page != null && !live.isScratch && !isPdf)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            child: PageSizePicker(
                              label: Text(l10n.pageSizeLabel,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600)),
                              size: Size(page.width, page.height),
                              onChanged: (size) =>
                                  notifier.setPageSize(size.width, size.height),
                            ),
                          ),
                      ],
                    ));
                  },
                )),
      ),
    );
  }

  String _paperTypeLabel(AppLocalizations l10n, PaperType type) {
    switch (type) {
      case PaperType.blank:
        return l10n.csPaperBlank;
      case PaperType.linedNarrow:
        return l10n.csPaperLinedNarrow;
      case PaperType.linedWide:
        return l10n.csPaperLinedWide;
      case PaperType.grid:
        return l10n.csPaperGrid;
      case PaperType.dotted:
        return l10n.csPaperDotted;
      case PaperType.cornell:
        return l10n.csPaperCornell;
      case PaperType.isometric:
        return l10n.csPaperIsometric;
      case PaperType.music:
        return l10n.csPaperMusic;
    }
  }
}
