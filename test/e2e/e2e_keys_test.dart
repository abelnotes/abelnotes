import 'dart:convert';
import 'dart:math';

import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => E2eKeyFile.pbkdf2Iterations = 1000);

  test('recovery key text round trips and tolerates typing', () {
    final r = Random(3);
    for (var i = 0; i < 50; i++) {
      final raw = List<int>.generate(32, (_) => r.nextInt(256));
      final text = encodeRecoveryKey(raw);
      expect(text.replaceAll('-', '').length, 52);
      expect(decodeRecoveryKey(text), raw);
      final sloppy = text.toLowerCase().replaceAll('-', ' ')
          .replaceAll('0', 'o').replaceAll('1', 'l');
      expect(decodeRecoveryKey(sloppy), raw);
    }
    expect(decodeRecoveryKey('ABCD-EFGH'), isNull);
    expect(decodeRecoveryKey('U' * 52), isNull);
  });

  test('create, store, parse and unlock both ways', () async {
    final c = await E2eKeyFile.create('correct horse battery');
    expect(c.file.state, E2eState.migrating);
    final parsed = E2eKeyFile.parse(c.file.encode());
    final a = await parsed.unlockWithPassphrase('  correct horse battery ');
    final b = await parsed.unlockWithRecovery(c.recovery.toLowerCase());
    expect(a.key, c.key.key);
    expect(b.key, c.key.key);
    expect(a.idHex, parsed.keyIdHex);
    expect(E2eLibraryKey.decode(a.encode())!.key, a.key);
  });

  test('wrong secrets say so, damaged files say otherwise', () async {
    final c = await E2eKeyFile.create('correct horse battery');
    await expectLater(c.file.unlockWithPassphrase('correct horse batterY'),
        throwsA(isA<E2eKeyException>().having((e) => e.wrongSecret, 'wrong', true)));
    final other = await E2eKeyFile.create('another passphrase!');
    await expectLater(c.file.unlockWithRecovery(other.recovery),
        throwsA(isA<E2eKeyException>().having((e) => e.wrongSecret, 'wrong', true)));
    expect(() => E2eKeyFile.parse('nope'.codeUnits), throwsA(isA<E2eKeyException>()));
    expect(() => E2eKeyFile.parse('{"format":1}'.codeUnits), throwsA(isA<E2eKeyException>()));
    final newer = {...c.file.json, 'format': 99};
    expect(() => E2eKeyFile.parse(utf8.encode(jsonEncode(newer))),
        throwsA(isA<E2eKeyException>().having(
            (e) => e.message, 'message', contains('newer'))));
  });

  test('changing passphrase or recovery keeps the library key', () async {
    final c = await E2eKeyFile.create('correct horse battery');
    final f2 = await c.file.withPassphrase(c.key, 'brand new phrase');
    expect((await f2.unlockWithPassphrase('brand new phrase')).key, c.key.key);
    await expectLater(f2.unlockWithPassphrase('correct horse battery'),
        throwsA(isA<E2eKeyException>()));
    expect((await f2.unlockWithRecovery(c.recovery)).key, c.key.key);
    final r = await f2.withNewRecovery(c.key);
    expect((await r.file.unlockWithRecovery(r.recovery)).key, c.key.key);
    await expectLater(r.file.unlockWithRecovery(c.recovery), throwsA(isA<E2eKeyException>()));
    expect(r.file.withState(E2eState.on, c.key).state, E2eState.on);
  });

  test('short passphrases are refused', () async {
    await expectLater(E2eKeyFile.create('short'), throwsA(isA<E2eKeyException>()));
  });
}
