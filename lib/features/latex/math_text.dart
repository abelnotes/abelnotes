// LaTeX source as it travels through the clipboard.

/// [latex] ready to paste: Obsidian, Notion, Typora and a .tex file all typeset
/// what stands between double dollars. A blank line would end the formula.
String mathToPaste(String latex) => '\$\$${mathLines(latex)}\$\$';

/// [latex] without the blank lines no math environment accepts.
String mathLines(String latex) => latex.trim().replaceAll(RegExp(r'\n\s*\n+'), '\n');

/// The formula in [text], pasted with or without its delimiters.
String bareMath(String text) {
  final t = text.trim();
  for (final (open, close) in const [(r'$$', r'$$'), (r'\[', r'\]'), (r'\(', r'\)'), (r'$', r'$')]) {
    if (t.length >= open.length + close.length && t.startsWith(open) && t.endsWith(close)) {
      final inner = t.substring(open.length, t.length - close.length);
      // "$a$ and $b$" is text with two formulas, not one.
      return inner.contains(r'$') ? t : inner.trim();
    }
  }
  return t;
}
