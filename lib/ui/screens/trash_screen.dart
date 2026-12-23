import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/primitives/hw_progress.dart';

/// Lists trashed notebooks (soft-deleted, see [NotebookListNotifier.deleteNotebook])
/// with restore / delete-forever actions, and an empty-trash action. There is
/// no Riverpod stream for trash — [FileService.listTrash] is a one-shot
/// Future, so this screen re-fetches after every mutation.
class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  List<TrashEntry>? _entries;
  bool _loading = true;

  /// The trash could not be read.
  bool _failed = false;

  /// A restore or delete is running: one at a time.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    // The list stays on screen while it is read again.
    setState(() => _loading = _entries == null);
    List<TrashEntry>? entries;
    try {
      entries = await ref.read(notebookListProvider.notifier).listTrash();
    } catch (e) {
      debugPrint('[Trash] not read: $e');
    }
    if (!mounted) return;
    setState(() {
      _entries = entries ?? _entries;
      _failed = entries == null;
      _loading = false;
    });
  }

  /// Runs [work], then reads the trash again; says [done], or that it failed.
  Future<void> _run(Future<void> Function() work, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    var ok = true;
    try {
      await work();
    } catch (e) {
      debugPrint('[Trash] $e');
      ok = false;
    }
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    final text = ok ? done : l10n.setTrashActionFailed;
    if (text == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _restore(TrashEntry entry) {
    final l10n = AppLocalizations.of(context);
    return _run(
        () => ref
            .read(notebookListProvider.notifier)
            .restoreFromTrash(entry.trashId),
        done: l10n.setTrashRestored(
            entry.title.isEmpty ? l10n.nbUntitled : entry.title));
  }

  Future<void> _purge(TrashEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.setTrashPurgeTitle(
            entry.title.isEmpty ? l10n.nbUntitled : entry.title)),
        content: Text(l10n.setTrashPurgeBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.setCancel)),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: HwTheme.syncConflict),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.setTrashPurge)),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _run(() => ref
        .read(notebookListProvider.notifier)
        .purgeTrashEntry(entry.trashId));
  }

  Future<void> _emptyTrash() async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.setTrashEmptyTitle),
        content: Text(l10n.setTrashEmptyBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.setCancel)),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: HwTheme.syncConflict),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.setTrashEmpty)),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _run(() => ref.read(notebookListProvider.notifier).emptyTrash());
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _deletedAgo(AppLocalizations l10n, DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inDays >= 1) return l10n.qlTrashDeletedDays(diff.inDays);
    if (diff.inHours >= 1) return l10n.qlTrashDeletedHours(diff.inHours);
    if (diff.inMinutes >= 1) return l10n.qlTrashDeletedMinutes(diff.inMinutes);
    return l10n.qlTrashDeletedNow;
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final entries = _entries ?? const <TrashEntry>[];
    return Scaffold(
      backgroundColor: p.paper1,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: HwIcon('chevron-left', size: 20, color: p.accent),
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(l10n.setTrash,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: p.ink0)),
                  ),
                  if (entries.isNotEmpty)
                    TextButton(
                      onPressed: _busy ? null : _emptyTrash,
                      child: Text(l10n.setTrashEmpty,
                          style: TextStyle(color: HwTheme.syncConflict)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: HwSpinner())
                  : entries.isEmpty
                      ? Center(
                          child: Text(
                              _failed
                                  ? l10n.setTrashActionFailed
                                  : l10n.setTrashEmptyState,
                              style: TextStyle(fontSize: 14, color: p.ink2)))
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) =>
                              Divider(color: p.paper2, height: 1),
                          itemBuilder: (_, i) {
                            final entry = entries[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Color(entry.coverColor)
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Icon(Icons.description_outlined,
                                        size: 18, color: Color(entry.coverColor)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(entry.title.isEmpty ? l10n.nbUntitled : entry.title,
                                            style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: p.ink0)),
                                        const SizedBox(height: 2),
                                        Text(
                                            _deletedAgo(l10n, entry.deletedAt),
                                            style: TextStyle(
                                                fontSize: 12, color: p.ink2)),
                                      ],
                                    ),
                                  ),
                                  Text(
                                      _formatSize(
                                          entry.meta?['file_size'] as int?),
                                      style:
                                          TextStyle(fontSize: 12, color: p.ink2)),
                                  const SizedBox(width: 12),
                                  HwButton(
                                      label: l10n.setTrashRestore,
                                      style: HwButtonStyle.solid,
                                      onPressed:
                                          _busy ? null : () => _restore(entry)),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: HwIcon('trash', size: 16, color: p.ink2),
                                    tooltip: l10n.setTrashPurge,
                                    onPressed:
                                        _busy ? null : () => _purge(entry),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
