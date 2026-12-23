import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/services/zip_guard.dart';
import 'package:abelnotes/core/services/import_limits.dart';

/// One SVG layer of a Squid template. Sizes and margins are CSS px (96 dpi).
class SquidTemplateLayer {
  const SquidTemplateLayer({
    required this.svg,
    required this.width,
    required this.height,
    required this.left,
    required this.top,
    required this.tileX,
    required this.tileY,
  });

  final Uint8List svg;
  final double width, height, left, top;
  final bool tileX, tileY;
}

/// A built-in Squid template (`papyr.json` plus its SVG files).
class SquidTemplate {
  const SquidTemplate({
    required this.name,
    required this.backgroundArgb,
    required this.pageWidth,
    required this.pageHeight,
    required this.layers,
  });

  final String name;
  final int backgroundArgb;

  /// Page size in CSS px; -1 when the page is unbounded.
  final double pageWidth, pageHeight;
  final List<SquidTemplateLayer> layers;
}

/// Most tile repetitions a layer may be drawn with.
const int _maxTiles = 20000;
const int _maxPatternTiles = 4000;

/// Longest side of a rendered template, in pixels (as the PDF import).
const int _maxSidePx = 12000;

/// CSS px to PDF points.
const double _pxToPt = 0.75;

double _num(Object? v, double fallback) =>
    v is num && v.isFinite ? v.toDouble() : fallback;

/// Reads a template document; null when [zipBytes] is not a zip holding a
/// valid `papyr.json`. A layer whose SVG is missing or too large is left out.
SquidTemplate? readSquidTemplate(Uint8List zipBytes) {
  try {
    final zip = decodeNotebookArchive(zipBytes);
    Uint8List? read(String name) {
      final f = zip.findFile(name);
      if (f == null || !f.isFile || f.size > ImportLimits.maxZipEntryBytes) {
        return null;
      }
      return Uint8List.fromList(f.content as List<int>);
    }

    final json = read('papyr.json');
    if (json == null) return null;
    final doc = jsonDecode(utf8.decode(json, allowMalformed: true));
    if (doc is! Map) return null;

    final layers = <SquidTemplateLayer>[];
    final raw = doc['layers'];
    for (final l in raw is List ? raw : const []) {
      if (l is! Map || l['src'] is! String) continue;
      final svg = read(l['src'] as String);
      if (svg == null) continue;
      layers.add(SquidTemplateLayer(
        svg: svg,
        width: _num(l['width'], 0),
        height: _num(l['height'], 0),
        left: _num(l['leftMargin'], 0),
        top: _num(l['topMargin'], 0),
        tileX: l['xFill'] == 'pattern',
        tileY: l['yFill'] == 'pattern',
      ));
    }
    final name = doc['name'];
    return SquidTemplate(
      name: name is String ? name : '',
      backgroundArgb: _parseColor(doc['backgroundColor']),
      pageWidth: _num(doc['pageWidth'], -1),
      pageHeight: _num(doc['pageHeight'], -1),
      layers: layers,
    );
  } catch (_) {
    return null;
  }
}

int _parseColor(Object? v) {
  if (v is String) {
    final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(v.trim());
    if (m != null) return 0xFF000000 | int.parse(m.group(1)!, radix: 16);
  }
  return 0xFFFFFFFF;
}

final RegExp _patternBlock =
    RegExp(r'<pattern\b([^>]*)>(.*?)</pattern>', dotAll: true);
final RegExp _rectFill =
    RegExp(r'<rect\b[^>]*\bfill="url\(#([^")]+)\)"[^>]*/>');

double _svgNum(String? v) => double.tryParse(v ?? "") ?? 0;

String? _attr(String tag, String name) =>
    RegExp('\\b$name="([^"]*)"').firstMatch(tag)?.group(1);

