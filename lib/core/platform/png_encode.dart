/// PNG of raw RGBA pixels, encoded by the browser off the UI thread; null
/// elsewhere (the engine encodes on a thread of its own there).
library;

export 'png_encode_io.dart' if (dart.library.js_interop) 'png_encode_web.dart';
