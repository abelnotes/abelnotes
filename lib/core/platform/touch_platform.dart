import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, MediaQuery;

import 'device_class.dart';

/// True on a phone or tablet (native, or the web build on a touch device).
bool get isTouchPlatform => kIsWeb
    ? isWebTouchDevice
    : (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

/// A phone in either orientation, or a phone-sized split of a tablet.
bool isPhoneLayout(BuildContext context) =>
    isTouchPlatform && MediaQuery.sizeOf(context).shortestSide < 600;
