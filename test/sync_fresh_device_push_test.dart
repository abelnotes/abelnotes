// A device that never synced a notebook the server already holds (no page
// versions, no meta ETag) used to upload its pages without a precondition and
// let the first pull overwrite its local pages: either way one side's strokes
// were lost. Its first push is now create-only and its first pull merges.

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
  @override
  Future<String?> getTemporaryPath() async => dir;
}

/// Holds the baseline identity (first step of the baseline load) until told.
class _SlowBaselineStore extends FakeRemoteStore {
  _SlowBaselineStore() : super(identity: 'nc');
  Completer<void>? gate;
  @override
  Future<String?> baselineIdentity() async {
    await gate?.future;
    return super.baselineIdentity();
  }
}

ContentElement _line(String id, double y) => ContentElement.stroke(
      id: id,
      zIndex: 0,
      data: StrokeData(
          points: [StrokePoint(x: 10, y: y), StrokePoint(x: 100, y: y)]),
    );

PageData _page(List<ContentElement> c) => PageData(
    pageId: 'p1',
    pageNumber: 1,
    width: 595,
    height: 842,
    layers: RenderingLayers(content: c));

const _id = '7a11b0c4-fresh-device-push';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('fresh_device_push');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
  });

  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  final now = DateTime(2026);
  final meta =
      NotebookMetadata(id: _id, title: 't', createdAt: now, modifiedAt: now);
  const doc = DocumentStructure(notebookId: _id, pages: [
    PageEntry(pageId: 'p1', pageNumber: 1, fileName: 'p1.json'),
  ]);

  Set<String> ids(PageData p) => {for (final e in p.layers.content) e.id};

  test('a fresh device keeps both its pages and the server\'s', () async {
    final store = _SlowBaselineStore();
    // Another device created the notebook on the server.
    final theirs = _page([_line('theirs', 300)]);
    await SyncService(store).syncDelta(
        notebookId: _id, metadata: meta, document: doc,
        dirtyPages: {'p1.json': theirs});

    // This device holds its own copy of the notebook and never synced it.
    final local = _page([_line('ours0', 100)]);
    final fs = FileService();
    await fs.init();
    await fs.saveNotebookFile(
        _id,
        await SyncService.buildPackageBytes(
            metadata: meta, document: doc, pages: {'p1.json': local}));

    store.gate = Completer<void>();
    final c = ProviderContainer(overrides: [
      fileServiceProvider.overrideWithValue(fs),
      remoteStoreProvider.overrideWithValue(store),
    ]);
    final n = c.read(canvasProvider.notifier);
    await n.openNotebook(
        metadata: meta, document: doc, pages: {'p1.json': local},
        remotePath: '/AbelNotes/nb.abelnote');
    final s = n.state!;
    n.state = s.copyWith(pages: {
      'p1.json': local.copyWith(
          layers: local.layers
              .copyWith(content: [...local.layers.content, _line('ours1', 200)])),
    }, isDirty: true);
    unawaited(n.save());
    await Future<void>.delayed(const Duration(milliseconds: 300));
    store.gate!.complete();

    Future<Set<String>> server() async =>
        ids(await SyncService(store).downloadDeltaPage(_id, 'p1.json'));
    const all = {'theirs', 'ours0', 'ours1'};
    var onServer = <String>{};
    for (var i = 0; i < 300; i++) {
      onServer = await server();
      if (onServer.containsAll(all) &&
          ids(n.state!.pages['p1.json']!).containsAll(all)) {
        break;
      }
      if (n.state!.isDirty) unawaited(n.save());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(onServer, containsAll(all));
    expect(ids(n.state!.pages['p1.json']!), containsAll(all));
    await n.closeNotebook();
    c.dispose();
  });
}
