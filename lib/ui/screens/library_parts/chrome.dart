part of '../library_screen.dart';

// ─── Folder filter chips ─────────────────────────────────────────
/// Horizontal scroller: "Tutti" + one chip per user folder. Long-press a
/// folder chip for rename/delete — "Tutti" has no such affordance since it
/// isn't a real folder.
/// Rename/delete actions for a folder (long-press or right click).
Future<void> _showFolderMenu(
  BuildContext context,
  NotebookFolder folder, {
  required ValueChanged<NotebookFolder> onRename,
  required ValueChanged<NotebookFolder> onDelete,
}) async {
  final l10n = AppLocalizations.of(context);
  final p = HwThemeScope.of(context);
  Widget row(String icon, String label, Color color, String value, BuildContext ctx) =>
      InkWell(
        onTap: () => Navigator.of(ctx).pop(value),
        borderRadius: BorderRadius.circular(HwTheme.rMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(children: [
            HwIcon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Expanded(
                child: Text(label,
                    style: HwType.callout.copyWith(color: color, fontSize: 15))),
          ]),
        ),
      );
  final action = await showScrollableSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: BoxDecoration(
        color: p.paper0,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(HwTheme.rXl)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                  color: p.paper3, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 12),
          row('pen', l10n.libRenameFolder, p.ink0, 'rename', ctx),
          row('trash', l10n.libDeleteFolder, HwTheme.syncConflict, 'delete', ctx),
        ],
      ),
    ),
  );
  if (action == 'rename') onRename(folder);
  if (action == 'delete') onDelete(folder);
}

class _FolderChipRow extends StatelessWidget {
  final List<NotebookFolder> folders;
  final String? selectedFolderId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onCreate;
  final ValueChanged<NotebookFolder> onRename;
  final ValueChanged<NotebookFolder> onDelete;

  const _FolderChipRow({
    required this.folders,
    required this.selectedFolderId,
    required this.onSelect,
    required this.onCreate,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        children: [
          _chip(context,
              label: l10n.libAllNotebooks,
              selected: selectedFolderId == null,
              onTap: () => onSelect(null)),
          for (final folder in folders)
            GestureDetector(
              onLongPress: () => _showFolderMenu(context, folder,
                  onRename: onRename, onDelete: onDelete),
              onSecondaryTap: () => _showFolderMenu(context, folder,
                  onRename: onRename, onDelete: onDelete),
              child: _chip(context,
                  label: folder.name,
                  selected: selectedFolderId == folder.id,
                  onTap: () => onSelect(folder.id)),
            ),
          _addChip(context),
        ],
      ),
    );
  }

  Widget _addChip(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Tooltip(
      message: AppLocalizations.of(context).libNewFolder,
      child: GestureDetector(
        onTap: onCreate,
        child: HwPressable(
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: p.paper2, shape: BoxShape.circle),
            child: Center(child: HwIcon('plus', size: 16, color: p.ink1)),
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context,
      {required String label,
      required bool selected,
      required VoidCallback onTap}) {
    final p = HwThemeScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: HwPressable(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? p.accentSoft : p.paper2,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(label,
                style: TextStyle(
                  fontSize: 13.5,
                  color: selected ? p.accentDeep : p.ink1,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                )),
          ),
        ),
      ),
    );
  }
}

/// Wide-window navigation: folders with counts, trash, settings, sync state.
class _Sidebar extends ConsumerWidget {
  final List<NotebookFolder> folders;
  final List<NotebookEntry> entries;
  final Map<String, String> folderOf;
  final String? selectedFolderId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onCreateFolder;
  final ValueChanged<NotebookFolder> onRenameFolder;
  final ValueChanged<NotebookFolder> onDeleteFolder;
  final VoidCallback onTrash;
  final VoidCallback onSettings;

  const _Sidebar({
    required this.folders,
    required this.entries,
    required this.folderOf,
    required this.selectedFolderId,
    required this.onSelect,
    required this.onCreateFolder,
    required this.onRenameFolder,
    required this.onDeleteFolder,
    required this.onTrash,
    required this.onSettings,
  });

