import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_migrator.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_remote_store.dart';

const id = '3af90959-7a5d-4626-8038-b47e49e34475';
const tree = '/AbelNotes/$e2eTreeName/';

void main() {
  final key = E2eLibraryKey(List.generate(32, (i) => i), List.filled(8, 3));
  Uint8List b(String s) => Uint8List.fromList(utf8.encode(s));

  // WebDAV-like listings: full hrefs in RemoteItem.path.
  Future<FakeRemoteStore> library() async {
    final s = FakeRemoteStore(hrefPrefix: '/remote.php/dav/files/u');
    await s.ensureBaseDirectory();
    for (final d in ['_delta/', '_delta/$id/', '_delta/$id/pages/']) {
      await s.createDirectory('/AbelNotes/$d');
    }
    await s.uploadFile('/AbelNotes/diario_$id.abelnote', b('PK root'));
    await s.uploadFile('/AbelNotes/_delta/$id/metadata.json', b('{"title":"Diario"}'));
    await s.uploadFile('/AbelNotes/_delta/$id/pages/page_001.json', b('{"ink":1}'));
    await s.uploadFile('/AbelNotes/folders.json', b('{"folders":["Segreti"]}'));
    await s.uploadFile('/AbelNotes/$e2eKeyFileName', b('{"format":1}'));
    return s;
  }

  test('copies everything sealed into .e2e, then removes the plaintext',
      () async {
    final s = await library();
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect(r.copied, 4);
    expect(r.renamed, 1);
    // Only the key file and the encrypted folder stay at the top.
    expect(s.files.keys.where((k) => !k.startsWith(tree)),
        ['/AbelNotes/$e2eKeyFileName']);
    expect(s.files.keys, contains('$tree$id.abelnote'));
    expect(s.files.keys, contains('${tree}_delta/$id/pages/page_001.json'));
    for (final e in s.files.entries) {
      if (e.key.endsWith(e2eKeyFileName)) continue;
      expect(E2eFormat.looksEncrypted(e.value), isTrue, reason: e.key);
      expect(utf8.decode(e.value, allowMalformed: true),
          isNot(contains('Segreti')), reason: e.key);
    }
    // The app reads it at its usual paths.
    final app = EncryptedRemoteStore(s, key, state: E2eState.on);
    expect(utf8.decode(await app.downloadFile('/AbelNotes/folders.json')),
        '{"folders":["Segreti"]}');
    expect((await app.listDirectory('/AbelNotes/')).map((i) => i.name),
        containsAll(['$id.abelnote', 'folders.json', '_delta']));

    final again = await E2eMigrator(s, key).encrypt();
    expect(again.copied, 0);
    expect(again.complete, isTrue);
  });

  test('a legacy titled .ncnote root also loses its title', () async {
    final s = await library();
    const old = '6da73223-86ea-4acb-b9a1-6f2a1afb52f2';
    await s.uploadFile('/AbelNotes/schizzo_$old.ncnote', b('PK legacy'));
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect(r.renamed, 2);
    expect(s.files.keys, contains('$tree$old.ncnote'));
    expect(s.files.keys.where((k) => k.contains('schizzo')), isEmpty);
    // Turning it off keeps the id name.
    await E2eMigrator(s, key).decrypt();
    expect(utf8.decode(s.files['/AbelNotes/$old.ncnote']!), 'PK legacy');
  });

  test('a failed copy keeps the plaintext and the next pass resumes',
      () async {
    final s = await library();
    s.failUploads.add('${tree}_delta/$id/pages/page_001.json');
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.pending.single, contains('page_001.json'));
    expect(r.removed, 0);
    expect(s.files.keys, contains('/AbelNotes/_delta/$id/pages/page_001.json'));
    s.failUploads.clear();
    final r2 = await E2eMigrator(s, key).encrypt();
    expect(r2.complete, isTrue);
    expect(r2.copied, 1, reason: 'only what was missing');
    expect(s.files.keys, isNot(contains('/AbelNotes/folders.json')));
  });

  test('decrypt copies back out and removes .e2e', () async {
    final s = await library();
    await E2eMigrator(s, key).encrypt();
    final r = await E2eMigrator(s, key).decrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect(s.files.keys.where((k) => k.startsWith(tree)), isEmpty);
    expect(utf8.decode(s.files['/AbelNotes/folders.json']!),
        '{"folders":["Segreti"]}');
    expect(utf8.decode(s.files['/AbelNotes/$id.abelnote']!), 'PK root');
  });

  test('a foreign file in .e2e stops decrypt from removing it', () async {
    final s = await library();
    await E2eMigrator(s, key).encrypt();
    final other = E2eLibraryKey(List.filled(32, 1), List.filled(8, 1));
    s.files['${tree}stray.json'] =
        await E2eFormat.encrypt(b('x'), libraryKey: other.key, keyId: other.id);
    final r = await E2eMigrator(s, key).decrypt();
    expect(r.pending.single, contains('stray.json'));
    expect(s.files.keys, contains('${tree}stray.json'));
  });

  test('temporary upload files are left alone', () async {
    final s = await library();
    s.files['/AbelNotes/x${atomicUploadMarker}123'] = b('half');
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.copied, 4);
  });
}
