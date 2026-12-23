import 'dart:async';

import 'package:abelnotes/core/platform/io.dart' as io;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart';
import 'package:abelnotes/core/services/google_drive_store.dart';
import 'package:abelnotes/core/services/google_oauth.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/native_google_auth.dart';
import 'package:abelnotes/core/services/secure_google_token_storage.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';

/// Backend names as persisted in settings. Strings rather than an enum
/// because they are written to disk and read back by older builds.
class SyncBackend {
  static const webdav = 'webdav';
  static const drive = 'drive';
}

final googleOAuthConfigProvider = Provider<GoogleOAuthConfig>(
    (ref) => GoogleOAuthConfig.fromEnvironment);

final googleTokenStorageProvider = Provider<GoogleTokenStorage>(
    (ref) => const SecureGoogleTokenStorage());

final googleOAuthClientProvider = Provider<GoogleOAuthClient>(
    (ref) => GoogleOAuthClient(ref.watch(googleOAuthConfigProvider)));

/// OAuth client of type "Web application" whose JavaScript origins list the
/// host serving the web build. Empty: Drive is unavailable in the browser.
const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

/// True where the platform's own account picker is the way in.
///
/// Google turned browser redirects off for new Android OAuth clients, so on
/// phones the native sheet isn't merely nicer — it is the flow that still
/// works. The browser has Google's own popup. Desktop has no such component
/// and keeps the loopback flow, and so does the FOSS Android build, which has
/// no Play Services: it carries a desktop client of its own.
bool get useNativeGoogleSignIn => nativeGoogleSignInOn(
    web: kIsWeb,
    android: io.Platform.isAndroid,
    ios: io.Platform.isIOS,
    foss: AppConfig.isFossBuild);

@visibleForTesting
bool nativeGoogleSignInOn({
  required bool web,
  required bool android,
  required bool ios,
  required bool foss,
}) =>
    web || ios || (android && !foss);

/// Mobile and web: the platform owns the tokens, so there is nothing of ours
/// to keep.
final nativeGoogleAuthProvider = Provider<NativeGoogleAuth>((ref) =>
    NativeGoogleAuth(kIsWeb
        ? WebGoogleSignInGateway(googleWebClientId)
        : PluginGoogleSignInGateway(
            // Optional: Android matches its OAuth client by package name and
            // signing certificate, so Drive works without a web client id.
            serverClientId:
                const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID').isEmpty
                    ? null
                    : const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
          )));

/// Desktop: this app holds the refresh token itself and renews it.
final desktopGoogleAuthProvider = Provider<GoogleDriveAuth>((ref) =>
    GoogleDriveAuth(ref.watch(googleOAuthClientProvider),
        ref.watch(googleTokenStorageProvider)));

/// Whichever of the two this platform uses, as the Drive store sees it.
final googleDriveAuthProvider = Provider<DriveAuth>((ref) =>
    useNativeGoogleSignIn
        ? ref.watch(nativeGoogleAuthProvider)
        : ref.watch(desktopGoogleAuthProvider));

/// Whether a Google account is connected, asked of whichever flow is in use.
///
/// Always asked, never stored: on mobile the platform owns the session and on
/// desktop the refresh token can die between launches, so a remembered
/// "connected" flag would be a claim the app can't back up. Invalidate it
/// after signing in or out to re-ask.
final googleDriveSignedInProvider = FutureProvider<bool>((ref) async =>
    useNativeGoogleSignIn
        ? ref.watch(nativeGoogleAuthProvider).isSignedIn
        : ref.watch(desktopGoogleAuthProvider).isSignedIn);

/// The remote the sync engine talks to, or null in local-only mode.
///
/// One backend at a time, chosen by the user: their own server or their
/// Google Drive. Everything downstream sees a [RemoteStore] and neither
/// knows nor cares which one it got.
final backendStoreProvider = Provider<RemoteStore?>((ref) {
  final backend = ref.watch(appSettingsProvider.select((s) => s.syncBackend));
  switch (backend) {
    case SyncBackend.drive:
      // The store is cheap to build and holds only a path->id cache; the
      // credentials live in GoogleDriveAuth, which outlives it.
      final store = GoogleDriveStore(ref.watch(googleDriveAuthProvider));
      ref.onDispose(store.dispose);
      return store;
    case SyncBackend.webdav:
      return ref.watch(webdavServiceProvider);
    default:
      // No explicit choice: fall back to the WebDAV client, which is null
      // unless credentials were saved. Keeps installs made before this
      // setting existed syncing exactly as they did.
      return ref.watch(webdavServiceProvider);
  }
});

/// Encryption status of the current account; checks the key file as soon as
/// the backend is known. Design: lib/core/e2e/README.md.
final e2eControllerProvider = ChangeNotifierProvider<E2eController>((ref) {
  // This device's own files follow: lib/core/vault/README.md.
  final c = E2eController(ref.watch(backendStoreProvider),
      onTurnedOff: () => unawaited(VaultKeeper.instance.turnOff()));
  c.addListener(() {
    final E2eStatus(:mode, :state, :key, :file) = c.value;
    if (mode == E2eMode.unlocked &&
        state == E2eState.on &&
        key != null &&
        file != null) {
      unawaited(VaultKeeper.instance.turnOn(key, file));
    }
  });
  unawaited(c.check().catchError((Object e) {
    debugPrint('[E2E] key file check failed: $e');
  }));
  return c;
});

/// The remote the sync engine talks to, or null in local-only mode: the
/// backend itself while encryption is off, else the encrypting wrapper,
/// which refuses everything while this device has no key (or the key file
/// has not been read yet).
final remoteStoreProvider = Provider<RemoteStore?>((ref) {
  final backend = ref.watch(backendStoreProvider);
  if (backend == null) {
    AppConfig.opaqueRemoteNames = false;
    return null;
  }
  final status = ref.watch(e2eControllerProvider.select((c) => c.value));
  AppConfig.opaqueRemoteNames = status.mode == E2eMode.unlocked;
  switch (status.mode) {
    case E2eMode.off:
      return ref.read(e2eControllerProvider).plainStore ?? backend;
    case E2eMode.checking:
    case E2eMode.locked:
      return EncryptedRemoteStore(backend, null, state: E2eState.on);
    case E2eMode.unlocked:
      return EncryptedRemoteStore(backend, status.key, state: status.state)
        ..onPlaintext = ref.read(e2eControllerProvider).queueSeal;
  }
});
