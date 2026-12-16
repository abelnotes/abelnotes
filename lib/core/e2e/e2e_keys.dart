import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show listEquals;

/// Name of the key file, directly under the sync base path.
const e2eKeyFileName = '.abelnotes-keys';

/// Left in its place when encryption is turned off: proof, which only a
/// device with the library key can write, that a user asked for it.
const e2eOffFileName = '.abelnotes-keys-off';

/// Where the library stands. Design: lib/core/e2e/README.md.
enum E2eState {
  /// Files are being rewritten encrypted; plaintext ones are still valid.
  migrating('migrating'),

  /// Every file is encrypted; a plaintext file is refused.
  on('on'),

  /// Files are being rewritten as plaintext before the key file goes.
  disabling('disabling');

  const E2eState(this.wire);
  final String wire;

  static E2eState? of(String? s) {
    for (final v in values) {
      if (v.wire == s) return v;
    }
    return null;
  }
}

/// The unlocked library key and its id.
class E2eLibraryKey {
  E2eLibraryKey(List<int> key, List<int> id)
      : key = Uint8List.fromList(key),
        id = Uint8List.fromList(id) {
    if (key.length != 32 || id.length != 8) {
      throw ArgumentError('library key must be 32 bytes, id 8');
    }
  }

  final Uint8List key;
  final Uint8List id;

  String get idHex => _hex(id);

  /// For the device's secure storage.
  String encode() => '${base64.encode(id)}.${base64.encode(key)}';

  static E2eLibraryKey? decode(String? s) {
    if (s == null) return null;
    final parts = s.split('.');
    if (parts.length != 2) return null;
    try {
      return E2eLibraryKey(base64.decode(parts[1]), base64.decode(parts[0]));
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}

class E2eKeyException implements Exception {
  const E2eKeyException(this.message, {this.wrongSecret = false});
  final String message;

  /// The passphrase or recovery key did not open the library key.
  final bool wrongSecret;

  @override
  String toString() => 'E2eKeyException: $message';
}

/// Contents of [e2eKeyFileName]: the library key wrapped under the
/// passphrase and under the recovery key. Plaintext JSON on purpose: it is
/// read before anything can be decrypted.
class E2eKeyFile {
  E2eKeyFile._(this.json);

  final Map<String, dynamic> json;

  static const format = 1;
  static const minPassphraseLength = 10;
  /// OWASP 2023 for PBKDF2-HMAC-SHA256. Tests lower it.
  static int pbkdf2Iterations = 600000;
  static final _gcm = AesGcm.with256bits();
  static final _info = utf8.encode('abelnotes recovery v1');

  String get keyIdHex => json['key_id'] as String;
  E2eState get state =>
      E2eState.of(json['state'] as String?) ?? E2eState.migrating;

  /// The same file in state [s], signed with the library key.
  E2eKeyFile withState(E2eState s, E2eLibraryKey key) => E2eKeyFile._({
        ...json,
        'state': s.wire,
        'state_mac': _stateMac(key, s),
        'off_hash': offHashOf(offProof(key)),
      });

  /// Whether a device with the library key wrote this state. The server can
  /// write any state, but not this.
  bool stateSignedBy(E2eLibraryKey key) {
    final mac = json['state_mac'];
    return mac is String &&
        listEquals(utf8.encode(mac), utf8.encode(_stateMac(key, state)));
  }

  static String _mac(E2eLibraryKey key, String what) => _hex(hash.Hmac(
          hash.sha256, key.key)
      .convert(utf8.encode('abelnotes $what|${key.idHex}'))
      .bytes);
  static String _stateMac(E2eLibraryKey key, E2eState s) =>
      _mac(key, 'state v1|${s.wire}');

  /// What [e2eOffFileName] holds. [offHash] lets a device without the key
  /// check it too.
  static String offProof(E2eLibraryKey key) => _mac(key, 'off v1');
  static String offHashOf(String proof) =>
      hash.sha256.convert(utf8.encode(proof)).toString();
  String? get offHash => json['off_hash'] as String?;

  Uint8List encode() => Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(json)));

