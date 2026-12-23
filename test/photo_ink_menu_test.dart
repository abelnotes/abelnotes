// "Convert to ink" in a picture's menu: the picture is swapped for strokes
// over its box, and one undo brings the picture back.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasEditOps, CanvasElementOps;

import 'support/editor_harness.dart';
import 'support/soft_pen.dart';

/// A white picture with a few joined-up words in blue.
Uint8List _notesPng() {
  final im = img.Image(width: 800, height: 400);
  img.fill(im, color: img.ColorRgb8(248, 248, 245));
  final ink = img.ColorRgb8(30, 50, 150);
  // Two lines of joined-up waves, a few words each.
  for (var line = 0; line < 2; line++) {
    for (var word = 0; word < 4; word++) {
      final turns = 4 + (word + line) % 3;
      softPen(im, (t) {
        final a = t * turns * 2 * math.pi;
        return (
          70 + word * 180 + 22 * turns * t + 6 * math.sin(a),
          140 + line * 120 + (16 + 7 * math.sin(a / 3 + word)) * math.cos(a) + 5 * t
        );
      }, (_) => 4, ink);
    }
  }
  return img.encodePng(im);
}

void main() {
  testEditor('Convert to ink swaps the picture for strokes; undo restores it', (h) async {
    h.notifier.addImageElement(const Offset(50, 80), 'notes.png', _notesPng(), 400, 200);
    await h.tester.pump();
    final id = h.content.whereType<ImageElement>().single.id;
    h.notifier.selectElement(id);
    await h.tester.pump();

    await h.tester.tap(find.byIcon(Icons.more_vert_rounded));
    await h.tester.pump();
    await h.tester.pump(const Duration(seconds: 1));
    await h.tester.tap(find.text('Convert to ink'));
    await h.tester.pump(const Duration(milliseconds: 100));
    // Decoding and tracing run outside the fake clock.
    for (var i = 0; i < 600 && h.strokeCount == 0; i++) {
      await h.tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await h.tester.pump();
    }

    expect(h.content.whereType<ImageElement>(), isEmpty);
    final strokes = h.content.whereType<StrokeElement>().toList();
    expect(strokes.length, inInclusiveRange(4, 40));
    // All inside the picture's box, in the blue pen.
    for (final s in strokes) {
      expect(s.data.color, 0xFF1F4FC1);
      for (final p in s.data.points) {
        expect(p.x, inInclusiveRange(48, 452));
        expect(p.y, inInclusiveRange(78, 282));
      }
    }

    h.notifier.undo();
    await h.tester.pump();
    expect(h.content.whereType<ImageElement>().single.id, id);
    expect(h.strokeCount, 0);
    await h.tester.pump(const Duration(seconds: 2));
  });
}