  static const width = 248.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final syncInfo = _syncFooterInfo(ref, l10n);
    int countIn(String id) =>
        entries.where((e) => folderOf[e.metadata.id] == id).length;
    return Container(
      width: width,
      decoration: BoxDecoration(
        // Heavier material than the content: separates structure from content.
        color: Color.alphaBlend(p.ink0.withValues(alpha: 0.035), p.paper1),
        border: Border(right: BorderSide(color: p.paper3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 18),
            child: Row(children: [
              Image.asset('assets/branding/logo.png', width: 26, height: 26),
              const SizedBox(width: 10),
              Flexible(
                child: Text(l10n.libAppName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HwType.title.copyWith(
                        color: p.ink0, fontSize: 17, letterSpacing: -0.25)),
              ),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                _SideItem(
                  icon: 'pages',
                  label: l10n.libAllNotebooks,
                  count: entries.length,
                  selected: selectedFolderId == null,
                  onTap: () => onSelect(null),
                ),
                for (final f in folders)
                  _SideItem(
                    icon: 'folder',
                    label: f.name,
                    count: countIn(f.id),
                    selected: selectedFolderId == f.id,
                    onTap: () => onSelect(f.id),
                    onMenu: () => _showFolderMenu(context, f,
                        onRename: onRenameFolder, onDelete: onDeleteFolder),
                  ),
                _SideItem(
                  icon: 'plus',
                  label: l10n.libNewFolder,
                  muted: true,
                  onTap: onCreateFolder,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(children: [
              _SideItem(icon: 'trash', label: l10n.setTrash, onTap: onTrash),
              _SideItem(
                  icon: 'settings',
                  label: l10n.setSettingsTitle,
                  onTap: onSettings),
            ]),
          ),
          if (syncInfo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 14),
              child: Row(children: [
                HwIcon(syncInfo.$1, size: 15, color: p.ink2),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(syncInfo.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HwType.footnote.copyWith(color: p.ink2)),
                ),
                const SyncRefreshButton(),
              ]),
            ),
        ],
      ),
    );
  }
}

class _SideItem extends StatefulWidget {
  final String icon;
  final String label;
  final int? count;
  final bool selected;
  final bool muted;
  final VoidCallback onTap;
  final VoidCallback? onMenu;

  const _SideItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count,
    this.selected = false,
    this.muted = false,
    this.onMenu,
  });

  @override
  State<_SideItem> createState() => _SideItemState();
}

class _SideItemState extends State<_SideItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final sel = widget.selected;
    final fg = sel ? p.accentDeep : (widget.muted ? p.ink2 : p.ink0);
    return Semantics(
      button: true,
      selected: sel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onMenu,
          onSecondaryTap: widget.onMenu,
          child: Container(
            margin: const EdgeInsets.only(bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: sel
                  ? p.accentSoft
                  : _hover
                      ? p.ink0.withValues(alpha: 0.05)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(HwTheme.rSm + 1),
            ),
            child: Row(children: [
              HwIcon(widget.icon,
                  size: 17, color: sel ? p.accent : p.ink2),
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                        color: fg)),
              ),
              if (widget.count != null)
                Text('${widget.count}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: sel ? p.accentDeep : p.ink3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
            ]),
          ),
        ),
      ),
    );
  }
}

// Not `offset`: crossing the sidebar width (rotating an iPad) rebuilds the
// list, and for one frame two scroll views share the controller.
double _scrollY(ScrollController c) =>
    c.hasClients ? c.positions.last.pixels : 0.0;

/// Folder name + count; fades as it scrolls under the bar, where the
/// inline title takes over.
class _LargeTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final ScrollController scroll;
  final double hPad;

  const _LargeTitle({
    required this.title,
    required this.subtitle,
    required this.scroll,
    required this.hPad,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, child) {
        final y = _scrollY(scroll);
        return Opacity(
            opacity: (1 - (y - 4) / 28).clamp(0.0, 1.0), child: child);
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(hPad, 2, hPad, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HwType.largeTitle.copyWith(color: p.ink0)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: HwType.footnote.copyWith(color: p.ink2, fontSize: 13.5)),
          ],
        ),
      ),
    );
  }
}

/// Icon and name of the connected sync target, or null while local-only.
(String, String)? _syncFooterInfo(WidgetRef ref, AppLocalizations l10n) {
  final backend = ref.watch(appSettingsProvider.select((s) => s.syncBackend));
  if (ref.watch(remoteStoreProvider) == null) return null;
  return backend == SyncBackend.drive
      ? ('cloud-check', l10n.setSyncDriveTitle)
      : ('cloud-check', l10n.onbNextcloudPill);
}

