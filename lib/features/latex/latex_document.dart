// Page blocks as one LaTeX document.

import 'page_layout.dart';
import 'page_reader.dart';

const _special = {
  '\\': r'\textbackslash{}', '{': r'\{', '}': r'\}', r'$': r'\$', '&': r'\&', '#': r'\#', '%': r'\%',
  '_': r'\_', '^': r'\textasciicircum{}', '~': r'\textasciitilde{}',
};

/// Symbols pdfLaTeX has no text glyph for, as math.
const _math = {
  'α': r'\alpha', 'β': r'\beta', 'γ': r'\gamma', 'δ': r'\delta', 'ε': r'\varepsilon', 'ζ': r'\zeta', 'η': r'\eta',
  'θ': r'\theta', 'ι': r'\iota', 'κ': r'\kappa', 'λ': r'\lambda', 'μ': r'\mu', 'µ': r'\mu', 'ν': r'\nu', 'ξ': r'\xi',
  'ο': 'o', 'π': r'\pi', 'ρ': r'\rho', 'σ': r'\sigma', 'ς': r'\varsigma', 'τ': r'\tau', 'υ': r'\upsilon',
  'φ': r'\varphi', 'χ': r'\chi', 'ψ': r'\psi', 'ω': r'\omega', 'Γ': r'\Gamma', 'Δ': r'\Delta', 'Θ': r'\Theta',
  'Λ': r'\Lambda', 'Ξ': r'\Xi', 'Π': r'\Pi', 'Σ': r'\Sigma', 'Υ': r'\Upsilon', 'Φ': r'\Phi', 'Ψ': r'\Psi',
  'Ω': r'\Omega', '\u2126': r'\Omega', '∞': r'\infty', '±': r'\pm', '×': r'\times', '÷': r'\div', '·': r'\cdot',
  '≤': r'\le', '≥': r'\ge', '≠': r'\ne', '≈': r'\approx', '≡': r'\equiv', '→': r'\to', '←': r'\leftarrow',
  '↑': r'\uparrow', '↓': r'\downarrow', '⇒': r'\Rightarrow', '⇔': r'\Leftrightarrow', '↔': r'\leftrightarrow',
  '∑': r'\sum', '∏': r'\prod', '∫': r'\int', '√': r'\surd', '∂': r'\partial', '∇': r'\nabla', '∈': r'\in',
  '∝': r'\propto', '∀': r'\forall', '∃': r'\exists', '∩': r'\cap', '∪': r'\cup', '⊂': r'\subset', '−': '-',
  '°': r'{}^\circ', '²': '{}^2', '³': '{}^3', '¹': '{}^1', '½': r'\tfrac12', '∼': r'\sim', '′': "{}'",
  '∅': r'\emptyset', '⊥': r'\perp', '∥': r'\parallel', '∠': r'\angle', '•': r'\bullet', '○': r'\circ',
  '●': r'\bullet', '□': r'\square', '■': r'\blacksquare', '△': r'\triangle', '★': r'\bigstar', '☆': r'\star',
  '✓': r'\checkmark', '✗': r'\times',
};

String escapeLatex(String s) => s
    .split('')
    .map((c) => _special[c] ?? (_math.containsKey(c) ? '\\ensuremath{${_math[c]}}' : c))
    .join();

/// What one page turns into; [pictures] names the file of each [PictureBlock].
typedef LatexPage = ({List<PageBlock> blocks, Map<PictureBlock, String> pictures, double width});

