import 'dart:math';

import 'package:abelnotes/features/canvas/data/ink_recognizer/latex_delimiters.dart';
import 'package:abelnotes/features/canvas/data/ink_recognizer/latex_grammar.dart';
import 'package:flutter_math_fork/tex.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('brackets around a matrix stretch', () {
    expect(stretchDelimiters(r'A=[\begin{matrix}1&-1\\-1&-1\end{matrix}]'),
        r'A=\left[\begin{matrix}1&-1\\-1&-1\end{matrix}\right]');
  });

  test('parentheses around a matrix and around a fraction stretch', () {
    expect(stretchDelimiters(r'(\begin{matrix}k\\t\end{matrix})'),
        r'\left(\begin{matrix}k\\t\end{matrix}\right)');
    expect(stretchDelimiters(r'(\frac{a}{b})^{2}'), r'\left(\frac{a}{b}\right)^{2}');
  });

  test('plain parentheses stay as they are', () {
    expect(stretchDelimiters(r'f(x)=(a+b)'), r'f(x)=(a+b)');
    expect(stretchDelimiters(r'[0,1]'), r'[0,1]');
  });

  test('only the pair holding tall content stretches', () {
    expect(stretchDelimiters(r'g(x)(\frac{1}{x})'), r'g(x)\left(\frac{1}{x}\right)');
  });

  test('a piecewise brace with no partner closes invisibly', () {
    expect(stretchDelimiters(r's=\{\begin{matrix}1&x>0\\0&x\le0\end{matrix}'),
        r's=\left\{\begin{matrix}1&x>0\\0&x\le0\end{matrix}\right.');
  });

  test('already stretched delimiters are left alone', () {
    const s = r'\left(\frac{a}{b}\right)';
    expect(stretchDelimiters(s), s);
  });

  test('unbalanced input does not throw', () {
    expect(stretchDelimiters(r'(\frac{a}{b}'), r'(\frac{a}{b}');
    expect(stretchDelimiters(r'\frac{a}{b})'), r'\frac{a}{b})');
  });

  test('the app renderer parses every rewritten form', () {
    for (final s in [
      r'A=[\begin{matrix}1&-1\\-1&-1\end{matrix}]',
      r'(\frac{a}{b})^{2}',
      r's=\{\begin{matrix}1&x>0\\0&x\le0\end{matrix}',
    ]) {
      expect(() => TexParser(stretchDelimiters(s), const TexParserSettings()).parse(), returnsNormally,
          reason: stretchDelimiters(s));
    }
  });

  test('open braces are closed and stray closers dropped', () {
    expect(repairLatex(r'\frac{NW(V_{os})^{2}'), r'\frac{NW(V_{os})^{2}}{}');
    expect(repairLatex(r'a}+b'), r'a+b');
    expect(repairLatex(r'\{x\}'), r'\{x\}');
    expect(repairLatex(r'\frac{a}{b}'), r'\frac{a}{b}');
    expect(() => TexParser(repairLatex(r'I_{0}=\frac{I_{1}}{2}\frac{NW(V_{os}-V_{TW})^{2}(1+\lambda_{D2})'),
        const TexParserSettings()).parse(), returnsNormally);
  });

  test('a pair across two groups or two cells does not stretch', () {
    expect(stretchDelimiters(r'\frac{(a}{b)}+(\sqrt{x}'), r'\frac{(a}{b)}+(\sqrt{x}');
    expect(stretchDelimiters(r'\begin{matrix}(\frac{a}{b}&c)\end{matrix}'),
        r'\begin{matrix}(\frac{a}{b}&c)\end{matrix}');
    expect(stretchDelimiters(r'\begin{matrix}(\frac{a}{b})&c\end{matrix}'),
        r'\begin{matrix}\left(\frac{a}{b}\right)&c\end{matrix}');
  });

  test('what a formula model gets wrong is repaired', () {
    for (final (wrong, right) in [
      (r'\frac{|A_{v_{LF}}(s)|=', r'\frac{|A_{v_{LF}}(s)|=}{}'),
      (r'\frac{a_{b_{c}}}=1', r'\frac{a_{b_{c}}}{1}'),
      (r'R^{\pi}^{2}', r'R^{\pi}{2}'),
      (r'x_{1}_{2}', r'x_{1}{2}'),
      (r'a&b\\c', r'abc'),
      (r'\begin{matrix}a&b', r'\begin{matrix}a&b\end{matrix}'),
      (r'\sqrt[3]{x}', r'\sqrt[3]{x}'),
      (r'\hat', r'\hat{}'),
      (r'x^{\prime}_{2}', r'x^{\prime}_{2}'),
    ]) {
      final got = repairLatex(wrong);
      if (!wrong.contains('=1')) expect(got, right);
      expect(() => TexParser(got, const TexParserSettings()).parse(), returnsNormally, reason: got);
      expect(repairLatex(got), got);
    }
  });

  test('any run of tokens typesets once repaired', () {
    const vocab = ['{', '}', '^', '_', r'\frac', '1', 'x', '(', ')', r'\sqrt', '[', ']', r'\\', '&', r'\begin',
      '{', 'm', 'a', 't', 'r', 'i', '}', r'\end', r'\hat', r'\{', r'\}', r'\not', '=', r'\sum', '|', r'\prime'];
    final rng = Random(7);
    for (var n = 0; n < 4000; n++) {
      final s = [for (var k = rng.nextInt(24); k >= 0; k--) vocab[rng.nextInt(vocab.length)]];
      final got = stretchDelimiters(repairLatex(s.join(' ').replaceAll(RegExp(r' (?![a-z])'), '')));
      expect(() => TexParser(got, const TexParserSettings()).parse(), returnsNormally, reason: '$s\n$got');
    }
  });
}
