// The phone changed network: its pooled connections are dead, nothing tells
// it so, and the server itself answers.
import 'dart:convert';
import 'dart:io';

import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/services/webdav_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  final dead = <int>{};
  var cutOff = false, halfway = false;
  var slow = Duration.zero;

  final silence = WebDavService.readSilence;
  setUp(() async {
    WebDavService.readSilence = const Duration(seconds: 1);
    dead.clear();
    cutOff = halfway = false;
    slow = Duration.zero;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      final port = r.connectionInfo!.remotePort;
      if (cutOff && dead.contains(port)) return; // black hole
      if (!cutOff) dead.add(port);
      if (r.uri.path.endsWith('/capabilities')) {
        r.response.write(jsonEncode({
          'ocs': {
            'data': {
              'version': {'major': 35},
              'capabilities': {'dav': {}}
            }
          }
        }));
      } else if (r.method == 'PROPFIND') {
        r.response.statusCode = 207;
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await Future<void>.delayed(slow);
        if (halfway) {
          halfway = false;
          r.response
            ..contentLength = 7
            ..write('{"a');
          return r.response.flush();
        }
        r.response.write('{"a":1}');
      }
      await r.response.close();
    });
  });
  tearDown(() {
    WebDavService.readSilence = silence;
    return server.close(force: true);
  });

  WebDavService service() => WebDavService(
      serverUrl: 'http://127.0.0.1:${server.port}',
      username: 'u',
      password: 'p');

  Future<Duration> openAfterCut(String extension) async {
    final dav = service();
    if (extension == 'json') await dav.parallelCalls(); // batches known
    await Future.wait(
        [for (var i = 0; i < 6; i++) dav.downloadFile('/warm$i.bin')]);
    cutOff = true;
    final clock = Stopwatch()..start();
    final got = await whileReachable(
        dav,
        Future.wait([
          for (var i = 0; i < 6; i++) dav.downloadFile('/p/page_$i.$extension')
        ]));
    expect(got.map(utf8.decode), everyElement('{"a":1}'));
    return clock.elapsed;
  }

  for (final (what, extension) in [('alone', 'bin'), ('in a batch', 'json')]) {
    test('files asked $what leave dead connections behind', () async {
      expect(await openAfterCut(extension),
          lessThan(const Duration(seconds: 12)));
    }, timeout: const Timeout(Duration(minutes: 1)));
  }

  test('a file that stops half way is asked again', () async {
    halfway = true;
    final clock = Stopwatch()..start();
    expect(utf8.decode(await service().downloadFile('/half.bin')), '{"a":1}');
    expect(clock.elapsed, lessThan(const Duration(seconds: 25)));
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('a server slow to start is waited for', () async {
    slow = const Duration(milliseconds: 1700);
    expect(utf8.decode(await service().downloadFile('/slow.bin')), '{"a":1}');
  }, timeout: const Timeout(Duration(minutes: 1)));
}
