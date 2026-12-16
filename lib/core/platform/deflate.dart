/// zlib both ways: `dart:io` natively, the browser's own streams on the web
/// (a pure Dart codec would stall the page there).
library;

export 'deflate_io.dart' if (dart.library.js_interop) 'deflate_web.dart';
