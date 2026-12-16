import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_migrator.dart';
import 'package:abelnotes/core/e2e/e2e_names.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_remote_store.dart';

const id = '3af90959-7a5d-4626-8038-b47e49e34475';
const tree = '/AbelNotes/$e2eTreeName/';

/// Lets a test write to the server while a pass runs, and counts how many
/// downloads overlap.
class BusyStore extends FakeRemoteStore {
  void Function(String path)? onDownload;
  Object? Function(String path)? fail;
  bool Function(String path)? cut;
  int running = 0, most = 0;

  @override
  Future<Uint8List> downloadFile(String remotePath,
      {int? timeoutSeconds, bool criticalVerify = false}) async {
    final x = fail?.call(remotePath);
    if (x != null) throw x;
    if (++running > most) most = running;
    final data = await super.downloadFile(remotePath);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    running--;
    onDownload?.call(remotePath);
    if (cut?.call(remotePath) ?? false) return data.sublist(0, data.length ~/ 2);
    return data;
  }
}

void main() {
  setUp(() => E2eMigrator.reconnectDelay = Duration.zero);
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

  Future<String> sealed(FakeRemoteStore s, String rel) async => utf8.decode(
      await E2eFormat.decrypt(s.files['$tree$rel']!, libraryKey: key.key));

  test('a file an older device writes after its copy is copied again',
      () async {
    final s = BusyStore();
    await s.ensureBaseDirectory();
    await s.uploadFile('/AbelNotes/a.json', b('old'));
    await s.uploadFile('/AbelNotes/b.json', b('b'));
    var late = true;
    s.onDownload = (p) {
      if (!late || p != '/AbelNotes/a.json') return;
      late = false;
      s.files[p] = b('new');
      s.bumpVersion(p);
      s.files['/AbelNotes/c.json'] = b('c');
    };
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect(r.refreshed, 1);
    expect(await sealed(s, 'a.json'), 'new');
    expect(await sealed(s, 'c.json'), 'c');
    expect(s.files.keys, isNot(contains('/AbelNotes/a.json')));
  });

  test('a file edited between two passes is copied again, others are not',
      () async {
    final s = await library();
    s.failUploads.add('${tree}folders.json');
    await E2eMigrator(s, key).encrypt();
    s.failUploads.clear();
    const page = '_delta/$id/pages/page_001.json';
    const meta = '_delta/$id/metadata.json';
    s.lastModified['/AbelNotes/$meta'] = DateTime(2026, 1, 1, 10);
    s.lastModified['$tree$meta'] = DateTime(2026, 1, 1, 11);
    s.lastModified['$tree$page'] = DateTime(2026, 1, 1, 11);
    s.lastModified['/AbelNotes/$page'] = DateTime(2026, 1, 1, 12);
    s.files['/AbelNotes/$page'] = b('{"ink":2}');
    s.calls.clear();
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect((r.copied, r.refreshed, r.alreadyDone), (1, 1, 2));
    expect(await sealed(s, page), '{"ink":2}');
    expect(s.calls, isNot(contains('download /AbelNotes/$meta')));
  });

  test('a library that keeps changing is never removed', () async {
    final s = BusyStore();
    await s.ensureBaseDirectory();
    await s.uploadFile('/AbelNotes/a.json', b('0'));
    var n = 0;
    s.onDownload = (p) {
      if (p != '/AbelNotes/a.json') return;
      s.files[p] = b('${++n}');
      s.bumpVersion(p);
    };
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.pending.single, contains('keeps changing'));
    expect(s.files.keys, contains('/AbelNotes/a.json'));
  });

  test('two roots of one notebook: the last written goes', () async {
    final s = await library();
    await s.uploadFile('/AbelNotes/nuovo_$id.abelnote', b('PK newer'));
    s.lastModified['/AbelNotes/diario_$id.abelnote'] = DateTime(2026, 1, 1);
    s.lastModified['/AbelNotes/nuovo_$id.abelnote'] = DateTime(2026, 1, 2);
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect(await sealed(s, '$id.abelnote'), 'PK newer');
  });

  test('several at a time, and no network stops the pass early', () async {
    final s = BusyStore();
    await s.ensureBaseDirectory();
    for (var i = 0; i < 100; i++) {
      await s.uploadFile('/AbelNotes/$i.json', b('$i'));
    }
    var asked = 0;
    s.fail = (_) {
      asked++;
      return Exception('connection closed');
    };
    final off = await E2eMigrator(s, key).encrypt();
    expect(off.complete, isFalse);
    expect(asked, lessThan(60), reason: 'of 300 tries');
    expect(s.files.keys.where((k) => !k.startsWith(tree)), hasLength(100));

    s.fail = null;
    final r = await E2eMigrator(s, key).encrypt();
    expect((r.complete, r.copied), (true, 100));
    expect(s.most, 6);
  });

  test('kept copies win over strays; removal waits for the go', () async {
    final s = await library();
    await E2eMigrator(s, key).encrypt();
    await s.uploadFile('/AbelNotes/folders.json', b('stray'));
    await expectLater(
        E2eMigrator(s, key).encrypt(
            keepExisting: true, beforeRemove: () => throw StateError('no')),
        throwsStateError);
    expect(s.files.keys, contains('/AbelNotes/folders.json'));
    final r = await E2eMigrator(s, key).encrypt(keepExisting: true);
    expect((r.complete, r.alreadyDone), (true, 1));
    expect(await sealed(s, 'folders.json'), '{"folders":["Segreti"]}');
  });

  test('a dropped connection costs a retry, not the pass', () async {
    final s = BusyStore();
    await s.ensureBaseDirectory();
    for (var i = 0; i < 20; i++) {
      await s.uploadFile('/AbelNotes/$i.json', b('$i'));
    }
    var n = 0;
    s.fail = (_) => ++n % 7 == 0 ? Exception('Connection closed') : null;
    final lost = <String>{};
    s.loseReply = (p) => p.endsWith('3.json') && lost.add(p);
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    for (var i = 0; i < 20; i++) {
      expect(await sealed(s, '$i.json'), '$i');
    }
  });

  test('a download cut short is never taken for the file', () async {
    final s = BusyStore();
    await s.ensureBaseDirectory();
    await s.uploadFile('/AbelNotes/a.json', b('whole content'));
    s.cut = (_) => true;
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.pending.single, contains('incomplete'));
    expect(s.files.keys, contains('/AbelNotes/a.json'));
    var first = true;
    s.cut = (_) => first && !(first = false);
    expect((await E2eMigrator(s, key).encrypt()).complete, isTrue);
    expect(await sealed(s, 'a.json'), 'whole content');
  });

  test('what appears after the last look stays', () async {
    final s = await library();
    final r = await E2eMigrator(s, key).encrypt(
        beforeRemove: () => s.uploadFile('/AbelNotes/late.json', b('late')));
    expect(r.complete, isTrue);
    expect(s.files.keys.where((k) => !k.startsWith(tree)),
        ['/AbelNotes/$e2eKeyFileName', '/AbelNotes/late.json']);
  });

  test('an upload cut short is found by the last listing and redone',
      () async {
    final s = await library();
    const page = '_delta/$id/pages/page_001.json';
    var cut = true;
    s.loseReply = (p) {
      if (cut && p == '$tree$page') {
        cut = false;
        s.files[p] = Uint8List.sublistView(s.files[p]!, 0, 20);
      }
      return false;
    };
    final r = await E2eMigrator(s, key).encrypt();
    expect((r.complete, r.refreshed), (true, 1), reason: '$r');
    expect(await sealed(s, page), '{"ink":1}');
  });

  test('an empty copy left by a killed pass is redone', () async {
    final s = await library();
    await s.createDirectory(tree);
    await s.uploadFile('${tree}folders.json', Uint8List(0));
    final r = await E2eMigrator(s, key).encrypt();
    expect((r.complete, r.refreshed), (true, 1), reason: '$r');
    expect(await sealed(s, 'folders.json'), '{"folders":["Segreti"]}');
  });

  test('small files first, progress follows the bytes', () async {
    final s = FakeRemoteStore();
    await s.ensureBaseDirectory();
    await s.uploadFile('/AbelNotes/big.bin', Uint8List(3 * 1024 * 1024));
    for (var i = 0; i < 4; i++) {
      await s.uploadFile('/AbelNotes/$i.json', b('$i'));
    }
    final seen = <(int, int, double)>[];
    await E2eMigrator(s, key).encrypt(
        progress: (d, t, share) => seen.add((d, t, share)));
    expect(seen.last, (5, 5, 1.0));
    expect(seen[3].$1, 4);
    expect(seen[3].$3, lessThan(0.3), reason: 'the big one is still to come');
  });

  test('a PDF shared by public link stays where its link points', () async {
    final s = await library();
    await s.createDirectory('/AbelNotes/shared/');
    await s.uploadFile('/AbelNotes/shared/Lab.pdf', b('%PDF'));
    expect((await E2eMigrator(s, key).encrypt()).complete, isTrue);
    expect(utf8.decode(s.files['/AbelNotes/shared/Lab.pdf']!), '%PDF');
    expect(s.files.keys, isNot(contains('${tree}shared/Lab.pdf')));
    expect((await E2eMigrator(s, key).decrypt()).complete, isTrue);
    expect(utf8.decode(s.files['/AbelNotes/shared/Lab.pdf']!), '%PDF');
  });

  test('an empty file is copied, though the store refuses empty downloads',
      () async {
    final s = BusyStore();
    await s.ensureBaseDirectory();
    await s.uploadFile('/AbelNotes/a.gone', Uint8List(0));
    s.fail = (p) => s.files[p]!.isEmpty ? Exception('empty body') : null;
    final r = await E2eMigrator(s, key).encrypt();
    expect(r.complete, isTrue, reason: '$r');
    expect(await sealed(s, 'a.gone'), '');
    expect((await E2eMigrator(s, key).decrypt()).complete, isTrue);
    expect(s.files['/AbelNotes/a.gone'], isEmpty);
  });

  test('pages are compressed, pictures are not, and a resumed pass copies '
      'neither again', () async {
    final s = await library();
    final page = b(jsonEncode(List.generate(3000, (i) => {'x': i})));
    const p = '_delta/$id/pages/page_002.json', a = '_delta/$id/assets/a.json';
    await s.createDirectory('/AbelNotes/_delta/$id/assets/');
    await s.uploadFile('/AbelNotes/$p', page);
    await s.uploadFile('/AbelNotes/$a', page);
    s.failUploads.add('${tree}folders.json');
    await E2eMigrator(s, key).encrypt();
    expect(s.files['$tree$p']!.length, lessThan(page.length ~/ 3));
    expect(s.files['$tree${E2eNames(key).sealPath(a)}']!.length,
        E2eFormat.cipherLength(page.length));
    s.failUploads.clear();
    for (final f in s.files.keys) {
      s.lastModified[f] =
          DateTime(2026, 1, 1, f.startsWith(tree) ? 12 : 10);
    }
    final r = await E2eMigrator(s, key).encrypt();
    expect((r.complete, r.copied, r.refreshed), (true, 1, 0), reason: '$r');
    final app = EncryptedRemoteStore(s, key, state: E2eState.on);
    expect(await app.downloadFile('/AbelNotes/$p'), page);
    expect(await app.getContentLength('/AbelNotes/$a'), page.length);
    expect(await app.getContentLength('/AbelNotes/$p'), isNull);
  });

  test('a compressed copy cut short by a killed pass is redone', () async {
    final s = await library();
    final page = b(jsonEncode(List.generate(3000, (i) => {'x': i})));
    const p = '_delta/$id/pages/page_002.json';
    await s.uploadFile('/AbelNotes/$p', page);
    s.failUploads.add('${tree}folders.json');
    await E2eMigrator(s, key).encrypt();
    s.failUploads.clear();
    s.files['$tree$p'] = Uint8List.sublistView(s.files['$tree$p']!, 0, 900);
    for (final f in s.files.keys) {
      s.lastModified[f] =
          DateTime(2026, 1, 1, f.startsWith(tree) ? 12 : 10);
    }
    final r = await E2eMigrator(s, key).encrypt();
    expect((r.complete, r.refreshed), (true, 1), reason: '$r');
    expect(utf8.decode(b(await sealed(s, p))), utf8.decode(page));
  });
}
