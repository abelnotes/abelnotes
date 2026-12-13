import 'package:flutter/widgets.dart';

/// App binding whose [disableAnimations] can be forced on for e-ink: every
/// duration-based framework animation (routes, dialogs, sheets, implicit
/// animations) then runs at 5 %, about one frame.
class AbelBinding extends WidgetsFlutterBinding {
  static bool einkAnimationsOff = false;

  /// Call first in main(), instead of WidgetsFlutterBinding.ensureInitialized.
  static void install() => AbelBinding();

  @override
  bool get disableAnimations => einkAnimationsOff || super.disableAnimations;
}