/// Unrolls `<pattern>` fills of rectangles into plain repeated shapes under
/// a clip, because vector_graphics fails to decode patterns on the web
/// (CanvasKit). Handles user-space patterns without a transform on `<rect>`
/// fills; anything else, and tilings above [_maxPatternTiles], is left as is.
String expandSvgPatterns(String svg) {
  if (!svg.contains('<pattern')) return svg;
  final patterns =
      <String, ({double x, double y, double w, double h, String body})>{};
  for (final m in _patternBlock.allMatches(svg)) {
    final attrs = m.group(1)!;
    final id = _attr(attrs, 'id');
    final units = _attr(attrs, 'patternUnits');
    final w = _svgNum(_attr(attrs, 'width')),
        h = _svgNum(_attr(attrs, 'height'));
    if (id == null ||
        units != 'userSpaceOnUse' ||
        attrs.contains('patternTransform') ||
        !(w > 0) ||
        !(h > 0)) {
      continue;
    }
    patterns[id] = (
      x: _svgNum(_attr(attrs, 'x')),
      y: _svgNum(_attr(attrs, 'y')),
      w: w,
      h: h,
      body: m.group(2)!,
    );
  }
  if (patterns.isEmpty) return svg;
  var n = 0;
  var out = svg.replaceAllMapped(_rectFill, (m) {
    final pat = patterns[m.group(1)];
    if (pat == null) return m.group(0)!;
    final tag = m.group(0)!;
    final rx = _svgNum(_attr(tag, 'x')), ry = _svgNum(_attr(tag, 'y'));
    final rw = _svgNum(_attr(tag, 'width')), rh = _svgNum(_attr(tag, 'height'));
    if (!(rw > 0) || !(rh > 0)) return tag;
    final i0 = ((rx - pat.x) / pat.w).floor(),
        i1 = ((rx + rw - pat.x) / pat.w).ceil();
    final j0 = ((ry - pat.y) / pat.h).floor(),
        j1 = ((ry + rh - pat.y) / pat.h).ceil();
    if ((i1 - i0).toDouble() * (j1 - j0) > _maxPatternTiles) return tag;
    final id = 'sqpat${n++}';
    final b = StringBuffer(
        '<clipPath id="$id"><rect x="$rx" y="$ry" width="$rw" height="$rh"/>'
        '</clipPath><g clip-path="url(#$id)">');
    for (var j = j0; j < j1; j++) {
      for (var i = i0; i < i1; i++) {
        b.write('<g transform="translate(${pat.x + i * pat.w} '
            '${pat.y + j * pat.h})">${pat.body}</g>');
      }
    }
    b.write('</g>');
    return b.toString();
  });
  for (final id in patterns.keys) {
    if (!out.contains('url(#$id)')) {
      out = out.replaceAllMapped(
          RegExp('<pattern\\b[^>]*\\bid="$id"[^>]*>.*?</pattern>',
              dotAll: true),
          (_) => '');
    }
  }
  return out;
}

/// Replaces `<style>` blocks of simple class rules (`.a, .b {k: v;}`) with
/// presentation attributes on the elements that carry the class, because
/// flutter_svg ignores CSS. A rule overrides an attribute of the same name
/// already on the element, as a stylesheet would. Selectors other than a
/// single class and at-rules are ignored. Linear in the input size.
String inlineSvgCss(String svg) {
  final css = StringBuffer();
  final body = StringBuffer();
  var pos = 0;
  var found = false;
  while (true) {
    final open = svg.indexOf('<style', pos);
    if (open < 0) break;
    final after = open + 6;
    final c = after < svg.length ? svg[after] : '';
    if (c != '>' && c != '/' && c.trim().isNotEmpty) {
      body.write(svg.substring(pos, after));
      pos = after;
      continue;
    }
    final tagEnd = svg.indexOf('>', after);
    if (tagEnd < 0) break;
    if (svg[tagEnd - 1] == '/') {
      // `<style/>`: empty, nothing to collect.
      body.write(svg.substring(pos, open));
      pos = tagEnd + 1;
      found = true;
      continue;
    }
    final close = svg.indexOf('</style>', tagEnd);
    if (close < 0) break;
    found = true;
    css.writeln(svg.substring(tagEnd + 1, close));
    body.write(svg.substring(pos, open));
    pos = close + 8;
  }
  if (!found) return svg;
  body.write(svg.substring(pos));

  final byClass = _parseCssRules(css.toString());
  return _rewriteClasses(body.toString(), byClass);
}

