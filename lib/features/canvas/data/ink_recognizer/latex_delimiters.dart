/// Makes delimiters around tall content stretch to its height.
///
/// The training labels write a matrix as `[\begin{matrix}…\end{matrix}]` and
/// the vocabulary has no `\left`/`\right`, so the model can only emit plain
/// brackets, which render at text height next to a multi-row matrix.
library;

import 'latex_grammar.dart' show latexTokens;

const _tall = [r'\begin', r'\frac', r'\sum', r'\int', r'\prod', r'\sqrt'];

const _operators = {r'\sum', r'\prod', r'\int', r'\oint', r'\iint', r'\bigcup', r'\bigcap'};

String stretchDelimiters(String latex) {
  final tokens = latexTokens(latex);
  // One list per group or matrix cell: a pair that straddles two does not
  // typeset once it stretches.
  final levels = [<int>[]];
  final alone = <int>[];
  final roots = Set<List<int>>.identity(); // the `[3]` of a `\sqrt[3]`
  final pairs = <int, int>{};
  var last = '';
  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    final open = levels.last, before = last;
    if (t.trim().isNotEmpty) last = t;
    if (t == '[' && before == r'\sqrt') {
      levels.add([]);
      roots.add(levels.last);
      continue;
    }
    if (t == ']' && roots.contains(open)) {
      alone.addAll(levels.removeLast());
      continue;
    }
    if (t == '{' || t == r'\begin') {
      levels.add([]);
      if (t == r'\begin') i = _nameEnd(tokens, i);
    } else if ((t == '}' || t == r'\end') && levels.length > 1) {
      if (t == r'\end') i = _nameEnd(tokens, i);
      alone.addAll(levels.removeLast());
    } else if (t == '&' || t == r'\\') {
      alone.addAll(open);
      open.clear();
    } else if (t == '(' || t == '[' || t == r'\{') {
      if (i > 0 && (tokens[i - 1] == r'\left' || tokens[i - 1] == r'\right')) continue;
      open.add(i);
    } else if (t == ')' || t == ']' || t == r'\}') {
      if (i > 0 && tokens[i - 1] == r'\right') continue;
      if (open.isNotEmpty && _matches(tokens[open.last], t)) pairs[open.removeLast()] = i;
    }
  }
  final left = <int, String>{};
  final right = <int, String>{};
  pairs.forEach((o, c) {
    if (_hasTall(tokens, o + 1, c)) {
      left[o] = r'\left';
      right[c] = r'\right';
    }
  });
  // A brace opening a matrix with no partner is a piecewise definition.
  for (final o in alone..addAll([for (final l in levels) ...l])) {
    if (tokens[o] == r'\{' && o + 1 < tokens.length && tokens[o + 1] == r'\begin') {
      left[o] = r'\left';
      final end = _matrixEnd(tokens, o + 1);
      if (end != null) right[end] = r'\right.';
    }
  }
  // `\right` precedes its closing token; `\right.` follows the `\end{…}`.
  final out = StringBuffer();
  for (var i = 0; i < tokens.length; i++) {
    if (left[i] != null) out.write(left[i]);
    // The renderer does not find `\right` straight after a big operator.
    if (right[i] == r'\right') out.write(_operators.contains(tokens[i - 1]) ? r'{}\right' : r'\right');
    out.write(tokens[i]);
    if (right[i] == r'\right.') out.write(r'\right.');
  }
  return out.toString();
}

/// The brace closing the name after `\begin` or `\end` at [i].
int _nameEnd(List<String> t, int i) {
  final end = i + 1 < t.length && t[i + 1] == '{' ? t.indexOf('}', i) : i;
  return end < 0 ? t.length - 1 : end;
}

bool _matches(String o, String c) =>
    (o == '(' && c == ')') || (o == '[' && c == ']') || (o == r'\{' && c == r'\}');

bool _hasTall(List<String> t, int from, int to) {
  for (var i = from; i < to; i++) {
    if (_tall.contains(t[i])) return true;
  }
  return false;
}

/// Index of the last token of the `\end{…}` closing the environment that
/// starts at [begin], or null.
int? _matrixEnd(List<String> t, int begin) {
  var depth = 0;
  for (var i = begin; i < t.length; i++) {
    if (t[i] == r'\begin') depth++;
    if (t[i] == r'\end') {
      depth--;
      if (depth == 0) {
        var j = i + 1;
        if (j < t.length && t[j] == '{') {
          while (j < t.length && t[j] != '}') {
            j++;
          }
        }
        return j < t.length ? j : t.length - 1;
      }
    }
  }
  return null;
}
