import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_migrator.dart';
import 'package:abelnotes/core/e2e/e2e_names.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/notebook/asset_key.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_remote_store.dart';

const id = '3af90959-7a5d-4626-8038-b47e49e34475';
const tree = '/AbelNotes/$e2eTreeName/';
const assets = '_delta/$id/assets/';
const pdfPage = 'e024804f-6797-4557-90f7-2ac4e3a3a7dd_blood test.pdf_p1.png';

void main() {
  final key = E2eLibraryKey(List.generate(32, (i) => i), List.filled(8, 3));
  final other = E2eLibraryKey(List.generate(32, (i) => i + 1), List.filled(8, 3));
  final names = E2eNames(key);
  Uint8List b(String s) => Uint8List.fromList(utf8.encode(s));

  Future<FakeRemoteStore> server() async {
    final s = FakeRemoteStore(hrefPrefix: '/remote.php/dav/files/u');
    await s.ensureBaseDirectory();
    for (final root in ['/AbelNotes/', tree]) {
      for (final d in ['', '_delta/', '_delta/$id/', assets]) {
        await s.createDirectory('$root$d');
      }
    }
    return s;
  }

  EncryptedRemoteStore app(FakeRemoteStore s) =>
      EncryptedRemoteStore(s, key, state: E2eState.on);
  bool readable(FakeRemoteStore s) =>
      [...s.files.keys, ...s.directories].any((k) => k.contains('blood'));

  test('every kind of name comes back, only with its key', () {
    for (final n in [
      pdfPage, 'a.png', '名前 é🙂.png', 'x' * 100, id, '${id.toUpperCase()}_a',
      '${id}_${'y' * 120}', '.hidden', 'N1-abc',
    ]) {
      final sealed = names.seal(n);
      expect(sealed, matches(r'^N1-[A-Za-z0-9_-]+$'), reason: n);
      expect(sealed, names.seal(n));
      expect(sealed.length, lessThanOrEqualTo(E2eNames.maxSealedLength));
      expect(names.open(sealed), n);
      expect(E2eNames(other).open(sealed), isNull);
    }
    for (final n in ['a.png', 'N1-', 'N1-abc', 'N1-%%', '${names.seal('a')}A']) {
      expect(names.open(n), isNull, reason: n);
    }
  });

  test('the format does not move: another build must find these files', () {
    expect(names.seal(pdfPage), matches(RegExp(r'^N1-')));
    expect(names.seal('a.png'), _pinned);
  });

  test('only asset names change', () {
    for (final p in [
      'folders.json', '$id.abelnote', '_delta/$id/pages/page_001.json',
      assets, '_delta/$id/sources/x.pdf', 'assets/x.png',
    ]) {
      expect(names.sealPath(p), p);
    }
    expect(names.openPath(names.sealPath('$assets$pdfPage')), '$assets$pdfPage');
  });

  test('a new key always fits, whatever the file was called', () {
    for (final n in ['${'é' * 300}.pdf_p12.png', '漢' * 200, 'a' * 250, 'b.png']) {
      final k = newAssetKey(n);
      expect(names.seal(k), startsWith(E2eNames.prefix));
      expect(names.open(names.seal(k)), k);
      expect(k.substring(k.length - 5), n.substring(n.length - 5));
    }
  });

  test('the server never sees the name; listing, size, download and delete '
      'work by it', () async {
    final s = await server();
    await app(s).uploadFile('/AbelNotes/$assets$pdfPage', b('PNG'));
    expect(readable(s), isFalse);
    final l = await app(s).listDirectory('/AbelNotes/$assets');
    expect(l.single.name, pdfPage);
    expect(l.single.path, endsWith('/AbelNotes/$assets$pdfPage'));
    expect(l.single.contentLength, 3);
    expect(await app(s).getContentLength('/AbelNotes/$assets$pdfPage'), 3);
    expect(await app(s).downloadFile('/AbelNotes/$assets$pdfPage'), b('PNG'));
    await app(s).delete('/AbelNotes/$assets$pdfPage');
    expect(s.files, isEmpty);
  });

  group('a library encrypted before names were', () {
    Future<FakeRemoteStore> old() async {
      final s = await server();
      s.files['$tree$assets$pdfPage'] =
          await E2eCipher.seal('$assets$pdfPage', b('PNG'), key);
      return s;
    }

    test('opens its files before any listing', () async {
      final s = await old();
      expect(await app(s).downloadFile('/AbelNotes/$assets$pdfPage'), b('PNG'));
      await expectLater(app(s).downloadFile('/AbelNotes/${assets}no.png'),
          throwsA(isA<RemoteStoreException>()
              .having((e) => e.statusCode, 'status', 404)));
    });

    test('is renamed by a listing', () async {
      final s = await old();
      final l = await app(s).listDirectory('/AbelNotes/$assets');
      expect(l.single.name, pdfPage);
      expect(readable(s), isFalse);
      expect(await app(s).downloadFile('/AbelNotes/$assets$pdfPage'), b('PNG'));
    });

    test('a file there under both names is listed once', () async {
      final s = await old();
      await app(s).uploadFile('/AbelNotes/$assets$pdfPage', b('PNG'));
      expect(readable(s), isTrue);
      final l = await app(s).listDirectory('/AbelNotes/$assets');
      expect(l.single.name, pdfPage);
      expect(readable(s), isFalse);
      expect(s.files, hasLength(1));
    });

    test('a half-finished upload is not taken for a file', () async {
      final s = await old();
      await app(s).listDirectory('/AbelNotes/$assets');
      s.files['${s.files.keys.single}${atomicUploadMarker}k3'] = b('x');
      expect(await app(s).listDirectory('/AbelNotes/$assets'), hasLength(1));
    });
  });

  test('turning encryption on hides the names, off brings them back', () async {
    final s = await server();
    s.files['/AbelNotes/$assets$pdfPage'] = b('PNG');
    final on = await E2eMigrator(s, key).encrypt();
    expect(on.complete, isTrue, reason: '$on');
    expect(readable(s), isFalse);
    expect(E2eFormat.looksEncrypted(s.files.values.single), isTrue);
    expect(await app(s).downloadFile('/AbelNotes/$assets$pdfPage'), b('PNG'));
    final off = await E2eMigrator(s, key).decrypt();
    expect(off.complete, isTrue, reason: '$off');
    expect(s.files.keys, ['/AbelNotes/$assets$pdfPage']);
    expect(s.files.values.single, b('PNG'));
  });
}

const _pinned = 'N1-ixTwBhzs1k1juhyPQNiQKxgrRQsbow';
