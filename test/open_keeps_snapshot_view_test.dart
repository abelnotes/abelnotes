// The full open that replaces the opening-page snapshot keeps the view and
// tool the editor already set on it (page-width fit, startup tool): they used
// to be recomputed from values taken before the open's awaits.

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'support/editor_harness.dart';

void main() {
  testEditor('replacing the snapshot keeps its zoom, pan and tool', (h) async {
    final s = h.state;
    final n = h.notifier;
    await h.tester.runAsync(() => n.showLoadingSnapshot(
      metadata: s.metadata,
      document: s.document,
      pages: s.pages,
      assets: const {},
      chapterId: s.activeChapterId,
      pageIndex: s.currentPageIndex,
      remotePath: s.remotePath,
    ));
    n.setTool(CanvasTool.pan);
    n.setZoomAndPan(1.37, const Offset(11, 22));
    await h.tester.runAsync(() => n.openNotebook(
          metadata: s.metadata,
          document: s.document,
          pages: s.pages,
          remotePath: s.remotePath,
        ));
    expect(h.state.zoom, 1.37);
    expect(h.state.panOffset, const Offset(11, 22));
    expect(h.state.currentTool, CanvasTool.pan);
  });
}
