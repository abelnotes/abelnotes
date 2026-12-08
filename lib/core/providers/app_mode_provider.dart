import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the user chose "local-only" mode at onboarding — use the app
/// without connecting any server. Notebooks live purely on-device.
///
/// The auth gate shows the library when EITHER real credentials exist OR
/// this flag is set; otherwise it shows onboarding. Cleared on full logout
/// so the user lands back on onboarding.
final localModeProvider =
    StateNotifierProvider<LocalModeNotifier, bool>((ref) {
  return LocalModeNotifier();
});

class LocalModeNotifier extends StateNotifier<bool> {
  LocalModeNotifier() : super(false) {
    _load();
  }

  static const _key = 'local_mode';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_key) ?? false;
  }

  /// Enter local-only mode (from onboarding's "try now" choice).
  Future<void> enable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
    state = true;
  }

  /// Leave local-only mode (connecting a server, or logging out to
  /// return to onboarding).
  Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, false);
    state = false;
  }
}

/// Whether the user dismissed the empty library's "bring your notes" card.
final importInviteDismissedProvider =
    StateNotifierProvider<ImportInviteNotifier, bool>(
        (ref) => ImportInviteNotifier());

class ImportInviteNotifier extends StateNotifier<bool> {
  // Hidden until prefs say otherwise, so it never flashes for a returning user.
  ImportInviteNotifier() : super(true) {
    _load();
  }

  static const _key = 'import_invite_dismissed';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) state = prefs.getBool(_key) ?? false;
  }

  Future<void> dismiss() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}

/// Set by the welcome screen's "Start writing": the library then creates the
/// first notebook and opens it, so the first screen after is a page.
final startWritingRequestProvider = StateProvider<bool>((ref) => false);