/// class name -> its (rule order, declarations) in source order.
Map<String, List<(int, Map<String, String>)>> _parseCssRules(String raw) {
  var text = raw.replaceAll('<![CDATA[', '').replaceAll(']]>', '');
  final noComments = StringBuffer();
  var p = 0;
  while (true) {
    final s = text.indexOf('/*', p);
    if (s < 0) {
      noComments.write(text.substring(p));
      break;
    }
    noComments.write(text.substring(p, s));
    final e = text.indexOf('*/', s + 2);
    if (e < 0) break;
    p = e + 2;
  }
  text = noComments.toString();

  final out = <String, List<(int, Map<String, String>)>>{};
  var order = 0;
  var i = 0;
  while (i < text.length) {
    final open = text.indexOf('{', i);
    if (open < 0) break;
    final selector = text.substring(i, open).trim();
    if (selector.startsWith('@')) {
      // Skip the whole at-rule block, nested braces included.
      var depth = 0;
      var j = open;
      for (; j < text.length; j++) {
        if (text[j] == '{') depth++;
        if (text[j] == '}' && --depth == 0) break;
      }
      i = j + 1;
      continue;
    }
    final close = text.indexOf('}', open);
    if (close < 0) break;
    i = close + 1;
    final props = <String, String>{};
    for (final d in text.substring(open + 1, close).split(';')) {
      final colon = d.indexOf(':');
      if (colon <= 0) continue;
      final k = d.substring(0, colon).trim();
      final v = d
          .substring(colon + 1)
          .replaceAll(RegExp(r'!\s*important\s*$'), '')
          .trim();
      if (k.isNotEmpty && v.isNotEmpty) props[k] = v;
    }
    if (props.isEmpty) continue;
    final rule = order++;
    for (final sel in selector.split(',')) {
      final s = sel.trim();
      if (RegExp(r'^\.[\w-]+$').hasMatch(s)) {
        (out[s.substring(1)] ??= []).add((rule, props));
      }
    }
  }
  return out;
}

final RegExp _classAttr =
    RegExp(r'''(^|\s)class\s*=\s*(?:"([^"]*)"|'([^']*)')''');