// ─── Top bar ─────────────────────────────────────────────────────
/// Floats over the list: clear at rest, glass once content slides under it.
class _TopBar extends StatelessWidget {
  static const double height = 60;

  final ScrollController scroll;
  final String title;
  final bool wide;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final bool gridView;
  final ValueChanged<bool> onViewToggle;
  final VoidCallback onSortTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onImportTap;
  final VoidCallback onNewNotebook;
  final VoidCallback onNewSketch;
  final String sortLabel;

  const _TopBar({
    required this.scroll,
    required this.title,
    required this.wide,
    required this.searchController,
    required this.onSearchChanged,
    required this.gridView,
    required this.onViewToggle,
    required this.onSortTap,
    required this.onSettingsTap,
    required this.onImportTap,
    required this.onNewNotebook,
    required this.onNewSketch,
    required this.sortLabel,
  });

  /// The one place to create things: notebook, sketch, or import a file.
  Future<void> _newMenu(BuildContext anchor) async {
    final l10n = AppLocalizations.of(anchor);
    final box = anchor.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(anchor).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final rect = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    PopupMenuItem<VoidCallback> item(String icon, String label, VoidCallback run,
            [String? sub]) =>
        PopupMenuItem(
          value: run,
          // Room for the subtitle that tells notebook from sketch.
          height: sub == null ? kMinInteractiveDimension : 56,
          child: Row(children: [
            HwIcon(icon, size: 16),
            const SizedBox(width: 12),
            if (sub == null)
              Flexible(child: Text(label))
            else
              Flexible(
                  child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  Text(sub,
                      style: TextStyle(
                          fontSize: 12,
                          color: HwThemeScope.of(anchor).ink2)),
                ],
              )),
          ]),
        );
    final run = await showMenu<VoidCallback>(
      context: anchor,
      position: RelativeRect.fromRect(
          Rect.fromLTWH(rect.left, rect.bottom + 4, rect.width, 0),
          Offset.zero & overlay.size),
      shape: hwEinkShape(anchor, RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      items: [
        item('pages', l10n.libNewNotebook, onNewNotebook, l10n.libNewNotebookSub),
        item('pen', l10n.libNewSketch, onNewSketch, l10n.libNewSketchSub),
        const PopupMenuDivider(),
        item('export', l10n.libImportNotebookMenu, onImportTap),
      ],
    );
    run?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (ctx, c) {
      final isCompact = c.maxWidth < 640;
      final iconOnly = !isCompact && c.maxWidth < 980;
      final hPad = isCompact ? 12.0 : (wide ? 24.0 : 20.0);
      final row = Row(
        children: [
          if (isCompact)
            Expanded(
              child: HwTextField(
                controller: searchController,
                hint: l10n.libSearchHintShort,
                leading: const HwIcon('search', size: 16),
                onChanged: onSearchChanged,
                width: double.infinity,
              ),
            )
          else ...[
            Expanded(
              child: AnimatedBuilder(
                animation: scroll,
                builder: (_, child) {
                  final y = _scrollY(scroll);
                  return Opacity(
                      opacity: ((y - 28) / 18).clamp(0.0, 1.0), child: child);
                },
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HwType.headline.copyWith(color: p.ink0, fontSize: 16)),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: HwTextField(
                controller: searchController,
                hint: l10n.libSearchHintNotebooks,
                leading: const HwIcon('search', size: 16),
                onChanged: onSearchChanged,
                width: double.infinity,
              ),
            ),
            const SizedBox(width: 10),
            _ViewToggle(gridView: gridView, onChanged: onViewToggle),
            const SizedBox(width: 6),
            if (iconOnly)
              HwButton.icon(
                  icon: const HwIcon('sort', size: 16),
                  tooltip: l10n.libSortWithLabel(sortLabel),
                  onPressed: onSortTap)
            else
              HwButton(
                leading: const HwIcon('sort', size: 16),
                label: sortLabel,
                onPressed: onSortTap,
              ),
            const SizedBox(width: 6),
            Builder(
              builder: (b) => HwButton(
                leading: const HwIcon('plus', size: 16),
                label: l10n.libNew,
                style: HwButtonStyle.primary,
                onPressed: () => _newMenu(b),
              ),
            ),
            if (!wide)
              HwButton.icon(
                  icon: const HwIcon('settings', size: 16),
                  tooltip: l10n.libSettingsTooltip,
                  onPressed: onSettingsTap),
          ],
          if (isCompact) ...[
            const SizedBox(width: 6),
            Builder(
              builder: (b) => HwButton.icon(
                icon: const HwIcon('plus', size: 16),
                tooltip: l10n.libNew,
                style: HwButtonStyle.primary,
                onPressed: () => _newMenu(b),
              ),
            ),
            const SizedBox(width: 4),
            HwButton.icon(
              icon: const HwIcon('more', size: 18),
              tooltip: l10n.libMoreTooltip,
              onPressed: () => _compactMenu(ctx),
            ),
          ],
        ],
      );
      return AnimatedBuilder(
        animation: scroll,
        builder: (_, child) {
          final y = _scrollY(scroll);
          final edge = (y / 20).clamp(0.0, 1.0);
          if (edge == 0) return child!;
          // E-ink: solid bar with a hairline, no fade-in.
          if (p.eink) {
            return DecoratedBox(
              decoration: BoxDecoration(
                color: p.paper1,
                border: Border(bottom: BorderSide(color: p.ink0)),
              ),
              child: child,
            );
          }
          // Web: fill only, no blur (see HwGlass).
          if (kIsWeb) {
            return DecoratedBox(
              decoration: BoxDecoration(
                color: Color.alphaBlend(p.glass, p.paper1)
                    .withValues(alpha: edge),
                border: Border(
                    bottom: BorderSide(
                        color: p.glassLine
                            .withValues(alpha: p.glassLine.a * edge))),
              ),
              child: child,
            );
          }
          // Materialize: blur and fill grow together with the scroll.
          return ClipRect(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20 * edge, sigmaY: 20 * edge),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.glass.withValues(alpha: p.glass.a * edge),
                  border: Border(
                      bottom: BorderSide(
                          color: p.glassLine.withValues(
                              alpha: p.glassLine.a * edge))),
                ),
                child: child,
              ),
            ),
          );
        },
        child: SizedBox(
          height: height,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: row,
          ),
        ),
      );
    });
  }

  Future<void> _compactMenu(BuildContext context) async {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await showScrollableSheet<void>(
        context: context,
        backgroundColor: p.paper0,
        shape: hwEinkShape(context, const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(HwTheme.rXl)),
        )),
        builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: HwIcon(gridView ? 'list' : 'grid', size: 18),
              title: Text(gridView ? l10n.libViewAsList : l10n.libViewAsGrid),
              onTap: () {
                Navigator.of(ctx).pop();
                onViewToggle(!gridView);
              },
            ),
            ListTile(
              leading: const HwIcon('sort', size: 18),
              title: Text(l10n.libSortWithLabel(sortLabel)),
              onTap: () {
                Navigator.of(ctx).pop();
                onSortTap();
              },
            ),
            const Divider(),
            ListTile(
              leading: const HwIcon('settings', size: 18),
              title: Text(l10n.libSettingsTooltip),
              onTap: () {
                Navigator.of(ctx).pop();
                onSettingsTap();
              },
            ),
          ],
        ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.libErrorGeneric(e.toString()))),
      );
    }
  }
}

