Future<T> inBackground<T>(T Function() work, int bytes) async => work();
