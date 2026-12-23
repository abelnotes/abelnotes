// A page file that disappears from the server while the page list still names
// it was lost, not deleted: Nextcloud answered 500 to the MOVE that replaces a
// page after removing the old file. The device that had edited the page was
// asked whether to delete it "as on the other device"; one that had not would
// have dropped its good copy without a word.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasEditOps, CanvasSyncApi;

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    a = SyncDevice('a', DeviceStore(server));
    syncDevices.add(a);
    await a.init();
    a.sync.lostPageGrace = const Duration(seconds: 2);
  });

  tearDown(() async {
    await a.dispose();
    syncDevices.clear();
  });

  /// Two synced pages, open on [a]. Returns the page folder.
  Future<String> twoPages() async {
    final e = await a.library.createNotebook(title: 'Lost');
    await a.waitFor(() =>
        server.files.keys.any((k) => k.endsWith(AppConfig.storageExtension)));
    await a.open(e);
    a.canvas.addPage();
    a.drawAll('base');
    expect(await a.settle(), isTrue);
    return '${server.basePath}${AppConfig.deltaSyncDir}${e.metadata.id}/pages/';
  }

  for (final edited in [false, true]) {
    test('a lost page is kept and sent again (${edited ? 'edited' : 'untouched'} here)',
        () async {
      await a.run(() async {
        final pages = await twoPages();
        expect(a.state!.pages, hasLength(2));
        server.files.remove('$pages$kPageFile');
        if (edited) a.draw('mine');
        // Another device's push: the next poll reads the whole folder.
        final meta = pages.replaceFirst('pages/', AppConfig.metadataFile);
        await server.uploadFile(meta, server.files[meta]!);

        final back = await a.waitFor(() {
          expect(a.state!.pendingConflicts, isEmpty);
          expect(a.state!.pages, contains(kPageFile));
          if (a.state!.isDirty && !a.canvas.remoteSaveInFlight.value) {
            a.canvas.save();
          }
          return server.files.containsKey('$pages$kPageFile');
        });
        expect(back, isTrue, reason: 'the page is on the server again');
        expect(await a.settle(), isTrue);
        expect(a.state!.document.pages, hasLength(2));
        expect(idsOf(a.state!.pages[kPageFile]),
            ['base-$kPageFile', if (edited) 'mine']);
      });
    });
  }
}
