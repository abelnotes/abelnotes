// Page blocks as one Markdown note: formulas between dollars, as Obsidian,
// Notion and Typora read them, circuits and drawings as pictures.

import 'package:abelnotes/shared/models/notebook_format.dart';

import 'math_text.dart';
import 'page_reader.dart';

/// What one page turns into; [pictures] names the file of each block shown as
/// a picture (a [CircuitBlock] or a [PictureBlock]).
typedef MarkdownPage = ({List<PageBlock> blocks, Map<PageBlock, String> pictures});

String markdownDocument(List<MarkdownPage> pages) {
  final body = [
    for (final p in pages) _page(p).where((s) => s.trim().isNotEmpty).join('\n\n'),
  ].where((s) => s.isNotEmpty);
  return body.isEmpty ? '' : '${body.join('\n\n---\n\n')}\n';
}

Iterable<String> _page(MarkdownPage page) sync* {
  for (final part in flow(page.blocks)) {
    switch (part.alone) {
      case null:
        // One typed box alone keeps its formatting, headings included.
        yield [
          for (final row in part.lines)
            [
              for (final b in row)
                if (b is TextBlock) _text(b) else if (b is FormulaBlock) '\$${mathLines(b.latex).replaceAll('\n', ' ')}\$'
            ].join(' ')
          // Two spaces: the line ends here, as it was written.
        ].join('  \n');
      case final TextBlock b:
        yield _text(b);
      case FormulaBlock(:final latex, :final unsure):
        yield '${unsure ? '<!-- Check this formula -->\n' : ''}\$\$\n${mathLines(latex)}\n\$\$';
      case final PageBlock b:
        final file = page.pictures[b];
        if (file != null) yield '![](${Uri.encodeFull(file)})';
    }
  }
}

String _text(TextBlock b) {
  final data = b.data;
  if (data == null) return escapeMarkdown(b.text);
  final spans = data.spans.isEmpty ? [TextSpanData(text: data.content, bold: data.bold, italic: data.italic)] : data.spans;
  // A short bold line in a large size is a heading, at the sizes the Markdown
  // import gives them.
  final size = spans.map((s) => s.fontSize ?? data.fontSize).reduce((a, b) => a > b ? a : b);
  final one = data.content.trim();
  if (size >= 18 && one.length < 120 && !one.contains('\n') && spans.every((s) => s.bold || s.text.trim().isEmpty)) {
    return '${'#' * (size >= 26 ? 1 : size >= 22 ? 2 : size >= 19 ? 3 : 4)} ${escapeMarkdown(one)}';
  }
  return _lineStarts([for (final s in spans) _span(s)].join().trim());
}

/// Marks hug the words: "** a**" is not bold.
String _span(TextSpanData s) => s.text.split('\n').map((line) {
      final t = line.trim();
      if (t.isEmpty) return line;
      final at = line.indexOf(t);
      final code = s.fontFamily == 'monospace' && !t.contains('`');
      final mark = '${s.bold ? '**' : ''}${s.italic ? '*' : ''}${s.strikethrough ? '~~' : ''}';
      final inner = code ? '`$t`' : _inline(t);
      return '${line.substring(0, at)}$mark$inner${mark.split('').reversed.join()}${line.substring(at + t.length)}';
    }).join('\n');

/// [s] shown as written, whatever marks it has in it.
String escapeMarkdown(String s) => _lineStarts(_inline(s));

/// Backslash before what would format, link, tag or open a formula.
String _inline(String s) => s
    .replaceAllMapped(RegExp(r'[\\`*_\[\]<$]|==|~~|%%'), (m) => m[0]!.split('').map((c) => '\\$c').join())
    .replaceAllMapped(RegExp(r'#(?=\S)'), (m) => '\\#')
    .replaceAllMapped(RegExp(r'&(?=#?\w+;)'), (m) => '\\&');

/// A line starting like a heading, quote or rule stays plain text; a list
/// stays a list, and the app's own bullets and tick boxes become Markdown's.
String _lineStarts(String s) => s
    .split('\n')
    .map((l) => l
        .replaceFirstMapped(RegExp(r'^(\s*)(#+\s|>|-{3,}$|={3,}$)'), (m) => '${m[1]}\\${m[2]}')
        .replaceFirstMapped(RegExp(r'^(\s*)[•◦▪]\s+'), (m) => '${m[1]}- ')
        .replaceFirstMapped(RegExp(r'^(\s*)([☐☑])\s+'), (m) => '${m[1]}- [${m[2] == '☑' ? 'x' : ' '}] '))
    .join('\n');