  static E2eKeyFile parse(List<int> bytes) {
    final Object? j;
    try {
      j = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const E2eKeyException('key file is not JSON');
    }
    if (j is! Map<String, dynamic> ||
        j['format'] is! int ||
        j['key_id'] is! String ||
        j['passphrase'] is! Map ||
        j['recovery'] is! Map) {
      throw const E2eKeyException('key file is incomplete');
    }
    if ((j['format'] as int) > format) {
      throw const E2eKeyException('key file from a newer AbelNotes');
    }
    return E2eKeyFile._(j);
  }

  /// A new library key, wrapped under [passphrase] and a fresh recovery
  /// key, which is returned for the user to keep.
  static Future<({E2eKeyFile file, E2eLibraryKey key, String recovery})>
      create(String passphrase, {Random? random}) async {
    checkPassphrase(passphrase);
    final rnd = random ?? Random.secure();
    List<int> bytes(int n) => List<int>.generate(n, (_) => rnd.nextInt(256));
    final key = E2eLibraryKey(bytes(32), bytes(8));
    final recovery = bytes(32);
    final file = E2eKeyFile._({
      'format': format,
      'key_id': key.idHex,
      'passphrase': await _wrapPassphrase(key, passphrase, bytes),
      'recovery': await _wrapRecovery(key, recovery, bytes),
    }).withState(E2eState.migrating, key);
    return (file: file, key: key, recovery: encodeRecoveryKey(recovery));
  }

  /// Same library key under a new passphrase; recovery is untouched.
  Future<E2eKeyFile> withPassphrase(E2eLibraryKey key, String passphrase,
      {Random? random}) async {
    checkPassphrase(passphrase);
    final rnd = random ?? Random.secure();
    return E2eKeyFile._({
      ...json,
      'passphrase': await _wrapPassphrase(
          key, passphrase, (n) => List.generate(n, (_) => rnd.nextInt(256))),
    });
  }

  /// Same library key under a new recovery key, returned for the user.
  Future<({E2eKeyFile file, String recovery})> withNewRecovery(
      E2eLibraryKey key, {Random? random}) async {
    final rnd = random ?? Random.secure();
    List<int> bytes(int n) => List<int>.generate(n, (_) => rnd.nextInt(256));
    final recovery = bytes(32);
    return (
      file: E2eKeyFile._(
          {...json, 'recovery': await _wrapRecovery(key, recovery, bytes)}),
      recovery: encodeRecoveryKey(recovery),
    );
  }

  Future<E2eLibraryKey> unlockWithPassphrase(String passphrase) async {
    final w = json['passphrase'] as Map;
    final kdf = w['kdf'];
    if (kdf != 'pbkdf2-sha256') {
      throw E2eKeyException('unknown key derivation $kdf');
    }
    final wrapKey = await _pbkdf2(passphrase, base64.decode(w['salt']),
        w['iterations'] as int);
    return _unwrap(w, wrapKey);
  }

  Future<E2eLibraryKey> unlockWithRecovery(String recoveryKey) async {
    final raw = decodeRecoveryKey(recoveryKey);
    if (raw == null) {
      throw const E2eKeyException('not a recovery key', wrongSecret: true);
    }
    final w = json['recovery'] as Map;
    final wrapKey = await _recoveryWrapKey(raw, base64.decode(w['salt']));
    return _unwrap(w, wrapKey);
  }

  Future<E2eLibraryKey> _unwrap(Map w, List<int> wrapKey) async {
    try {
      final box = SecretBox(base64.decode(w['box']),
          nonce: base64.decode(w['nonce']), mac: Mac(base64.decode(w['mac'])));
      final key = await _gcm.decrypt(box,
          secretKey: SecretKey(wrapKey), aad: utf8.encode(keyIdHex));
      return E2eLibraryKey(key, _unhex(keyIdHex));
    } on SecretBoxAuthenticationError {
      throw const E2eKeyException('wrong passphrase or recovery key',
          wrongSecret: true);
    } on FormatException {
      throw const E2eKeyException('key file is damaged');
    }
  }

