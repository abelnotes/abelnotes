// Two windows of one process on the same library (desktop). Both run this:
// the oldest window leads. The driver (Linux) closes a window when a line
// says "close" (or ABEL_SCN_CLOSE does it here, for Wayland), then starts the app again, which only counts what is stored.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/vault/vault_convert.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';
import 'package:abelnotes/features/canvas/presentation/notebook_preview.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/screens/library_screen.dart';
import 'package:abelnotes/ui/services/notebook_opener.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'windows';
const _a = 'scn-win-a', _b = 'scn-win-b';

/// Notebook a is long: this page is far from the first ones.
const _far = 81;

/// Set by the driver. ABEL_SCN_DAV: a WebDAV server with Nextcloud paths and
/// demo/demo, else local mode. ABEL_SCN_E2E: a passphrase, turned on while
/// both windows write. ABEL_SCN_CLOSE: close the windows from here.
/// ABEL_SCN_CYCLES: how many windows to open and close while one draws.
String _env(String name) => Platform.environment['ABEL_SCN_$name'] ?? '';

Future<void> windows(ProviderContainer c) async {
  await Future<void>.delayed(const Duration(seconds: 2));
  if (!await AppWindows.isLeader()) {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('scn_cycling') ?? false) {
      return _Side._runner.invokeMethod<void>('closeWindow');
    }
    return _Side(c, 'w2').second();
  }
  final side = _Side(c, 'w1');
  if (_env('DAV').isNotEmpty && c.read(credentialsProvider) == null) {
    await c.read(credentialsProvider.notifier).login(NextcloudCredentials(
        serverUrl: _env('DAV'), username: 'demo', password: 'demo'));
  }
  await c.read(notebookListProvider.notifier).refresh(showProgress: false);
  // Set by the driver for the start that counts.
  final counts = (await SharedPreferences.getInstance()).getBool('scn_count') ?? false;
  await (counts ? side.count() : side.first());
}

/// Dart code running in the background for [ms], as an index or a save does.
int _busy(int ms) {
  final end = Stopwatch()..start();
  var n = 0;
  while (end.elapsedMilliseconds < ms) {
    n = (n * 31 + 7) % 1000003;
  }
  return n;
}

class _Side {
  _Side(this.c, this.who);
  final ProviderContainer c;
  final String who;

  void step(String name, {bool ok = true, Map<String, Object?> extra = const {}}) =>
      scnStep(_scn, '$who:$name', ok: ok, extra: extra);

  CanvasNotifier get canvas => c.read(canvasProvider.notifier);
  int get strokes => scnStrokeCount(c.read(canvasProvider)!.currentPage!);

  NotebookEntry? entry(String title) => (c.read(notebookListProvider).valueOrNull ?? [])
      .where((e) => e.metadata.title == title)
      .firstOrNull;

  /// The list starts over when the library is unlocked or the login changes.
  Future<NotebookEntry> find(String title) async {
    NotebookEntry? e;
    final ok = await until(() => (e = entry(title)) != null, seconds: 30);
    if (!ok) step('listed $title', ok: false);
    return e!;
  }

  /// Tells the other window through the shared preferences, which is a check
  /// of its own.
  Future<void> say(String what) async =>
      (await SharedPreferences.getInstance()).setBool('scn_$what', true);

  Future<bool> until(FutureOr<bool> Function() ok, {int seconds = 20}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      if (await ok()) return true;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return false;
  }

  Future<void> heard(String what) async {
    final prefs = await SharedPreferences.getInstance();
    step('heard $what', ok: await until(() async {
      await prefs.reload();
      return prefs.getBool('scn_$what') ?? false;
    }));
  }

