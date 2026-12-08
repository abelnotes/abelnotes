import 'package:flutter/foundation.dart';

import 'device_class.dart';

/// True on a phone or tablet (native, or the web build on a touch device).
bool get isTouchPlatform => kIsWeb
    ? isWebTouchDevice
    : (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);
