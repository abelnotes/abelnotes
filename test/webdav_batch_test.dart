// Small files asked for together travel in one request on a Nextcloud that
// can, and one by one, with the same result, everywhere else.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:abelnotes/core/services/webdav_batch.dart';
import 'package:abelnotes/core/services/webdav_service.dart';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// A zip as Nextcloud streams it: sizes and CRC only after each file.
Uint8List streamedZip(Map<String, List<int>> files) {
  final out = BytesBuilder(), central = BytesBuilder();
  List<int> n(int v, int bytes) => [for (var i = 0; i < bytes; i++) v >> 8 * i & 255];
  files.forEach((name, data) {
    final at = out.length, crc = getCrc32(data);
    final sizes = [...n(crc, 4), ...n(data.length, 4), ...n(data.length, 4)];
    out.add([...n(0x04034b50, 4), ...n(20, 2), ...n(8, 2), ...n(0, 2), ...n(0, 4), ...n(0, 12), ...n(name.length, 2), ...n(0, 2), ...utf8.encode(name), ...data, ...n(0x08074b50, 4), ...sizes]);
    central.add([...n(0x02014b50, 4), ...n(20, 2), ...n(20, 2), ...n(8, 2), ...n(0, 2), ...n(0, 4), ...sizes, ...n(name.length, 2), ...n(0, 12), ...n(at, 4), ...utf8.encode(name)]);
  });
  final at = out.length, c = central.takeBytes();
  out.add([...c, ...n(0x06054b50, 4), ...n(0, 4), ...n(files.length, 2), ...n(files.length, 2), ...n(c.length, 4), ...n(at, 4), ...n(0, 2)]);
  return out.takeBytes();
}

