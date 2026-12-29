// A save right after open used to push before the pull baseline had loaded:
// no known page version, so a plain PUT replaced strokes another device had
// pushed meanwhile. The push now waits for the baseline and goes up with
// If-Match; the local stroke is never dropped.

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

const _id = '7a11b0c4-push-waits-baseline';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('push_waits_baseline');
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

  Future<void> until(bool Function() ok, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 50 && !ok(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Set<String> ids(PageData p) => {for (final e in p.layers.content) e.id};

  test('a save before the baseline loads keeps the other device\'s stroke',
      () async {
    final store = _SlowBaselineStore();
    final base = _page([_line('a', 10)]);
    final first = await SyncService(store).syncDelta(
        notebookId: _id, metadata: meta, document: doc,
        dirtyPages: {'p1.json': base});

    final fs = FileService();
    await fs.init();
    await fs.saveNotebookFile(
        _id,
        await SyncService.buildPackageBytes(
            metadata: meta, document: doc, pages: {'p1.json': base}));

    // Session 1: open, let the first pull record the baseline, close.
    var c = ProviderContainer(overrides: [
      fileServiceProvider.overrideWithValue(fs),
      remoteStoreProvider.overrideWithValue(store),
    ]);
    var n = c.read(canvasProvider.notifier);
    await n.openNotebook(
        metadata: meta, document: doc, pages: {'p1.json': base},
        remotePath: '/AbelNotes/nb.abelnote');
    await until(() => store.calls.any((x) => x.startsWith('version ')));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await n.closeNotebook();
    c.dispose();

    // Another device adds a stroke while this one is closed.
    final theirs = _page([_line('a', 10), _line('theirs', 300)]);
    await SyncService(store).syncDelta(
        notebookId: _id, metadata: meta, document: doc,
        dirtyPages: {'p1.json': theirs},
        pageBaseVersions: {'p1.json': first.pageEtags['p1.json']!});

    // Session 2: draw and save before the baseline has loaded.
    store.gate = Completer<void>();
    c = ProviderContainer(overrides: [
      fileServiceProvider.overrideWithValue(fs),
      remoteStoreProvider.overrideWithValue(store),
    ]);
    n = c.read(canvasProvider.notifier);
    await n.openNotebook(
        metadata: meta, document: doc, pages: {'p1.json': base},
        remotePath: '/AbelNotes/nb.abelnote');
    final s = n.state!;
    n.state = s.copyWith(pages: {
      'p1.json': base.copyWith(
          layers: base.layers
              .copyWith(content: [...base.layers.content, _line('ours', 200)])),
    }, isDirty: true);
    unawaited(n.save());
    await Future<void>.delayed(const Duration(milliseconds: 300));
    store.gate!.complete();

    // Settles once the pull has merged and the merge went back up.
    Future<Set<String>> server() async =>
        ids(await SyncService(store).downloadDeltaPage(_id, 'p1.json'));
    var onServer = <String>{};
    for (var i = 0; i < 300; i++) {
      onServer = await server();
      if (onServer.containsAll({'theirs', 'ours'}) &&
          ids(n.state!.pages['p1.json']!).containsAll({'theirs', 'ours'})) {
        break;
      }
      // The editor autosaves on the dirty edge; no widget here, so do it.
      if (n.state!.isDirty) unawaited(n.save());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(onServer, containsAll(['a', 'theirs', 'ours']));
    expect(ids(n.state!.pages['p1.json']!), containsAll(['a', 'theirs', 'ours']));
    await n.closeNotebook();
    c.dispose();
  });
}
