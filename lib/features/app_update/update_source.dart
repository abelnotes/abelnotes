import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/platform/io.dart' as io;

/// The store the app came from, asked about critical updates only.
abstract class UpdateSource {
  /// True when the store offers an update marked critical.
  Future<bool> criticalUpdateReady();

  /// Starts the store's own full-screen update. Returning means it did not
  /// finish: on success the store restarts the app.
  Future<void> update();

  /// Null where no store can answer: the app is then never blocked.
  static final UpdateSource? app =
      AppConfig.isPlayBuild && !kIsWeb && io.Platform.isAndroid
          ? PlayUpdateSource()
          : null;
}

class PlayUpdateSource implements UpdateSource {
  /// `inAppUpdatePriority` given to a release only when it is critical.
  static const int criticalPriority = 5;

  static bool isCritical(AppUpdateInfo info) =>
      info.updateAvailability == UpdateAvailability.updateAvailable &&
      info.immediateUpdateAllowed &&
      info.updatePriority >= criticalPriority;

  @override
  Future<bool> criticalUpdateReady() async =>
      isCritical(await InAppUpdate.checkForUpdate());

  @override
  Future<void> update() async {
    // Play accepts each answer for one attempt only: ask again first.
    if (await criticalUpdateReady()) await InAppUpdate.performImmediateUpdate();
  }
}
