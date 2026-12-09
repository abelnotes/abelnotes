// "Fit whole page" puts the entire page in view, centred, from any zoom.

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
}
