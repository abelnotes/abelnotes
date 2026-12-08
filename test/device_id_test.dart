// The device tag in chunk names is one per install, kept across restarts,
// and a chunk name that already exists is never overwritten.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/sync/device_id.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/core/sync/stroke_ops_remote.dart';

import 'support/fake_remote_store.dart';

void main() {
  setUp(DeviceId.resetForTest);
  tearDown(DeviceId.resetForTest);

  test('the tag is stored once and read back after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await DeviceId.load();
    expect(first, matches(RegExp(r'^[0-9a-z]{8}$')));
    DeviceId.resetForTest(); // restart
    expect(await DeviceId.load(), first);
    expect(SyncService(FakeRemoteStore()).strokeOps.device, first);
  });

  test('a damaged stored tag is replaced', () async {
    SharedPreferences.setMockInitialValues({DeviceId.prefKey: 'Bad~tag'});
    final tag = await DeviceId.load();
    expect(tag, isNot('Bad~tag'));
    expect(tag, matches(RegExp(r'^[0-9a-z]{8}$')));
  });

  test('without a loaded tag every service draws its own (old behaviour)',
      () {
    expect(SyncService(FakeRemoteStore()).strokeOps.device,
        isNot(SyncService(FakeRemoteStore()).strokeOps.device));
  });

  test('old chunk names with another tag still parse', () {
    final p = parseChunkFileName('page_003~k3f9a2x1~lz8q0c.abop')!;
    expect(p.id.device, 'k3f9a2x1');
  });

  test('a chunk name already on the server takes the next clock', () async {
    final store = FakeRemoteStore();
    final ops = StrokeOpsRemote(store, device: 'aaaaaaaa');
    final clock = DateTime.now().millisecondsSinceEpoch + 60000;
    // Occupy the next few names this writer would pick.
    for (var c = clock + 1; c < clock + 3; c++) {
      store.files['/d/${StrokeOps.folder}'
          '${chunkFileName('p.json', ChunkId('aaaaaaaa', c))}'] = Uint8List(1);
    }
    // Force the clock so the next pick is clock + 1.
    while (ops.nextClock() < clock) {}
    final id = await ops.write('/d/', 'p.json',
        const OpChunk(pageId: 'p', ops: []));
    expect(id.clock, clock + 3);
  });
}
