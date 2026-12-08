import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';

/// Shown only when the HONOR system page-turning setting is explicitly off.
/// The user remains in control of that setting; this button just opens it.
class HonorSwipeWarning extends StatelessWidget {
  const HonorSwipeWarning({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final warning = p.isDark ? const Color(0xFFF2C66D) : const Color(0xFF805400);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Color.alphaBlend(warning.withValues(alpha: 0.08), p.paper1),
          border: Border.all(color: warning.withValues(alpha: 0.45)),
          borderRadius: BorderRadius.circular(HwTheme.rMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: warning, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(l10n.setHonorSwipeDisabledTitle,
                      style: HwType.headline.copyWith(color: warning)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.setHonorSwipeDisabled,
                style: HwType.callout.copyWith(color: p.ink1)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              child: Text(l10n.setHonorSwipeOpenAction,
                  textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}
