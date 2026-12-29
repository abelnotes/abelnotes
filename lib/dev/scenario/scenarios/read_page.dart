// Handwriting read in the real app, driven with pointer events from inside so
// it runs the same on web and Android: a lasso on words, then the LaTeX export
// page with its corrections. The ink comes from ABEL_SCN_INK (a URL, or a file
// beside the web build), as {"strokes":[[x,y,x,y,...]],"lassos":[[l,t,r,b],...]}.
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:abelnotes/features/search/search_providers.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_paint_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/latex/circuit_drawing.dart';
import 'package:abelnotes/features/latex/read_review.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'read_page';
const _words = ['invece', 'quindi', 'sopra'];

/// On the same page, read otherwise: found as likely.
const _likely = ['rigettata', 'carico'];
const _ink = String.fromEnvironment('ABEL_SCN_INK', defaultValue: 'scn_ink.json');

RenderBox? _box(bool Function(Widget w) test, {bool last = false}) {
  RenderBox? box;
  void visit(Element e) {
    if (box != null && !last) return;
    final ro = test(e.widget) ? e.renderObject : null;
    if (ro is RenderBox && ro.attached && ro.hasSize) {
      box = ro;
      if (!last) return;
    }
    e.debugVisitOnstageChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return box;
}

var _pointer = 900;

Future<void> _drag(List<Offset> path) async {
  final id = ++_pointer;
  final view = WidgetsBinding.instance.platformDispatcher.views.first.viewId;
  final g = GestureBinding.instance;
  final clock = Stopwatch()..start();
  g.handlePointerEvent(PointerDownEvent(viewId: view, pointer: id, position: path.first));
  for (var i = 1; i < path.length; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 16));
    g.handlePointerEvent(PointerMoveEvent(
        viewId: view, pointer: id, timeStamp: clock.elapsed, position: path[i], delta: path[i] - path[i - 1]));
  }
  await Future<void>.delayed(const Duration(milliseconds: 50));
  g.handlePointerEvent(PointerUpEvent(viewId: view, pointer: id, timeStamp: clock.elapsed, position: path.last));
}

/// Taps what [test] finds, waiting for it to come up; [shot] is taken after.
Future<bool> _tap(String step, bool Function(Widget w) test,
    {String? shot, int waitMs = 900, bool last = false, int seconds = 15}) async {
  RenderBox? b;
  for (var i = 0; i < seconds * 5 && (b = _box(test, last: last)) == null; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  if (b != null) await _drag([b.localToGlobal(b.size.center(Offset.zero))]);
  await Future<void>.delayed(Duration(milliseconds: waitMs));
  scnStep(_scn, step, ok: b != null, extra: {if (shot != null) 'shot': shot});
  if (shot != null) await Future<void>.delayed(const Duration(milliseconds: 1800));
  return b != null;
}

/// Taps [words] where they stand inside a paragraph.
Future<void> _tapWords(String step, String words, {String? shot}) async {
  RenderParagraph? at;
  TextBox? box;
  void visit(Element e) {
    if (at != null) return;
    if (e.renderObject case final RenderParagraph p when p.attached) {
      final i = p.text.toPlainText().indexOf(words);
      if (words.isNotEmpty && i >= 0) {
        at = p;
        box = p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + words.length)).first;
        return;
      }
    }
    e.debugVisitOnstageChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  if (box != null) await _drag([at!.localToGlobal(box!.toRect().center)]);
  await Future<void>.delayed(const Duration(milliseconds: 900));
  scnStep(_scn, step, ok: box != null, extra: {if (shot != null) 'shot': shot});
  if (shot != null) await Future<void>.delayed(const Duration(milliseconds: 1800));
}

bool Function(Widget) _text(String s) => (w) => w is Text && w.data == s;
bool Function(Widget) _tip(String s) => (w) => w is Tooltip && w.message == s;

Future<void> _shot(String name, {Map<String, Object?> extra = const {}, bool ok = true}) async {
  scnStep(_scn, name, ok: ok, extra: {'shot': 'read_$name', ...extra});
  await Future<void>.delayed(const Duration(milliseconds: 1800));
}

