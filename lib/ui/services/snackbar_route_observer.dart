import 'package:flutter/material.dart';

/// The app's messenger, so snackbars can be cleared from outside a widget.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Snackbars paint above modal routes: a sheet, dialog or menu opening
/// clears them instead of being covered.
class SnackBarRouteObserver extends NavigatorObserver {
  SnackBarRouteObserver(this.messenger);

  final GlobalKey<ScaffoldMessengerState> messenger;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) messenger.currentState?.clearSnackBars();
  }
}
