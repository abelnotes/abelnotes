/// FOSS stand-in for package:in_app_review: never available, does nothing.
library;

class InAppReview {
  InAppReview._();

  static final InAppReview instance = InAppReview._();

  Future<bool> isAvailable() async => false;

  Future<void> requestReview() async {}

  Future<void> openStoreListing({
    String? appStoreId,
    String? microsoftStoreId,
  }) async {}
}
