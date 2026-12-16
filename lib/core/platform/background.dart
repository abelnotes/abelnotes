/// Runs heavy pure work off the UI isolate where there is one to spare.
library;

export 'background_io.dart' if (dart.library.js_interop) 'background_web.dart';
