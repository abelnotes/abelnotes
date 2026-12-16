import 'dart:isolate';

/// Work on fewer bytes than this costs less than starting an isolate.
const _isolateFrom = 128 * 1024;

Future<T> inBackground<T>(T Function() work, int bytes) async =>
    bytes < _isolateFrom ? work() : await Isolate.run(work);
