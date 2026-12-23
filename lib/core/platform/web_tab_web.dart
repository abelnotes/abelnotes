import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'io_web.dart';
import 'web_tab.dart';

// One tab at a time has the library: each keeps its own index of the files
// and its own SQLite pages in memory, so two would overwrite each other.
const _name = 'abelnotes-library';
const _yielded = 'abelnotes_yielded';

/// A reload finds the lock of the page it replaces for a moment.
const _reloadGrace = Duration(seconds: 2);

/// A tab the browser put to sleep never answers: its lock is taken.
const _answerWait = Duration(seconds: 12);
const _saveWait = Duration(seconds: 7);

web.BroadcastChannel? _channel;
Completer<JSAny?>? _held;
Completer<void>? _waiting;
void Function(WebTabState state)? _onState;
Future<void> Function()? _save, _close;
bool _asking = false;
bool _leaving = false;

/// Completes once this tab has the library; until then [onState] says why
/// not. At once on a page without HTTPS, where browsers have no locks.
Future<void> holdWebLibrary(void Function(WebTabState state) onState) async {
  if ((web.window.navigator as JSObject)['locks'].isUndefinedOrNull) return;
  _onState = onState;
  _waiting = Completer<void>();
  _channel = web.BroadcastChannel(_name)
    ..onmessage = ((web.MessageEvent e) => _onMessage(e.data)).toJS;
  final gaveWay = web.window.sessionStorage.getItem(_yielded) != null;
  web.window.sessionStorage.removeItem(_yielded);
  final until = DateTime.now().add(gaveWay ? Duration.zero : _reloadGrace);
  while (!gaveWay && !await _request()) {
    if (DateTime.now().isAfter(until)) break;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  if (_held == null) {
    onState(WebTabState.elsewhere);
    // Back on this tab after closing the other one: go on by itself.
    // Retried a little, the closed tab lets go after this one shows.
    var looking = false;
    Future<void> tryAWhile() async {
      if (looking || _asking) return;
      looking = true;
      for (var i = 0; i < 10 && !await _request(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      looking = false;
    }

    void look(web.Event _) {
      if (web.document.visibilityState == 'visible' && _held == null) {
        unawaited(tryAWhile());
      }
    }

    web.document.addEventListener('visibilitychange', look.toJS);
    web.window.addEventListener('focus', look.toJS);
  }
  await _waiting!.future;
}

/// Before the library goes to another tab: [save] stores what is open, and
/// [close] stops the app once everything saved is stored.
void onWebLibraryAsked(
    {required Future<void> Function() save,
    required Future<void> Function() close}) {
  _save = save;
  _close = close;
}

/// The user wants the library here: the other tab saves and lets go.
void takeWebLibrary() => unawaited(_take());

Future<void> _take() async {
  if (_asking || _held != null) return;
  _asking = true;
  _onState?.call(WebTabState.asking);
  _channel?.postMessage('take'.toJS);
  final until = DateTime.now().add(_answerWait);
  while (_asking && !await _request()) {
    if (DateTime.now().isAfter(until)) {
      await _request(steal: true);
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
  _asking = false;
}

/// True when the lock is ours; it stays so until [_release].
Future<bool> _request({bool steal = false}) async {
  if (_held != null) return true;
  final answer = Completer<bool>();
  JSPromise<JSAny?> granted(web.Lock? lock) {
    if (lock == null || _held != null) {
      if (!answer.isCompleted) answer.complete(_held != null);
      return Future<JSAny?>.value(null).toJS;
    }
    final held = _held = Completer<JSAny?>();
    answer.complete(true);
    if (!_waiting!.isCompleted) _waiting!.complete();
    return held.future.toJS;
  }

  // A browser takes only one of the two options at a time.
  final options =
      steal ? web.LockOptions(steal: true) : web.LockOptions(ifAvailable: true);
  unawaited(web.window.navigator.locks
      .request(_name, options, granted.toJS)
      .toDart
      .then((_) {}, onError: (Object _) {
    if (!answer.isCompleted) {
      answer.complete(false);
    } else if (_held != null && !_leaving) {
      _leave(); // taken while this tab slept: nothing here may be stored
    }
  }));
  return answer.future;
}

void _onMessage(JSAny? data) {
  final message = data.typeofEquals('string') ? (data as JSString).toDart : '';
  if (message == 'take' && _held != null && !_leaving) unawaited(_giveWay());
  if (message == 'refused' && _asking) {
    _asking = false;
    _onState?.call(WebTabState.refused);
  }
}

Future<void> _giveWay() async {
  if (WebFs.instance.persistError.value != null) {
    _channel?.postMessage('refused'.toJS);
    return;
  }
  _leaving = true;
  try {
    await _save?.call().timeout(_saveWait);
  } catch (_) {}
  await WebFs.instance.settle(const Duration(seconds: 2));
  if (WebFs.instance.persistError.value != null) {
    _leaving = false;
    _channel?.postMessage('refused'.toJS);
    return;
  }
  try {
    await _close?.call().timeout(const Duration(seconds: 1));
  } catch (_) {}
  await WebFs.instance.settle(const Duration(seconds: 1));
  _leave();
}

/// This page goes: what it has in memory is no longer the library.
void _leave() {
  _leaving = true;
  WebFs.instance.close();
  try {
    web.window.sessionStorage.setItem(_yielded, '1');
  } catch (_) {}
  _held?.complete(null);
  web.window.location.reload();
}