/// Grid/list segmented control; the thumb slides on a spring.
class _ViewToggle extends StatelessWidget {
  final bool gridView;
  final ValueChanged<bool> onChanged;
  const _ViewToggle({required this.gridView, required this.onChanged});

  static const _seg = 34.0;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    Widget seg(String icon, bool value) => Tooltip(
          message: value
              ? AppLocalizations.of(context).libViewAsGrid
              : AppLocalizations.of(context).libViewAsList,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(value),
              child: SizedBox(
                width: _seg,
                height: 28,
                child: Center(
                  child: HwIcon(icon,
                      size: 16, color: gridView == value ? p.ink0 : p.ink2),
                ),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.paper2,
        borderRadius: BorderRadius.circular(HwTheme.rSm + 2),
      ),
      child: Stack(children: [
        HwSpringOffset(
          offset: Offset(gridView ? 0 : _seg, 0),
          child: Container(
            width: _seg,
            height: 28,
            decoration: BoxDecoration(
              color: p.isDark ? p.paper3 : p.paper0,
              borderRadius: BorderRadius.circular(HwTheme.rSm),
              border: hwEinkBorder(p),
              boxShadow: hwShadow1(p),
            ),
          ),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: [
          seg('grid', true),
          seg('list', false),
        ]),
      ]),
    );
  }
}
