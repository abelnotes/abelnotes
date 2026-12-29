// Scenario runner tests: the scenarios run through the real providers on a
// fake file system (one SyncDevice), their [SCN] lines are captured and
// checked: every line is JSON, exactly one done line, it comes last, and
// nothing fails.

@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/dev/scenario/scenario_runner.dart';
import 'package:abelnotes/dev/scenario/scn_log.dart';
import 'package:abelnotes/dev/scenario/scenarios/big_open.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeRemoteStore server;
  late SyncDevice d;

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
    d = SyncDevice('scn', DeviceStore(server));
    syncDevices.add(d);
    await d.init();
  });

  tearDown(() async {
    for (final x in syncDevices) {
      await x.dispose();
    }
    syncDevices.clear();
    StrokeOps.restoreDefaults();
  });

  /// Runs [body] capturing every print, then checks the [SCN] shape.
  Future<void> expectScn(String scn, Future<void> Function() body) async {
    final printed = <String>[];
    await runZoned(body,
        zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) => printed.add(line)));
    final lines = printed.where((l) => l.startsWith('[SCN] ')).toList();
    expect(lines, isNotEmpty, reason: 'no [SCN] lines were printed');
    final objs = lines
        .map((l) => jsonDecode(l.substring(6)) as Map<String, Object?>)
        .toList();
    for (final o in objs) {
      expect(o['scn'], scn);
      if (o['done'] != true) expect(o['ok'], isA<bool>());
    }
    final done = objs.where((o) => o['done'] == true).toList();
    expect(done.length, 1, reason: 'exactly one done line');
    expect(objs.last['done'], true, reason: 'the done line comes last');
    expect(done.single['fail'], 0,
        reason: '${objs.where((o) => o['ok'] == false).toList()}');
    expect(done.single['pass'], isA<int>());
    expect(done.single['pass'] as int, greaterThan(0));
    expect(done.single['ms'], isA<int>());
  }

  test('smoke runs through the runner and passes', () async {
    await expectScn('smoke', () => d.run(() => runScenario('smoke', d.c)));
  });

  test('big_open passes at tiny sizes', () async {
    // runScenario's signature is fixed by the gate, so the tiny sizes go
    // straight into the scenario the way the runner would wrap it.
    await expectScn('big_open', () => d.run(() async {
          scnReset();
          final sw = Stopwatch()..start();
          try {
            await bigOpen(d.c, pages: 8, strokes: 2);
          } finally {
            scnDone('big_open', ms: sw.elapsedMilliseconds);
          }
        }));
  });

  // Page residency on: create must stay bounded (the residency tick evicts
  // the saved pages while the loop keeps adding) and the open step must
  // report the window, not the whole notebook.
  test('big_open with page residency on stays bounded', () async {
    CanvasNotifier.pageResidency = true;
    try {
      final printed = <String>[];
      var peak = 0;
      // The peak assertion is about the CREATE step only: the open step
      // loads the whole store into memory by design and the awaited tick
      // evicts down to the window (see the pages_resident check below), so
      // sampling the probe through open would race that transient. Stop at
      // the create SCN line.
      var createDone = false;
      await runZoned(() async {
        await d.run(() async {
          var running = true;
          final probe = Future<void>(() async {
            while (running) {
              if (!createDone) {
                final n = d.c.read(canvasProvider)?.pages.length ?? 0;
                if (n > peak) peak = n;
              }
              await Future<void>.delayed(const Duration(milliseconds: 5));
            }
          });
          scnReset();
          final sw = Stopwatch()..start();
          try {
            await bigOpen(d.c, pages: 60, strokes: 3);
          } finally {
            scnDone('big_open', ms: sw.elapsedMilliseconds);
            running = false;
            await probe;
          }
        });
      }, zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, l) {
        printed.add(l);
        if (!createDone && l.startsWith('[SCN] ')) {
          try {
            if ((jsonDecode(l.substring(6)) as Map<String, Object?>)['step'] ==
                'create') {
              createDone = true;
            }
          } on FormatException {
            // Not JSON: leave the gate open.
          }
        }
      }));
      final objs = printed
          .where((l) => l.startsWith('[SCN] '))
          .map((l) => jsonDecode(l.substring(6)) as Map<String, Object?>)
          .toList();
      final done = objs.where((o) => o['done'] == true).toList();
      expect(done.length, 1);
      expect(done.single['fail'], 0, reason: 'every step must pass');
      final create = objs.firstWhere((o) => o['step'] == 'create');
      expect(create['ok'], true);
      final open = objs.firstWhere((o) => o['step'] == 'open');
      expect(open['ok'], true);
      expect(open['residency'], true);
      // The open step reports the window only, well below the 60 pages: the
      // whole store loads into memory at open, then the awaited tick evicts
      // down to the warm window (maxResident 24), so 24 is the design value.
      expect(open['pages_resident'] as int, lessThan(40));
      // During create the peak stays under the notebook size: the tick ran
      // and evicted the saved pages (the unsaved backlog is capped by the
      // save cadence, not by the page count).
      expect(peak, lessThan(60));
      // The scenario ends state-less: closed and deleted.
      expect(d.c.read(canvasProvider), isNull);
    } finally {
      CanvasNotifier.pageResidency = false;
    }
  });

  test('an unknown scenario fails loudly but still finishes', () async {
    final printed = <String>[];
    await runZoned(() => runScenario('no_such', d.c),
        zoneSpecification:
            ZoneSpecification(print: (self, parent, zone, l) => printed.add(l)));
    final lines = printed.where((l) => l.startsWith('[SCN] ')).toList();
    expect(lines.length, 2);
    final objs =
        lines.map((l) => jsonDecode(l.substring(6)) as Map<String, Object?>).toList();
    expect(objs[0]['step'], 'lookup');
    expect(objs[0]['ok'], false);
    expect('${objs[0]['error']}', contains('unknown scenario'));
    expect(objs[1]['done'], true);
    expect(objs[1]['fail'], 1);
  });
}