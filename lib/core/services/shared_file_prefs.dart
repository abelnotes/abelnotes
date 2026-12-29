// Preferences several windows of the app can write; the browser has its own.
export 'shared_file_prefs_io.dart'
    if (dart.library.js_interop) 'shared_file_prefs_web.dart';
