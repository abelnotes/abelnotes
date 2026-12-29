// The pages panel shows each page as it is: it follows new ink.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_page_strip.dart';
import 'package:abelnotes/features/canvas/presentation/preview_rasters.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import 'support/editor_harness.dart';

int inkInStrip(EditorHarness h) {
  final images = find.descendant(
      of: find.byType(HwPagePanel), matching: find.byType(RawImage));
  var n = 0;
  for (final w in h.tester.widgetList<RawImage>(images)) {
    if (w.key case ValueKey<PreviewKey>(value: PreviewKey(:final PageData page))) {
      n += page.layers.content.whereType<StrokeElement>().length;
    }
  }
  return n;
}

bool paperInStrip(EditorHarness h) => h.tester
    .widgetList<CustomPaint>(find.descendant(
        of: find.byType(HwPagePanel), matching: find.byType(CustomPaint)))
    .any((w) => w.painter.runtimeType.toString() == '_PaperPatternPainter');

Future<void> togglePanel(EditorHarness h) async {
  // A mouse: a finger right after the pen would be taken for a palm.
  await h.tester.tapAt(
      h.tester.getCenter(find.byType(HwPageChip)), kind: PointerDeviceKind.mouse);
  await h.tester.pump(const Duration(milliseconds: 300));
  // The pictures are made between frames.
  for (var i = 0; i < 30; i++) {
    await h.tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testEditor('a notebook with one chapter shows no chapter chip', (h) async {
    expect(h.state.metadata.chapters.length, lessThanOrEqualTo(1));
    expect(find.byIcon(Icons.expand_more_rounded), findsNothing);
    await togglePanel(h);
    expect(find.byType(HwPagePanel), findsOneWidget);
    final panel = h.tester.widget<HwPagePanel>(find.byType(HwPagePanel));
    expect(panel.model.chapterLabel, isNull);
  });

  testEditor('the panel thumbnail of a lined page draws its ruling', (h) async {
    await togglePanel(h);
    expect(paperInStrip(h), isTrue);
  }, paperType: 'lined');

  testEditor('the panel thumbnail gains the stroke just written', (h) async {
    await togglePanel(h);
    expect(inkInStrip(h), 0);
    await togglePanel(h);
    await h.drag([for (var i = 0; i <= 12; i++) h.canvasCenter + Offset(i * 8.0, 0)]);
    await h.tester.pump(const Duration(milliseconds: 300));
    expect(h.strokeCount, 1);
    await togglePanel(h);
    expect(inkInStrip(h), 1);
  });

  testEditor('an open thumbnail waits for the pen to rest', (h) async {
    await togglePanel(h);
    final builds = h.tester.widget(find.byType(HwPagePanel));
    h.notifier.startStroke(const Offset(100, 100), .5);
    h.notifier.continueStroke(const Offset(150, 150), .5);
    h.notifier.continueStroke(const Offset(200, 200), .5);
    h.notifier.endStroke();
    await h.tester.pump(const Duration(milliseconds: 100));
    expect(h.strokeCount, 1);
    expect(inkInStrip(h), 0);
    expect(h.tester.widget(find.byType(HwPagePanel)), same(builds),
        reason: 'the panel itself has nothing new to show');
    await h.tester.pump(PageThumb.rest);
    for (var i = 0; i < 30; i++) {
      await h.tester.pump(const Duration(milliseconds: 16));
    }
    expect(inkInStrip(h), 1);
  });
}
