import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'package:abelnotes/core/platform/io_web.dart';

import 'web_update.dart';

@JS('abelnotesNewBuild')
external JSString? get _newBuild;

WebUpdate? platformWebUpdate() => _PageUpdate();

/// The other half is the service worker script in web/index.html.
class _PageUpdate implements WebUpdate {
  static const _reloadedFor = 'abelnotes_reloaded_for';

  @override
  void watch(void Function() onReady) {
    web.window.addEventListener(
        'abelnotes-new-build', ((web.Event _) => onReady()).toJS);
    if (_newBuild != null) onReady();
  }

  @override
  bool settledFor(Duration quiet) => WebFs.instance.settledFor(quiet);

  @override
  bool get storageFailed => WebFs.instance.persistError.value != null;

  @override
  bool get mayReloadAlone {
    try {
      return web.window.sessionStorage.getItem(_reloadedFor) !=
          _newBuild?.toDart;
    } catch (_) {
      // No session storage, no way to tell a loop: leave it to the user.
      return false;
    }
  }

  @override
  void reload() {
    try {
      web.window.sessionStorage.setItem(_reloadedFor, _newBuild?.toDart ?? '');
    } catch (_) {}
    web.window.location.reload();
  }
}
