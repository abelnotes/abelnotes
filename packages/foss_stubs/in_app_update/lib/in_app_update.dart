/// FOSS stand-in for package:in_app_update: no update is ever available.
library;

enum UpdateAvailability {
  unknown,
  updateNotAvailable,
  updateAvailable,
  developerTriggeredUpdateInProgress,
}

enum AppUpdateResult { success, userDeniedUpdate, inAppUpdateFailed }

class AppUpdateInfo {
  const AppUpdateInfo();

  UpdateAvailability get updateAvailability =>
      UpdateAvailability.updateNotAvailable;
  bool get immediateUpdateAllowed => false;
  int get updatePriority => 0;
}

class InAppUpdate {
  static Future<AppUpdateInfo> checkForUpdate() async => const AppUpdateInfo();

  static Future<AppUpdateResult> performImmediateUpdate() async =>
      AppUpdateResult.inAppUpdateFailed;
}
