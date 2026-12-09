// The dock's zoom controls: absent by default, and, once switched on, fit the
// page, step the zoom and show the level.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/editor_harness.dart';

const _on = {
  'app_settings_v1': '{"zoom_controls":true}',
};

Finder get fit => find.byTooltip('Fit page').hitTestable();
Finder get zoomOut => find.byTooltip('Zoom out').hitTestable();
Finder get zoomIn => find.byTooltip('Zoom in').hitTestable();

void main() {
  testEditor('the zoom controls are not in the dock by default', (h) async {
    expect(find.byTooltip('Fit page'), findsNothing);
    expect(find.byTooltip('Zoom in'), findsNothing);
  });

  testEditor('fit, out and in change the zoom; the level follows', prefs: _on,
      (h) async {
    final n = h.notifier;
    expect(fit, findsOneWidget);
    final pct = find.textContaining('%');
    expect(pct, findsOneWidget);

    n.setZoomAndPan(3.0, const Offset(-300, -200));
    await h.tester.pump(const Duration(milliseconds: 100));
    await h.tester.tap(fit);
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.state.zoom, closeTo(1.0, 1e-6));
    final label = h.tester.widget<Text>(pct).data!;
    expect(label, '${(n.displayScale() * 100).round()}%');

    await h.tester.tap(zoomIn);
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.state.zoom, closeTo(1.25, 1e-6));
    await h.tester.tap(zoomOut);
    await h.tester.tap(zoomOut);
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.state.zoom, closeTo(1 / 1.25, 1e-6));
    expect(h.tester.widget<Text>(pct).data,
        '${(n.displayScale() * 100).round()}%');

    n.zoomBy(3);
    await h.tester.pump(const Duration(milliseconds: 100));
    await h.tester.tap(find.byTooltip('Fit page width').hitTestable());
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.state.zoom, closeTo(n.defaultZoom(), 1e-6));

    n.zoomBy(3);
    await h.tester.pump(const Duration(milliseconds: 100));
    await h.tester.tap(pct);
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.state.zoom, closeTo(n.defaultZoom(), 1e-6));
  });

  // On a phone the bar is wider than the screen and scrolls: the controls
  // are there, past the edge, and nothing overflows.
  for (final size in const [Size(360, 740), Size(1280, 800)]) {
    testEditor('the dock with zoom controls lays out on a $size screen',
        prefs: _on, size: size, (h) async {
      expect(find.byTooltip('Fit page'), findsOneWidget);
      expect(h.tester.takeException(), isNull);
    });
  }
}
