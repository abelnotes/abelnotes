export 'web_update_stub.dart'
    if (dart.library.js_interop) 'web_update_web.dart';

/// The page's newer build, downloaded and waiting for a reload.
abstract class WebUpdate {
  /// Calls [onReady] when a newer build is waiting, now or later.
  void watch(void Function() onReady);

  /// Every local write is stored and there was none for [quiet].
  bool settledFor(Duration quiet);

  /// The browser refused a local write: only memory has it, so no reload.
  bool get storageFailed;

  /// False when this build already reloaded the page by itself once.
  bool get mayReloadAlone;

  void reload();
}
