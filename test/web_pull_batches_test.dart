// Web pulls take a limited batch of pages per tick (SyncPull.batchSize);
// the rest of a big change arrives on the following pull ticks.

@Timeout(Duration(minutes: 2))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas/sync_pull.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasEditOps, CanvasSaveOps, CanvasSyncBookkeeping;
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
    SyncPull.batchSize = null;
    for (final d in syncDevices) {
      await d.dispose();
    }
    syncDevices.clear();
    StrokeOps.restoreDefaults();
  });

  /// Pages on [d] that carry a stroke whose id starts with [prefix].
  int pagesWith(SyncDevice d, String prefix) => d.state!.pages.values
      .where((p) => idsOf(p).any((id) => id.startsWith(prefix)))
      .length;

  /// One delta pull: starting a device's run re-arms the pull loop (one
  /// immediate pull), and flushing awaits it and stops the loop again.
  Future<void> pullOnce(SyncDevice d) =>
      d.run(() => d.canvas.flushPendingWork());

  /// A notebook with 10 pages, drawn on and saved; returns its id.
  Future<String> createTenPages() => a.run(() async {
        final e = await a.library.createNotebook(title: 'Batches');
        await a.waitFor(() => server.files.keys
            .any((k) => k.endsWith(AppConfig.storageExtension)));
        await a.open(e);
        for (var i = 0; i < 9; i++) {
          a.canvas.addPage();
        }
        a.drawAll('base');
        await a.canvas.save();
        await a.waitFor(() => !a.state!.isDirty);
        return e.metadata.id;
      });

  Future<void> openOnB(String id) => b.run(() async {
        await b.library.refresh();
        final be = (b.c.read(notebookListProvider).valueOrNull ?? [])
            .singleWhere((x) => x.metadata.id == id);
        await b.open(be);
        await b.waitFor(() => b.state!.pages.length == 10);
      });

  Future<void> drawXEverywhere() => a.run(() async {
        a.drawAll('x');
        await a.canvas.save();
        await a.waitFor(() => !a.state!.isDirty);
      });

  test('pulls in batches and converges', () async {
    SyncPull.batchSize = 3;
    final id = await createTenPages();
    await openOnB(id);
    await drawXEverywhere();

    // First pull: at most the batch of pages, never all 10.
    await pullOnce(b);
    expect(pagesWith(b, 'x-'), lessThanOrEqualTo(3));
    expect(pagesWith(b, 'x-'), lessThan(10),
        reason: 'the rest waits for the next pull');

    // Keep pulling until every page carries the new stroke.
    for (var i = 0; i < 10 && pagesWith(b, 'x-') < 10; i++) {
      await pullOnce(b);
    }
    expect(pagesWith(b, 'x-'), 10);
    expect(b.state!.pendingConflicts, isEmpty);
  });

  test('closing the notebook between batches and reopening converges',
      () async {
    SyncPull.batchSize = 3;
    final id = await createTenPages();
    await openOnB(id);
    await drawXEverywhere();

    // One batch lands, then the notebook is closed and reopened before the
    // deferred pages arrive — the stale batch counters must not survive.
    await pullOnce(b);
    expect(pagesWith(b, 'x-'), lessThan(10),
        reason: 'the rest waits for the next pull');
    await b.canvas.closeNotebook();
    await openOnB(id);

    // Keep pulling until every page carries the new stroke.
    for (var i = 0; i < 10 && pagesWith(b, 'x-') < 10; i++) {
      await pullOnce(b);
    }
    expect(pagesWith(b, 'x-'), 10);
    expect(b.state!.pendingConflicts, isEmpty);
  });

  test('the pull pill stays steady across batches', () async {
    SyncPull.batchSize = 3;
    final id = await createTenPages();
    await openOnB(id);
    await drawXEverywhere();

    // Record every distinct value of the pill during the pulls.
    final seen = <bool>[];
    void listener() {
      if (seen.isEmpty || seen.last != b.canvas.isPullingFromRemote.value) {
        seen.add(b.canvas.isPullingFromRemote.value);
      }
    }

    b.canvas.isPullingFromRemote.addListener(listener);
    try {
      // First batch: the pill is on and must STAY on while pages are
      // still missing (it does not blink off between batches).
      await pullOnce(b);
      expect(b.canvas.isPullingFromRemote.value, isTrue,
          reason: 'the pill stays lit while pages are still missing');
      expect(pagesWith(b, 'x-'), lessThan(10));

      for (var i = 0; i < 10 && pagesWith(b, 'x-') < 10; i++) {
        await pullOnce(b);
      }
      expect(pagesWith(b, 'x-'), 10);
      expect(b.canvas.isPullingFromRemote.value, isFalse);
      // Exactly one steady run: on, then off — no false in between.
      expect(seen, [true, false]);
    } finally {
      b.canvas.isPullingFromRemote.removeListener(listener);
    }
  });

  test('no batching when batchSize is null: one pull brings all 10', () async {
    SyncPull.batchSize = null;
    final id = await createTenPages();
    await openOnB(id);
    await drawXEverywhere();

    await pullOnce(b);
    expect(pagesWith(b, 'x-'), 10);
  });
}