/// A document that compiles with pdfLaTeX, XeLaTeX and LuaLaTeX.
String latexDocument(List<LatexPage> pages, {String title = ''}) {
  final body = <String>[];
  for (final p in pages) {
    if (body.isNotEmpty) body.add('\\newpage');
    body.addAll(_page(p));
  }
  return '''
\\documentclass[11pt,a4paper]{article}
\\usepackage{iftex}
\\ifPDFTeX
  \\usepackage[utf8]{inputenc}
  \\usepackage[T1]{fontenc}
\\else
  \\usepackage{fontspec}
\\fi
\\usepackage[margin=2cm]{geometry}
\\usepackage{amsmath,amssymb}
\\usepackage{graphicx}
\\usepackage{adjustbox}
\\usepackage[american,cuteinductors]{circuitikz}
\\setlength{\\parindent}{0pt}
\\setlength{\\parskip}{8pt}
% \\placeat{x}{piece}: a piece that far from the left, as on the page; one too
% wide for the line is moved back or made smaller.
\\newsavebox{\\piece}
\\newlength{\\pieceat}
\\newcommand{\\placeat}[2]{%
  \\sbox{\\piece}{\\adjustbox{max width=\\linewidth}{#2}}%
  \\setlength{\\pieceat}{#1\\linewidth}%
  \\ifdim\\dimexpr\\pieceat+\\wd\\piece\\relax>\\linewidth
    \\setlength{\\pieceat}{\\dimexpr\\linewidth-\\wd\\piece\\relax}%
  \\fi
  \\par\\noindent\\hspace*{\\pieceat}\\usebox{\\piece}\\par}
${title.trim().isEmpty ? '' : '\\title{${escapeLatex(title.trim())}}\n\\author{}\n\\date{}\n'}
\\begin{document}
${title.trim().isEmpty ? '' : '\\maketitle\n\n'}${body.join('\n\n')}

\\end{document}
''';
}

Iterable<String> _page(LatexPage page) => _bands(page, page.blocks, pageFrame(page.blocks, page.width));

Iterable<String> _bands(LatexPage page, List<PageBlock> blocks, Frame f) sync* {
  for (final band in pageBands(blocks, page.width)) {
    if (band.right.isEmpty) {
      yield* _parts(page, band.left, f);
      continue;
    }
    final (left, right, part) = split(band, f);
    final from = startTogether(band) ? 't' : 'c';
    String box(List<PageBlock> v, Frame f, double width) =>
        '\\begin{minipage}[$from]{${_n(width)}\\linewidth}\\setlength{\\parskip}{8pt}\n${from == 't' ? '\\vspace{0pt}\n' : ''}'
        '${_bands(page, v, f).join('\n\n')}\n\\end{minipage}';
    yield '\\noindent\n${box(band.left, left, part)}%\n\\hfill\n${box(band.right, right, 0.98 - part)}';
  }
}

String _n(double v) => v.toStringAsFixed(2);

Iterable<String> _parts(LatexPage page, List<PageBlock> blocks, Frame f) sync* {
  String placed(PageBlock b, String what) => '\\placeat{${_n(indentOf(b, f))}}{$what}';
  for (final part in flow(blocks)) {
    switch (part.alone) {
      case null:
        // Each written line is a line, as far in as it was.
        final lines = [
          for (final row in part.lines)
            for (final l in _line(row).split('\n'))
              if (l.trim().isEmpty) '' else '${_indent(row.first, f)}$l'
        ];
        final text = StringBuffer(lines.first);
        for (var i = 1; i < lines.length; i++) {
          text.write(lines[i].isEmpty || lines[i - 1].isEmpty ? '\n' : '\\\\\n');
          text.write(lines[i].startsWith(RegExp(r'[\[*]')) ? '{}${lines[i]}' : lines[i]);
        }
        yield '$text';
      case TextBlock(:final text):
        yield escapeLatex(text);
      case final FormulaBlock b:
        // A numbered formula cannot stand in a line, and a comment must end.
        final math = b.latex.contains(r'\tag')
            ? '\\[\n${b.latex}\n\\]'
            : placed(b, '\$\\displaystyle ${b.latex}${b.latex.contains('%') ? '\n' : ''}\$');
        yield '${b.unsure ? '% Check this formula\n' : ''}$math';
      case final CircuitBlock b:
        yield placed(b, '%\n${b.tikz}');
      case final PictureBlock b:
        final file = page.pictures[b];
        if (file == null) continue;
        yield placed(b, '\\includegraphics[width=${_n((b.box.width / f.width).clamp(0.05, 1.0))}\\linewidth]{$file}');
    }
  }
}

String _line(List<PageBlock> row) => [
      for (final b in row)
        if (b is TextBlock) escapeLatex(b.text) else if (b is FormulaBlock) '\$${b.latex}\$'
    ].join(' ');

String _indent(PageBlock b, Frame f) => switch (indentOf(b, f)) { 0 => '', final x => '\\hspace*{${_n(x)}\\linewidth}' };
