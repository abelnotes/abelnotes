import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/screens/settings_screen.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/features/sync/drive_connect.dart';

/// Sessions that added content before the nudge shows, and how long a
/// dismissal keeps it away.
const int kBackupNudgeSessions = 3;
const Duration kBackupNudgeRepeat = Duration(days: 30);

/// Whether to suggest a backup: only after a few sessions that wrote
/// something, never while connected, and at most once per month after a
/// dismissal.
bool shouldShowBackupNudge({
  required bool connected,
  required int contentSessions,
  required int? dismissedAtMs,
  required int nowMs,
}) {
  if (connected || contentSessions < kBackupNudgeSessions) return false;
  if (dismissedAtMs == null) return true;
  return nowMs - dismissedAtMs >= kBackupNudgeRepeat.inMilliseconds;
}

/// Whether [BackupNudge] is on screen now (other nudges wait their turn).
bool isBackupNudgeShown(WidgetRef ref, int nowMs) {
  final connected = ref.watch(credentialsProvider) != null ||
      ref.watch(remoteStoreProvider) != null;
  final s = ref.watch(appSettingsProvider);
  return shouldShowBackupNudge(
      connected: connected,
      contentSessions: s.contentSessions,
      dismissedAtMs: s.backupNudgeDismissedAt,
      nowMs: nowMs);
}

/// The library's one reminder to connect Drive or Nextcloud.
class BackupNudge extends ConsumerWidget {
  const BackupNudge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Credentials outlive the active backend, so check both.
    final connected = ref.watch(credentialsProvider) != null ||
        ref.watch(remoteStoreProvider) != null;
    final sessions = ref.watch(appSettingsProvider.select((s) => s.contentSessions));
    final dismissedAt =
        ref.watch(appSettingsProvider.select((s) => s.backupNudgeDismissedAt));
    if (!shouldShowBackupNudge(
      connected: connected,
      contentSessions: sessions,
      dismissedAtMs: dismissedAt,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    )) {
      return const SizedBox.shrink();
    }
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (ctx, c) {
      final compact = c.maxWidth < 600;
      return Container(
        width: double.infinity,
        color: p.paper2,
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 32, vertical: 8),
        child: Row(children: [
          HwIcon('cloud', size: 16, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                driveOffered ? l10n.backupNudgeTitle : l10n.backupNudgeTitleFoss,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: p.ink0)),
          ),
          const SizedBox(width: 8),
          HwButton(
            label: l10n.setConnect,
            style: HwButtonStyle.primary,
            dense: true,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const SettingsScreenV2(initialSection: 'sync'))),
          ),
          IconButton(
            tooltip: l10n.rcbDismiss,
            visualDensity: VisualDensity.compact,
            icon: HwIcon('x', size: 14, color: p.ink2),
            onPressed: () =>
                ref.read(appSettingsProvider.notifier).dismissBackupNudge(),
          ),
        ]),
      );
    });
  }
}
