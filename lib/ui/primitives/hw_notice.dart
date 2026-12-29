import 'package:flutter/material.dart';

import '../theme/hw_theme.dart';

/// A full-width notice under the library's title: an icon, what is going on
/// and, if there is something to do, a button. Every line of text starts in
/// the same column, so notices on top of each other read as one list. The
/// button sits beside the text, or under it on a narrow screen.
class HwNotice extends StatelessWidget {
  /// Drawn in a 16 px box, level with the first line.
  final Widget icon;
  final List<HwNoticeText> texts;

  /// Under the text, in its column (a progress bar).
  final Widget? below;
  final Widget? action;

  /// Tints the notice: for what does not go away by itself.
  final Color? alarm;

  const HwNotice(
      {super.key,
      required this.icon,
      required this.texts,
      this.below,
      this.action,
      this.alarm});

  static const _compactWidth = 600.0;

  /// Longer lines are hard to follow back to their start.
  static const _maxTextWidth = 720.0;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return LayoutBuilder(builder: (context, c) {
      final compact = c.maxWidth < _compactWidth;
      final text = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxTextWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, t) in texts.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              Text(t.title,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: p.ink0)),
              if (t.body case final body?) ...[
                const SizedBox(height: 2),
                Text(body,
                    style: TextStyle(fontSize: 12, height: 1.45, color: p.ink2)),
              ],
            ],
            if (below != null) ...[const SizedBox(height: 8), below!],
            if (compact && action != null) ...[
              const SizedBox(height: 10),
              action!,
            ],
          ],
        ),
      );
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: alarm == null
              ? p.paper2
              : Color.alphaBlend(alarm!.withValues(alpha: 0.16), p.paper2),
          border: Border(bottom: BorderSide(color: p.paper3)),
        ),
        padding:
            EdgeInsets.symmetric(horizontal: compact ? 16 : 32, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: SizedBox.square(dimension: 16, child: Center(child: icon)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Align(alignment: Alignment.topLeft, child: text)),
            if (!compact && action != null) ...[
              const SizedBox(width: 16),
              action!,
            ],
          ],
        ),
      );
    });
  }
}

/// One thing a [HwNotice] says, with what it means or what to do.
class HwNoticeText {
  final String title;
  final String? body;
  const HwNoticeText(this.title, [this.body]);
}
