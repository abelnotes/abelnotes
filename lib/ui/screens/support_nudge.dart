import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/features/app_update/update_card.dart';
import 'package:abelnotes/features/app_update/whats_new.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/screens/backup_nudge.dart';
import 'package:abelnotes/ui/screens/support_sketch.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Builds that may link to GitHub Sponsors: web, flatpak, AUR, .deb. Store
/// builds (Play, Microsoft) leave it off: their payment rules forbid it.
const bool kSponsorLink = bool.fromEnvironment('ABEL_SPONSOR_LINK');

final sponsorUrl = Uri.parse('https://github.com/sponsors/abelnotes');

const int kSupportNudgeSessions = 10;
const Duration kSupportNudgeRepeat = Duration(days: 120);

/// Whether to ask for support: only in builds that may link, after real use,
/// never beside the backup reminder, at most every four months, and never
/// again once the sponsor page was opened.
bool shouldShowSupportNudge({
  required bool allowed,
  required bool backupShown,
  required int contentSessions,
  required int? dismissedAtMs,
  required int nowMs,
}) {
  if (!allowed || backupShown) return false;
  if (contentSessions < kSupportNudgeSessions) return false;
  if (dismissedAtMs == null) return true;
  if (dismissedAtMs < 0) return false;
  return nowMs - dismissedAtMs >= kSupportNudgeRepeat.inMilliseconds;
}

Future<void> openSponsors() =>
    launchUrl(sponsorUrl, mode: LaunchMode.externalApplication);

/// The library's card asking for support, shown rarely
/// (see [shouldShowSupportNudge]).
class SupportNudge extends ConsumerWidget {
  const SupportNudge({super.key, this.allowed = kSponsorLink});

  final bool allowed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appSettingsProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    // The news card has its own link: never two at once.
    if (UpdateCardHost.cardAbove(context) || WhatsNewNotice.askedSupport) {
      return const SizedBox.shrink();
    }
    if (!shouldShowSupportNudge(
      allowed: allowed,
      backupShown: isBackupNudgeShown(ref, now),
      contentSessions: s.contentSessions,
      dismissedAtMs: s.supportNudgeDismissedAt,
      nowMs: now,
    )) {
      return const SizedBox.shrink();
    }
    final settings = ref.read(appSettingsProvider.notifier);
    return LayoutBuilder(builder: (ctx, c) {
      final side = c.maxWidth < 600 ? 16.0 : 32.0;
      return Padding(
        padding: EdgeInsets.fromLTRB(side, 12, side, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SupportCard(
              title: AppLocalizations.of(context).supportNudge,
              onOpen: () => settings.dismissSupportNudge(forever: true),
              onNotNow: settings.dismissSupportNudge,
            ),
          ),
        ),
      );
    });
  }
}

/// Why support matters, three facts, what it pays for (when [showUses]) and
/// one button. The library card and Settings > Support share it.
class SupportCard extends StatelessWidget {
  const SupportCard({
    super.key,
    required this.title,
    this.onOpen,
    this.onNotNow,
    this.showUses = false,
    this.body,
    this.thanks = false,
  });

  final String title;

  /// Runs before the sponsor page opens.
  final VoidCallback? onOpen;

  /// Null hides "Not now".
  final VoidCallback? onNotNow;
  final bool showUses;

  /// Text under the title; the library's by default.
  final String? body;

  /// After the sponsor page was opened: a thank-you under the button.
  final bool thanks;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    Widget fact(IconData icon, String label) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: p.paper0,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: p.accentDeep),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, color: p.ink1)),
          ]),
        );
    Widget use(IconData icon, String label) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 16, color: p.accentDeep),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 13, color: p.ink1, height: 1.4)),
            ),
          ],
        );
    return LayoutBuilder(builder: (ctx, c) {
      final compact = c.maxWidth < 560;
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600, color: p.ink0)),
          const SizedBox(height: 6),
          Text(body ?? l10n.supportNudgeBody,
              style: TextStyle(fontSize: 13, color: p.ink1, height: 1.45)),
          // Phones: the facts would make the card half the screen.
          if (!compact) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              fact(Icons.block_rounded, l10n.supportFactNoAds),
              fact(Icons.lock_outline_rounded, l10n.supportFactYours),
              fact(Icons.code_rounded, l10n.supportFactOpen),
            ]),
          ],
          if (showUses) ...[
            const SizedBox(height: 16),
            Text(l10n.supportUsesTitle,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: p.ink0)),
            const SizedBox(height: 8),
            use(Icons.tablet_mac_rounded, l10n.supportUseApple),
            const SizedBox(height: 6),
            use(Icons.dns_outlined, l10n.supportUseServers),
            const SizedBox(height: 6),
            use(Icons.schedule_rounded, l10n.supportUseTime),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              HwButton(
                label: l10n.supportNudgeOpen,
                style: HwButtonStyle.primary,
                onPressed: () {
                  onOpen?.call();
                  openSponsors();
                },
              ),
              if (onNotNow != null)
                TextButton(
                  onPressed: onNotNow,
                  style: TextButton.styleFrom(foregroundColor: p.ink2),
                  child: Text(l10n.supportNotNow),
                ),
              Text(l10n.supportNudgeHint,
                  style: TextStyle(fontSize: 12, color: p.ink2)),
            ],
          ),
          if (thanks) ...[
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.favorite_rounded, size: 14, color: p.accentDeep),
              const SizedBox(width: 6),
              Flexible(
                child: Text(l10n.supportThanks,
                    style: TextStyle(fontSize: 13, color: p.ink1)),
              ),
            ]),
          ],
        ],
      );
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(compact ? 16 : 20),
        decoration: BoxDecoration(
          color: p.paper2,
          borderRadius: BorderRadius.circular(16),
        ),
        // A sheet written in red pen: the app's own medium, not an icon.
        child: compact
            ? Stack(clipBehavior: Clip.none, children: [
                Padding(padding: const EdgeInsets.only(right: 92), child: text),
                const Positioned(
                    top: -6, right: -6, child: SupportSketch(width: 96)),
              ])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: text),
                const SizedBox(width: 24),
                const SupportSketch(width: 150),
              ]),
      );
    });
  }
}
