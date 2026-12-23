import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:crypto/crypto.dart';

/// Names of the files in a notebook's `assets/` folder on the server. The
/// app calls them after the imported file (`<uuid>_lab report.pdf_p1.png`),
/// so in an encrypted library they are encrypted too. The same name always
/// gives the same result: devices find each other's files without an index.
/// Design: lib/core/e2e/README.md, "File names".
class E2eNames {
  E2eNames(E2eLibraryKey key) : this.raw(key.key);

  /// Under any other 32-byte key (this device's own, see core/vault).
  E2eNames.raw(List<int> key)
      : _mac = Hmac(sha256, _derive(key, 'abelnotes name tag v1')),
        _stream = Hmac(sha256, _derive(key, 'abelnotes name stream v1'));

  final Hmac _mac, _stream;

  static const prefix = 'N1-';
  static const _tagLength = 16;

  /// Servers stop at 250-255 bytes, and an atomic upload adds a suffix.
  static const maxSealedLength = 230;

  static List<int> _derive(List<int> key, String purpose) =>
      Hmac(sha256, key).convert(utf8.encode(purpose)).bytes;

  static final _uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}');

  static final _titledRoot = RegExp(
      r'^.+_([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(\.abelnote|\.ncnote)$',
      caseSensitive: false);

  /// A notebook's title leaves its name at the top of the library:
  /// `<title>_<id>.abelnote` -> `<id>.abelnote`.
  static String untitled(String rel) {
    if (rel.contains('/')) return rel;
    final m = _titledRoot.firstMatch(rel);
    return m == null ? rel : '${m.group(1)}${m.group(2)!.toLowerCase()}';
  }

  /// [name] as the server sees it; unchanged if the result would not fit.
  String seal(String name) {
    final plain = _pack(name);
    final tag = _mac.convert(plain).bytes.sublist(0, _tagLength);
    final body = base64Url.encode([...tag, ..._xor(plain, tag)]);
    final sealed = '$prefix${body.replaceAll('=', '')}';
    return sealed.length > maxSealedLength ? name : sealed;
  }

  /// The name behind [sealed], or null if it was not sealed with this key.
  String? open(String sealed) {
    if (!sealed.startsWith(prefix)) return null;
    try {
      final body =
          base64Url.decode(base64Url.normalize(sealed.substring(prefix.length)));
      if (body.length <= _tagLength) return null;
      final tag = body.sublist(0, _tagLength);
      final plain = _xor(body.sublist(_tagLength), tag);
      final expected = _mac.convert(plain).bytes;
      for (var i = 0; i < _tagLength; i++) {
        if (tag[i] != expected[i]) return null;
      }
      return _unpack(plain);
    } on FormatException {
      return null;
    }
  }

  /// [rel] is a path below the library's root. Only names inside a
  /// notebook's `assets/` change.
  String sealPath(String rel) => _onNames(rel, seal);
  String openPath(String rel) => _onNames(rel, (n) => open(n) ?? n);

  static final _assets = RegExp('^${RegExp.escape(AppConfig.deltaSyncDir)}'
      '[^/]+/${RegExp.escape(AppConfig.assetsDir)}/');

  /// Whether [rel] is below a notebook's `assets/`, or that folder itself.
  static bool inAssets(String rel) => _assets.hasMatch(rel);

  static String _onNames(String rel, String Function(String) f) {
    final m = _assets.firstMatch(rel);
    if (m == null) return rel;
    return m.group(0)! +
        rel
            .substring(m.end)
            .split('/')
            .map((n) => n.isEmpty ? n : f(n))
            .join('/');
  }

  /// A leading UUID goes in as 16 bytes, which leaves room for long names.
  static Uint8List _pack(String name) {
    final id = _uuid.stringMatch(name);
    if (id == null) return Uint8List.fromList([0, ...utf8.encode(name)]);
    final hex = id.replaceAll('-', '');
    return Uint8List.fromList([
      1,
      for (var i = 0; i < 32; i += 2) int.parse(hex.substring(i, i + 2), radix: 16),
      ...utf8.encode(name.substring(id.length)),
    ]);
  }

  static String? _unpack(List<int> b) {
    if (b[0] == 0) return utf8.decode(b.sublist(1));
    if (b[0] != 1 || b.length < 17) return null;
    final h = [
      for (final x in b.sublist(1, 17)) x.toRadixString(16).padLeft(2, '0')
    ].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}${utf8.decode(b.sublist(17))}';
  }

  List<int> _xor(List<int> data, List<int> tag) {
    final out = Uint8List(data.length);
    for (var at = 0, block = 0; at < data.length; at += 32, block++) {
      final pad = _stream.convert([...tag, block]).bytes;
      for (var i = 0; i < 32 && at + i < data.length; i++) {
        out[at + i] = data[at + i] ^ pad[i];
      }
    }
    return out;
  }
}