/// Writes [s] in the text field on screen, as typed.
Future<void> _type(String s) async {
  EditableText? field;
  void visit(Element e) {
    if (e.widget case final EditableText w) field = w;
    e.debugVisitOnstageChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  field?.controller.text = s;
  field?.onChanged?.call(s);
  scnStep(_scn, 'type', ok: field != null, extra: {'text': s});
  await Future<void>.delayed(const Duration(milliseconds: 1500));
}

Future<void> readPageScenario(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  try {
    final got = await http.get(Uri.base.resolve(_ink));
    final ink = jsonDecode(got.body) as Map<String, dynamic>;
    entry = await library.createNotebook(title: 'scn-read-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    canvas.setTool(CanvasTool.pen);
    for (final s in ink['strokes'] as List) {
      final v = [for (final n in s as List) (n as num).toDouble()];
      canvas.commitAndEndStroke([for (var i = 0; i + 1 < v.length; i += 2) StrokePoint(x: v[i], y: v[i + 1])]);
    }
    syncNavigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future<void>.delayed(const Duration(seconds: 4));
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    List<ContentElement> content() => container.read(canvasProvider)!.currentPage!.layers.content;
    final strokes = content().length;
    await _shot('page', extra: {'strokes': strokes});

    // The written words are found by the library search, once saved and indexed.
    await canvas.saveLocally();
    final find = container.read(searchServiceProvider), clock = Stopwatch()..start();
    var found = 0;
    while (found < _words.length && clock.elapsed.inSeconds < 60) {
      await Future<void>.delayed(const Duration(seconds: 1));
      await container.read(searchIndexerProvider).reconcile();
      found = 0;
      for (final w in _words) {
        if ((await find.search(w, titles: false)).any((h) => h.notebookId == entry!.metadata.id)) found++;
      }
    }
    scnStep(_scn, 'search', ok: found == _words.length, extra: {'found': found, 'ms': clock.elapsedMilliseconds});
    clock.reset();
    final maybe = [
      for (final w in _likely)
        (await find.likely(w))!.where((h) => h.notebookId == entry!.metadata.id).firstOrNull?.snippet
    ];
    scnStep(_scn, 'search_likely', ok: !maybe.contains(null), extra: {'lines': maybe, 'ms': clock.elapsedMilliseconds});

    // Ink under each lasso becomes text boxes and formulas, and comes back.
    String? said;
    for (final (i, words) in (ink['lassos'] as List).indexed) {
      canvas.setTool(CanvasTool.lasso);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final w = [for (final n in words as List) (n as num).toDouble()];
      final r = Rect.fromLTRB(w[0], w[1], w[2], w[3]);
      final layer = _box((w) => w is CanvasPaintLayer)!;
      final view = PageViewTransform.of(container.read(canvasProvider)!, layer.size);
      final corners = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft, r.topLeft];
      await _drag([
        for (var i = 0; i < 4; i++)
          for (var k = 0; k < 10; k++)
            layer.localToGlobal(view.toScreen(Offset.lerp(corners[i], corners[i + 1], k / 10)!)),
        layer.localToGlobal(view.toScreen(r.topLeft)),
      ]);
      await Future<void>.delayed(const Duration(seconds: 1));
      await _shot('lasso$i', ok: container.read(canvasProvider)!.lassoSelection != null);
      bool read() => content().any((e) => e is TextElement || e is MathElement);
      final clock = Stopwatch()..start();
      await _tap('recognize$i', _text(l10n.csRecognize), waitMs: 0);
      while (clock.elapsed.inSeconds < 60 && !read()) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final ms = clock.elapsedMilliseconds;
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await _shot('as_text$i', ok: read(), extra: {
        'ms': ms,
        'text': [for (final e in content()) if (e is TextElement) e.data.content],
        'math': [for (final e in content()) if (e is MathElement) e.data.latex],
        'strokes': content().whereType<StrokeElement>().length,
      });
      for (final e in content()) {
        if (e is TextElement) said ??= e.data.content;
      }
      if (read()) canvas.undo();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await _shot('undone$i', ok: content().length == strokes, extra: {'strokes': content().length});
    }

    // The export page: menu, format, scope, then what was read.
    canvas.setTool(CanvasTool.pen);
    await _tap('menu', _tip(l10n.chromeMore), shot: 'read_menu');
    await _tap('export', _text(l10n.chromeExport));
    await _tap('latex', _text(l10n.csExportAsLatex), shot: 'read_scope');
    final read = Stopwatch()..start();
    // One page only: there is no scope to ask for.
    if (_box((w) => w is ReadReview) == null) await _tap('scope', _text(l10n.csExport), last: true, waitMs: 400);
    await _shot('reading', ok: _box((w) => w is ReadReview) != null);
    bool busy(Widget w) => w is LinearProgressIndicator;
    while (read.elapsed.inSeconds < 240 && _box(busy) != null) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final readMs = read.elapsedMilliseconds;
    await Future<void>.delayed(const Duration(seconds: 3));
    await _shot('review', ok: _box(busy) == null, extra: {'ms': readMs});
    final list = _box((w) => w is ReadReview)!;
    final mid = list.localToGlobal(list.size.center(Offset.zero));
    for (var i = 1; i <= 2; i++) {
      await _drag([for (var k = 0; k <= 12; k++) mid + Offset(0, 150 - 25.0 * k)]);
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      await _shot('review_down$i');
    }
    if (_box((w) => w is FilterChip) != null) {
      await _tap('only_unsure', (w) => w is FilterChip, shot: 'read_only_unsure', waitMs: 1500);
      await _tap('all_again', (w) => w is FilterChip);
    }
    for (var i = 0; i < 2; i++) {
      await _drag([for (var k = 0; k <= 12; k++) mid + Offset(0, -150 + 25.0 * k)]);
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    await _tapWords('piece', said ?? '', shot: 'read_piece');
    await _tap('as_picture', _tip(l10n.rvAsPicture), shot: 'read_as_picture');
    await _tap('back', _tip(l10n.rvAsRead));
    await _type('Per op-amp ci serve DP!');
    await _shot('edit');
    await _tap('circuit', (w) => w is CircuitView, shot: 'read_circuit');
    await _tap('formula', (w) => w is Math && w.mathStyle == MathStyle.display, shot: 'read_formula');
    await _type(r'\frac{a}{');
    await _shot('formula_wrong');
    await _type(r'\frac{a}{b}');
    await _tap('left_out', _tip(l10n.csDelete), shot: 'read_left_out');
    await _tap('undo', _text(l10n.csShortcutUndo));
    await _tapWords('piece_open', 'Per op-amp ci serve DP!');
    final settings = container.read(appSettingsProvider.notifier);
    final theme = container.read(appSettingsProvider).themeMode;
    settings.setThemeMode(ThemeMode.dark);
    await Future<void>.delayed(const Duration(seconds: 1));
    await _shot('dark');
    settings.setThemeMode(theme);
    scnStep(_scn, 'phone', extra: {'act': 'viewport', 'w': 390, 'h': 780});
    await Future<void>.delayed(const Duration(seconds: 2));
    await _shot('phone');
    scnStep(_scn, 'wide', extra: {'act': 'viewport', 'w': 1280, 'h': 800});
    await Future<void>.delayed(const Duration(seconds: 1));
    syncNavigatorKey.currentState!.maybePop();
    await Future<void>.delayed(const Duration(seconds: 1));
    await _shot('leaving', ok: _box(_text(l10n.csDiscard)) != null);
    await _tap('discard', _text(l10n.csDiscard));
    await _shot('after', ok: _box((w) => w is ReadReview) == null && content().length == strokes);

    // Saved for real, with a drawing in the zip (elsewhere a system dialog asks where).
    if (kIsWeb) {
      await _tap('menu_again', _tip(l10n.chromeMore));
      await _tap('export_again', _text(l10n.chromeExport));
      await _tap('latex_again', _text(l10n.csExportAsLatex));
      if (_box((w) => w is ReadReview) == null) await _tap('scope_again', _text(l10n.csExport), last: true, waitMs: 400);
      for (var i = 0; i < 1200 && _box(busy) != null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(seconds: 1));
      await _tapWords('piece_again', said ?? '');
      await _tap('to_drawing', _tip(l10n.rvAsPicture), shot: 'read_to_drawing');
      await _tap('save', _text(l10n.csSave), waitMs: 4000);
      await _shot('saved', ok: _box((w) => w is ReadReview) == null);
    }

    // The same from the library's own field, then in the open notebook.
    if (_box(_tip(l10n.findInNotebook)) != null) {
      await _tap('find', _tip(l10n.findInNotebook));
    } else {
      await _tap('more', _tip(l10n.chromeMore));
      await _tap('find', _text(l10n.findShort));
    }
    await _type('rigettata');
    await _shot('find_likely');
    await _type('');
    syncNavigatorKey.currentState!.pop();
    await Future<void>.delayed(const Duration(seconds: 2));
    if (_box(_text(l10n.onbStartWriting)) != null) {
      // First launch: the button opens a new notebook, the library is behind it.
      await _tap('start', _text(l10n.onbStartWriting), waitMs: 3000);
      await syncNavigatorKey.currentState!.maybePop();
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    await _type('invece');
    await _shot('library_read');
    await _type('carico');
    await _shot('library_likely', ok: _box(_text(l10n.srchLikely)) != null);
    scnStep(_scn, 'phone_library', extra: {'act': 'viewport', 'w': 390, 'h': 780});
    await Future<void>.delayed(const Duration(seconds: 2));
    await _shot('library_phone', ok: _box(_text(l10n.srchLikely)) != null);
    settings.setThemeMode(ThemeMode.dark);
    await Future<void>.delayed(const Duration(seconds: 1));
    await _shot('library_dark');
    settings.setThemeMode(theme);
    scnStep(_scn, 'wide_library', extra: {'act': 'viewport', 'w': 1280, 'h': 800});
    await _type('');
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(4).join(' | ')}');
  }
  try {
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
