import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show Database;

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_cells.dart';
import 'package:abelnotes/core/vault/vault_convert.dart';

/// Where the key of this device's files is kept. The system's keyring only:
/// beside the files it would protect nothing (README.md).
abstract class VaultKeyStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
}

class KeyringKeyStore implements VaultKeyStore {
  const KeyringKeyStore();
  static const _secure = FlutterSecureStorage();
  @override
  Future<String?> read(String name) => _secure.read(key: name);
  @override
  Future<void> write(String name, String value) =>
      _secure.write(key: name, value: value);
}

enum VaultMode {
  /// Files are kept readable.
  off,

  /// No keyring on this system, or no engine: they stay readable though the
  /// library is encrypted, and the settings say so.
  unavailable,

  /// Files are being turned over, or some could not be yet.
  working,

  /// Everything is sealed.
  sealed,

  /// Sealed files and no key: nothing may be opened (see [VaultKeeper.start]).
  locked,
}

@immutable
class VaultStatus {
  const VaultStatus(this.mode, {this.done = 0, this.total = 0});
  final VaultMode mode;
  final int done, total;
}

/// Owns the key of this device's files and turns them over when encryption
/// goes on or off. Design: README.md beside this.
class VaultKeeper extends ValueNotifier<VaultStatus> {
  VaultKeeper({VaultKeyStore? keys, this.batch = 24})
      : _keys = keys ?? const KeyringKeyStore(),
        super(const VaultStatus(VaultMode.off));

  static VaultKeeper instance = VaultKeeper();

  final VaultKeyStore _keys;
  final int batch;

  /// How long the keyring may take to answer (a locked one asks the user).
  static Duration keyringPatience = const Duration(seconds: 20);
  static const fileName = 'local-vault.json';
  static const _prefsCopy = 'local_vault_v1';

  String? _base;
  List<String> _roots = const [];
  Database? _db;
  Future<T> Function<T>(String path, Future<T> Function() body)? _guard;

  /// {v, id, seal, done, box, file}: `seal` is the form wanted, `done`
  /// that everything has it, `box` the key under the library key, `file` the
  /// library's key file, so that the passphrase opens this device too.
  Map<String, dynamic>? _card;

  bool get _wanted => _card?['seal'] == true;

  /// Reads the card in [base] and the key. Run before anything in there is
  /// opened. False when files are sealed and the key is nowhere: the app must
  /// stop and ask ([unlock], or [start] again), since to the rest of the code
  /// an unreadable store looks like one to fetch again from the server.
  Future<bool> start(String base) async {
    _base = base;
    if (kIsWeb) return true;
    _card = await _readCard();
    if (_card == null && await _sealedWithoutCard()) {
      _card = await _cardFromRing();
      if (_card == null) {
        value = const VaultStatus(VaultMode.locked);
        return false;
      }
    }
    final card = _card;
    if (card == null) return true;
    // Another window of this process may have set it already.
    if (!LocalVault.hasKey) {
      final key = LocalVault.available ? await _keyFromRing(card) : null;
      if (key == null) {
        // Turned off and every file opened again: the key has no more use.
        if (!_wanted && card['done'] == true) return true;
        value = const VaultStatus(VaultMode.locked);
        return false;
      }
      LocalVault.setKey(key);
    }
    LocalVault.setSealing(_wanted);
    value = VaultStatus(!_wanted
        ? VaultMode.off
        : card['done'] == true
            ? VaultMode.sealed
            : VaultMode.working);
    return true;
  }

  /// Whether [unlock] has something to open.
  bool get canUnlock => LocalVault.available && _card?['file'] is String;

  /// The key out of the card, with the library's passphrase or recovery key.
  /// Throws [E2eKeyException] on a wrong one.
  Future<void> unlock(String secret, {required bool recovery}) async {
    final card = _card!;
    final file = E2eKeyFile.parse(utf8.encode(card['file'] as String));
    final library = recovery
        ? await file.unlockWithRecovery(secret)
        : await file.unlockWithPassphrase(secret);
    final key = await _unwrap(card, library);
    if (key == null) {
      throw const E2eKeyException('the key of this device is damaged');
    }
    LocalVault.setKey(key);
    try {
      await _keys
          .write(_name(card), base64.encode(key))
          .timeout(keyringPatience);
    } catch (e) {
      debugPrint('[Vault] keyring: $e'); // asked again next time
    }
    await start(_base!);
  }

