part of '../library_screen.dart';

/// Sync state under the list, only while a server or Drive is connected.
class _FooterBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final info = _syncFooterInfo(ref, l10n);
    if (info == null) return const SizedBox.shrink();
    final (footerIcon, footerLabel) = info;
    return LayoutBuilder(builder: (ctx, c) {
      final compact = c.maxWidth < 600;
      return Container(
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 24, vertical: 10),
        decoration: BoxDecoration(
          color: p.paper1,
          border: Border(top: BorderSide(color: p.paper3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HwIcon(footerIcon, size: 14, color: p.ink2),
            const SizedBox(width: 6),
            Flexible(
              child: Text(footerLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.ink2)),
            ),
            const SizedBox(width: 4),
            const SyncRefreshButton(),
          ],
        ),
      );
    });
  }
}

/// Shown when the remote refuses writes for lack of space.
///
/// Louder than the pending-uploads line on purpose: that one resolves itself
/// in a few seconds, this one never does until the user goes and deletes
/// something. It also names where the space ran out, because on Drive the
/// quota is shared with Gmail and Photos and people don't expect that.
class _StorageFullNotice extends ConsumerWidget {
  final NotebookListNotifier notifier;
  const _StorageFullNotice({required this.notifier});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final onDrive =
        ref.watch(appSettingsProvider.select((s) => s.syncBackend)) ==
            SyncBackend.drive;