void main() {
  const root = '/remote.php/dav/files/u';
  late HttpServer server;
  final store = <String, List<int>>{};
  final log = <String>[];
  var bulk = true, major = 35, bulkStatus = 200;
  var refuse = '';
  var cutZip = false, flipBit = false;
  var solo = 0, mostSolo = 0;

  setUp(() async {
    store.clear();
    log.clear();
    (bulk, major, bulkStatus, refuse, cutZip) = (true, 35, 200, '', false);
    flipBit = false;
    (solo, mostSolo) = (0, 0);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = Uint8List.fromList(
          await req.fold<List<int>>([], (a, b) => a..addAll(b)));
      final path = Uri.decodeFull(req.uri.path), res = req.response;
      final zip = req.uri.queryParameters['accept'] == 'zip';
      if (req.method != 'HEAD') log.add(zip ? 'ZIP' : '${req.method} $path');
      if (path.endsWith('/capabilities')) {
        res.write(jsonEncode({
          'ocs': {
            'data': {
              'version': {'major': major},
              'capabilities': {
                'dav': {if (bulk) 'bulkupload': '1.0'}
              },
            }
          }
        }));
      } else if (req.method == 'POST') {
        res.statusCode = bulkStatus;
        if (bulkStatus == 200) {
          final answer = <String, Object>{};
          final text = latin1.decode(body);
          for (final m in RegExp(
                  r'X-File-Path: (.*)\r\nX-File-MD5: (.*)\r\nContent-Length: (\d+)\r\n\r\n')
              .allMatches(text)) {
            final data = body.sublist(m.end, m.end + int.parse(m.group(3)!));
            expect('${md5.convert(data)}', m.group(2));
            if (m.group(1) == refuse) {
              answer[m.group(1)!] = {'error': true, 'message': 'no'};
              continue;
            }
            store['$root${m.group(1)}'] = data;
            answer[m.group(1)!] = {'error': false, 'etag': 'b${md5.convert(data)}'};
          }
          res.write(jsonEncode(answer));
        }
      } else if (zip) {
        final a = Archive();
        for (final n in jsonDecode(req.uri.queryParameters['files']!) as List) {
          final d = store['$path$n']!;
          a.addFile(ArchiveFile('$n', d.length, d)..compress = false);
        }
        final out = streamedZip({for (final f in a.files) f.name: f.content as List<int>});
        if (flipBit) out[45] ^= 1;
        res.add(cutZip ? out.sublist(0, out.length ~/ 2) : out);
      } else if (req.method == 'PUT') {
        mostSolo = ++solo > mostSolo ? solo : mostSolo;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        solo--;
        store[path] = body;
        res
          ..statusCode = 201
          ..headers.set('etag', '"p${md5.convert(body)}"');
      } else if (req.method == 'MOVE') {
        final to = Uri.decodeFull(Uri.parse(req.headers.value('destination')!).path);
        store[to] = store.remove(path)!;
        res.statusCode = 201;
      } else if (req.method == 'GET') {
        final d = store[path];
        d == null ? res.statusCode = 404 : res.add(d);
      }
      await res.close();
    });
  });
  tearDown(() => server.close(force: true));

  WebDavService service({WebDavServerType? type}) => WebDavService(
      serverUrl: 'http://127.0.0.1:${server.port}',
      username: 'u',
      password: 'p',
      serverType: type ?? WebDavServerType.nextcloud);

  final files = {
    for (var i = 0; i < 50; i++)
      '/AbelNotes/pages/page_$i.json': utf8.encode('{"page":$i}')
  };
  Future<List<String?>> putAll(WebDavService s) => Future.wait([
        for (final f in files.entries) s.uploadFile(f.key, f.value)
      ]);
  int count(String what) => log.where((l) => l.startsWith(what)).length;

  test('fifty pages go up and come down in a few requests', () async {
    final s = service();
    expect(await parallelCallsFor(s, 50), greaterThan(6));
    final versions = await putAll(s);
    expect(count('POST'), 2);
    expect(count('PUT'), 0);
    expect(versions, everyElement(startsWith('b')));
    final back =
        await Future.wait([for (final p in files.keys) s.downloadFile(p)]);
    expect(back, files.values);
    expect(count('ZIP'), 2);
    expect(count('GET $root'), 0);
  });

  test('a file alone, a picture and a conditional write keep their request',
      () async {
    final s = service();
    await parallelCallsFor(s, 50);
    await s.uploadFile('/AbelNotes/one.json', utf8.encode('{}'));
    await Future.wait([
      for (var i = 0; i < 5; i++)
        s.uploadFileConditional('/AbelNotes/c$i.json', utf8.encode('{}'),
            ifAbsent: true),
      for (var i = 0; i < 4; i++)
        s.uploadFile('/AbelNotes/big$i.png',
            Uint8List(WebDavBatch.maxFileBytes + 1), skipVerify: true),
    ]);
    expect(count('POST'), 0);
    expect(count('PUT'), 10);
  });

  test('servers without it get one request per file, six at a time', () async {
    bulk = false;
    major = 28;
    for (final type in WebDavServerType.values) {
      log.clear();
      final s = service(type: type);
      expect(await parallelCallsFor(s, 50), 6);
      await putAll(s);
      expect(count('POST') + count('ZIP'), 0);
      expect(count('PUT'), 50);
      expect(mostSolo, lessThanOrEqualTo(6));
    }
  });

  test('a refused file, a refused batch and a cut zip all end one by one',
      () async {
    refuse = files.keys.first;
    var s = service();
    await parallelCallsFor(s, 50);
    final versions = await putAll(s);
    expect(versions.first, startsWith('p'));
    expect(count('PUT'), 1);
    cutZip = true;
    expect(await Future.wait([for (final p in files.keys) s.downloadFile(p)]),
        files.values);

    store.clear();
    log.clear();
    bulkStatus = 413;
    s = service();
    await parallelCallsFor(s, 50);
    await putAll(s);
    expect(store.length, 50);
    expect(mostSolo, lessThanOrEqualTo(6));
    // It stops trying for a while.
    log.clear();
    await putAll(s);
    expect(count('POST'), 0);
    expect(await parallelCallsFor(s, 50), 6);
  });

  test('a flipped bit in a folder download is noticed', () async {
    final s = service();
    await parallelCallsFor(s, 50);
    await putAll(s);
    flipBit = true;
    expect(await Future.wait([for (final p in files.keys) s.downloadFile(p)]),
        files.values);
    expect(count('GET $root'), greaterThan(0));
  });

  test('pages saved with their guard share the upload, not the rename',
      () async {
    final s = service();
    await parallelCallsFor(s, 50);
    await Future.wait([
      for (final f in files.entries.take(20)) s.uploadFileAtomic(f.key, f.value)
    ]);
    expect(count('POST'), 1);
    expect(count('PUT'), 0);
    expect(count('MOVE'), 20);
    expect(store['$root${files.keys.first}'], files.values.first);
  });

  test('the same file twice: the later content stays', () async {
    final s = service();
    await parallelCallsFor(s, 50);
    final all = putAll(s);
    final later = s.uploadFile(files.keys.last, utf8.encode('{"page":"new"}'));
    await Future.wait([all, later]);
    expect(utf8.decode(store['$root${files.keys.last}']!), '{"page":"new"}');
  });
}
