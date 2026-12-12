// The dock's zoom controls: fit the page, fit its width, zoom out, the level, zoom in. Shown
// after the tools when Settings → Zoom controls is on.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Step of the − and + buttons, as for Ctrl + and Ctrl −.
const double dockZoomStep = 1.25;

List<Widget> dockZoomControls(DockMetrics m, bool isVert) => [
      _ZoomButton('fit', (l) => l.chromeZoomFit, m, (n) => n.fitWholePage()),
      _ZoomButton(
          'fitWidth', (l) => l.chromeZoomFitWidth, m, (n) => n.resetZoom()),
      _ZoomButton('minus', (l) => l.chromeZoomOut, m,
          (n) => n.zoomBy(1 / dockZoomStep)),
      _ZoomLevel(m, isVert),
      _ZoomButton(
          'plus', (l) => l.chromeZoomIn, m, (n) => n.zoomBy(dockZoomStep)),
    ];

class _ZoomButton extends ConsumerWidget {
  const _ZoomButton(this.icon, this.label, this.m, this.onTap);

  final String icon;
  final String Function(AppLocalizations) label;
  final DockMetrics m;
  final void Function(CanvasNotifier) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final text = label(AppLocalizations.of(context));
    return Semantics(
      button: true,
      label: text,
      child: Tooltip(
        message: text,
        waitDuration: const Duration(milliseconds: 400),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(ref.read(canvasProvider.notifier)),
            child: HwPressable(
              pressedScale: 0.9,
              child: SizedBox(
                width: m.btn,
                height: m.btn,
                child: Center(child: HwIcon(icon, size: m.icon, color: p.ink1)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The zoom level in percent; a tap goes back to the default view.
class _ZoomLevel extends ConsumerWidget {
  const _ZoomLevel(this.m, this.isVert);

  final DockMetrics m;
  final bool isVert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    ref.watch(canvasProvider.select((s) => (s?.zoom, s?.currentPageFileName)));
    final notifier = ref.read(canvasProvider.notifier);
    final percent = (notifier.displayScale() * 100).round();
    final text = AppLocalizations.of(context).chromeZoomReset;
    return Semantics(
      button: true,
      label: text,
      value: '$percent%',
      child: Tooltip(
        message: text,
        waitDuration: const Duration(milliseconds: 400),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: notifier.resetZoom,
            child: SizedBox(
              width: isVert ? m.btn : m.zoomLabel,
              height: isVert ? m.zoomLabel : m.btn,
              child: Center(
                child: Text(
                  '$percent%',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12 * m.scale,
                    fontWeight: FontWeight.w600,
                    color: p.ink1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
