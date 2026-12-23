import 'package:flutter/material.dart';

import 'package:abelnotes/features/app_update/ink_line.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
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
    this.points = const [],
    this.line = true,
    this.writing = false,
    this.primary,
    this.secondary,
    this.aside,
  });

  final String text;

  /// Short sentences below the text, one per line.
  final List<String> points;
  final bool line;

  /// The ink line keeps drawing itself: work in progress.
  final bool writing;
  final UpdateAction? primary;
  final UpdateAction? secondary;

  /// A quiet link across from the buttons.
  final UpdateAction? aside;
}

/// Shows [card] at the bottom of [child], sliding in and out.
class UpdateCardHost extends StatelessWidget {
  const UpdateCardHost({super.key, required this.card, required this.child});

  final UpdateCard? card;
  final Widget child;

  /// Whether a host above [context] has its card out: it sits in the same place.
  static bool cardAbove(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CardOut>()?.out ?? false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final card = this.card;
    return Stack(
      fit: StackFit.expand,
      children: [
        _CardOut(out: card != null || cardAbove(context), child: child),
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
                      key: const ValueKey('card'), child: UpdatePaper(card)),
            ),
          ),
        ),
      ],
    );
  }

}

class _CardOut extends InheritedWidget {
  const _CardOut({required this.out, required super.child});
  final bool out;

  @override
  bool updateShouldNotify(_CardOut old) => out != old.out;
}

/// The card itself, also used in a dialog.
class UpdatePaper extends StatelessWidget {
  const UpdatePaper(this.card, {super.key});
  final UpdateCard card;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final primary = card.primary, secondary = card.secondary;
    final aside = card.aside;
    return Container(
      constraints: BoxConstraints(
          maxWidth: 440, maxHeight: MediaQuery.sizeOf(context).height * .7),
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
              if (card.points.isNotEmpty) ...[
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(children: [
                      for (final point in card.points) _point(p, point),
                    ]),
                  ),
                ),
              ],
              if (primary != null || secondary != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: aside == null
                          ? const SizedBox.shrink()
                          : Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: _aside(p, aside)),
                    ),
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

  Widget _aside(HwPalette p, UpdateAction aside) => TextButton.icon(
        onPressed: aside.onPressed,
        icon: HwIcon('heart', size: 15, color: p.accent),
        label: Text(aside.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        style: TextButton.styleFrom(
          foregroundColor: p.ink1,
          padding: const EdgeInsets.symmetric(horizontal: 4),
        ),
      );

  Widget _point(HwPalette p, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 14,
              height: 2.5,
              margin: const EdgeInsets.only(top: 9, right: 12, left: 2),
              decoration: BoxDecoration(
                  color: p.accent, borderRadius: BorderRadius.circular(2)),
            ),
            Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 14, height: 1.4, color: p.ink1)),
            ),
          ],
        ),
      );
}
