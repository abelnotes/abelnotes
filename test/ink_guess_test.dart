// Words looked up in the reader's probabilities (lib/features/search/ink_guess.dart).
import 'dart:typed_data';

import 'package:abelnotes/features/search/ink_guess.dart';
import 'package:flutter_test/flutter_test.dart';

// Columns of a reader that saw [text], with other letters nearly as likely.
({Float32List probs, int frames, List<String> chars}) _hesitant(String text, Map<int, (String, double)> or) {
  const chars = ['a', 'b', 'c', 'd', 'e', 'i', 'n', 'q', 'u', 'v', 'U', '1', ' ', '-'];
  final n = chars.length + 1, frames = 2 * text.length + 30;
  final p = Float32List(frames * n);
  for (var t = 0; t < frames; t++) {
    p[t * n] = 1;
  }
  for (var i = 0; i < text.length; i++) {
    final t = 2 * i + 1;
    p[t * n] = 0;
    final (o, q) = or[i] ?? ('a', 0.0);
    p[t * n + 1 + chars.indexOf(o)] = q;
    p[t * n + 1 + chars.indexOf(text[i])] = 1 - q;
  }
  return (probs: p, frames: frames, chars: chars);
}

String _line(String text, [Map<int, (String, double)> or = const {}]) {
  final h = _hesitant(text, or);
  return encodeGuess(h.probs, h.frames, h.chars.length + 1, h.chars, x: 100, dx: 5);
}

void main() {
  test('a word is found where the reader nearly read it, with its place', () {
    final line = _line('ie qvindi', {4: ('u', .4)});
    final f = LikelyWords.of(['quindi'])!.find(line)!;
    expect(f.cost, inExclusiveRange(0, .2));
    // Columns 7 to 17: the middle of the first is 100.
    expect((f.x0, f.x1), (100 + 6.5 * 5, 100 + 17.5 * 5));
    expect(LikelyWords.of(['quindi'])!.find(_line('ie qvindi')), isNull);
    expect(LikelyWords.of(['abcde'])!.find(line), isNull);
  });

  test('a doubled letter needs the gap between the two', () {
    expect(LikelyWords.of(['anna'])!.find(_line('anna'))?.cost, 0);
    expect(LikelyWords.of(['anna'])!.find(_line('ana')), isNull);
  });

  test('the start of a longer word is as good, its middle costs more', () {
    expect(LikelyWords.of(['quin'])!.find(_line('quindi'))!.cost, 0);
    expect(LikelyWords.of(['uindi'])!.find(_line('quindi'))!.cost, greaterThan(0));
  });

  test('capitals, words together, and what is not guessed at', () {
    expect(LikelyWords.of(['una'])!.find(_line('Una'))!.cost, 0);
    expect(LikelyWords.of(['una', 'neve'])!.find(_line('una neve'))!.cost, 0);
    expect(LikelyWords.of(['una', 'neve'])!.find(_line('neve una')), isNull);
    for (final w in ['', 'di', '11111', 'a-b-c']) {
      expect(LikelyWords.of([w]), isNull, reason: w);
    }
  });

  test('damaged or empty text finds nothing', () {
    for (final s in ['', ';', 'x', '1;aA.', '1,2;', '1,2;!!', '1,2;a', '1,2;aA']) {
      LikelyWords.of(['quindi'])!.find(s);
    }
    expect(_line('quindi'), isNot(contains('\n')));
  });
}