  /// As a tap on its card does.
  void open(NotebookEntry e) {
    Element? library;
    void visit(Element x) {
      if (x.widget is LibraryScreenV2) library = x;
      if (library == null) x.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(visit);
    unawaited(openNotebookAndNavigate(library!, library! as WidgetRef, e));
  }

  bool get _editorShown {
    var found = false;
    void visit(Element x) {
      found = found || x.widget is EditorWithReference;
      if (!found) x.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(visit);
    return found;
  }

  /// A real press on what [test] finds.
  Future<void> tap(String name, bool Function(Widget w) test) async {
    Offset? at;
    void visit(Element e) {
      if (at != null) return;
      final box = test(e.widget) ? e.renderObject : null;
      if (box is RenderBox && box.attached && box.hasSize) {
        at = box.localToGlobal(box.size.center(Offset.zero));
      } else {
        e.visitChildren(visit);
      }
    }

    step('tap $name', ok: await until(() {
      WidgetsBinding.instance.rootElement!.visitChildren(visit);
      return at != null;
    }), extra: {'editor': _editorShown, 'inUse': notebookInUse});
    final view = WidgetsBinding.instance.platformDispatcher.views.first.viewId;
    for (final e in [
      PointerDownEvent(viewId: view, pointer: 901, position: at!),
      PointerUpEvent(viewId: view, pointer: 901, position: at!),
    ]) {
      GestureBinding.instance.handlePointerEvent(e);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
  }

  Future<void> leave() async {
    // The notebook is there before its page: back does nothing on the loader.
    await until(() => _editorShown);
    syncNavigatorKey.currentState!.maybePop();
    final gone = await until(() => !_editorShown, seconds: 5);
    final since = DateTime.now();
    final closed = await until(() => !notebookInUse && c.read(canvasProvider) == null);
    step('left', ok: gone && closed, extra: {
      'gone': gone,
      'closed': closed,
      'ms': DateTime.now().difference(since).inMilliseconds,
    });
  }

  Future<void> draw(int n, int seed, {int gapMs = 20}) async {
    canvas.setTool(CanvasTool.pen);
    final page = c.read(canvasProvider)!.currentPage!;
    final rnd = Random(seed);
    for (var i = 0; i < n; i++) {
      canvas.commitAndEndStroke(syntheticStroke(rnd, page.width, page.height));
      await Future<void>.delayed(Duration(milliseconds: gapMs));
    }
  }

  static const _runner = MethodChannel('abelnotes/windows');

  Future<void> close({bool last = false}) async {
    step('close', extra: {'last': last});
    if (_env('CLOSE').isNotEmpty) {
      await _runner.invokeMethod<void>('closeWindow');
    }
    await Future<void>.delayed(const Duration(seconds: 30)); // gone by then
  }

  Future<void> first() async {
    final seededA = await scnSeedBig(c, pages: 100, strokes: 4, textPage: 2, findWord: 'alpha', title: _a);
    final seededB = await scnSeedBig(c, pages: 2, strokes: 4, textPage: 1, findWord: 'beta', title: _b);
    await c.read(notebookListProvider.notifier).refresh(showProgress: false);
    open(await find(_a));
    step('open', ok: await until(() => c.read(canvasProvider)?.metadata.id == seededA.metadata.id));
    await Future<void>.delayed(const Duration(seconds: 1));
    canvas.goToPage(_far);
    await scnWaitPage(c, _far);
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    await tap('more', (w) => w is HwIcon && w.name == 'more' && w.size == 16);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    step('menu');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await tap('new window', (w) => w is Text && w.data == l10n.winOpenNewWindow);
    await heard('mirror');
    await draw(1, 1);
    await say('drew');
    await heard('mirror_ok');
    await heard('b_open');
    step('b is held', ok: await AppWindows.heldElsewhere(seededB.metadata.id));
    final before = strokes;
    c.read(appSettingsProvider.notifier).toggleFavorite(seededA.metadata.id);
    if (_env('E2E').isNotEmpty) {
      final e2e = c.read(e2eControllerProvider);
      await e2e.enable(_env('E2E'));
      unawaited(e2e.migrate());
    }
    await draw(60, 2);
    step('drew while the other did', ok: strokes == before + 60, extra: {'strokes': strokes});
    final favs = c.read(appSettingsProvider).favoriteNotebookIds;
    step('both favourites', ok: await until(() => c.read(appSettingsProvider).favoriteNotebookIds.length == 2), extra: {'n': favs.length});
    if (_env('E2E').isNotEmpty) {
      step('encrypted', ok: await until(() => c.read(e2eControllerProvider).value.state == E2eState.on && c.read(e2eControllerProvider).value.mode == E2eMode.unlocked, seconds: 40));
    }
    await say('w1_done');
    step('other window gone', ok: await until(() async =>
        await _runner.invokeMethod<int>('count') == 1, seconds: 40));
    step('b is free', ok: !await AppWindows.heldElsewhere(seededB.metadata.id));
    // Windows that come and go must leave this one drawing.
    final cycles = int.tryParse(_env('CYCLES')) ?? 0;
    if (cycles > 0) await (await SharedPreferences.getInstance()).setBool('scn_cycling', true);
    var frames = 0;
    for (var i = 0; i < cycles; i++) {
      await AppWindows.openInNewWindow();
      step('cycle', ok: await until(() async {
        canvas.setZoomAndPan(1 + (frames++ % 50) / 100, Offset.zero);
        return await _runner.invokeMethod<int>('count') == 1;
      }));
    }
    await draw(1, 3);
    await leave();
    open(await find(_b));
    step('open b', ok: await until(() => c.read(canvasProvider)?.metadata.id == seededB.metadata.id));
    await Future<void>.delayed(const Duration(seconds: 1));
    step('b has it all', ok: strokes == 65, extra: {'strokes': strokes});
    await draw(1, 4, gapMs: 0);
    await close(last: true);
  }

  Future<void> second() async {
    final a = await until(() => c.read(windowMirrorProvider) != null);
    await Future<void>.delayed(const Duration(seconds: 1));
    final st = c.read(canvasProvider);
    step('mirror', ok: a && st != null, extra: {'page': st?.currentPageIndex, 'strokes': st == null ? null : strokes});
    step('same page', ok: st?.currentPageIndex == _far && st?.currentPage != null);
    for (final i in [0, 40, 99, _far]) {
      await canvas.goToPage(i);
      final shown = c.read(canvasProvider);
      step('page ${i + 1}', ok: shown?.currentPageIndex == i && shown?.currentPage != null && strokes == 4);
    }
    canvas.setZoomAndPan(1.7, const Offset(-50, -60));
    step('read-only', ok: canvas.isPreview);
    await say('mirror');
    await heard('drew');
    step('mirror follows', ok: await until(() => strokes == 5), extra: {'strokes': strokes, 'page': c.read(canvasProvider)?.currentPageIndex});
    final after = c.read(canvasProvider)!;
    step('view kept', ok: after.zoom == 1.7 && after.panOffset == const Offset(-50, -60) && after.currentPageIndex == _far);
    await say('mirror_ok');
    await leave();
    open(await find(_b));
    step('open b', ok: await until(() => c.read(canvasProvider)?.metadata.title == _b));
    step('a is held', ok: await AppWindows.heldElsewhere(entry(_a)!.metadata.id));
    await say('b_open');
    c.read(appSettingsProvider.notifier).toggleFavorite(entry(_b)!.metadata.id);
    await draw(60, 5);
    await heard('w1_done');
    // Closed right after a stroke: it has to be on disk all the same.
    await draw(1, 6, gapMs: 0);
    // And with work of this window still going on once it is gone.
    unawaited(compute(_busy, 4000));
    await close();
  }

  /// The second start.
  Future<void> count() async {
    if (_env('E2E').isNotEmpty) {
      final e2e = c.read(e2eControllerProvider);
      await until(() => e2e.value.mode != E2eMode.checking);
      if (e2e.value.mode == E2eMode.locked) await e2e.unlockWithPassphrase(_env('E2E'));
      step('unlocked', ok: e2e.value.mode == E2eMode.unlocked);
      await c.read(notebookListProvider.notifier).refresh(showProgress: false);
    }
    for (final (title, page, want) in [(_a, _far, 66), (_b, 0, 66)]) {
      open(await find(title));
      await until(() => c.read(canvasProvider)?.metadata.title == title);
      canvas.goToPage(page);
      await scnWaitPage(c, page);
      final all = await until(() => strokes == want);
      step('stored $title', ok: all, extra: {'strokes': strokes, 'want': want});
      await leave();
    }
    // A device setting: a device that only has the server knows none.
    final fresh = (await SharedPreferences.getInstance()).getBool('scn_w1_done') == null;
    step('favourites', ok: c.read(appSettingsProvider).favoriteNotebookIds.length == (fresh ? 0 : 2));
    if (_env('E2E').isNotEmpty) {
      await VaultKeeper.instance.convert();
      final left = await compute(vaultPending, (c.read(fileServiceProvider).vaultRoots, true));
      step('all sealed', ok: left.isEmpty, extra: {'left': left.length});
    }
    step('no repair needed', ok: (await c.read(fileServiceProvider).database.rawQuery('PRAGMA integrity_check')).first.values.first == 'ok');
  }
}
