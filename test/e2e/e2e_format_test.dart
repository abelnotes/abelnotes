import 'dart:math';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final key = List<int>.generate(32, (i) => i);
  final other = List<int>.generate(32, (i) => 255 - i);
  final keyId = List<int>.generate(8, (i) => 0xA0 + i);
  Uint8List bytes(int n, [int seed = 1]) {
    final r = Random(seed);
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  Future<Uint8List> seal(List<int> p, {int log2 = 10}) =>
      E2eFormat.encrypt(p, libraryKey: key, keyId: keyId, segmentLog2: log2);

  test('round trip at segment edges', () async {
    for (final n in [0, 1, 1023, 1024, 1025, 2048, 5000]) {
      final p = bytes(n, n);
      final c = await seal(p);
      expect(c.length, E2eFormat.cipherLength(n, segmentLog2: 10), reason: '$n');
      expect(E2eFormat.plainLength(c.length, segmentLog2: 10), n);
      expect(E2eFormat.looksEncrypted(c), isTrue);
      expect(E2eFormat.keyIdOf(c), keyId);
      expect(await E2eFormat.decrypt(c, libraryKey: key), p, reason: '$n');
    }
  });

  test('default 64 KiB segments round trip a large file', () async {
    final p = bytes(300000);
    final c = await E2eFormat.encrypt(p, libraryKey: key, keyId: keyId);
    expect(c.length, 300000 + E2eFormat.headerLength + 5 * 16);
    expect(await E2eFormat.decrypt(c, libraryKey: key), p);
  });

  test('every length maps back, impossible lengths are refused', () {
    for (var n = 0; n < 4000; n++) {
      final c = E2eFormat.cipherLength(n, segmentLog2: 10);
      expect(E2eFormat.plainLength(c, segmentLog2: 10), n);
    }
    // A body shorter than one tag, or a last segment with no room for its tag.
    expect(E2eFormat.plainLength(E2eFormat.headerLength + 15, segmentLog2: 10),
        isNull);
    expect(
        E2eFormat.plainLength(
            E2eFormat.headerLength + 1040 + 5, segmentLog2: 10),
        isNull);
  });

  test('same plaintext encrypts differently each time', () async {
    final p = bytes(100);
    expect(await seal(p), isNot(await seal(p)));
  });

  test('wrong key, flipped bit, truncation, reorder and extension fail',
      () async {
    final p = bytes(3000);
    final c = await seal(p);
    Future<void> bad(List<int> d, [List<int>? k]) => expectLater(
        E2eFormat.decrypt(d, libraryKey: k ?? key),
        throwsA(isA<E2eFormatException>()));

    await bad(c, other);
    for (final i in [0, 4, 6, 15, 29, 30, 500, c.length - 1]) {
      final f = Uint8List.fromList(c)..[i] ^= 1;
      await bad(f);
    }
    // Cut at a segment boundary: the new last segment was not sealed as last.
    await bad(c.sublist(0, E2eFormat.headerLength + 2 * (1024 + 16)));
    await bad(c.sublist(0, c.length - 1));
    await bad([...c, 0]);
    // Swap the first two segments.
    const h = E2eFormat.headerLength, s = 1024 + 16;
    final swapped = [
      ...c.sublist(0, h),
      ...c.sublist(h + s, h + 2 * s),
      ...c.sublist(h, h + s),
      ...c.sublist(h + 2 * s),
    ];
    await bad(swapped);
    // Drop a whole middle segment.
    await bad([...c.sublist(0, h), ...c.sublist(h + s)]);
  });

  test('plaintext and foreign files are not taken for encrypted ones',
      () async {
    expect(E2eFormat.looksEncrypted([0x50, 0x4B, 3, 4]), isFalse); // zip
    expect(E2eFormat.looksEncrypted('{"a":1}'.codeUnits), isFalse);
    expect(E2eFormat.keyIdOf([0x41, 0x42]), isNull);
    await expectLater(E2eFormat.decrypt([0x50, 0x4B, 3, 4], libraryKey: key),
        throwsA(isA<E2eFormatException>()));
  });
}