  static void checkPassphrase(String p) {
    if (p.runes.length < minPassphraseLength) {
      throw const E2eKeyException('passphrase too short');
    }
  }

  static Future<Map<String, Object>> _wrapPassphrase(E2eLibraryKey key,
      String passphrase, List<int> Function(int) bytes) async {
    final salt = bytes(16);
    final wrapKey = await _pbkdf2(passphrase, salt, pbkdf2Iterations);
    return {
      'kdf': 'pbkdf2-sha256',
      'iterations': pbkdf2Iterations,
      'salt': base64.encode(salt),
      ...await _seal(key, wrapKey, bytes),
    };
  }

  static Future<Map<String, Object>> _wrapRecovery(E2eLibraryKey key,
      List<int> recovery, List<int> Function(int) bytes) async {
    final salt = bytes(16);
    return {
      'kdf': 'hkdf-sha256',
      'salt': base64.encode(salt),
      ...await _seal(key, await _recoveryWrapKey(recovery, salt), bytes),
    };
  }

  static Future<Map<String, String>> _seal(E2eLibraryKey key,
      List<int> wrapKey, List<int> Function(int) bytes) async {
    final box = await _gcm.encrypt(key.key,
        secretKey: SecretKey(wrapKey),
        nonce: bytes(12),
        aad: utf8.encode(key.idHex));
    return {
      'nonce': base64.encode(box.nonce),
      'box': base64.encode(box.cipherText),
      'mac': base64.encode(box.mac.bytes),
    };
  }

  static Future<List<int>> _pbkdf2(
      String passphrase, List<int> salt, int iterations) async {
    final k = await Pbkdf2(
            macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256)
        .deriveKeyFromPassword(
            password: _normalize(passphrase), nonce: salt);
    return k.extractBytes();
  }

  static Future<List<int>> _recoveryWrapKey(
      List<int> recovery, List<int> salt) async {
    final k = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: SecretKey(recovery), nonce: salt, info: _info);
    return k.extractBytes();
  }

  /// Same text typed on another keyboard must give the same key: trims the
  /// ends only, everything inside counts.
  static String _normalize(String p) => p.trim();
}

// Crockford base32: no I, L, O, U; read back case-insensitive with
// I/L as 1 and O as 0.
const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// 32 bytes as 52 Crockford base32 characters in groups of four.
String encodeRecoveryKey(List<int> raw) {
  var bits = 0, value = 0;
  final out = StringBuffer();
  for (final b in raw) {
    value = (value << 8) | b;
    bits += 8;
    while (bits >= 5) {
      out.write(_alphabet[(value >> (bits - 5)) & 31]);
      bits -= 5;
    }
    value &= (1 << bits) - 1;
  }
  if (bits > 0) out.write(_alphabet[(value << (5 - bits)) & 31]);
  final s = out.toString();
  return [
    for (var i = 0; i < s.length; i += 4) s.substring(i, min(i + 4, s.length))
  ].join('-');
}

/// Inverse of [encodeRecoveryKey], tolerant of case, spaces, dashes and
/// the usual look-alikes; null if it is not 32 bytes' worth.
Uint8List? decodeRecoveryKey(String text) {
  final s = text
      .toUpperCase()
      .replaceAll(RegExp(r'[\s\-]'), '')
      .replaceAll(RegExp('[IL]'), '1')
      .replaceAll('O', '0');
  if (s.length != 52) return null;
  var bits = 0, value = 0;
  final out = <int>[];
  for (final c in s.split('')) {
    final v = _alphabet.indexOf(c);
    if (v < 0) return null;
    value = (value << 5) | v;
    bits += 5;
    if (bits >= 8) {
      out.add((value >> (bits - 8)) & 0xFF);
      bits -= 8;
      value &= (1 << bits) - 1;
    }
  }
  return out.length == 32 ? Uint8List.fromList(out) : null;
}

String _hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

Uint8List _unhex(String s) => Uint8List.fromList([
      for (var i = 0; i + 1 < s.length; i += 2)
        int.parse(s.substring(i, i + 2), radix: 16)
    ]);
