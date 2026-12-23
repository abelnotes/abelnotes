import 'dart:convert';
import 'dart:ffi';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'package:abelnotes/core/e2e/e2e_names.dart';
import 'package:abelnotes/core/vault/local_vault_errors.dart';
import 'package:abelnotes/features/canvas/data/circuit_recognizer/native_engine_ffi.dart'
    show circuitEngineLibrary;

typedef _SegmentC = Int32 Function(
    Pointer<Uint8>, Pointer<Uint8>, Int64, Pointer<Uint8>, Int64, Int32);
typedef _Segment = int Function(
    Pointer<Uint8>, Pointer<Uint8>, int, Pointer<Uint8>, int, int);

class _Native {
  _Native(DynamicLibrary lib)
      : seal = lib.lookupFunction<_SegmentC, _Segment>('ce_vault_seal',
            isLeaf: true),
        open = lib.lookupFunction<_SegmentC, _Segment>('ce_vault_open',
            isLeaf: true),
        key = lib.lookupFunction<Void Function(Pointer<Uint8>),
            void Function(Pointer<Uint8>)>('ce_vault_key', isLeaf: true),
        sealing = lib.lookupFunction<Void Function(Int32), void Function(int)>(
            'ce_vault_sealing',
            isLeaf: true),
        namesKey = lib.lookupFunction<Int32 Function(Pointer<Uint8>),
            int Function(Pointer<Uint8>)>('ce_vault_names_key', isLeaf: true),
        state = lib.lookupFunction<Int32 Function(), int Function()>(
            'ce_vault_state',
            isLeaf: true);
  final _Segment seal, open;
  final void Function(Pointer<Uint8>) key;
  final void Function(int) sealing;
  final int Function(Pointer<Uint8>) namesKey;
  final int Function() state;
}

/// Sealed file: "ABLV" | 1 | nonce (24) | segments, each up to 1 MiB of
/// XChaCha20-Poly1305 ciphertext and its tag (16). The key is the process's
/// own (vault.c), so every isolate can read and write without being told it.
class LocalVault {
  static const _magic = [0x41, 0x42, 0x4C, 0x56, 1];
  static const _nonce = 24, _tag = 16;
  static const tagLength = _tag;
  static const headLength = 5 + _nonce;
  static const segmentLength = 1 << 20;
  static const _textMark = 'ablv1:';

  static final _Native? _n = () {
    try {
      final lib = circuitEngineLibrary();
      return lib == null ? null : _Native(lib);
    } catch (_) {
      return null; // an engine built before the vault
    }
  }();
  static final _random = Random.secure();

  /// Whether this build can seal at all.
  static bool get available => _n != null;
  static bool get hasKey => ((_n?.state() ?? 0) & 1) != 0;

  /// Whether what is written from now on is sealed. Reading accepts both.
  static bool get sealing => ((_n?.state() ?? 0) & 2) != 0;

  static void setKey(List<int> key) {
    if (key.length != 32) throw ArgumentError('the vault key is 32 bytes');
    final p = malloc<Uint8>(32);
    p.asTypedList(32).setAll(0, key);
    _n!.key(p);
    p.asTypedList(32).fillRange(0, 32, 0);
    malloc.free(p);
  }

  /// For tests: the key belongs to the whole process.
  static void forgetKey() => _n?.key(nullptr);

  static void setSealing(bool on) => _n?.sealing(on ? 1 : 0);

  static bool isSealed(List<int> head) {
    if (head.length < _magic.length) return false;
    for (var i = 0; i < _magic.length; i++) {
      if (head[i] != _magic[i]) return false;
    }
    return true;
  }

  /// What is sealed is the content, zeros up to one of a few lengths, and the
  /// true length in the last 8 bytes: a file's size says at most roughly how
  /// long its content is. Steps of 1/32 to 1/4 as in Padmé, at least 64.
  static int paddedLength(int plain) {
    final need = max(plain + 8, 64);
    final e = need.bitLength - 1;
    final step = 1 << (e - e.bitLength);
    final n = (need + step - 1) & ~(step - 1);
    // The 8 bytes must not straddle two segments.
    final tail = n % segmentLength;
    return tail < 8 ? n + 8 : n;
  }

  /// Length of [plain] bytes once sealed.
  static int sealedLength(int plain) {
    final n = paddedLength(plain);
    return headLength + n + (n ~/ segmentLength + 1) * _tag;
  }

  /// The zeros and the length that go after [plain] bytes.
  static Uint8List trailer(int plain) {
    final t = Uint8List(paddedLength(plain) - plain);
    ByteData.sublistView(t, t.length - 8).setUint64(0, plain, Endian.little);
    return t;
  }

  /// The true length, from the opened last segment.
  static int trueLength(Uint8List last, int padded) {
    if (last.length < 8) throw const LocalVaultDamagedException();
    final n = ByteData.sublistView(last, last.length - 8)
        .getUint64(0, Endian.little);
    if (n < 0 || n > padded || paddedLength(n) != padded) {
      throw const LocalVaultDamagedException();
    }
    return n;
  }

  static Uint8List newHead() {
    final h = Uint8List(headLength)..setRange(0, _magic.length, _magic);
    for (var i = _magic.length; i < headLength; i++) {
      h[i] = _random.nextInt(256);
    }
    return h;
  }

