// A notebook root renamed on the server (title dropped, as the encrypted
// library does) stays the same notebook on every device: no duplicate, no
// deletion, no re-upload under the old name.

@Timeout(Duration(minutes: 3))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';

import '../support/fake_remote_store.dart';
import '../support/sync_devices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    StrokeOps.restoreDefaults();
  });

  test('a root renamed to its id is followed, not duplicated or deleted',
      () async {
    final server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    final a = SyncDevice('a', DeviceStore(server));
    final b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    for (final d in syncDevices) {
      await d.init();
    }

    final id = await a.run(() async {
      final e = await a.library.createNotebook(title: 'Diario privato');
      for (var i = 0; i < 100; i++) {
        if (server.files.keys.any((k) => k.contains('diario_privato_'))) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return e.metadata.id;
    });
    await b.run(() => b.library.refresh());
    expect(b.library.state.value!.map((n) => n.metadata.id), [id]);

    final oldPath = server.files.keys.firstWhere((k) => k.contains('diario_privato_'));
    final newPath = '${server.basePath}$id${AppConfig.storageExtension}';
    await server.rename(oldPath, newPath);

    for (final d in [b, a]) {
      await d.run(() => d.library.refresh());
      final ids = d.library.state.value!.map((n) => n.metadata.id).toList();
      expect(ids, [id], reason: '${d.name} keeps exactly one copy');
      final row = (await d.fs.getAllNotebookMeta())
          .firstWhere((r) => r['id'] == id);
      expect(row['remote_path'], newPath, reason: d.name);
    }
    // Nobody brought the titled name back.
    await b.run(() => b.library.refresh());
    expect(server.files.keys.where((k) => k.contains('diario_privato_')), isEmpty);
    expect(server.files.keys, contains(newPath));
  });
}
