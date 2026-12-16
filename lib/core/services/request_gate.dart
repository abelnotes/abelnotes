import 'dart:async';

/// Runs at most [max] remote calls at once. Firing every page at the
/// connection pool queued them all and started each timeout at queue time,
/// so a big first upload timed out in cascade and restarted from scratch.
class RequestGate {
  RequestGate(this.max);
  final int max;
  int _active = 0;
  final _waiting = <Completer<void>>[];

  Future<T> run<T>(Future<T> Function() task) async {
    if (_active < max) {
      _active++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future; // the finishing task hands its slot over
    }
    try {
      return await task();
    } finally {
      if (_waiting.isNotEmpty) {
        _waiting.removeAt(0).complete();
      } else {
        _active--;
      }
    }
  }
}
