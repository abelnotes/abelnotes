import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Full-screen conflict resolver showing local vs remote pages
/// side-by-side with rendered previews. User picks per-page.
class ConflictResolutionScreen extends ConsumerStatefulWidget {
  const ConflictResolutionScreen({super.key});

  @override
  ConsumerState<ConflictResolutionScreen> createState() =>
      _ConflictResolutionScreenState();
}

class _ConflictResolutionScreenState
    extends ConsumerState<ConflictResolutionScreen> {
  /// Per-page choice: true = keep local, false = accept remote, null = undecided
  final Map<String, bool> _choices = {};
  int _currentConflictIndex = 0;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final conflicts = ref.watch(
      canvasProvider.select((s) => s?.pendingConflicts ?? []),
    );
    if (conflicts.isEmpty) {
      // Conflicts were resolved/dismissed externally — show nothing.
      // The explicit Navigator.pop() in _applyChoices / _confirmDismiss
      // handles navigation; no auto-pop here to avoid double-pop.
      return const SizedBox.shrink();
    }

    if (_currentConflictIndex >= conflicts.length) {
      _currentConflictIndex = conflicts.length - 1;
    }
    final conflict = conflicts[_currentConflictIndex];
    final choice = _choices[conflict.fileName];

    return Scaffold(
      backgroundColor: p.paper1,
      appBar: AppBar(
        backgroundColor: p.paper0,
        elevation: 0,
        // Tooltip + a11y label make it clear this is "decide later", not
        // "discard everything" — bare close icon on a dark conflict screen
        // is easy to misread as a destructive cancel.
        leading: IconButton(
          icon: Icon(Icons.close, color: p.ink1),
          tooltip: l10n.confDecideLater,
          onPressed: () => _confirmDismiss(context, conflicts),
        ),
        title: Text(
          conflict.isDeletion
              ? l10n.confTitlePageDeletedElsewhere(conflict.pageNumber)
              : l10n.confTitleConflictPage(conflict.pageNumber),
          style: TextStyle(
            color: p.ink0,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: [
          if (conflicts.length > 1)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '${_currentConflictIndex + 1}/${conflicts.length}',
                  style: TextStyle(color: p.ink2, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Chapter / page header ──
          if (conflict.chapterName != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              color: p.paper0,
              child: Text(
                conflict.chapterName!,
                style: TextStyle(color: p.ink1, fontSize: 12),
              ),
            ),

          // ── Element count diff bar (only meaningful for edit-vs-edit) ──
          if (!conflict.isDeletion) _DiffSummaryBar(conflict: conflict),

          // ── Deletion-conflict explainer banner ──
          if (conflict.isDeletion)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Color(0xFFD97706), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.confDeletionExplainer,
                      style: TextStyle(
                          color: p.ink1, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),

          // ── Choice cards ──
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  // KEEP (local) — shows the user's actual page
                  Expanded(
                    child: _VersionCard(
                      label: conflict.isDeletion
                          ? l10n.confKeepPage
                          : l10n.confLocalYours,
                      sublabel: _modifiedLabel(conflict.localPage.modifiedAt),
                      page: conflict.localPage,
                      imageCache: conflict.localImageCache,
                      selected: choice == true,
                      accentColor: p.accent,
                      onTap: () => setState(() {
                        _choices[conflict.fileName] = true;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // REMOTE / DELETE
                  Expanded(
                    child: conflict.isDeletion
                        ? _DeleteCard(
                            selected: choice == false,
                            onTap: () => setState(() {
                              _choices[conflict.fileName] = false;
                            }),
                          )
                        : _VersionCard(
                            label: l10n.confRemoteOtherDevice,
                            sublabel:
                                _modifiedLabel(conflict.remotePage.modifiedAt),
                            page: conflict.remotePage,
                            imageCache: conflict.remoteImageCache,
                            selected: choice == false,
                            accentColor: p.accent,
                            onTap: () => setState(() {
                              _choices[conflict.fileName] = false;
                            }),
                          ),
                  ),
                ],
              ),
            ),
          ),

          // ── Navigation + confirm buttons ──
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Bulk action buttons (for many conflicts)
                  if (conflicts.length > 3)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.phone_android, size: 15),
                              label: Text(l10n.confKeepAllLocal, style: const TextStyle(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.accent,
                                side: BorderSide(color: p.accent, width: 0.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                              onPressed: () => setState(() {
                                for (final c in conflicts) {
                                  _choices[c.fileName] = true;
                                }
                              }),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.cloud_outlined, size: 15),
                              label: Text(l10n.confAcceptAllRemote, style: const TextStyle(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.accent,
                                side: BorderSide(color: p.accent, width: 0.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                              onPressed: () => setState(() {
                                for (final c in conflicts) {
                                  _choices[c.fileName] = false;
                                }
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  // Page navigation
                  if (conflicts.length > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: l10n.chromePrevPage,
                          icon: Icon(Icons.chevron_left, color: p.ink2),
                          onPressed: _currentConflictIndex > 0
                              ? () => setState(() => _currentConflictIndex--)
                              : null,
                        ),
                        // Compact indicator: number + progress instead of individual dots
                        GestureDetector(
                          onTap: () => _showJumpToDialog(context, conflicts),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: p.paper2,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              l10n.confProgressIndicator(
                                  _currentConflictIndex + 1,
                                  conflicts.length,
                                  _choices.length),
                              style: TextStyle(color: p.ink1, fontSize: 13),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.chromeNextPage,
                          icon: Icon(Icons.chevron_right, color: p.ink2),
                          onPressed: _currentConflictIndex < conflicts.length - 1
                              ? () => setState(() => _currentConflictIndex++)
                              : null,
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  // Confirm button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _allDecided(conflicts)
                          ? () => _applyChoices(conflicts)
                          : null,
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(
                        _allDecided(conflicts)
                            ? l10n.confApplyChoices
                            : l10n.confDecidedProgress(
                                _choices.length, conflicts.length),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accent,
                        disabledBackgroundColor: p.paper3,
                        foregroundColor: p.onAccent,
                        disabledForegroundColor: p.ink2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _allDecided(List<PageConflict> conflicts) =>
      _choices.length == conflicts.length;

  /// Jump-to dialog: scrollable list of all conflicts for quick navigation.
  void _showJumpToDialog(BuildContext ctx, List<PageConflict> conflicts) {
    final l10n = AppLocalizations.of(ctx);
    final p = HwThemeScope.of(ctx);
    showModalBottomSheet(
      context: ctx,
      backgroundColor: p.paper0,
      shape: hwEinkShape(ctx, const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      )),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Text(l10n.confJumpToConflict,
                      style: TextStyle(color: p.ink0, fontSize: 15, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(l10n.confJumpDecidedCount(_choices.length, conflicts.length),
                      style: TextStyle(color: p.ink2, fontSize: 12)),
                ],
              ),
            ),
            Divider(color: p.paper3, height: 1),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.4,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: conflicts.length,
                itemBuilder: (_, i) {
                  final c = conflicts[i];
                  final decided = _choices.containsKey(c.fileName);
                  final choice = _choices[c.fileName];
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      decided
                          ? (choice == true ? Icons.phone_android : Icons.cloud_done)
                          : Icons.help_outline,
                      color: decided
                          ? (choice == true ? p.accent : p.accent)
                          : p.ink3,
                      size: 20,
                    ),
                    title: Text(
                      c.chapterName != null
                          ? l10n.confJumpItemPageWithChapter(
                              c.pageNumber, c.chapterName!)
                          : l10n.confJumpItemPage(c.pageNumber),
                      style: TextStyle(
                        color: i == _currentConflictIndex ? p.ink0 : p.ink1,
                        fontSize: 13,
                        fontWeight: i == _currentConflictIndex ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: i == _currentConflictIndex
                        ? Icon(Icons.arrow_forward_ios, color: p.ink2, size: 14)
                        : null,
                    onTap: () {
                      setState(() => _currentConflictIndex = i);
                      Navigator.of(ctx).pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _applyChoices(List<PageConflict> conflicts) {
    final resolutions = <String, bool>{};
    for (final c in conflicts) {
      resolutions[c.fileName] = _choices[c.fileName] ?? true; // default local
    }
    ref.read(canvasProvider.notifier).resolveConflicts(resolutions);
    Navigator.of(context).pop();
  }

  void _confirmDismiss(BuildContext ctx, List<PageConflict> conflicts) {
    final l10n = AppLocalizations.of(ctx);
    final p = HwThemeScope.of(ctx);
    if (_choices.isEmpty) {
      // No choices made — keep local for all
      ref.read(canvasProvider.notifier).dismissConflicts();
      Navigator.of(ctx).pop();
      return;
    }
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: p.paper0,
        title: Text(
          l10n.confDismissDialogTitle,
          style: TextStyle(color: p.ink0, fontSize: 16),
        ),
        content: Text(
          l10n.confDismissDialogBody,
          style: TextStyle(color: p.ink1, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.confContinue),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(canvasProvider.notifier).dismissConflicts();
              Navigator.of(context).pop();
            },
            child: Text(l10n.confCancel,
                style: const TextStyle(color: HwTheme.syncConflict)),
          ),
        ],
      ),
    );
  }

  String _modifiedLabel(DateTime? dt) {
    if (dt == null) return '';
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return l10n.confModifiedJustNow;
    if (diff.inMinutes < 60) return l10n.confModifiedMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.confModifiedHoursAgo(diff.inHours);
    final at = dt.toLocal();
    return '${at.day}/${at.month} ${at.hour}:${at.minute.toString().padLeft(2, '0')}';
  }
}

// ═══════════════════════════════════════════════════════════════
//  DIFF SUMMARY BAR
// ═══════════════════════════════════════════════════════════════

class _DiffSummaryBar extends StatelessWidget {
  final PageConflict conflict;
  const _DiffSummaryBar({required this.conflict});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final localCounts = _countElements(conflict.localPage);
    final remoteCounts = _countElements(conflict.remotePage);
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      color: p.paper0,
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 4,
        children: [
          _DiffChip(Icons.gesture, l10n.quDiffStrokes, localCounts.strokes, remoteCounts.strokes),
          _DiffChip(Icons.image_outlined, l10n.quDiffImages, localCounts.images, remoteCounts.images),
          _DiffChip(Icons.crop_square, l10n.quDiffShapes, localCounts.shapes, remoteCounts.shapes),
          _DiffChip(Icons.text_fields, l10n.quDiffTexts, localCounts.texts, remoteCounts.texts),
        ],
      ),
    );
  }

  _ElementCounts _countElements(PageData page) {
    var s = 0, i = 0, sh = 0, t = 0;
    for (final el in page.layers.content) {
      el.map(unknown: (_) => 0, stroke: (_) => s++, image: (_) => i++, shape: (_) => sh++, text: (_) => t++, math: (_) => 0);
    }
    return _ElementCounts(s, i, sh, t);
  }
}

class _ElementCounts {
  final int strokes, images, shapes, texts;
  const _ElementCounts(this.strokes, this.images, this.shapes, this.texts);
}

class _DiffChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final int localCount;
  final int remoteCount;

  const _DiffChip(this.icon, this.label, this.localCount, this.remoteCount);

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final diff = remoteCount - localCount;
    final color = diff == 0
        ? p.ink2
        : diff > 0
            ? HwTheme.syncOk
            : HwTheme.syncConflict;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: p.ink2, size: 14),
        const SizedBox(width: 4),
        Text(
          '$localCount',
          style: TextStyle(color: p.accent, fontSize: 11, fontWeight: FontWeight.w600),
        ),
        Text(' / ', style: TextStyle(color: p.ink3, fontSize: 11)),
        Text(
          '$remoteCount',
          style: TextStyle(color: p.ink1, fontSize: 11, fontWeight: FontWeight.w600),
        ),
        if (diff != 0) ...[
          const SizedBox(width: 2),
          Text(
            diff > 0 ? '+$diff' : '$diff',
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  SELECTABLE CARD — one choice tile (local / remote / delete)
// ═══════════════════════════════════════════════════════════════

/// A selectable choice tile: animated bordered container with a header
/// (radio/check icon + label + optional sublabel tinted by [accentColor])
/// and an arbitrary [preview] body. Shared by the keep/remote/delete cards.
class _SelectableCard extends StatelessWidget {
  final String label;
  final String sublabel;
  final Color accentColor;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  const _SelectableCard({
    required this.label,
    this.sublabel = '',
    required this.accentColor,
    required this.selected,
    required this.onTap,
    required this.preview,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accentColor : p.paper3,
            width: selected ? 2.5 : 1,
          ),
          color: selected
              ? accentColor.withValues(alpha: 0.08)
              : p.paper0,
        ),
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? accentColor.withValues(alpha: 0.12)
                    : p.paper2,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
              ),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.check_circle : Icons.radio_button_off,
                    color: selected ? accentColor : p.ink3,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            color: selected ? accentColor : p.ink1,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (sublabel.isNotEmpty)
                          Text(
                            sublabel,
                            style: TextStyle(color: p.ink2, fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Body / preview
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(13)),
                child: preview,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  VERSION CARD — renders one side (local or remote)
// ═══════════════════════════════════════════════════════════════

class _VersionCard extends StatelessWidget {
  final String label;
  final String sublabel;
  final PageData page;
  final Map<String, ui.Image> imageCache;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  const _VersionCard({
    required this.label,
    required this.sublabel,
    required this.page,
    required this.imageCache,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _SelectableCard(
      label: label,
      sublabel: sublabel,
      accentColor: accentColor,
      selected: selected,
      onTap: onTap,
      preview: _PagePreview(page: page, imageCache: imageCache),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  DELETE CARD — the "accept the remote deletion" choice
// ═══════════════════════════════════════════════════════════════

class _DeleteCard extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;

  const _DeleteCard({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return _SelectableCard(
      label: l10n.confDeletePage,
      accentColor: HwTheme.syncConflict,
      selected: selected,
      onTap: onTap,
      preview: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline, color: p.ink3, size: 44),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                l10n.confAsOnOtherDevice,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.ink2, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  PAGE PREVIEW — renders page using CanvasRenderEngine
// ═══════════════════════════════════════════════════════════════

class _PagePreview extends StatelessWidget {
  final PageData page;
  final Map<String, ui.Image> imageCache;

  const _PagePreview({required this.page, required this.imageCache});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: CanvasRenderEngine(
            pageData: page,
            zoom: 1.0,
            panOffset: Offset.zero,
            imageCache: imageCache,
          ),
        );
      },
    );
  }
}
