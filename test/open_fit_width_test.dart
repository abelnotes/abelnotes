// A notebook opens with the page width filling the screen, not at a fixed
// zoom, on phones and tablets in both orientations.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'support/editor_harness.dart';

void main() {
  settleTests();
  const a4 = Size(595, 842);

  test('page width fills a portrait phone', () {
    final z = CanvasNotifier.fitWidthZoom(const Size(360, 700), a4);
    // zoom 1 is the whole page in view: width-limited on a phone, so just under 1
    expect(z, closeTo(1 - 32 / 360, 0.01));
  });

  test('page width fills a landscape phone and a tablet', () {
    for (final vp in [const Size(800, 360), const Size(1280, 800), const Size(800, 1280)]) {
      final z = CanvasNotifier.fitWidthZoom(vp, a4);
      final fit = vp.width / a4.width < vp.height / a4.height
          ? vp.width / a4.width
          : vp.height / a4.height;
      expect(a4.width * fit * z, closeTo(vp.width - 32, 0.5), reason: '$vp');
    }
  });

  test('a wide page and a degenerate viewport stay sane', () {
    expect(CanvasNotifier.fitWidthZoom(const Size(360, 700), const Size(842, 595)),
        closeTo(1 - 32 / 360, 0.01));
    expect(CanvasNotifier.fitWidthZoom(Size.zero, a4), 2.0);
  });

  testEditor('the editor opens fitted to the page width, centred', (h) async {
    final vp = h.notifier.viewportSize!;
    final page = h.state.currentPage!;
    final z = CanvasNotifier.fitWidthZoom(vp, Size(page.width, page.height));
    expect(h.state.zoom, closeTo(z, 1e-6));
    expect(h.state.panOffset.dx, closeTo(h.notifier.centeredPanOffset(z).dx, 1e-6));
  });
}

void settleTests() {
  const vp = Size(400, 800);
  const a4 = Size(595, 842);
  final home = CanvasNotifier.centeredPanIn(vp, 1.0, a4);

  test('a centred page stays put', () {
    final p = CanvasNotifier.settledPan(vp, a4, 1.0, home);
    expect(p.dx, closeTo(home.dx, 1e-6));
    expect(p.dy, closeTo(home.dy, 1e-6));
  });

  test('a page dragged far sideways comes back inside the screen', () {
    for (final dx in [-900.0, 900.0]) {
      final p = CanvasNotifier.settledPan(vp, a4, 1.0, home + Offset(dx, 0));
      final left = (vp.width - 400 * 1.0) / 2 + p.dx; // page is 400 wide at fit
      expect(left, inInclusiveRange(0, 0.5), reason: 'fills the width: centred');
    }
    // A narrower page keeps some freedom but stays inside the screen.
    for (final dx in [-900.0, 900.0]) {
      final p = CanvasNotifier.settledPan(vp, a4, 0.6, const Offset(0, 0) + Offset(dx, 0));
      final left = (vp.width - 400) / 2 * 0.6 + p.dx;
      expect(left, inInclusiveRange(0, vp.width - 400 * 0.6));
    }
  });

  test('a page moved a little past an edge stays where it was left', () {
    for (final d in [const Offset(120, 0), const Offset(-120, 0), const Offset(0, 300)]) {
      final p = CanvasNotifier.settledPan(vp, a4, 1.0, home + d);
      expect(p, home + d);
    }
    const z = 2.0;
    final past = CanvasNotifier.settledPan(vp, a4, z, const Offset(-450, 0));
    expect(past, const Offset(-450, 0));
  });

  test('a zoomed page can be panned to its edges but not past them', () {
    const z = 2.0;
    final far = CanvasNotifier.settledPan(vp, a4, z, const Offset(-5000, 0));
    final fit = vp.width / a4.width;
    final right = (vp.width - a4.width * fit) / 2 * z + far.dx + a4.width * fit * z;
    expect(right, closeTo(vp.width - 16, 1e-6));
  });
}
