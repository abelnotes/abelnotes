// A server that is down must be noticed in seconds, whatever the way it is
// down: refusing, hanging, or a proxy answering for it.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/services/webdav_service.dart';

class _Server implements ReachableStore {
  _Server(this.up);
  bool up;
  int asked = 0;
  @override
  DateTime? lastAnswer;
  @override
  Future<bool> reachable() async {
    asked++;
    return up;
  }
}

void main() {
  const soon = Duration(milliseconds: 20);

  test('a silent server ends the wait, the late result is dropped', () async {
    final work = Completer<int>();
    final s = _Server(false);
    await expectLater(whileReachable(s, work.future, firstCheck: soon),
        throwsA(isA<ServerUnreachableException>()));
    work.completeError(const SocketException('late')); // not an unhandled error
    await Future<void>.delayed(soon);
  });

  test('quick work asks nothing, its errors pass through', () async {
    final s = _Server(false);
    expect(await whileReachable(s, Future.value(3), firstCheck: soon), 3);
    await expectLater(
        whileReachable(s, Future<int>.error(StateError('x')), firstCheck: soon),
        throwsStateError);
    await Future<void>.delayed(soon * 2);
    expect(s.asked, 0);
  });

  test('slow work goes on while the server answers, then dies with it',
      () async {
    final s = _Server(true);
    final wait = whileReachable(s, Completer<int>().future,
        firstCheck: soon, every: soon);
    Timer(soon * 5, () => s.up = false);
    await expectLater(wait, throwsA(isA<ServerUnreachableException>()));
    expect(s.asked, greaterThan(2));
  });

  test('a server sending data is not asked', () async {
    final s = _Server(false)..lastAnswer = DateTime.now();
    final work = Completer<int>();
    final wait = whileReachable(s, work.future, firstCheck: soon);
    await Future<void>.delayed(soon * 3);
    work.complete(1);
    expect(await wait, 1);
    expect(s.asked, 0);
  });

  test('which errors mean unreachable', () {
    expect(isServerUnreachable(const SocketException('x')), isTrue);
    expect(isServerUnreachable(WebDavException('x', 502)), isTrue);
    expect(isServerUnreachable(WebDavException('x', 404)), isFalse);
    expect(isServerUnreachable(WebDavException('x', 500)), isFalse);
    expect(isServerUnreachable(RemoteStorageFullException('x')), isFalse);
  });

  group('WebDAV', () {
    late HttpServer server;
    late void Function(HttpRequest) answer;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) => answer(r));
    });
    tearDown(() => server.close(force: true));

    WebDavService dav() => WebDavService(
        serverUrl: 'http://127.0.0.1:${server.port}',
        username: 'u',
        password: 'p');

    void Function(HttpRequest) status(int code) => (r) {
          r.response.statusCode = code;
          r.response.close();
        };

    test('answers count, also a refusal', () async {
      for (final code in [207, 401, 404, 500]) {
        answer = status(code);
        expect(await dav().reachable(), isTrue, reason: '$code');
      }
    });

    test('a proxy for a dead server does not', () async {
      answer = status(502);
      final d = dav();
      expect(await d.reachable(), isFalse);
      expect(d.lastAnswer, isNull);
    });

    test('a hanging server is given up in seconds', () async {
      answer = (_) {};
      final clock = Stopwatch()..start();
      expect(await dav().reachable(), isFalse);
      expect(clock.elapsed, lessThan(const Duration(seconds: 9)));
    });

    test('a refused connection is down', () async {
      answer = status(207);
      final d = dav();
      await server.close(force: true);
      expect(await d.reachable(), isFalse);
    });
  });
}
