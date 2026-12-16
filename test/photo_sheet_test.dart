import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:flutter_test/flutter_test.dart';

/// A w x h class map with 1 inside each box (x0, y0, x1, y1).
Uint8List _map(int w, int h, List<(int, int, int, int)> boxes) {
  final c = Uint8List(w * h);
  for (final (x0, y0, x1, y1) in boxes) {
    for (var y = y0; y < y1; y++) {
      c.fillRange(y * w + x0, y * w + x1, 1);
    }
  }
  return c;
}

final _same = Float64List.fromList([1, 0, 0, 0, 1, 0, 0, 0, 1]);

void main() {
  test('a sheet on a desk: corners, and only what lies off it is cleared', () {
    final s = SheetRegion.fromClasses(_map(300, 400, [(60, 50, 260, 350)]), 300, 400)!;
    expect(s.whole, isFalse);
    final q = s.quad(600, 800)!;
    for (final (got, want) in [(q[0], (120, 100)), (q[2], (520, 700))]) {
      expect(got.$1, closeTo(want.$1, 8));
      expect(got.$2, closeTo(want.$2, 8));
    }
    final cls = Uint8List(300 * 400)..fillRange(0, 300 * 400, 1);
    s.clearOutside(cls, 300, 400, _same, 300, 400);
    expect(cls[20 * 300 + 20], 0);
    expect(cls[200 * 300 + 150], 1);
  });

  test('writing on a second sheet stays', () {
    final s = SheetRegion.fromClasses(_map(300, 400, [(10, 10, 180, 390), (200, 100, 295, 300)]), 300, 400)!;
    final cls = Uint8List(300 * 400)..fillRange(0, 300 * 400, 1);
    s.clearOutside(cls, 300, 400, _same, 300, 400);
    expect(cls[200 * 300 + 250], 1);
    expect(cls[20 * 300 + 250], 0);
  });

  test('a sheet filling the picture is left alone; no sheet, no region', () {
    expect(SheetRegion.fromClasses(_map(300, 400, [(0, 0, 300, 400)]), 300, 400)!.whole, isTrue);
    expect(SheetRegion.fromClasses(Uint8List(300 * 400), 300, 400), isNull);
  });

  test('a narrow strip is widened for the net and read back in place', () {
    final rgba = Uint8List(1600 * 200 * 4)..fillRange(0, 1600 * 200 * 4, 255);
    final (_, _, _, w, h) = sheetNetInput(rgba, 1600, 200);
    expect((w, h), (256, 128));
    expect(sheetFromClasses(Uint8List(4 * w * h)..fillRange(0, 4 * w * h, 1), 1600, 200)!.whole, isTrue);
  });

  test('a guess that cuts into the sheet is refused, one that holds it is not', () {
    // A sheet running off the right side of the picture.
    final s = SheetRegion.fromClasses(_map(300, 400, [(20, 40, 300, 380)]), 300, 400)!;
    expect(s.agrees([(40, 80), (600, 80), (600, 760), (40, 760)], 600, 800), isTrue);
    expect(s.agrees([(40, 400), (600, 400), (600, 760), (40, 760)], 600, 800), isFalse);
  });
}
