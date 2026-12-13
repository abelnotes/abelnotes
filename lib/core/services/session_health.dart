/// Remembers, for this run only, whether the user hit a crash or a sync error.
/// The review request (lib/features/review) stays quiet after either.
class SessionHealth {
  SessionHealth._();

  static bool _troubled = false;

  static bool get troubled => _troubled;

  static void markTrouble() => _troubled = true;

  /// Tests only.
  static void reset() => _troubled = false;
}
