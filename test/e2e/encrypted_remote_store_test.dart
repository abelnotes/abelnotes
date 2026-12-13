import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_remote_store.dart';

const tree = '/AbelNotes/$e2eTreeName/';

void main() {
  final key = E2eLibraryKey(List.generate(32, (i) => i), List.filled(8, 9));
  final otherKey =
      E2eLibraryKey(List.generate(32, (i) => i + 1), List.filled(8, 8));
  Uint8List b(String s) => Uint8List.fromList(utf8.encode(s));

  late FakeRemoteStore fake;
  setUp(() async {
    fake = FakeRemoteStore(hrefPrefix: '/remote.php/dav/files/u');
    await fake.ensureBaseDirectory();
  });

  EncryptedRemoteStore store(E2eLibraryKey? k,
          [E2eState state = E2eState.on]) =>
      EncryptedRemoteStore(fake, k, state: state);

  test('the app addresses <base>/..., the server holds <base>/.e2e/... sealed',
      () async {
    final s = store(key);
    await s.ensureBaseDirectory();
    await s.uploadFile('/AbelNotes/a.abelnote', b('notebook bytes'));
    expect(fake.files.keys, isNot(contains('/AbelNotes/a.abelnote')));
    final onServer = fake.files['${tree}a.abelnote']!;
    expect(E2eFormat.looksEncrypted(onServer), isTrue);
    expect(utf8.decode(onServer, allowMalformed: true),
        isNot(contains('notebook')));
    expect(await s.downloadFile('/AbelNotes/a.abelnote'), b('notebook bytes'));

    await s.createDirectory('/AbelNotes/_delta/');
    await s.uploadFileConditional('/AbelNotes/_delta/c.json', b('{"x":1}'),
        ifAbsent: true);
    await s.uploadFileAtomic('/AbelNotes/d.json', b('{"y":2}'));
    expect(await s.downloadFile('/AbelNotes/_delta/c.json'), b('{"x":1}'));
    expect(await s.downloadFile('/AbelNotes/d.json'), b('{"y":2}'));
    expect(fake.directories, contains('${tree}_delta/'));

    // Listings come back at the app's paths.
    final items = await s.listDirectory('/AbelNotes/');
    expect(items.map((i) => i.name), containsAll(['a.abelnote', 'd.json', '_delta']));
    expect(items.every((i) => !i.path.contains(e2eTreeName)), isTrue);

    await s.rename('/AbelNotes/d.json', '/AbelNotes/e.json');
    expect(fake.files.keys, contains('${tree}e.json'));
    await s.delete('/AbelNotes/e.json');
    expect(fake.files.keys, isNot(contains('${tree}e.json')));
  });

  test('sizes the engine checks are plaintext sizes', () async {
    final s = store(key);
    await s.ensureBaseDirectory();
    final data = Uint8List(200000);
    await s.uploadFile('/AbelNotes/big.bin', data);
    expect(fake.files['${tree}big.bin']!.length, greaterThan(200000));
    expect(await s.getContentLength('/AbelNotes/big.bin'), 200000);
    final listed = (await s.listDirectory('/AbelNotes/'))
        .firstWhere((i) => i.name == 'big.bin');
    expect(listed.contentLength, 200000);
    expect(listed.version, isNotNull);
  });

  test('the key file stays at the top, untouched, readable while locked',
      () async {
    final s = store(key);
    final kf = b('{"format":1}');
    await s.uploadFile(s.keyFilePath, kf);
    expect(fake.files['/AbelNotes/$e2eKeyFileName'], kf);
    expect(await s.downloadFile(s.keyFilePath), kf);
    expect(await store(null).downloadFile(s.keyFilePath), kf);
    expect(await store(key, E2eState.migrating).downloadFile(s.keyFilePath), kf);
  });

  test('locked or mid-rewrite: nothing is read, written, listed or deleted',
      () async {
    fake.files['${tree}x'] = b('x');
    fake.directories.add(tree);
    for (final s in [
      store(null),
      store(key, E2eState.migrating),
      store(key, E2eState.disabling),
    ]) {
      final locked = throwsA(isA<E2eLockedException>()
          .having((e) => e.statusCode, 'status', e2eStatus));
      await expectLater(s.downloadFile('/AbelNotes/x'), locked);
      await expectLater(s.uploadFile('/AbelNotes/y', b('y')), locked);
      await expectLater(s.listDirectory('/AbelNotes/'), locked);
      await expectLater(s.delete('/AbelNotes/x'), locked);
      await expectLater(s.rename('/AbelNotes/x', '/AbelNotes/z'), locked);
      await expectLater(s.createDirectory('/AbelNotes/d/'), locked);
      await expectLater(s.getVersion('/AbelNotes/x'), locked);
    }
    expect(fake.files.keys, ['${tree}x']);
  });

  test('plaintext in the encrypted folder is refused and reported', () async {
    fake.files['${tree}old.json'] = b('{"plain":true}');
    final reported = <String>[];
    final s = store(key)..onPlaintext = reported.add;
    await expectLater(s.downloadFile('/AbelNotes/old.json'),
        throwsA(isA<E2eDecryptException>()));
    expect(reported, ['${tree}old.json']);
  });

  test('foreign key or tampering is an error, never empty or absent',
      () async {
    await store(otherKey).uploadFile('/AbelNotes/f', b('theirs'));
    await expectLater(store(key).downloadFile('/AbelNotes/f'),
        throwsA(isA<E2eDecryptException>()
            .having((e) => e.statusCode, 'status', isNot(404))));
    await store(key).uploadFile('/AbelNotes/g', b('mine'));
    fake.files['${tree}g']![40] ^= 1;
    await expectLater(store(key).downloadFile('/AbelNotes/g'),
        throwsA(isA<RemoteStoreException>()
            .having((e) => e.statusCode, 'status', e2eStatus)));
  });

  test('large payloads round trip (isolate path on desktop)', () async {
    final s = store(key);
    final data = Uint8List.fromList(List.generate(600000, (i) => i * 7 & 255));
    await s.uploadFile('/AbelNotes/pdf', data);
    expect(await s.downloadFile('/AbelNotes/pdf'), data);
  });
}
