import 'dart:async';

import 'package:http/http.dart' as http;

/// Aborts one read that has gone silent while the server answers on a new
/// connection. Only that request ends: uploads under way are left alone.
class ReadWatch {
  ReadWatch(this._reachable, this._patience) {
    heard();
  }
  final Future<bool> Function() _reachable;
  final Duration _patience;
  final _abort = Completer<void>();
  Timer? _timer;
  bool _stopped = false;
  bool gaveUp = false;

  http.BaseRequest guard(http.Request r) {
    final g = http.AbortableRequest(r.method, r.url, abortTrigger: _abort.future)
      ..headers.addAll(r.headers)
      ..followRedirects = r.followRedirects
      ..maxRedirects = r.maxRedirects
      ..persistentConnection = r.persistentConnection;
    if (r.bodyBytes.isNotEmpty) g.bodyBytes = r.bodyBytes;
    return g;
  }

  /// The next number of reads given up, from the patience this one had.
  int strikes(Duration first) =>
      (_patience.inSeconds ~/ first.inSeconds).bitLength;

  void heard() {
    _timer?.cancel();
    if (!_stopped) _timer = Timer(_patience, _check);
  }

  Future<void> _check() async {
    final asked = _timer;
    final alive = await _reachable();
    if (_stopped || !identical(asked, _timer)) return; // heard meanwhile
    // A silent server is told by whoever waits (see whileReachable).
    if (!alive) return heard();
    gaveUp = true;
    stop();
    _abort.complete();
  }

  void stop() {
    _stopped = true;
    _timer?.cancel();
  }
}
