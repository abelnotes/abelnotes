// Two devices answer "keep" to the same deleted page: the second must merge
// with what the first put back, never write over it.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

/// Another device's page lands right before this one's own write of it.
class _Racing extends FakeRemoteStore {
  void Function(String path)? beforeWrite;

  @override
  Future<String?> uploadFileAtomic(String path, Uint8List data,
      {String? ifMatchVersion, bool ifAbsent = false, int? timeoutSeconds}) {
    beforeWrite?.call(path);
    return super.uploadFileAtomic(path, data,
        ifMatchVersion: ifMatchVersion, ifAbsent: ifAbsent, timeoutSeconds: timeoutSeconds);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('a page kept on two devices has the ink of both', () async {
    final server = _Racing();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    final a = SyncDevice('a', DeviceStore(server)), b = SyncDevice('b', DeviceStore(server));
    syncDevices.addAll([a, b]);
    await a.init();
    await b.init();
    addTearDown(() async {
      await a.dispose();
      await b.dispose();
      syncDevices.clear();
    });

    late final String page;
    late final PageData base;
    final e = await a.run(() async {
      final e = await a.library.createNotebook(title: 'Kept');
      await a.waitFor(() =>
          server.files.keys.any((k) => k.endsWith(AppConfig.storageExtension)));
      await a.open(e);
      a.canvas.addPage();
      a.drawAll('base');
      expect(await a.settle(), isTrue);
      page = '${server.basePath}${AppConfig.deltaSyncDir}${e.metadata.id}/pages/$kPageFile';
      base = a.state!.pages[kPageFile]!;
      return e;
    });
    await b.run(() async {
      await b.open(e);
      expect(await b.settle(), isTrue);
    });
    // Offline ink on b, while a deletes the page.
    b.store.offline = true;
    await b.run(() async => b.draw('ink-b'));
    await a.run(() async {
      a.canvas.deletePages([a.state!.document.pages.indexWhere((p) => p.fileName == kPageFile)]);
      expect(await a.settle(), isTrue);
      expect(server.files, isNot(contains(page)));
    });
    b.store.offline = false;
    await b.run(() async {
      expect(await b.waitFor(() => b.state!.pendingConflicts.isNotEmpty), isTrue);
      var landed = false;
      server.beforeWrite = (path) {
        if (path != page || landed) return;
        landed = true;
        server.files[page] = encodePageBytes(base.copyWith(
            layers: base.layers.copyWith(
                content: [...base.layers.content, syncLine('ink-a', 400)])));
        server.bumpVersion(page);
      };
      b.canvas.resolveConflicts({kPageFile: true});
      expect(await b.waitFor(() => landed), isTrue);
      expect(await b.settle(), isTrue);
      expect(b.state!.pendingConflicts, isEmpty);
      expect(idsOf(b.state!.pages[kPageFile]), ['base-$kPageFile', 'ink-a', 'ink-b']);
    });
    expect(idsOf(decodePageBytes(server.files[page]!)),
        ['base-$kPageFile', 'ink-a', 'ink-b']);
  });

  test('a page damaged on the server is replaced by the good copy here', () async {
    final server = _Racing();
    await server.ensureBaseDirectory();
    syncDevices.clear();
    final a = SyncDevice('a', DeviceStore(server));
    syncDevices.add(a);
    await a.init();
    addTearDown(() async {
      await a.dispose();
      syncDevices.clear();
    });
    await a.run(() async {
      final e = await a.library.createNotebook(title: 'Damaged');
      await a.waitFor(() =>
          server.files.keys.any((k) => k.endsWith(AppConfig.storageExtension)));
      await a.open(e);
      a.drawAll('base');
      expect(await a.settle(), isTrue);
      final dir = '${server.basePath}${AppConfig.deltaSyncDir}${e.metadata.id}/';
      final page = server.files.keys.singleWhere((k) => k.startsWith('${dir}pages/'));
      server.files[page] = Uint8List.sublistView(server.files[page]!, 0, 40);
      server.bumpVersion(page);
      final meta = '$dir${AppConfig.metadataFile}';
      await server.uploadFile(meta, server.files[meta]!);
      final healed = await a.waitFor(() {
        if (a.state!.isDirty && !a.canvas.remoteSaveInFlight.value) a.canvas.save();
        return server.files[page]!.length > 40;
      });
      expect(healed, isTrue);
      expect(await a.settle(), isTrue);
      expect(idsOf(decodePageBytes(server.files[page]!)), ['base-$kPageFile']);
    });
  });
}