    return ValueListenableBuilder<bool>(
      valueListenable: notifier.storageFull,
      builder: (_, full, __) {
        if (!full) return const SizedBox.shrink();
        return LayoutBuilder(builder: (ctx, c) {
          final compact = c.maxWidth < 600;
          return Container(
            width: double.infinity,
            color: HwTheme.syncConflict.withValues(alpha: 0.12),
            padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 32, vertical: 12),
            child: Row(
              children: [
                const HwIcon('cloud-off', size: 16,
                    color: HwTheme.syncConflict),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        onDrive
                            ? l10n.libStorageFullDrive
                            : l10n.libStorageFullServer,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.ink0),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        onDrive
                            ? l10n.libStorageFullBody
                            : l10n.libStorageFullBodyServer,
                        style: TextStyle(
                            fontSize: 12, color: p.ink2, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}

/// Says in words how many notebooks are still queued for upload.
class _PendingUploadsNotice extends ConsumerWidget {
  final List<NotebookEntry> entries;
  const _PendingUploadsNotice({required this.entries});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kept-here and not-downloaded notebooks are never going up.
    final waiting = entries
        .where((e) => e.isLocal && !e.localOnly && !e.notOnDevice)
        .toList();
    if (waiting.isEmpty) return const SizedBox.shrink();
    final needsOpen = ref
        .read(notebookListProvider.notifier)
        .needsOpenToUpload
        .value;
    final blocked =
        waiting.where((e) => needsOpen.contains(e.metadata.id)).length;
    final unblocked =
        waiting.where((e) => !needsOpen.contains(e.metadata.id));
    final fresh = unblocked.where((e) => e.neverUploaded).toList();
    final edited = unblocked.where((e) => !e.neverUploaded).toList();

    final backend = ref.watch(appSettingsProvider.select((s) => s.syncBackend));
    // Local-only has no destination to name and nothing is queued for one.
    final remote = ref.watch(remoteStoreProvider);
    if (remote == null) return const SizedBox.shrink();

    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (ctx, c) {
      final compact = c.maxWidth < 600;
      return Container(
        width: double.infinity,
        color: p.paper2,
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 32, vertical: 10),
        child: Row(
          children: [
            const HwIcon('cloud-pending',
                size: 14, color: HwTheme.syncPending),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (fresh.isNotEmpty)
                    Text(
                      backend == SyncBackend.drive
                          ? l10n.libPendingNewDrive(fresh.length, _titles(fresh))
                          : l10n.libPendingNewServer(
                              fresh.length, _titles(fresh)),
                      style: TextStyle(fontSize: 13, color: p.ink1),
                    ),
                  if (edited.isNotEmpty)
                    Text(l10n.libPendingChanges(edited.length, _titles(edited)),
                        style: TextStyle(fontSize: 13, color: p.ink1)),
                  if (fresh.isNotEmpty || edited.isNotEmpty)
                    Text(l10n.libPendingUploadsHint,
                        style: TextStyle(fontSize: 11, color: p.ink3)),
                  if (blocked > 0) ...[
                    Text(l10n.qtNeedsOpenToUpload(blocked),
                        style: TextStyle(fontSize: 13, color: p.ink1)),
                    Text(l10n.qtNeedsOpenToUploadHint,
                        style: TextStyle(fontSize: 11, color: p.ink3)),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Up to three titles, then a count of the rest.
String _titles(List<NotebookEntry> entries) {
  final shown = entries.take(3).map((e) => e.metadata.title).join(', ');
  final more = entries.length - 3;
  return more > 0 ? '$shown +$more' : shown;
}

/// A delete that hasn't reached the remote yet: other devices still show it.
class _PendingRemoteDeletesNotice extends StatelessWidget {
  final NotebookListNotifier notifier;
  const _PendingRemoteDeletesNotice({required this.notifier});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: notifier.pendingRemoteDeletes,
      builder: (_, count, __) {
        if (count == 0) return const SizedBox.shrink();
        return LayoutBuilder(builder: (ctx, c) {
          final compact = c.maxWidth < 600;
          return Container(
            width: double.infinity,
            color: p.paper2,
            padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 32, vertical: 10),
            child: Row(
              children: [
                const HwIcon('cloud-pending',
                    size: 14, color: HwTheme.syncPending),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.libPendingRemoteDeletes(count),
                          style: TextStyle(fontSize: 13, color: p.ink1)),
                      Text(l10n.libPendingRemoteDeletesHint,
                          style: TextStyle(fontSize: 11, color: p.ink3)),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}

class _ServerUnreachableNotice extends StatelessWidget {
  final NotebookListNotifier notifier;
  const _ServerUnreachableNotice({required this.notifier});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: notifier.serverUnreachable,
      builder: (_, down, __) {
        if (!down) return const SizedBox.shrink();
        return LayoutBuilder(builder: (ctx, c) {
          final compact = c.maxWidth < 600;
          return Container(
            width: double.infinity,
            color: p.paper2,
            padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 32, vertical: 10),
            child: Row(
              children: [
                HwIcon('cloud-off', size: 14, color: p.ink3),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.libServerUnreachable,
                          style: TextStyle(fontSize: 13, color: p.ink1)),
                      Text(l10n.libServerUnreachableHint,
                          style: TextStyle(fontSize: 11, color: p.ink3)),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}

/// Hides [child] while the server is unreachable: that notice already says
/// the changes stay on this device until it is back.
class _UnlessUnreachable extends StatelessWidget {
  final NotebookListNotifier notifier;
  final Widget child;
  const _UnlessUnreachable({required this.notifier, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: notifier.serverUnreachable,
        builder: (_, down, __) => down ? const SizedBox.shrink() : child,
      );
}

class _SyncBanner extends StatelessWidget {
  final NotebookListNotifier notifier;
  const _SyncBanner({required this.notifier});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: notifier.isSyncing,
      builder: (_, syncing, __) {
        if (!syncing) return const SizedBox.shrink();
        return Material(
          color: p.paper2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
            child: ValueListenableBuilder<({int done, int total})>(
              valueListenable: notifier.syncProgress,
              builder: (_, progress, __) {
                final l10n = AppLocalizations.of(context);
                final label = progress.total == 0
                    ? l10n.libSyncingWithServer
                    : l10n.libDownloadingProgress(
                        progress.done, progress.total);
                return Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: HwSpinner(
                        strokeWidth: 2,
                        value: progress.total == 0
                            ? null
                            : progress.done / progress.total,
                        color: p.ink0,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(fontSize: 13, color: p.ink1),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Loading view shown while [notebookListProvider] is still in
/// `AsyncValue.loading` (i.e. before the very first `_loadFromLocalDb`
/// returns). On a fresh install this is the brief window between app boot
/// and the DB-read completing; afterwards the body itself takes over with
/// the [_SyncBanner] above. If sync is already in flight (rare but possible
/// on fast SSDs where DB read races sync kickoff), show progress text so
/// the user sees the work happening immediately.
class _LoadingState extends StatelessWidget {
  final NotebookListNotifier notifier;
  const _LoadingState({required this.notifier});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: notifier.isSyncing,
      builder: (_, syncing, __) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<({int done, int total})>(
                valueListenable: notifier.syncProgress,
                builder: (_, progress, __) {
                  return SizedBox(
                    width: 40,
                    height: 40,
                    child: HwSpinner(
                      value: progress.total == 0
                          ? null
                          : progress.done / progress.total,
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<({int done, int total})>(
                valueListenable: notifier.syncProgress,
                builder: (_, progress, __) {
                  final l10n = AppLocalizations.of(context);
                  final label = !syncing
                      ? l10n.libLoadingNotebooks
                      : progress.total == 0
                          ? l10n.libLoadingNotebooksFromServer
                          : l10n.libDownloadingProgress(
                              progress.done, progress.total);
                  return Text(label, style: TextStyle(color: p.ink2));
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Helpers ──────────────────────────────────────────────────────
/// Only "kept on this device" explains itself on tap.
VoidCallback? _syncTap(BuildContext context, NotebookEntry e) =>
    _syncStateOf(e) == HwSyncState.localOnly
        ? () => explainLocalOnly(context, serverless: e.serverless)
        : null;

HwSyncState _syncStateOf(NotebookEntry e) {
  // Kept here on purpose: not syncing is the desired state, not a failure.
  if (e.localOnly || e.serverless) return HwSyncState.localOnly;
  // On the remote, deliberately not here. Checked before [isLocal] so the
  // stub card never reads as "waiting to upload".
  if (e.notOnDevice) return HwSyncState.notOnDevice;
  if (e.isLocal) return HwSyncState.pending;
  return HwSyncState.ok;
}

String _coverStyleName(AppLocalizations l10n, CoverStyle style) =>
    switch (style) {
      CoverStyle.auto => l10n.libCoverStyleAuto,
      CoverStyle.plain => l10n.libCoverStylePlain,
      CoverStyle.pinstripe => l10n.libCoverStylePinstripe,
      CoverStyle.diagonal => l10n.libCoverStyleDiagonal,
      CoverStyle.polka => l10n.libCoverStylePolka,
      CoverStyle.gingham => l10n.libCoverStyleGingham,
      CoverStyle.waves => l10n.libCoverStyleWaves,
      CoverStyle.label => l10n.libCoverStyleLabel,
      CoverStyle.twoTone => l10n.libCoverStyleTwoTone,
      CoverStyle.sheen => l10n.libCoverStyleSheen,
    };

/// One pattern choice in the cover sheet, drawn in the chosen color.
class _CoverStyleSwatch extends StatelessWidget {
  final Color color;
  final CoverStyle style;
  final BackgroundTexture texture;
  final bool selected;
  const _CoverStyleSwatch({
    required this.color,
    required this.style,
    required this.texture,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: selected ? p.ink0 : Colors.transparent, width: 2),
      ),
      child: NotebookCover(
        color: color,
        title: '',
        texture: texture,
        style: style,
        width: 44,
        height: 58,
      ),
    );
  }
}
