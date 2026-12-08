import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_mode_provider.dart';
import 'package:abelnotes/features/sync/drive_connect.dart';
import 'package:abelnotes/features/auth/login_screen.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// First-run screen: one big button that starts writing (the library then
/// creates the first notebook and opens it), and a quiet row for people who
/// already keep notes in a cloud, shown by the services' own marks.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: p.paper1,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/branding/logo.png',
                    width: 72,
                    height: 72,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.onbAppName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: HwTheme.fontSans,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: p.ink0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.onbSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: HwTheme.fontSans,
                      fontSize: 15,
                      height: 1.5,
                      color: p.ink2,
                    ),
                  ),
                  const SizedBox(height: 36),
                  _StartButton(
                    label: l10n.onbStartWriting,
                    onTap: () async {
                      ref.read(startWritingRequestProvider.notifier).state =
                          true;
                      await ref.read(localModeProvider.notifier).enable();
                    },
                  ),
                  const SizedBox(height: 40),
                  Text(
                    l10n.onbHaveCloud,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: HwTheme.fontSans,
                      fontSize: 13,
                      color: p.ink2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _CloudPill(
                        logo: 'assets/branding/google-drive.png',
                        label: l10n.onbDriveShort,
                        tooltip:
                            driveSignInSupported ? null : l10n.onbDriveUnavailable,
                        onTap: driveSignInSupported
                            ? () async {
                                if (await connectDrive(context, ref)) {
                                  // The gate also accepts a Drive account on
                                  // its own; this answers the first question.
                                  await ref
                                      .read(localModeProvider.notifier)
                                      .enable();
                                }
                              }
                            : null,
                      ),
                      _CloudPill(
                        logo: 'assets/branding/nextcloud.png',
                        label: l10n.onbNextcloudPill,
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 36),
                  Text(
                    l10n.onbLicenseNote,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: HwTheme.fontSans,
                      fontSize: 12,
                      height: 1.4,
                      color: p.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one primary action of the screen.
class _StartButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _StartButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Material(
      color: p.accent,
      borderRadius: BorderRadius.circular(HwTheme.rLg),
      child: InkWell(
        borderRadius: BorderRadius.circular(HwTheme.rLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: HwTheme.fontSans,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: p.onAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A cloud service as a small pill with its own mark (never tinted: the
/// colours are the recognisable part).
class _CloudPill extends StatelessWidget {
  final String logo;
  final String label;
  final String? tooltip;
  final VoidCallback? onTap;

  const _CloudPill({
    required this.logo,
    required this.label,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final pill = Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Material(
        color: p.paper0,
        shape: StadiumBorder(side: BorderSide(color: p.paper3)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 16, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(logo,
                    height: 20,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium),
                const SizedBox(width: 8),
                Flexible(
                    child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: HwTheme.fontSans,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.ink0,
                  ),
                )),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
  }
}
