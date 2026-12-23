// Resident memory of this process in MB: real on io platforms, null on web.
export 'scn_rss_io.dart'
    if (dart.library.js_interop) 'scn_rss_web.dart';