  /// What to turn over, once the stores are open. [guard] runs a piece of work
  /// while nobody else writes the notebook a path belongs to.
  void attach(List<String> roots, Database? db,
      Future<T> Function<T>(String path, Future<T> Function() body) guard) {
    _roots = roots;
    _db = db;
    _guard = guard;
    if (_card != null) unawaited(_later(_startDelay));
  }

  static Duration _startDelay = const Duration(seconds: 15);
  @visibleForTesting
  static set startDelay(Duration d) => _startDelay = d;

  Future<void> _later(Duration wait) async {
    await Future<void>.delayed(wait);
    if (!_disposed) await convert();
  }

  static const _cardClaim = 'app:vault-card', _filesClaim = 'app:vault-files';

  /// Runs [work] while no other window is at the same.
  static Future<void> _alone(String claim, Future<void> Function() work) async {
    while (!await AppWindows.claim(claim)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    try {
      await work();
    } finally {
      await AppWindows.release(claim);
    }
  }

  Future<void> _chain = Future.value();
  Future<void> _queued(Future<void> Function() work) =>
      _chain = _chain.then((_) => _alone(_cardClaim, () async {
            // Another window may have made the key meanwhile: a second one
            // would leave the files it sealed without theirs.
            if (_base != null && !kIsWeb) _card = await _readCard() ?? _card;
            await work();
          })).catchError((Object e) {
        debugPrint('[Vault] $e');
        unawaited(CrashLogger.append('[Vault] failed: ${e.runtimeType}'));
      });

  /// The library is encrypted and open here: seal this device's files too.
  /// Called again at every change of the key file, which the card follows.
  Future<void> turnOn(E2eLibraryKey library, E2eKeyFile file) =>
      _queued(() async {
        if (_base == null || kIsWeb || value.mode == VaultMode.locked) return;
        if (!LocalVault.available) {
          value = const VaultStatus(VaultMode.unavailable);
          return;
        }
        final text = utf8.decode(file.encode());
        final old = _card;
        if (old != null && _wanted && old['file'] == text) return;
        List<int>? key = old == null
            ? null
            : await _keyFromRing(old) ?? await _unwrap(old, library);
        if (old != null && key == null) {
          // Readable now, by a key we can't put under the new passphrase.
          return;
        }
        final card = <String, dynamic>{...?old, 'v': 1, 'seal': true};
        if (key == null) {
          final r = Random.secure();
          key = List.generate(32, (_) => r.nextInt(256));
          card['id'] = _idOf(key);
        }
        // In the keyring, and readable back, before any file depends on it.
        if (!await _store(card, key)) {
          value = const VaultStatus(VaultMode.unavailable);
          return;
        }
        card
          ..['file'] = text
          ..['box'] = await _wrap(key, library)
          ..['done'] = _wanted && old?['done'] == true;
        await _writeCard(card);
        if (!LocalVault.hasKey) LocalVault.setKey(key);
        LocalVault.setSealing(true);
        if (card['done'] != true) unawaited(convert());
      });

  /// Encryption was turned off by the user: files go back to readable. The
  /// key stays in the keyring and the card, for a backup found sealed later.
  Future<void> turnOff() => _queued(() async {
        final card = _card;
        if (card == null || !_wanted || value.mode == VaultMode.locked) return;
        await _writeCard({...card, 'seal': false, 'done': false});
        LocalVault.setSealing(false);
        unawaited(convert());
      });

  Future<void>? _converting;

  /// Turns over whatever is not in the wanted form yet. Files can be used
  /// meanwhile, stopping halfway is fine, and what fails (disk full, a file in
  /// use) is tried again: later in this run, then at every start.
  Future<void> convert() => _converting ??= () async {
        var seal = _wanted;
        do {
          await _alone(_filesClaim, () async {
            // What another window turned on or off since counts.
            _card = await _readCard() ?? _card;
            await _convert(seal = _wanted);
          });
        } while (!_disposed && _wanted != seal); // switched meanwhile
      }()
          .whenComplete(() => _converting = null);

  int _tries = 0;
  Future<void> _convert(bool seal) async {
    final guard = _guard;
    if (guard == null || _card == null || !LocalVault.hasKey) return;
    var failed = 0;
    String? error;
    try {
      // New files already take the new form; the second look finds those
      // swapped in or written while the first went round.
      for (var look = 0; look < 4; look++) {
        final todo = await compute(vaultPending, (_roots, seal));
        failed = 0;
        if (todo.isEmpty) break;
        var done = 0;
        _tell(seal, done, todo.length);
        for (final group in _groups(todo)) {
          if (_disposed || _wanted != seal) return;
          if (await _inAnotherWindow(group.first.$1)) {
            failed += group.length; // tried again later
            continue;
          }
          final r = await guard(
              group.first.$1, () => compute(vaultConvert, (group, seal)));
          failed += r.failed;
          error ??= r.error;
          done += group.length;
          _tell(seal, done, todo.length);
        }
      }
      final db = _db;
      if (db != null && db.isOpen) await convertCells(db);
      await _convertPrefs(seal);
      if (seal) await CrashLogger.scrub();
    } catch (e) {
      failed++;
      error ??= '${e.runtimeType}';
      debugPrint('[Vault] pass failed: $e');
    }
    if (_disposed || _wanted != seal) return;
    if (failed > 0) {
      unawaited(CrashLogger.append('[Vault] $failed left, first: $error'));
      _tell(seal, 0, 0);
      if (_tries++ < 5) unawaited(_later(Duration(minutes: _tries)));
      return;
    }
    _tries = 0;
    await _queued(() async {
      if (_disposed || _wanted != seal) return;
      if (_card!['done'] != true) await _writeCard({..._card!, 'done': true});
      value = VaultStatus(seal ? VaultMode.sealed : VaultMode.off);
    });
  }

  /// [guard] keeps out this window's saves only.
  Future<bool> _inAnotherWindow(String path) async {
    final notebooks = p.join(_base!, 'notebooks');
    if (!p.isWithin(notebooks, path)) return false;
    final first = p.split(p.relative(path, from: notebooks)).first;
    return AppWindows.heldElsewhere(AppConfig.notebookStem(first));
  }

  void _tell(bool seal, int done, int total) {
    if (_disposed) return;
    // Back to readable is told by the server's own pass, not by this one.
    value = seal
        ? VaultStatus(VaultMode.working, done: done, total: total)
        : const VaultStatus(VaultMode.off);
  }

  /// Files of one folder together, at most [batch]: a save of that notebook
  /// waits for one group only.
  Iterable<List<Turn>> _groups(List<Turn> turns) sync* {
    var group = <Turn>[];
    for (final turn in turns) {
      if (group.isNotEmpty &&
          (group.length >= batch ||
              p.dirname(turn.$1) != p.dirname(group.first.$1))) {
        yield group;
        group = [];
      }
      group.add(turn);
    }
    if (group.isNotEmpty) yield group;
  }

  /// Preferences that hold titles, folder names or page lists.
  static bool holdsContent(String key) =>
      key == 'app_settings_v1' ||
      key.startsWith('unpushed_base_') ||
      key.startsWith('pending_meta_commit') ||
      key.startsWith('incurable_assets_') ||
      key == 'pending_remote_deletes_v1';

  /// Lists of file names, sealed one by one.
  static bool holdsNames(String key) =>
      key.startsWith('pending_asset_deletes_');

  Future<void> _convertPrefs(bool seal) async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().where(holdsNames).toList()) {
      final names = prefs.getStringList(k);
      if (names == null || names.isEmpty) continue;
      await prefs.setStringList(k, seal ? sealNames(names) : openNames(names));
    }
    for (final k in prefs.getKeys().where(holdsContent)) {
      final v = prefs.get(k);
      if (v is! String || v.isEmpty || LocalVault.isSealedText(v) == seal) {
        continue;
      }
      await prefs.setString(
          k, seal ? LocalVault.sealText(v) : LocalVault.openText(v));
    }
  }

  // ── Key and card ──

  static String _name(Map<String, dynamic> card) => 'local_vault_${card['id']}';
  static String _idOf(List<int> key) => hash.sha256
      .convert([...utf8.encode('abelnotes vault id|'), ...key])
      .toString()
      .substring(0, 16);

  Future<List<int>?> _keyFromRing(Map<String, dynamic> card) async {
    try {
      final v = await _keys.read(_name(card)).timeout(keyringPatience);
      if (v == null) return null;
      final key = base64.decode(v);
      return key.length == 32 && _idOf(key) == card['id'] ? key : null;
    } catch (e) {
      debugPrint('[Vault] keyring: $e');
      return null;
    }
  }

  /// Id of the key last put in the keyring, should both cards be lost.
  static const _lastName = 'local_vault_last';

  Future<Map<String, dynamic>?> _cardFromRing() async {
    try {
      final id = await _keys.read(_lastName).timeout(keyringPatience);
      if (id == null) return null;
      final card = <String, dynamic>{'v': 1, 'id': id, 'seal': true};
      if (await _keyFromRing(card) == null) return null;
      await _writeCard(card);
      return card;
    } catch (e) {
      debugPrint('[Vault] keyring: $e');
      return null;
    }
  }

  /// No card, yet sealed files: both copies were lost. Never the moment to
  /// make a new key. Looks at a few files only, it runs at every start.
  Future<bool> _sealedWithoutCard() async {
    final prefs = await SharedPreferences.getInstance();
    if (LocalVault.isSealedText(prefs.getString('app_settings_v1') ?? '')) {
      return true;
    }
    final root = Directory(p.join(_base!, 'notebooks'));
    if (!await root.exists()) return false;
    final some = [
      await for (final e in root.list().take(20))
        e is Directory ? p.join(e.path, 'document.json') : e.path
    ];
    // What is left to make readable is what is sealed.
    return vaultPending((some, false)).isNotEmpty;
  }

  /// The way out when neither key nor passphrase can be had: everything
  /// sealed is moved aside, not deleted, and the app starts empty, to fetch
  /// the library from the server again. [extra]: content outside the base.
  Future<void> setAside(List<String> extra) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    for (final path in [_base!, ...extra]) {
      final d = Directory(path);
      if (await d.exists()) await d.rename('$path-locked-$stamp');
    }
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().toList()) {
      final v = prefs.get(k);
      if (v is String && LocalVault.isSealedText(v)) await prefs.remove(k);
    }
    await prefs.remove(_prefsCopy);
    _card = null;
    value = const VaultStatus(VaultMode.off);
  }

  Future<bool> _store(Map<String, dynamic> card, List<int> key) async {
    if (await _keyFromRing(card) != null) return true;
    try {
      await _keys
          .write(_name(card), base64.encode(key))
          .timeout(keyringPatience);
      await _keys
          .write(_lastName, '${card['id']}')
          .timeout(keyringPatience);
    } catch (e) {
      debugPrint('[Vault] keyring: $e');
      return false;
    }
    return await _keyFromRing(card) != null;
  }

  static final _gcm = AesGcm.with256bits();
  static SecretKey _wrapKey(E2eLibraryKey library) => SecretKey(hash.Hmac(
          hash.sha256, library.key)
      .convert(utf8.encode('abelnotes local vault v1'))
      .bytes);

  static Future<Map<String, String>> _wrap(
      List<int> key, E2eLibraryKey library) async {
    final box = await _gcm.encrypt(key, secretKey: _wrapKey(library));
    return {
      'nonce': base64.encode(box.nonce),
      'box': base64.encode(box.cipherText),
      'mac': base64.encode(box.mac.bytes),
    };
  }

  static Future<List<int>?> _unwrap(
      Map<String, dynamic> card, E2eLibraryKey library) async {
    try {
      final w = card['box'] as Map;
      final key = await _gcm.decrypt(
          SecretBox(base64.decode(w['box']),
              nonce: base64.decode(w['nonce']),
              mac: Mac(base64.decode(w['mac']))),
          secretKey: _wrapKey(library));
      return _idOf(key) == card['id'] ? key : null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? _parse(String? text) {
    if (text == null) return null;
    try {
      final j = jsonDecode(text);
      return j is Map<String, dynamic> && j['id'] is String ? j : null;
    } on FormatException {
      return null;
    }
  }

  /// The card beside the files, else its copy in the preferences.
  Future<Map<String, dynamic>?> _readCard() async {
    String? text;
    try {
      final f = File(p.join(_base!, fileName));
      if (await f.exists()) text = await f.readAsString();
    } catch (_) {}
    final found = _parse(text);
    if (found != null) return found;
    final prefs = await SharedPreferences.getInstance();
    final copy = _parse(prefs.getString(_prefsCopy));
    return copy?['base'] == _base ? copy : null;
  }

  Future<void> _writeCard(Map<String, dynamic> card) async {
    final f = File(p.join(_base!, fileName));
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(card), flush: true);
    await tmp.rename(f.path);
    await (await SharedPreferences.getInstance())
        .setString(_prefsCopy, jsonEncode({...card, 'base': _base}));
    _card = card;
  }

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
