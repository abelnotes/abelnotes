import 'dart:async';

import 'package:http/http.dart' as http;

import 'package:abelnotes/core/platform/io.dart'
    show HandshakeException, SocketException;
import 'package:abelnotes/core/services/remote_store.dart';

/// A store that can tell in seconds whether its server answers, while its
/// own requests (minutes of timeouts and retries) are still waiting.
abstract interface class ReachableStore {
  /// When the server last sent something, null before the first time.
  DateTime? get lastAnswer;

  /// Asks the server for a sign of life, outside the store's own queue.
  Future<bool> reachable();
}

/// The server gave no sign of life while a call was waiting for it.
class ServerUnreachableException implements Exception {
  @override
  String toString() => 'ServerUnreachableException: the server does not answer';
}

/// How long a probe waits for an answer.
const serverProbeTimeout = Duration(seconds: 6);

/// A proxy answering for a server that is down, or one in maintenance.
bool isServerDownStatus(int code) =>
    code == 502 || code == 503 || code == 504 || (code >= 520 && code <= 527);

/// Whether [e] means the server could not be reached, as opposed to it
/// refusing the request.
bool isServerUnreachable(Object e) =>
    e is ServerUnreachableException ||
    e is SocketException ||
    e is TimeoutException ||
    e is HandshakeException ||
    e is http.ClientException ||
    (e is RemoteStoreException && isServerDownStatus(e.statusCode));

/// [work], or [ServerUnreachableException] as soon as [store]'s server is
/// found silent. The abandoned work runs on by itself, its errors dropped.
/// Nothing is asked of a server that keeps answering.
Future<T> whileReachable<T>(
  Object? store,
  Future<T> work, {
  Duration firstCheck = const Duration(seconds: 1),
  Duration every = const Duration(seconds: 10),
}) {
  if (store is! ReachableStore) return work;
  final out = Completer<T>();
  Timer? timer;

  Future<void> check() async {
    final last = store.lastAnswer;
    final recent = last != null && DateTime.now().difference(last) < every;
    final ok = recent || await store.reachable();
    if (out.isCompleted) return;
    if (!ok) {
      out.completeError(ServerUnreachableException());
      return;
    }
    timer = Timer(every, check);
  }

  timer = Timer(firstCheck, check);
  work.then((v) {
    timer?.cancel();
    if (!out.isCompleted) out.complete(v);
  }, onError: (Object e, StackTrace st) {
    timer?.cancel();
    if (!out.isCompleted) out.completeError(e, st);
  });
  return out.future;
}
