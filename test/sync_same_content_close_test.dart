// Two devices close a notebook after writing the same page (both folded the
// same strokes): the second one finds the server moved, but to exactly what
// it holds. No conflict, no "changed on another device" notice.

@Timeout(Duration(minutes: 2))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasSaveOps, CanvasSyncBookkeeping;
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    StrokeOps.read = true;
    StrokeOps.write = true;
    StrokeOps.readersHold = Duration.zero;
    server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    a = SyncDevice('a', DeviceStore(server));
    b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    for (final d in syncDevices) {
      await d.init();
    }
  });

  tearDown(() async {
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    StrokeOps.restoreDefaults();
  });

  /// One notebook open on both devices; A then writes [aStroke] and closes,
  /// B writes [bStroke] offline, closes, and its library retries the upload.
  Future<String> closeBoth(String aStroke, String bStroke) async {
    final id = await a.run(() async {
      final e = await a.library.createNotebook(title: 'Same');
      await a.waitFor(() => server.files.keys
          .any((k) => k.endsWith(AppConfig.storageExtension)));
      await a.open(e);
      a.draw('a0', y: 50);
      await a.canvas.save();
      await a.waitFor(() => !a.state!.isDirty);
      return e.metadata.id;
    });
    await b.run(() async {
      await b.library.refresh();
      final be = (b.c.read(notebookListProvider).valueOrNull ?? [])
          .singleWhere((x) => x.metadata.id == id);
      await b.open(be);
      await b.waitFor(() => idsOf(b.state!.pages[kPageFile]).contains('a0'));
    });
    await a.run(() async {
      a.draw(aStroke, y: 90);
      await a.canvas.save();
      await a.canvas.closeNotebook();
    });
    await b.run(() async {
      b.store.offline = true;
      b.draw(bStroke, y: 90);
      await b.canvas.save();
      await b.canvas.closeNotebook();
      b.store.offline = false;
      await b.library.retryPendingUploads();
    });
    return id;
  }

  test('same page on both: adopted silently', () async {
    final id = await closeBoth('x', 'x');
    expect(b.library.needsOpenToUpload.value, isNot(contains(id)));
    expect(await b.fs.dirtyPagesOf(id), isEmpty);
    expect(idsOf(await b.sync.downloadDeltaPage(id, kPageFile)), ['a0', 'x']);
  });

  test('different strokes: still left for the editor to merge', () async {
    final id = await closeBoth('x', 'y');
    expect(b.library.needsOpenToUpload.value, contains(id));
    expect(await b.fs.dirtyPagesOf(id), isNotEmpty);
  });
}
