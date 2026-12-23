import 'package:flutter/material.dart';

import 'package:abelnotes/features/app_update/ink_line.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

class UpdateAction {
  const UpdateAction(this.label, this.onPressed);
  final String label;
  final VoidCallback onPressed;
}

/// What the paper card about an update says.
class UpdateCard {
  const UpdateCard({
    required this.text,
    this.line = true,
    this.writing = false,
    this.primary,
    this.secondary,
  });

  final String text;
  final bool line;

  /// The ink line keeps drawing itself: work in progress.
  final bool writing;
  final UpdateAction? primary;
  final UpdateAction? secondary;
}

/// Shows [card] at the bottom of [child], sliding in and out.
class UpdateCardHost extends StatelessWidget {
  const UpdateCardHost({super.key, required this.card, required this.child});

  final UpdateCard? card;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final card = this.card;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          left: 16,
          right: 16,
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
          child: Center(
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: still ? 0 : 320),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, t) => FadeTransition(
                opacity: t,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, .25), end: Offset.zero)
                      .animate(t),
                  child: child,
                ),
              ),
              // One key for every content: the card stays, its text changes.
              child: card == null
                  ? const SizedBox.shrink()
                  : KeyedSubtree(
                      key: const ValueKey('card'), child: _paper(context, card)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _paper(BuildContext context, UpdateCard card) {
    final p = HwThemeScope.of(context);
    final primary = card.primary, secondary = card.secondary;
    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      decoration: BoxDecoration(
        color: p.paper0,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.paperEdge),
        boxShadow: p.eink
            ? null
            : [
                BoxShadow(
                    color: p.ink0.withValues(alpha: .14),
                    blurRadius: 28,
                    offset: const Offset(0, 10)),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Image.asset('assets/branding/logo.png',
                      width: 44, height: 44),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(card.text,
                            style: TextStyle(
                                fontSize: 15,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: p.ink0)),
                        if (card.line) ...[
                          const SizedBox(height: 4),
                          InkLine(writing: card.writing),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (primary != null || secondary != null) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (secondary != null)
                      HwButton(
                          label: secondary.label,
                          onPressed: secondary.onPressed),
                    if (primary != null) ...[
                      const SizedBox(width: 8),
                      HwButton(
                        label: primary.label,
                        style: HwButtonStyle.primary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 9),
                        onPressed: primary.onPressed,
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