String _rewriteClasses(
    String svg, Map<String, List<(int, Map<String, String>)>> byClass) {
  final out = StringBuffer();
  var pos = 0;
  while (true) {
    final lt = svg.indexOf('<', pos);
    if (lt < 0 || lt + 1 >= svg.length) break;
    if (!RegExp(r'[A-Za-z]').hasMatch(svg[lt + 1])) {
      out.write(svg.substring(pos, lt + 1));
      pos = lt + 1;
      continue;
    }
    // End of the tag: the first `>` outside quotes.
    var end = lt + 1;
    String? quote;
    for (; end < svg.length; end++) {
      final ch = svg[end];
      if (quote != null) {
        if (ch == quote) quote = null;
      } else if (ch == '"' || ch == "'") {
        quote = ch;
      } else if (ch == '>') {
        break;
      }
    }
    if (end >= svg.length) break; // unterminated: leave the rest as is
    out.write(svg.substring(pos, lt));
    pos = end + 1;

    final tag = svg.substring(lt + 1, end);
    final m = _classAttr.firstMatch(tag);
    if (m == null) {
      out.write('<$tag>');
      continue;
    }
    final classes = (m.group(2) ?? m.group(3)!)
        .split(RegExp(r'\s+'))
        .where((c) => c.isNotEmpty);
    final rules = <(int, Map<String, String>)>[
      for (final c in classes) ...?byClass[c]
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final props = <String, String>{};
    for (final r in rules) {
      props.addAll(r.$2);
    }

    var attrs = tag.replaceRange(m.start + m.group(1)!.length, m.end, '');
    var selfClose = false;
    final trimmed = attrs.trimRight();
    if (trimmed.endsWith('/')) {
      selfClose = true;
      attrs = trimmed.substring(0, trimmed.length - 1);
    }
    for (final k in props.keys) {
      attrs = attrs.replaceAll(
          RegExp('\\s${RegExp.escape(k)}\\s*=\\s*(?:"[^"]*"|\'[^\']*\')'), '');
    }
    final added = StringBuffer();
    props.forEach((k, v) {
      if (RegExp(r'^[\w:-]+$').hasMatch(k)) {
        added.write(' $k="${v.replaceAll('"', '&quot;')}"');
      }
    });
    out.write('<${attrs.trimRight()}$added${selfClose ? '/' : ''}>');
  }
  out.write(svg.substring(pos));
  return out.toString();
}

/// Renders [t] as an opaque PNG of [widthPt] x [heightPt] points at [pxPerPt]
/// pixels per point (each side capped at 12000 px). Layer sizes are CSS px
/// (x0.75 to points). A `single` axis draws the SVG once at the layer margin,
/// scaled to the layer size; a tiled axis repeats the SVG at its own size
/// across the page. Null on any failure (undecodable SVG, degenerate size,
/// too many tiles); never throws. Needs `dart:ui`, so call it on the main
/// isolate.
Future<Uint8List?> renderSquidTemplate(
  SquidTemplate t, {
  required double widthPt,
  required double heightPt,
  double pxPerPt = 2,
}) async {
  final pictures = <ui.Picture>[];
  ui.Image? image;
  try {
    bool ok(double v) => v.isFinite && v > 0;
    if (!ok(widthPt) || !ok(heightPt) || !ok(pxPerPt)) return null;
    final outW = (widthPt * pxPerPt).round().clamp(1, _maxSidePx);
    final outH = (heightPt * pxPerPt).round().clamp(1, _maxSidePx);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(ui.Color(t.backgroundArgb), ui.BlendMode.src);
    canvas.scale(outW / widthPt, outH / heightPt);

    for (final layer in t.layers) {
      final info = await vg.loadPicture(
          SvgStringLoader(expandSvgPatterns(
              inlineSvgCss(utf8.decode(layer.svg, allowMalformed: true)))),
          null);
      pictures.add(info.picture);
      final iw = info.size.width, ih = info.size.height;
      if (!ok(iw) || !ok(ih)) return null;

      // Per axis: first origin, step, repeat count and scale in pt per unit.
      ({double start, double step, int count, double scale})? axis(bool tiled,
          double intrinsic, double size, double margin, double page) {
        final left = margin.isFinite ? margin * _pxToPt : 0.0;
        if (!tiled) {
          final dest = ok(size) ? size * _pxToPt : intrinsic * _pxToPt;
          return (start: left, step: dest, count: 1, scale: dest / intrinsic);
        }
        final step = intrinsic * _pxToPt;
        if (!ok(step)) return null;
        var start = left % step;
        if (start > 0) start -= step;
        final count = ((page - start) / step).ceil();
        if (count < 1 || count > _maxTiles) return null;
        return (start: start, step: step, count: count, scale: _pxToPt);
      }

      final ax = axis(layer.tileX, iw, layer.width, layer.left, widthPt);
      final ay = axis(layer.tileY, ih, layer.height, layer.top, heightPt);
      if (ax == null || ay == null) return null;
      if (ax.count * ay.count > _maxTiles) return null;
      for (var iy = 0; iy < ay.count; iy++) {
        for (var ix = 0; ix < ax.count; ix++) {
          canvas.save();
          canvas.translate(ax.start + ix * ax.step, ay.start + iy * ay.step);
          canvas.scale(ax.scale, ay.scale);
          canvas.drawPicture(info.picture);
          canvas.restore();
        }
      }
    }

    final picture = recorder.endRecording();
    pictures.add(picture);
    image = await picture.toImage(outW, outH);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } catch (e) {
    debugPrint('[SquidImport] template render failed: $e');
    return null;
  } finally {
    image?.dispose();
    for (final p in pictures) {
      p.dispose();
    }
  }
}
