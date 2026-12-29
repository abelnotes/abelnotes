// A notebook shown read-only: a file opened from outside, or the notebook
// another window has open. Every page can be reached, however long it is.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' show Offset;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/features/reference/reference_pane.dart' show showMirror;
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart' show SyncTestPaths;

const _pages = 100;
const _id = 'long';

String _file(int i) => 'page_${(i + 1).toString().padLeft(3, '0')}.json';

PageData _page(int i, {String text = 'as first written'}) => PageData(
      pageId: 'p$i',
      pageNumber: i + 1,
      width: 600,
      height: 800,
      layers: RenderingLayers(
        background: const BackgroundLayer(),
        content: [
          ContentElement.text(
              id: 't$i',
              zIndex: 0,
              data: TextData(
                  x: 0, y: 0, width: 100, height: 20, content: '$i: $text', fontSize: 12)),
        ],
      ),
    );

String _text(PageData? p) =>
    [for (final e in p?.layers.content ?? const <ContentElement>[]) if (e is TextElement) e.data.content].join('|');

NotebookMetadata _meta(String id) => NotebookMetadata(
    id: id, title: 'Long', createdAt: DateTime.utc(2026), modifiedAt: DateTime.utc(2026));

DocumentStructure _doc(String id) => DocumentStructure(notebookId: id, pages: [
      for (var i = 0; i < _pages; i++)
        PageEntry(pageId: 'p$i', pageNumber: i + 1, fileName: _file(i)),
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late FileService files;
  late ProviderContainer reader;
  late FakeRemoteStore server;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('abel_read_only');
    PathProviderPlatform.instance = SyncTestPaths(tmp.path);
    files = FileService();
    await files.init();
    CanvasNotifier.pageResidency = true;
    reader = ProviderContainer(overrides: [
      fileServiceProvider.overrideWithValue(files),
      remoteStoreProvider.overrideWithValue(server = FakeRemoteStore()),
    ]);
  });

  tearDown(() async {
    reader.dispose();
    CanvasNotifier.pageResidency = false;
    await files.database.close();
    await tmp.delete(recursive: true);
  });

  CanvasNotifier canvas() => reader.read(canvasProvider.notifier);

  /// Moves to page [i] and reads it as the editor does.
  Future<String> show(int i) async {
    canvas().goToPage(i);
    await pumpEventQueue();
    final s = canvas().state!;
    return _text(await canvas().ensurePage(s.document.pages[i].fileName));
  }

  test('a file preview reaches every page', () async {
    await canvas().openNotebook(
      metadata: _meta('preview-1'),
      document: _doc('preview-1'),
      pages: {for (var i = 0; i < _pages; i++) _file(i): _page(i)},
      remotePath: '',
      preview: true,
    );
    for (final i in [81, 0, 99, 40]) {
      expect(await show(i), '$i: as first written');
    }
  });

  group('the notebook another window writes', () {
    Uint8List json(Object o) => utf8.encode(jsonEncode(o));

    /// What the other window's save puts on disk.
    Future<void> write(Map<int, PageData> pages,
            {DocumentStructure? doc,
            Map<String, Uint8List> assets = const {},
            List<String> deleted = const []}) =>
        files.saveNotebookIncremental(_id,
            metadataJson: json(_meta(_id).toJson()),
            documentJson: json((doc ?? _doc(_id)).toJson()),
            changedPages: {
              for (final e in pages.entries) _file(e.key): json(e.value.toJson()),
            },
            changedAssets: assets,
            deletedPages: deleted);

    Future<void> mirror({int page = 81}) => showMirror(canvas(), files,
        reader.read(syncServiceProvider), _id,
        as: 'mirror-1', page: page);

    setUp(() => write({for (var i = 0; i < _pages; i++) i: _page(i)}));

    test('opens where that window is and reaches every page', () async {
      await mirror();
      expect(canvas().isPreview, isTrue);
      expect(canvas().state!.metadata.id, 'mirror-1');
      expect(canvas().state!.currentPageIndex, 81);
      expect(_text(canvas().state!.currentPage), '81: as first written');
      expect(canvas().state!.pages.length, lessThan(25), reason: 'not all in memory');
      for (final i in [0, 99, 40, 81]) {
        expect(await show(i), '$i: as first written');
      }
    });

    test('follows what is written, near and far, without moving the view',
        () async {
      await mirror();
      canvas().setZoomAndPan(2.5, const Offset(-30, -40));
      final untouched = await canvas().ensurePage(_file(80));
      expect(untouched, isNotNull);
      await write({81: _page(81, text: 'new'), 5: _page(5, text: 'new')});
      expect(await canvas().refreshMirror(), isTrue);
      final s = canvas().state!;
      expect(_text(s.currentPage), '81: new');
      expect(identical(s.pages[_file(80)], untouched), isTrue,
          reason: 'only what changed is read again');
      expect((s.zoom, s.panOffset, s.currentPageIndex), (2.5, const Offset(-30, -40), 81));
      expect(await show(5), '5: new');
      expect(await show(81), '81: new');
      // Written while out of memory here.
      await write({5: _page(5, text: 'newer')});
      await canvas().refreshMirror();
      expect(await show(5), '5: newer');
    });

    test('stays on its page when others come and go', () async {
      await mirror();
      final doc = _doc(_id);
      await write({
        100: _page(100)
      }, deleted: [
        _file(3)
      ], doc: doc.copyWith(pages: [
        ...doc.pages.where((p) => p.fileName != _file(3)),
        PageEntry(pageId: 'p100', pageNumber: 101, fileName: _file(100)),
      ]));
      await canvas().refreshMirror();
      expect(canvas().state!.currentPageIndex, 80);
      expect(_text(canvas().state!.currentPage), '81: as first written');
      expect(canvas().hasPage(_file(3)), isFalse);
      expect(await show(99), '100: as first written');
      // Its own page goes: the next one takes its place.
      canvas().goToPage(80);
      await pumpEventQueue();
      final now = canvas().state!.document;
      await write({}, deleted: [_file(81)], doc: DocumentStructure(
          notebookId: _id,
          pages: now.pages.where((p) => p.fileName != _file(81)).toList()));
      await canvas().refreshMirror();
      expect(await show(80), '82: as first written');
    });

    test('changes chapter with its page', () async {
      DocumentStructure split(String? of81) => DocumentStructure(notebookId: _id, pages: [
            for (final (i, p) in _doc(_id).pages.indexed)
              p.copyWith(chapterId: i == 81 ? of81 : (i < 50 ? 'one' : 'two')),
          ]);
      final meta = _meta(_id).copyWith(chapters: const [
        Chapter(id: 'one', title: 'One'),
        Chapter(id: 'two', title: 'Two'),
      ]);
      Future<void> put(String? of81) => files.saveNotebookIncremental(_id,
          metadataJson: json(meta.toJson()), documentJson: json(split(of81).toJson()));
      await put('two');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_chapter_$_id', 'two');
      await prefs.setInt('last_page_$_id', 81);
      await showMirror(canvas(), files, reader.read(syncServiceProvider), _id,
          as: 'mirror-1', page: 81, chapter: 'two');
      expect(canvas().state!.activeChapterId, 'two');
      expect(canvas().state!.previousPageIndex, isNull, reason: 'opened there');
      for (final now in ['one', null]) {
        await put(now);
        await canvas().refreshMirror();
        expect(canvas().state!.activeChapterId, now);
        expect(canvas().state!.currentPageIndex, 81);
      }
    });

    test('its pictures come from that notebook too', () async {
      final png = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
      await write({20: _page(20).copyWith(assetReferences: ['pic'])}, assets: {'pic': png});
      await mirror();
      expect(canvas().state!.assetBytes, isEmpty);
      await show(20);
      expect(canvas().state!.assetBytes['pic'], png);
      // The same picture cropped keeps its name.
      final cropped = Uint8List.fromList([...png, 0]);
      await write({20: _page(20, text: 'cropped').copyWith(assetReferences: ['pic'])},
          assets: {'pic': cropped});
      await canvas().refreshMirror();
      expect(canvas().state!.assetBytes['pic'], cropped);
    });

    test('saves that come close together all land', () async {
      await mirror();
      final refreshes = <Future<bool>>[];
      for (var i = 0; i < 6; i++) {
        await write({81: _page(81, text: 'v$i')});
        refreshes.add(canvas().refreshMirror());
      }
      await Future.wait(refreshes);
      expect(_text(canvas().state!.currentPage), '81: v5');
    });

    test('the server is never asked about its id', () async {
      await File('${files.notebooksDir}/$_id/pages/${_file(81)}').delete();
      await mirror();
      server.calls.clear();
      final asked = await canvas().checkMissingPages();
      expect((asked.reachable, asked.noServer), (false, false));
      expect(server.calls, isEmpty);
    });

    test('nothing of it is written', () async {
      final dir = Directory(files.notebooksDir);
      await mirror();
      await show(3);
      await canvas().save();
      await canvas().closeNotebook();
      expect(dir.listSync().map((e) => e.path.split('/').last), [_id]);
      expect(canvas().storeId, isNull);
    });
  });
}
