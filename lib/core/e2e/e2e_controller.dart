import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_migrator.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/google_drive_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum E2eMode {
  /// Not known yet for this account: the store stays locked meanwhile.
  checking,

  /// No key file: plain sync, as before.
  off,

  /// Key file, no key on this device: nothing syncs.
  locked,

  /// Key file and key: encrypted sync.
  unlocked,
}

@immutable
class E2eStatus {
  const E2eStatus(this.mode, {this.key, this.file, this.error});

  final E2eMode mode;
  final E2eLibraryKey? key;
  final E2eKeyFile? file;

  /// Last failure to read the key file (offline, server error), if any.
  final Object? error;

  E2eState get state => file?.state ?? E2eState.on;
}

/// Where a device keeps the library key: the OS keyring, or the app's
/// preferences where there is none (headless Linux), like the sync password.
abstract class E2eKeyVault {
  Future<String?> read(String account);
  Future<void> write(String account, String value);
  Future<void> delete(String account);
}

class SecureE2eKeyVault implements E2eKeyVault {
  const SecureE2eKeyVault();
  static const _secure = FlutterSecureStorage();
  static String _name(String account) => 'e2e_key_$account';

  @override
  Future<String?> read(String account) async {
    try {
      final v = await _secure.read(key: _name(account));
      if (v != null) return v;
    } catch (_) {}
    return (await SharedPreferences.getInstance()).getString(_name(account));
  }

  @override
  Future<void> write(String account, String value) async {
    try {
      await _secure.write(key: _name(account), value: value);
      return;
    } catch (_) {}
    await (await SharedPreferences.getInstance())
        .setString(_name(account), value);
  }

  @override
  Future<void> delete(String account) async {
    try {
      await _secure.delete(key: _name(account));
    } catch (_) {}
    await (await SharedPreferences.getInstance()).remove(_name(account));
  }
}

/// Reads the key file of the current account and holds this device's key.
/// Design: lib/core/e2e/README.md.
class E2eController extends ValueNotifier<E2eStatus> {
  E2eController(this.remote, {E2eKeyVault? vault})
      : vault = vault ?? const SecureE2eKeyVault(),
        super(const E2eStatus(E2eMode.checking));

  /// The backend itself, not the encrypting wrapper.
  final RemoteStore? remote;
  final E2eKeyVault vault;

  String get _keyPath => '${remote!.basePath}$e2eKeyFileName';
  static String _cacheName(String account) => 'e2e_mode_$account';

  /// Bumped whenever mode, state or library key changes: a sync pass that
  /// started under another generation must not trust its listing.
  int get generation => _generation;
  int _generation = 0;

  @override
  set value(E2eStatus next) {
    final prev = super.value;
    if (prev.mode != next.mode ||
        prev.state != next.state ||
        prev.file?.keyIdHex != next.file?.keyIdHex ||
        prev.key?.idHex != next.key?.idHex) {
      _generation++;
      // The library moved (into or out of .e2e/, or was rewritten by
      // another device): cached folder ids may name trashed folders.
      remote?.forgetCached(remote!.basePath);
    }
    super.value = next;
  }

  /// Version of the key file last read, so [recheck] can skip the download.
  String? _keyVersion;
  DateTime _lastRecheck = DateTime.fromMillisecondsSinceEpoch(0);
  Future<bool>? _rechecking;
  Future<void>? _checking;

  /// Minimum time between two unforced [recheck]s.
  static Duration recheckEvery = const Duration(seconds: 15);

  /// Names the server account + base path; null when it can't be told now
  /// (Drive before its folder exists). Never a shared default: a key kept
  /// under the wrong account would unlock nothing, or the wrong library.
  Future<String?> _account() async {
    try {
      final raw = await remote?.baselineIdentity();
      if (raw == null || raw.isEmpty) return null;
      return sha256.convert(utf8.encode(raw)).toString().substring(0, 32);
    } catch (_) {
      return null;
    }
  }

  Future<String> _requireAccount() async =>
      await _account() ?? (throw StateError('sync account unknown'));

  /// Reads the key file; on failure falls back to what this device last
  /// knew about the account (kept in preferences).
  Future<void> check() =>
      _checking ??= _check().whenComplete(() => _checking = null);

