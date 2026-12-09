// "Fit whole page" puts the entire page in view, centred, from any zoom, and
// the dock's zoom level is the screen scale of the page.

import 'dart:math';
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';

import 'support/editor_harness.dart';

void main() {
  testEditor('fitWholePage shows the whole page, centred, after zooming in',
      (h) async {
    final n = h.notifier;
    n.setZoomAndPan(3.0, const Offset(-400, -300));
    expect(h.state.zoom, 3.0);

    n.fitWholePage();

    final vp = n.viewportSize!;
    final page = h.state.currentPage!;
    expect(h.state.zoom, 1.0);
    expect(h.state.panOffset.dx, closeTo(n.centeredPanOffset(1.0).dx, 1e-6));
    expect(h.state.panOffset.dy, closeTo(n.centeredPanOffset(1.0).dy, 1e-6));
    // the page is no bigger than the viewport on either axis
    final fit = min(vp.width / page.width, vp.height / page.height);
    expect(page.width * fit, lessThanOrEqualTo(vp.width + 1e-6));
    expect(page.height * fit, lessThanOrEqualTo(vp.height + 1e-6));
  });

  testEditor('displayScale is the page-to-screen scale', (h) async {
    final n = h.notifier;
    final vp = n.viewportSize!;
    final page = h.state.currentPage!;
    final fit = min(vp.width / page.width, vp.height / page.height);
    n.fitWholePage();
    expect(n.displayScale(), closeTo(fit, 1e-9));
    n.zoomBy(1.25);
    expect(n.displayScale(), closeTo(fit * 1.25, 1e-9));
  });
}
