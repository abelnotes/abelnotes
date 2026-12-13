// The bottom page strip shows the page as it is: it follows new ink.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import 'support/editor_harness.dart';

int inkInStrip(EditorHarness h) {
  final paints = find.descendant(
      of: find.byType(HwBottomPageStrip), matching: find.byType(CustomPaint));
  var n = 0;
  for (final w in h.tester.widgetList<CustomPaint>(paints)) {
    final painter = w.painter;
    if (painter is CanvasRenderEngine) {
      n += painter.pageData.layers.content.whereType<StrokeElement>().length;
    }
  }
  return n;
}

bool paperInStrip(EditorHarness h) => h.tester
    .widgetList<CustomPaint>(find.descendant(
        of: find.byType(HwBottomPageStrip), matching: find.byType(CustomPaint)))
    .any((w) => w.painter.runtimeType.toString() == '_PaperPatternPainter');

void main() {
  testEditor('a notebook with one chapter shows no chapter chip', (h) async {
    expect(h.state.metadata.chapters.length, lessThanOrEqualTo(1));
    expect(find.byIcon(Icons.expand_more_rounded), findsNothing);
    expect(find.byType(HwBottomPageStrip), findsOneWidget);
    final strip = h.tester.widget<HwBottomPageStrip>(find.byType(HwBottomPageStrip));
    expect(strip.chapterLabel, isNull);
  });

  testEditor('the strip thumbnail of a lined page draws its ruling', (h) async {
    expect(paperInStrip(h), isTrue);
  }, paperType: 'lined');

  testEditor('the strip thumbnail gains the stroke just written', (h) async {
    expect(inkInStrip(h), 0);
    await h.drag([for (var i = 0; i <= 12; i++) h.canvasCenter + Offset(i * 8.0, 0)]);
    await h.tester.pump(const Duration(milliseconds: 300));
    expect(h.strokeCount, 1);
    expect(inkInStrip(h), 1);
  });
}
