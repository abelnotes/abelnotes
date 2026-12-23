// Page blocks as one LaTeX document.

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
\\setlength{\\parskip}{6pt}
${title.trim().isEmpty ? '' : '\\title{${escapeLatex(title.trim())}}\n\\date{}\n'}
\\begin{document}
${title.trim().isEmpty ? '' : '\\maketitle\n\n'}${body.join('\n\n')}

\\end{document}
''';
}

Iterable<String> _page(LatexPage page) sync* {
  for (final part in flow(page.blocks)) {
    switch (part.alone) {
      case null:
        yield [
          for (final row in part.lines)
            [
              for (final b in row)
                if (b is TextBlock)
                  escapeLatex(b.text).replaceAll(RegExp(r'\n\s*\n'), '\n\n').replaceAll(RegExp(r'(?<!\n)\n(?!\n)'), '\\\\\n')
                else if (b is FormulaBlock)
                  '\$${b.latex}\$'
            ].join(' ')
        ].join('\n');
      case TextBlock(:final text):
        yield escapeLatex(text);
      case FormulaBlock(:final latex, :final unsure):
        yield '${unsure ? '% Check this formula\n' : ''}\\[\n$latex\n\\]';
      case CircuitBlock(:final tikz):
        yield '\\begin{center}\n\\begin{adjustbox}{max width=\\linewidth}\n$tikz\n\\end{adjustbox}\n\\end{center}';
      case final PictureBlock b:
        final file = page.pictures[b];
        if (file == null) continue;
        final w = (b.box.width / page.width).clamp(0.05, 1.0).toStringAsFixed(2);
        yield '\\begin{center}\n\\includegraphics[width=$w\\linewidth]{$file}\n\\end{center}';
    }
  }
}
