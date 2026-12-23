export 'web_tab_stub.dart' if (dart.library.js_interop) 'web_tab_web.dart';

/// Where this tab stands with the library stored in the browser.
enum WebTabState {
  /// Another tab has it.
  elsewhere,

  /// That tab was asked to save and let go.
  asking,

  /// It cannot let go: it holds notes the browser refused to store.
  refused,
}
