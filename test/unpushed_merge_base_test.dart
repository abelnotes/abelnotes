// A page edited offline, the app closed or killed, another device drawing on
// the same page meanwhile: what was erased here stays erased, and nothing
// drawn on either side is lost.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice a, b;
  late NotebookEntry e;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  void erase(SyncDevice d, String id) {
    final s = d.state!;
    final page = s.pages[kPageFile]!;
    d.canvas.state = s.copyWith(pages: {
      ...s.pages,
      kPageFile: page.copyWith(
          layers: page.layers.copyWith(content: [
        for (final el in page.layers.content)
          if (elementIdOf(el) != id) el,
      ])),
    }, isDirty: true);
  }

  setUp(() async {
    server = FakeRemoteStore();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    a = SyncDevice('a', DeviceStore(server));
    b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    await a.init();
    await b.init();
    // "one" and "two" on the server, both devices up to date.
    e = await a.run(() async {
      final e = await a.library.createNotebook(title: 'Bases');
      await a.waitFor(() =>
          server.files.keys.any((k) => k.endsWith(AppConfig.storageExtension)));
      await a.open(e);
      a.draw('one', y: 100);
      a.draw('two', y: 200);
      expect(await a.settle(), isTrue);
      return e;
    });
    await b.run(() async {
      await b.open(e);
      expect(await b.settle(), isTrue);
      expect(idsOf(b.state!.pages[kPageFile]), ['one', 'two']);
    });
  });

  tearDown(() async {
    await a.dispose();
    await b.dispose();
    syncDevices.clear();
  });

  /// b opens again, online: every edit of both devices is in.
  Future<void> reopened(List<String> want) async {
    b.store.offline = false;
    await b.run(() async {
      await b.open(e);
      await b.waitFor(() => idsOf(b.state!.pages[kPageFile]).join() == want.join(),
          timeout: const Duration(seconds: 15));
      expect(await b.settle(), isTrue);
      expect(b.state!.pendingConflicts, isEmpty);
      expect(idsOf(b.state!.pages[kPageFile]), want);
      expect(await b.fs.dirtyPagesOf(e.metadata.id), isEmpty);
    });
    final path = '${server.basePath}${AppConfig.deltaSyncDir}${e.metadata.id}/pages/$kPageFile';
    expect(server.files, contains(path));
    await a.run(() async {
      await a.waitFor(() => idsOf(a.state!.pages[kPageFile]).join() == want.join(),
          timeout: const Duration(seconds: 15));
      expect(idsOf(a.state!.pages[kPageFile]), want);
    });
  }

  for (final killed in [false, true]) {
    final how = killed ? 'killed' : 'closed';

    test('ink erased offline stays erased, app $how', () async {
      b.store.offline = true;
      await b.run(() async {
        erase(b, 'one');
        await b.canvas.save();
        b.draw('mine', y: 300);
        await b.canvas.save();
        await b.canvas.persistLocalNow();
        if (killed) {
          await b.crash();
        } else {
          await b.canvas.closeNotebook();
        }
      });
      await a.run(() async {
        a.draw('theirs', y: 400);
        expect(await a.settle(), isTrue);
      });
      await reopened(['mine', 'theirs', 'two']);
    });
  }

  test('ink erased on the other device stays erased', () async {
    b.store.offline = true;
    await b.run(() async {
      b.draw('mine', y: 300);
      await b.canvas.save();
      await b.canvas.closeNotebook();
    });
    await a.run(() async {
      erase(a, 'one');
      expect(await a.settle(), isTrue);
    });
    await reopened(['mine', 'two']);
  });

  test('two offline sessions: ink never sent is not read as deleted', () async {
    b.store.offline = true;
    await b.run(() async {
      b.draw('first', y: 300);
      await b.canvas.save();
      await b.canvas.closeNotebook();
    });
    await b.run(() async {
      await b.open(e);
      b.draw('second', y: 320);
      erase(b, 'two');
      await b.canvas.save();
      await b.canvas.persistLocalNow();
      await b.crash();
    });
    await a.run(() async {
      a.draw('theirs', y: 400);
      expect(await a.settle(), isTrue);
    });
    await reopened(['first', 'one', 'second', 'theirs']);
  });
}
