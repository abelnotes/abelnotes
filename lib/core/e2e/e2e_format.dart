import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/page_packing.dart';
import 'package:abelnotes/core/platform/deflate.dart';
import 'package:cryptography/cryptography.dart';

/// Encrypted file format `ABNE`: v1, v2 (compressed payload) and v3
/// (compressed page in the binary form).
/// Design: lib/core/e2e/README.md.
class E2eFormat {
  static const magic = [0x41, 0x42, 0x4E, 0x45]; // "ABNE"
  static const version = 1;
  static const versionDeflated = 2;
  static const versionPage = 3;
  static const keyIdLength = 8;
  static const saltLength = 16;
  static const tagLength = 16;
  static const headerLength = 4 + 1 + keyIdLength + saltLength + 1;
  static const defaultSegmentLog2 = 16;

  static final _gcm = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final _info = utf8.encode('abelnotes file v1');

  /// Whether [bytes] start like an `ABNE` file (any version).
  static bool looksEncrypted(List<int> bytes) {
    if (bytes.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  /// Ciphertext length of [plainLength] bytes.
  static int cipherLength(int plainLength,
      {int segmentLog2 = defaultSegmentLog2}) {
    final seg = 1 << segmentLog2;
    final segments = plainLength ~/ seg + 1;
    return headerLength + plainLength + segments * tagLength;
  }

  /// Plaintext length of an `ABNE` file of [cipherLength] bytes, or null if
  /// no plaintext length gives that size.
  static int? plainLength(int cipherLength,
      {int segmentLog2 = defaultSegmentLog2}) {
    final seg = 1 << segmentLog2;
    final body = cipherLength - headerLength;
    if (body < tagLength) return null;
    // Every full segment is seg + tag; the last one holds 0..seg-1 bytes.
    final full = body ~/ (seg + tagLength);
    final rest = body - full * (seg + tagLength);
    if (rest < tagLength) return null;
    final plain = full * seg + rest - tagLength;
    return E2eFormat.cipherLength(plain, segmentLog2: segmentLog2) ==
            cipherLength
        ? plain
        : null;
  }

  static Future<SecretKey> _fileKey(List<int> libraryKey, List<int> salt) =>
      _hkdf.deriveKey(
          secretKey: SecretKey(libraryKey), nonce: salt, info: _info);

  /// Segment index as a 64-bit big-endian number in the last 8 bytes.
  /// Two 32-bit writes: dart2js has no 64-bit accessors.
  static List<int> _nonce(int index) {
    final n = Uint8List(12);
    ByteData.sublistView(n)
      ..setUint32(4, index ~/ 0x100000000)
      ..setUint32(8, index % 0x100000000);
    return n;
  }

  static List<int> _aad(List<int> header, int index, bool last) {
    final b = BytesBuilder(copy: false)
      ..add(header)
      ..add(_nonce(index).sublist(4))
      ..addByte(last ? 1 : 0);
    return b.takeBytes();
  }

  /// Below this a compressed file would save nothing worth a format.
  static const _compressFrom = 512;

  /// Encrypts [plain] under [libraryKey] ([keyId] names it in the header).
  /// With [compress] the payload is deflated first when that pays: the
  /// length of such a file no longer tells the length of what is inside.
  /// With [page] too, page JSON goes in as the binary form.
  static Future<Uint8List> encrypt(
    List<int> plain, {
    required List<int> libraryKey,
    required List<int> keyId,
    int segmentLog2 = defaultSegmentLog2,
    bool compress = false,
    bool page = false,
    Random? random,
  }) async {
    if (keyId.length != keyIdLength) {
      throw ArgumentError.value(keyId.length, 'keyId', 'must be 8 bytes');
    }
    var fileVersion = version;
    if (compress && plain.length >= _compressFrom) {
      final bytes = plain is Uint8List ? plain : Uint8List.fromList(plain);
      final packed = page ? await packPage(bytes) : null;
      final small = await deflate(packed ?? bytes);
      if (small.length < plain.length * 9 ~/ 10) {
        plain = small;
        fileVersion = packed == null ? versionDeflated : versionPage;
      }
    }
    final rnd = random ?? Random.secure();
    final salt = List<int>.generate(saltLength, (_) => rnd.nextInt(256));
    final header = Uint8List(headerLength)
      ..setRange(0, 4, magic)
      ..[4] = fileVersion
      ..setRange(5, 5 + keyIdLength, keyId)
      ..setRange(5 + keyIdLength, 5 + keyIdLength + saltLength, salt)
      ..[headerLength - 1] = segmentLog2;
    final key = await _fileKey(libraryKey, salt);
    final seg = 1 << segmentLog2;
    final out = Uint8List(cipherLength(plain.length, segmentLog2: segmentLog2))
      ..setRange(0, headerLength, header);
    var at = headerLength;
    final segments = plain.length ~/ seg + 1;
    for (var i = 0; i < segments; i++) {
      final start = i * seg;
      final end = min(start + seg, plain.length);
      final last = i == segments - 1;
      final box = await _gcm.encrypt(
        plain is Uint8List
            ? Uint8List.sublistView(plain, start, end)
            : plain.sublist(start, end),
        secretKey: key,
        nonce: _nonce(i),
        aad: _aad(header, i, last),
      );
      out.setRange(at, at + box.cipherText.length, box.cipherText);
      at += box.cipherText.length;
      out.setRange(at, at + tagLength, box.mac.bytes);
      at += tagLength;
    }
    return out;
  }

  /// Key id named in the header of an `ABNE` file, or null if [bytes] is
  /// not one.
  static Uint8List? keyIdOf(List<int> bytes) {
    if (bytes.length < headerLength || !looksEncrypted(bytes)) return null;
    return Uint8List.fromList(bytes.sublist(5, 5 + keyIdLength));
  }

  /// Decrypts an `ABNE` file. Throws [E2eFormatException] for anything that
  /// is not a complete, untouched file sealed with [libraryKey].
  static Future<Uint8List> decrypt(
    List<int> data, {
    required List<int> libraryKey,
  }) async {
    if (data.length < headerLength + tagLength || !looksEncrypted(data)) {
      throw const E2eFormatException('not an encrypted file');
    }
    if (data[4] < version || data[4] > versionPage) {
      throw E2eFormatException('unknown format version ${data[4]}');
    }
    final segmentLog2 = data[headerLength - 1];
    if (segmentLog2 < 10 || segmentLog2 > 24) {
      throw E2eFormatException('bad segment size 2^$segmentLog2');
    }
    final plainLen = plainLength(data.length, segmentLog2: segmentLog2);
    if (plainLen == null) {
      throw const E2eFormatException('truncated or padded file');
    }
    final header = data.sublist(0, headerLength);
    final salt = data.sublist(5 + keyIdLength, 5 + keyIdLength + saltLength);
    final key = await _fileKey(libraryKey, salt);
    final seg = 1 << segmentLog2;
    final segments = plainLen ~/ seg + 1;
    final out = Uint8List(plainLen);
    var at = headerLength;
    for (var i = 0; i < segments; i++) {
      final last = i == segments - 1;
      final len = last ? plainLen - i * seg : seg;
      final cipher = data is Uint8List
          ? Uint8List.sublistView(data, at, at + len)
          : data.sublist(at, at + len);
      final mac = Mac(data.sublist(at + len, at + len + tagLength));
      at += len + tagLength;
      try {
        final plain = await _gcm.decrypt(
          SecretBox(cipher, nonce: _nonce(i), mac: mac),
          secretKey: key,
          aad: _aad(header, i, last),
        );
        out.setRange(i * seg, i * seg + plain.length, plain);
      } on SecretBoxAuthenticationError {
        throw E2eFormatException('segment $i does not authenticate');
      }
    }
    if (data[4] != version) {
      try {
        final whole = await inflate(out);
        return data[4] == versionPage ? await unpackPage(whole) : whole;
      } on FormatException {
        throw const E2eFormatException('bad compressed payload');
      }
    }
    return out;
  }
}

class E2eFormatException implements Exception {
  const E2eFormatException(this.message);
  final String message;

  @override
  String toString() => 'E2eFormatException: $message';
}