  /// Notices encryption turned on or off on another device while this one
  /// runs: re-reads the key file (a version probe when it is known) and
  /// switches mode without a restart. Errors keep the current status.
  /// Returns true when mode, state or key changed.
  Future<bool> recheck({bool force = false}) {
    if (remote == null) return Future.value(false);
    final running = _rechecking;
    if (running != null) return running;
    if (!force &&
        DateTime.now().difference(_lastRecheck) < recheckEvery &&
        value.mode != E2eMode.checking) {
      return Future.value(false);
    }
    return _rechecking = _recheck().whenComplete(() {
      _lastRecheck = DateTime.now();
      _rechecking = null;
    });
  }

  /// Forces a [recheck]; true when the status moved past [gen].
  Future<bool> changedSince(int gen) async {
    await recheck(force: true);
    return generation != gen;
  }

  Future<bool> _recheck() async {
    final before = generation;
    try {
      if (value.mode == E2eMode.checking) {
        await check();
        return generation != before;
      }
      await _reread();
    } catch (e) {
      debugPrint('[E2E] key file recheck failed: $e');
    }
    return generation != before;
  }

  Future<void> _reread() async {
    final r = remote!;
    final cur = value;
    String? version;
    if (cur.file != null) {
      version = await r.getVersion(_keyPath);
      if (version != null && version == _keyVersion) return;
    }
    E2eKeyFile? file;
    try {
      file = E2eKeyFile.parse(await r.downloadFile(_keyPath));
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) rethrow;
    } on E2eKeyException catch (e) {
      if (cur.mode != E2eMode.locked) {
        _replace(cur, E2eStatus(E2eMode.locked, error: e));
      }
      return;
    }
    final account = await _account();
    final prefs = await SharedPreferences.getInstance();
    if (file == null) {
      _keyVersion = null;
      if (cur.mode == E2eMode.off) return;
      // Turning off removes `.e2e/` before the key file: files still in it
      // mean a key file lost some other way, so stay as we are.
      if (await _treeHasFiles(r)) return;
      if (!identical(value, cur)) return;
      debugPrint('[E2E] key file gone: encryption was turned off elsewhere');
      if (account != null) {
        await vault.delete(account);
        await prefs.setString(_cacheName(account), 'off');
      }
      _replace(cur, const E2eStatus(E2eMode.off));
      return;
    }
    _keyVersion = version ?? await r.getVersion(_keyPath);
    if (cur.file != null && listEquals(cur.file!.encode(), file.encode())) {
      return;
    }
    if (cur.file == null) {
      debugPrint('[E2E] key file appeared: encryption turned on elsewhere');
    }
    if (account == null) {
      _replace(cur, E2eStatus(E2eMode.locked, file: file));
      return;
    }
    await prefs.setString(_cacheName(account), file.keyIdHex);
    final key = E2eLibraryKey.decode(await vault.read(account));
    _replace(
        cur,
        key != null && key.idHex == file.keyIdHex
            ? E2eStatus(E2eMode.unlocked, key: key, file: file)
            : E2eStatus(E2eMode.locked, file: file));
  }

  Future<bool> _treeHasFiles(RemoteStore r) async {
    try {
      final items = await r.listDirectory('${r.basePath}$e2eTreeName/');
      return items.any((i) {
        final name = i.name.replaceAll('/', '');
        return name.isNotEmpty && name != e2eTreeName;
      });
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return false;
      rethrow;
    }
  }

  /// Sets [next] unless something else (unlock, enable) changed the status
  /// while the key file was being read.
  void _replace(E2eStatus cur, E2eStatus next) {
    if (identical(value, cur)) value = next;
  }

  Future<void> _check() async {
    final r = remote;
    if (r == null) {
      value = const E2eStatus(E2eMode.off);
      return;
    }
    final account = await _account();
    final prefs = await SharedPreferences.getInstance();
    if (account == null) return _checkWithoutAccount(r);
    if (!_disposed) {
      trashNote.value = prefs.getBool(_trashName(account)) ?? false;
    }
    if (value.mode == E2eMode.checking) {
      // What this device knew last time, so a plain library syncs at once
      // instead of waiting for the key file round trip.
      final cached = prefs.getString(_cacheName(account));
      if (cached == 'off') {
        value = const E2eStatus(E2eMode.off);
      } else if (cached != null) {
        final key = E2eLibraryKey.decode(await vault.read(account));
        if (key != null && key.idHex == cached) {
          value = E2eStatus(E2eMode.unlocked, key: key);
        }
      }
    }
    E2eKeyFile? file;
    try {
      file = E2eKeyFile.parse(await r.downloadFile(_keyPath));
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) return _fallback(account, prefs, e);
    } on E2eKeyException catch (e) {
      // A key file this build can't read: stay locked, never sync plain.
      value = E2eStatus(E2eMode.locked, error: e);
      return;
    } catch (e) {
      return _fallback(account, prefs, e);
    }
    if (file == null) {
      await prefs.setString(_cacheName(account), 'off');
      value = const E2eStatus(E2eMode.off);
      return;
    }
    await prefs.setString(_cacheName(account), file.keyIdHex);
    final key = E2eLibraryKey.decode(await vault.read(account));
    if (key != null && key.idHex == file.keyIdHex) {
      value = E2eStatus(E2eMode.unlocked, key: key, file: file);
      _resume();
    } else {
      value = E2eStatus(E2eMode.locked, file: file);
    }
  }

  /// No account name yet: the key file decides off or locked, nothing is
  /// remembered or unlocked.
  Future<void> _checkWithoutAccount(RemoteStore r) async {
    try {
      final file = E2eKeyFile.parse(await r.downloadFile(_keyPath));
      value = E2eStatus(E2eMode.locked, file: file);
    } on RemoteStoreException catch (e) {
      value = e.statusCode == 404
          ? const E2eStatus(E2eMode.off)
          : E2eStatus(E2eMode.checking, error: e);
    } catch (e) {
      value = E2eStatus(E2eMode.locked, error: e);
    }
  }

  Future<void> _fallback(
      String account, SharedPreferences prefs, Object error) async {
    final cached = prefs.getString(_cacheName(account));
    if (cached == 'off') {
      value = E2eStatus(E2eMode.off, error: error);
      return;
    }
    final key = E2eLibraryKey.decode(await vault.read(account));
    if (cached != null && key != null && key.idHex == cached) {
      // Encrypted and unlocked last time: keep going on what we know; the
      // state comes back with the next successful read.
      value = E2eStatus(E2eMode.unlocked, key: key, error: error);
      return;
    }
    value = E2eStatus(
        cached == null ? E2eMode.checking : E2eMode.locked,
        error: error);
  }

  Future<void> unlockWithPassphrase(String passphrase) =>
      _unlock((f) => f.unlockWithPassphrase(passphrase));

  Future<void> unlockWithRecovery(String recovery) =>
      _unlock((f) => f.unlockWithRecovery(recovery));

  Future<void> _unlock(
      Future<E2eLibraryKey> Function(E2eKeyFile) open) async {
    final file = value.file;
    if (file == null) throw StateError('no key file to unlock');
    final key = await open(file);
    await vault.write(await _requireAccount(), key.encode());
    value = E2eStatus(E2eMode.unlocked, key: key, file: file);
    _resume();
  }

  /// A pass that stopped halfway (app closed, offline) carries on.
  void _resume() {
    final st = value.state;
    if (value.mode != E2eMode.unlocked || st == E2eState.on) return;
    unawaited((_migrating ??= _pass(encrypt: st == E2eState.migrating)
            .whenComplete(() => _migrating = null))
        .then<void>((_) {}, onError: (Object e) {
      debugPrint('[E2E] ${st.name} pass failed: $e');
    }));
  }

  /// First wait before an unfinished pass tries again; doubles up to
  /// [_maxRetryDelay] while passes get nowhere.
  static Duration retryDelay = const Duration(seconds: 30);
  static const _maxRetryDelay = Duration(minutes: 10);
  Duration? _retryIn;
  Timer? _retryTimer;

  void _retryLater({required bool progressed}) {
    if (_disposed) return;
    var wait = progressed ? retryDelay : (_retryIn ?? retryDelay);
    if (wait > _maxRetryDelay) wait = _maxRetryDelay;
    _retryIn = wait * 2;
    _retryTimer?.cancel();
    _retryTimer = Timer(wait, _resume);
  }

  /// Makes a library key and its recovery key, uploading nothing: the
  /// user confirms the recovery key before [commitEnable] writes anything.
  Future<E2ePrepared> prepare(String passphrase) async {
    final made = await E2eKeyFile.create(passphrase);
    return E2ePrepared._(made.file, made.key, made.recovery);
  }

  /// Writes the key file (state migrating) and keeps the key here. Refuses
  /// if a key file is already there. Run [migrate] next.
  Future<void> commitEnable(E2ePrepared made) async {
    final r = remote ?? (throw StateError('no remote'));
    // Busy from the tap on: the first pass follows.
    progress.value = (0, 0, 0);
    try {
      await r.ensureBaseDirectory();
      final account = await _requireAccount();
      await r.uploadFileConditional(_keyPath, made.file.encode(),
          ifAbsent: true);
      await vault.write(account, made.key.encode());
      await (await SharedPreferences.getInstance())
          .setString(_cacheName(account), made.key.idHex);
    } catch (_) {
      progress.value = null;
      rethrow;
    }
    value = E2eStatus(E2eMode.unlocked, key: made.key, file: made.file);
  }

  /// [prepare] and [commitEnable] in one go; returns the recovery key.
  Future<String> enable(String passphrase) async {
    final made = await prepare(passphrase);
    await commitEnable(made);
    return made.recovery;
  }

  /// Writes a new state into the key file (migration progress).
  Future<void> setState(E2eState state) => _rewrite((f) async => f.withState(state));

  Future<void> changePassphrase(String passphrase) =>
      _rewrite((f) => f.withPassphrase(_unlockedKey, passphrase));

  /// Replaces the recovery key and returns the new one to show once.
  Future<String> newRecoveryKey() async {
    late String recovery;
    await _rewrite((f) async {
      final r = await f.withNewRecovery(_unlockedKey);
      recovery = r.recovery;
      return r.file;
    });
    return recovery;
  }

  Future<E2eMigration>? _migrating;

  /// Done / total files and share of the work done, of the pass running now, null when none runs.
  final ValueNotifier<(int, int, double)?> progress = ValueNotifier(null);

  /// The readable originals went to the server's trash (Nextcloud keeps it
  /// 30 days by default), where only the user should empty it: it is also
  /// their way back. True until they say they know. Drive deletes for good.
  final ValueNotifier<bool> trashNote = ValueNotifier(false);
  static String _trashName(String account) => 'e2e_trash_note_$account';

  Future<void> _setTrashNote(bool on) async {
    final account = await _account();
    if (account == null) return;
    await (await SharedPreferences.getInstance())
        .setBool(_trashName(account), on);
    if (!_disposed) trashNote.value = on;
  }

  Future<void> dismissTrashNote() => _setTrashNote(false);

  /// Rewrites every plaintext file encrypted, then marks the library `on`.
  /// One pass at a time; a partial pass leaves the state `migrating` and the
  /// next check resumes it.
  Future<E2eMigration> migrate() =>
      _migrating ??= _pass(encrypt: true).whenComplete(() => _migrating = null);

  /// Rewrites the library as plaintext and removes the key file.
  Future<E2eMigration> disable() async {
    progress.value = (0, 0, 0);
    try {
      await setState(E2eState.disabling);
    } catch (_) {
      progress.value = null;
      rethrow;
    }
    return _migrating ??=
        _pass(encrypt: false).whenComplete(() => _migrating = null);
  }

  /// How long plain files beside `.e2e/` must stay unchanged before
  /// [adoptStrays] moves them in: a build may still be uploading them.
  static Duration strayQuiet = const Duration(seconds: 60);
  String? _strays;
  DateTime? _straysSince;

  /// Moves in, sealed, the plain files an older build wrote beside `.e2e/`
  /// while encryption was on (it sees an empty library and adds notebooks
  /// there, out of sight of this one). Only once two looks [strayQuiet]
  /// apart found them unchanged. True when files were moved.
  Future<bool> adoptStrays() async {
    final r = remote;
    final cur = value;
    if (r == null ||
        cur.mode != E2eMode.unlocked ||
        cur.state != E2eState.on ||
        _migrating != null) {
      return false;
    }
    final seen = await _strayPrint(r);
    final now = DateTime.now();
    if (seen == null || seen != _strays) {
      _strays = seen;
      _straysSince = seen == null ? null : now;
      return false;
    }
    if (now.difference(_straysSince!) < strayQuiet) return false;
    _strays = _straysSince = null;
    debugPrint('[E2E] moving in plain files an older build left beside .e2e/');
    final m = await migrate();
    return m.copied > 0;
  }

  /// Paths and versions of everything in the base folder but `.e2e/` and
  /// the key file, null when there is nothing.
  Future<String?> _strayPrint(RemoteStore r) async {
    final base = r.basePath;
    final out = <String>[];
    Future<void> walk(String dir) async {
      for (final i in await r.listDirectory(dir)) {
        final name = i.name.endsWith('/')
            ? i.name.substring(0, i.name.length - 1)
            : i.name;
        if (name.isEmpty || '$dir$name/' == dir) continue;
        if (dir == base &&
            (name == e2eTreeName ||
                name == e2eKeyFileName ||
                name == AppConfig.sharedDirName)) {
          continue;
        }
        if (i.isDirectory) {
          await walk('$dir$name/');
        } else {
          out.add('$dir$name ${i.version}');
        }
      }
    }

    try {
      await walk(base);
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
    if (out.isEmpty) return null;
    out.sort();
    return out.join('\n');
  }

  Future<E2eMigration> _pass({required bool encrypt}) async {
    _retryTimer?.cancel();
    final m = E2eMigrator(remote!, _unlockedKey);
    // Already on: these are files an older build left beside `.e2e/`.
    final adopting = encrypt && value.state == E2eState.on;
    var progressed = false;
    var finished = false;
    try {
      // Listing the library comes first and takes a while.
      if (!adopting) progress.value = (0, 0, 0);
      void tick(int d, int t, double share) {
        if (!_disposed) progress.value = (d, t, share);
      }

      final E2eMigration r;
      if (encrypt) {
        // `on` before the plaintext goes: a removal cut short leaves strays
        // for [adoptStrays], never a pass that takes them for newer.
        r = await m.encrypt(
            progress: tick,
            keepExisting: adopting,
            beforeRemove: () async {
              if (value.state != E2eState.on) await setState(E2eState.on);
            });
      } else {
        r = await m.decrypt(progress: tick);
      }
      debugPrint('[E2E] ${encrypt ? 'encrypt' : 'decrypt'} pass: $r');
      for (final p in r.pending.take(5)) {
        debugPrint('[E2E] not copied: $p');
      }
      progressed = r.copied + r.refreshed > 0;
      if (!r.complete) return r;
      if (encrypt && r.removed > 0 && remote is! GoogleDriveStore) {
        await _setTrashNote(true);
      }
      if (!encrypt) {
        await _setTrashNote(false);
        await remote!.delete(_keyPath);
        final account = await _account();
        if (account != null) {
          await vault.delete(account);
          await (await SharedPreferences.getInstance())
              .setString(_cacheName(account), 'off');
        }
        value = const E2eStatus(E2eMode.off);
      }
      finished = true;
      return r;
    } finally {
      if (!_disposed) progress.value = null;
      if (finished) {
        _retryIn = null;
      } else if (!adopting) {
        _retryLater(progressed: progressed);
      }
    }
  }

  final Set<String> _toSeal = {};
  Timer? _sealTimer;

  /// A plaintext file was refused (see [EncryptedRemoteStore.onPlaintext]):
  /// sealed shortly after, then the next sync reads it.
  void queueSeal(String path) {
    if (value.mode != E2eMode.unlocked || !_toSeal.add(path)) return;
    _sealTimer?.cancel();
    _sealTimer = Timer(const Duration(seconds: 2), () async {
      final paths = _toSeal.toList();
      _toSeal.clear();
      try {
        final r = await E2eMigrator(remote!, _unlockedKey).seal(paths);
        debugPrint('[E2E] sealed plaintext files: $r');
      } catch (e) {
        debugPrint('[E2E] sealing plaintext files failed: $e');
      }
    });
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _sealTimer?.cancel();
    _retryTimer?.cancel();
    progress.dispose();
    trashNote.dispose();
    super.dispose();
  }

  /// Forgets the key on this device only; the library stays encrypted.
  Future<void> forgetKeyOnThisDevice() async {
    final account = await _account();
    if (account != null) await vault.delete(account);
    value = E2eStatus(E2eMode.locked, file: value.file);
  }

  E2eLibraryKey get _unlockedKey =>
      value.key ?? (throw StateError('library is locked'));

  /// Read-modify-write of the key file guarded by its version, so two
  /// devices changing it at once can't lose each other's change silently.
  Future<void> _rewrite(
      Future<E2eKeyFile> Function(E2eKeyFile current) change) async {
    final r = remote ?? (throw StateError('no remote'));
    for (var attempt = 0;; attempt++) {
      final version = await r.getVersion(_keyPath);
      final current = E2eKeyFile.parse(await r.downloadFile(_keyPath));
      if (current.keyIdHex != _unlockedKey.idHex) {
        throw const E2eKeyException('the library key changed elsewhere');
      }
      final next = await change(current);
      try {
        await r.uploadFileConditional(_keyPath, next.encode(),
            ifMatchVersion: version);
        value = E2eStatus(E2eMode.unlocked, key: value.key, file: next);
        return;
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 412 || attempt >= 3) rethrow;
      }
    }
  }
}

/// A library key made but not yet written, see [E2eController.prepare].
class E2ePrepared {
  E2ePrepared._(this.file, this.key, this.recovery);
  final E2eKeyFile file;
  final E2eLibraryKey key;

  /// Shown to the user once.
  final String recovery;
}
