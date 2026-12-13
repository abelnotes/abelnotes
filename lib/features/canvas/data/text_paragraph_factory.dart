import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:abelnotes/core/config/japanese_font.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Shared builder for the ui.Paragraph that represents a [TextData] element.
///
/// This is the single source of truth for how text elements are shaped:
/// [CanvasRenderEngine] paints exactly this paragraph, and the import
/// paginator measures exactly this paragraph to decide page breaks — so a
/// page break computed at import time can never disagree with what the
/// canvas later draws.
///
/// Matches http(s):// URLs and bare www. links inside text content, so
/// they can be rendered as styled (blue + underlined) link spans. Kept in
/// sync with the Ctrl+click hit-test in canvas_screen.dart.
final RegExp urlInTextPattern = RegExp(
  r'((https?://)|(www\.))[^\s]+',
  caseSensitive: false,
);

// Set from the resolved app locale so canvas painting and import pagination
// make the same font choice, even when the operating system uses another locale.
bool preferJapaneseTypography = false;

/// Resolve the effective ui.TextStyle for one rich span (or the legacy
/// whole-element run when [span] is null). [asLink] layers the blue
/// underline link affordance on top.
ui.TextStyle textStyleFor(TextData t, TextSpanData? span,
    {bool asLink = false, bool japanese = false}) {
  final bold = (span?.bold ?? false) || t.bold;
  final italic = (span?.italic ?? false) || t.italic;
  final underline = (span?.underline ?? false) || asLink;
  final strike = span?.strikethrough ?? false;
  final color = asLink
      ? const Color(0xFF1565C0)
      : Color(span?.color ?? t.color);
  TextDecoration deco = TextDecoration.none;
  if (underline && strike) {
    deco = TextDecoration.combine(
        [TextDecoration.underline, TextDecoration.lineThrough]);
  } else if (underline) {
    deco = TextDecoration.underline;
  } else if (strike) {
    deco = TextDecoration.lineThrough;
  }
  return ui.TextStyle(
    color: color,
    fontSize: span?.fontSize ?? t.fontSize,
    fontFamily: span?.fontFamily ?? t.fontFamily,
    fontFamilyFallback: japanese ? japaneseFontFallback : null,
    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    decoration: deco,
    decorationColor: color,
  );
}

/// The styled runs of [textData], in paragraph order: rich spans when
/// present, otherwise one legacy run carrying the element-level style
/// (null span). Inside each run, URL matches get the link affordance so
/// Ctrl+click targets stay visible in both forms.
Iterable<({String text, TextSpanData? span, bool asLink})> textRuns(
    TextData textData) sync* {
  final runs =
      textData.spans.isNotEmpty ? textData.spans : <TextSpanData?>[null];
  for (final span in runs) {
    final text = span?.text ?? textData.content;
    var last = 0;
    for (final m in urlInTextPattern.allMatches(text)) {
      if (m.start > last) {
        yield (text: text.substring(last, m.start), span: span, asLink: false);
      }
      yield (text: text.substring(m.start, m.end), span: span, asLink: true);
      last = m.end;
    }
    if (last < text.length) {
      yield (text: text.substring(last), span: span, asLink: false);
    }
  }
}

/// Build (and lay out) the paragraph for [textData]. [width] overrides the
/// layout width; defaults to the element's own box width.
ui.Paragraph buildTextParagraph(TextData textData, {double? width}) {
  final japanese = preferJapaneseTypography ||
      containsKana(textData.content) ||
      textData.spans.any((span) => containsKana(span.text));
  if (japanese) unawaited(ensureJapaneseFont());
  final paragraphStyle = ui.ParagraphStyle(
    locale: japanese ? const Locale('ja') : null,
    textAlign: textData.alignment == 'center'
        ? TextAlign.center
        : textData.alignment == 'right'
            ? TextAlign.right
            : TextAlign.left,
  );
  final builder = ui.ParagraphBuilder(paragraphStyle);
  var any = false;
  for (final r in textRuns(textData)) {
    any = true;
    builder
      ..pushStyle(textStyleFor(
        textData,
        r.span,
        asLink: r.asLink,
        japanese: japanese,
      ))
      ..addText(r.text)
      ..pop();
  }
  if (!any) {
    builder
      ..pushStyle(textStyleFor(textData, null, japanese: japanese))
      ..addText('');
  }
  return builder.build()
    ..layout(ui.ParagraphConstraints(width: width ?? textData.width));
}