  /// Runs [work] with native room for one segment in, one out, and [head]'s
  /// nonce. Freed at once: isolates come and go, their native memory would not.
  static T _room<T>(int segment, Uint8List head,
      T Function(Pointer<Uint8> a, Pointer<Uint8> b, Pointer<Uint8> nonce) work) {
    final p = malloc<Uint8>(2 * (segment + _tag) + _nonce);
    try {
      final nonce = p + 2 * (segment + _tag);
      nonce
          .asTypedList(_nonce)
          .setAll(0, Uint8List.sublistView(head, _magic.length, headLength));
      return work(p, p + segment + _tag, nonce);
    } finally {
      malloc.free(p);
    }
  }

  /// One segment of a file sealed as it is written (see SealedOutput).
  static Uint8List sealSegment(
          Uint8List plain, Uint8List head, int index, bool last) =>
      _room(plain.length, head, (a, b, nonce) {
        a.asTypedList(plain.length).setAll(0, plain);
        if (_n!.seal(b, a, plain.length, nonce, index, last ? 1 : 0) != 0) {
          throw const LocalVaultLockedException();
        }
        return Uint8List.fromList(b.asTypedList(plain.length + _tag));
      });

  /// The other way of [sealSegment]; [sealed] counts the tag.
  static Uint8List openSegment(
          Uint8List sealed, Uint8List head, int index, bool last) =>
      _room(sealed.length - _tag, head, (a, b, nonce) {
        a.asTypedList(sealed.length).setAll(0, sealed);
        final r = _n!.open(b, a, sealed.length, nonce, index, last ? 1 : 0);
        if (r == -2) throw const LocalVaultLockedException();
        if (r != 0) throw const LocalVaultDamagedException();
        return Uint8List.fromList(b.asTypedList(sealed.length - _tag));
      });

  /// [plain] as it goes to disk: sealed while [sealing], else as it is.
  static Uint8List seal(List<int> plain) => sealing
      ? sealAlways(plain)
      : plain is Uint8List
          ? plain
          : Uint8List.fromList(plain);

  static Uint8List sealAlways(List<int> plain) {
    final src = plain is Uint8List ? plain : Uint8List.fromList(plain);
    final head = newHead();
    final tail = trailer(src.length);
    final total = src.length + tail.length;
    final out = Uint8List(sealedLength(src.length))..setRange(0, headLength, head);
    final segments = total ~/ segmentLength + 1;
    _room(min(total, segmentLength), head, (a, b, nonce) {
      for (var i = 0; i < segments; i++) {
        final from = i * segmentLength;
        final size = min(segmentLength, total - from);
        final mid = (src.length - from).clamp(0, size);
        final into = a.asTypedList(size);
        if (mid > 0) {
          into.setAll(0, Uint8List.sublistView(src, from, from + mid));
        }
        if (mid < size) {
          final t = from + mid - src.length;
          into.setAll(mid, Uint8List.sublistView(tail, t, t + size - mid));
        }
        if (_n!.seal(b, a, size, nonce, i, i == segments - 1 ? 1 : 0) != 0) {
          throw const LocalVaultLockedException();
        }
        out.setAll(headLength + i * (segmentLength + _tag),
            b.asTypedList(size + _tag));
      }
    });
    return out;
  }

  /// What [seal] was given. Bytes that are not sealed come back as they are.
  static Uint8List open(Uint8List bytes) {
    if (!isSealed(bytes)) return bytes;
    if (_n == null || !hasKey) throw const LocalVaultLockedException();
    final body = bytes.length - headLength;
    const full = segmentLength + _tag;
    final segments = body <= 0 ? 0 : (body + full - 1) ~/ full;
    final padded = body - segments * _tag;
    if (segments == 0 || padded ~/ segmentLength + 1 != segments) {
      throw const LocalVaultDamagedException();
    }
    Uint8List piece(int i) {
      final from = headLength + i * full;
      final to = min(from + full, bytes.length);
      if (to - from < _tag) throw const LocalVaultDamagedException();
      return openSegment(
          Uint8List.sublistView(bytes, from, to), bytes, i, i == segments - 1);
    }

    final last = piece(segments - 1);
    final length = trueLength(last, padded);
    final out = Uint8List(length);
    for (var i = 0; i < segments; i++) {
      final from = i * segmentLength;
      final p = i == segments - 1 ? last : piece(i);
      final n = min(p.length, length - from);
      if (n > 0) out.setRange(from, from + n, p);
    }
    return out;
  }

  static E2eNames? _nameCache;
  static Uint8List? _nameKey;

  /// Names are sealed in Dart, with a key of their own. Asked each time: the
  /// vault's key may have changed since (tests only).
  static E2eNames? get _names {
    final n = _n;
    if (n == null || !hasKey) return null;
    final p = malloc<Uint8>(32);
    try {
      n.namesKey(p);
      final k = p.asTypedList(32);
      if (_nameKey == null || !listEquals(_nameKey, k)) {
        _nameKey = Uint8List.fromList(k);
        _nameCache = E2eNames.raw(_nameKey!);
      }
      return _nameCache;
    } finally {
      malloc.free(p);
    }
  }

  /// [name] as a file name that says nothing, always the same for the same
  /// name. Left as it is without a key, or if the result would be too long.
  static String sealName(String name) => _names?.seal(name) ?? name;

  /// What [sealName] was given; any other name comes back as it is.
  static String openName(String name) => name.startsWith(E2eNames.prefix)
      ? _names?.open(name) ?? name
      : name;

  static bool isSealedText(String text) => text.startsWith(_textMark);

  /// [seal] for values kept as text (preferences).
  static String sealText(String text) => sealing && !isSealedText(text)
      ? '$_textMark${base64.encode(sealAlways(utf8.encode(text)))}'
      : text;

  static String openText(String text) => isSealedText(text)
      ? utf8.decode(open(base64.decode(text.substring(_textMark.length))))
      : text;
}
