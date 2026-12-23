// What else a handwritten line may say. The reader gives every letter a
// probability in every column of the line, and its text keeps only the best
// one; a searched word is looked up in all of them (see README, "Likely words").

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/shared/utils/text_fold.dart';

/// Letters a-z, digits, then white (space and signs) and the reader's blank.
const _symbols = 'abcdefghijklmnopqrstuvwxyz0123456789 -';
const _white = 36, _blank = 37;

/// Costs are how much less likely (log) a letter is than the column's best,
/// saved in steps as 'A'..'Z'; a letter not saved costs [_missing].
const _step = 0.25, _missing = 8.0;

/// Starting inside a longer word costs this much more than after white.
const _inside = 2.0;

/// Words to look up in a line's probabilities, and how unlikely they may be.
class LikelyWords {
  final List<int> _letters;
  final double allowance;
  const LikelyWords._(this._letters, this.allowance);

  /// [words] (folded) one after the other; null when that would guess at
  /// digits or signs, or at words too short to tell apart.
  static LikelyWords? of(List<String> words) {
    final letters = <int>[];
    var allowance = 0.0;
    for (final w in words) {
      if (letters.isNotEmpty) letters.add(_white);
      for (final c in w.codeUnits) {
        if (c < 97 || c > 122) return null;
        letters.add(c - 97);
      }
      allowance += math.max(0, 1.6 * (w.length - 2.5));
    }
    return allowance > 0 ? LikelyWords._(letters, allowance) : null;
  }

  /// Their best place in a line saved by [encodeGuess]: how unlikely (0 as
  /// read, 1 the most allowed) and the page x range; null when not there.
  ({double cost, double x0, double x1})? find(String line) {
    final at = line.indexOf(';');
    if (at < 0) return null;
    final head = line.substring(0, at).split(',');
    final x = double.tryParse(head[0]), dx = head.length < 2 ? null : double.tryParse(head[1]);
    if (x == null || dx == null) return null;

    final w = _letters, m = w.length;
    // State 2k: in letter k; 2k+1: in the blank after it. With each, its first column.
    var a = Float64List(2 * m)..fillRange(0, 2 * m, 1e9), b = Float64List(2 * m);
    var sa = Int32List(2 * m), sb = Int32List(2 * m);
    final col = Float64List(_symbols.length);
    var best = 1e9, from = 0, to = 0, open = 0.0, t = 0;
    for (var i = at + 1; i < line.length; i++) {
      col.fillRange(0, col.length, _missing);
      var run = 1;
      if (_upper(line.codeUnitAt(i))) {
        run = line.codeUnitAt(i) - 64;
        col[_blank] = 0;
      } else {
        for (; i + 1 < line.length && line.codeUnitAt(i) != 46; i += 2) {
          final s = _symbolOf(line.codeUnitAt(i));
          if (s < 0) return null;
          col[s] = (line.codeUnitAt(i + 1) - 65) * _step;
        }
      }
      for (var k = 0; k < m; k++) {
        var c = a[2 * k], s = sa[2 * k];
        if (k == 0) {
          final start = math.min(open, _inside);
          if (start < c) {
            c = start;
            s = t;
          }
        } else {
          if (a[2 * k - 1] < c) {
            c = a[2 * k - 1];
            s = sa[2 * k - 1];
          }
          if (w[k] != w[k - 1] && a[2 * k - 2] < c) {
            c = a[2 * k - 2];
            s = sa[2 * k - 2];
          }
        }
        b[2 * k] = c + col[w[k]];
        sb[2 * k] = s;
        final blank = a[2 * k + 1] <= a[2 * k] ? 2 * k + 1 : 2 * k;
        b[2 * k + 1] = a[blank] + col[_blank];
        sb[2 * k + 1] = sa[blank];
      }
      t += run;
      if (b[2 * m - 2] < best) {
        best = b[2 * m - 2];
        from = sb[2 * m - 2];
        to = t;
      }
      open = math.min(open + math.min(col[_blank], col[_white]), col[_white]);
      final f = a, sf = sa;
      a = b;
      b = f;
      sa = sb;
      sb = sf;
    }
    if (best > allowance) return null;
    return (cost: best / allowance, x0: x + (from - 0.5) * dx, x1: x + (to - 0.5) * dx);
  }
}

bool _upper(int c) => c >= 65 && c <= 90;

int _symbolOf(int c) => switch (c) {
      >= 97 && <= 122 => c - 97,
      >= 48 && <= 57 => c - 48 + 26,
      32 => _white,
      45 => _blank,
      _ => -1,
    };

final _symbolsOf = Expando<List<int>>();

/// A line's probabilities as short text without line breaks: `x,dx;` (page x
/// of the first column's middle, width of a column), then per column its
/// likely letters with their cost and `.`, or the length of a run of columns
/// where only the blank is likely, as a capital. [probs] is [frames] x
/// [classes], class 0 the blank and [chars] the others.
String encodeGuess(Float32List probs, int frames, int classes, List<String> chars,
    {required double x, required double dx}) {
  final symbol = _symbolsOf[chars] ??= [
    _blank,
    for (final c in chars)
      switch (foldForSearch(c)) {
        final f when f.length == 1 && _symbolOf(f.codeUnitAt(0)) >= 0 && f != '-' => _symbolOf(f.codeUnitAt(0)),
        _ => _white,
      }
  ];
  final out = StringBuffer('${x.toStringAsFixed(2)},${dx.toStringAsFixed(3)};');
  final col = Float64List(_symbols.length);
  var run = 0;
  void endRun() {
    if (run > 0) out.writeCharCode(64 + run);
    run = 0;
  }

  for (var t = 0; t < frames; t++) {
    col.fillRange(0, col.length, 0);
    var top = 1e-9;
    for (var c = 0; c < classes; c++) {
      final p = probs[t * classes + c], s = symbol[c];
      if (p > top) top = p;
      if (p > col[s]) col[s] = p;
    }
    final kept = StringBuffer();
    var only = true;
    for (var s = 0; s < col.length; s++) {
      final q = (math.log(top / math.max(col[s], 1e-9)) / _step).round();
      if (q > 25) continue;
      if (s != _blank) only = false;
      kept
        ..write(_symbols[s])
        ..writeCharCode(65 + q);
    }
    if (only) {
      if (++run == 26) endRun();
      continue;
    }
    endRun();
    out
      ..write(kept)
      ..write('.');
  }
  endRun();
  return out.toString();
}
