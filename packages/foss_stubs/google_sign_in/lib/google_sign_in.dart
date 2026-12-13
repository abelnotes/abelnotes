/// FOSS stand-in for package:google_sign_in: the subset AbelNotes calls.
/// Every sign-in path fails with [GoogleSignInExceptionCode.uiUnavailable].
library;

enum GoogleSignInExceptionCode {
  unknownError,
  canceled,
  interrupted,
  clientConfigurationError,
  providerConfigurationError,
  uiUnavailable,
  userMismatch,
}

class GoogleSignInException implements Exception {
  const GoogleSignInException({
    required this.code,
    this.description,
    this.details,
  });

  final GoogleSignInExceptionCode code;
  final String? description;
  final Object? details;

  @override
  String toString() =>
      'GoogleSignInException(code $code, $description, $details)';
}

const _unavailable = GoogleSignInException(
  code: GoogleSignInExceptionCode.uiUnavailable,
  description: 'Google sign-in is not part of this build',
);

class GoogleSignInClientAuthorization {
  const GoogleSignInClientAuthorization({required this.accessToken});
  final String accessToken;
}

class GoogleSignInAccount {
  GoogleSignInAccount._();
  String get id => '';
  String get email => '';
  String? get displayName => null;
  String? get photoUrl => null;
}

class GoogleSignInAuthorizationClient {
  const GoogleSignInAuthorizationClient._();

  Future<GoogleSignInClientAuthorization?> authorizationForScopes(
          List<String> scopes) async =>
      null;

  Future<GoogleSignInClientAuthorization> authorizeScopes(
          List<String> scopes) =>
      Future.error(_unavailable);

  Future<void> clearAuthorizationToken({required String accessToken}) async {}
}

class GoogleSignIn {
  GoogleSignIn._();

  static final GoogleSignIn instance = GoogleSignIn._();

  Future<void> initialize({
    String? clientId,
    String? serverClientId,
    String? nonce,
    String? hostedDomain,
  }) async {}

  Future<GoogleSignInAccount?>? attemptLightweightAuthentication({
    bool reportAllExceptions = false,
  }) =>
      null;

  Future<GoogleSignInAccount> authenticate({
    List<String> scopeHint = const <String>[],
  }) =>
      Future.error(_unavailable);

  GoogleSignInAuthorizationClient get authorizationClient =>
      const GoogleSignInAuthorizationClient._();

  Future<void> signOut() async {}

  Future<void> disconnect() async {}
}
