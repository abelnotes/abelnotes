import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/import_service.dart';
import 'package:abelnotes/features/import/data/squid/squid_batch.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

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

const _noteId = '00000000-0000-4000-8000-000000000001';

Uint8List _zipOf(Map<String, List<int>> files) {
  final out = Archive();
  files.forEach(
      (name, data) => out.addFile(ArchiveFile(name, data.length, data)));
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}

/// [zip] with the bytes of "Mini" in note.db blanked (same length, so the
/// b-tree stays valid): a note without a name.
Uint8List _untitled(Uint8List zip) {
  final files = <String, List<int>>{
    for (final f in ZipDecoder().decodeBytes(zip).files)
      if (f.isFile) f.name: f.content as List<int>,
  };
  final db = Uint8List.fromList(files['note.db']!);
  final name = utf8.encode('Mini');
  var at = 0;
  while (!List.generate(name.length, (j) => db[at + j] == name[j])
      .every((same) => same)) {
    at++;
  }
  files['note.db'] = db..fillRange(at, at + name.length, 0x20);
  return _zipOf(files);
}

Uint8List _manifest() => _zipOf({
      'manifest.json': utf8.encode(jsonEncode({
        'folders': [
          {'id': 'f1', 'name': 'Courses', 'parentId': null},
          {'id': 'f2', 'name': 'Maths', 'parentId': 'f1'},
        ],
        'notes': [
          {'id': _noteId, 'name': 'Mini', 'parentId': 'f2'},
        ],
        'version': 1,
      })),
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mini =
      File('test/import/fixtures/squid/mini.squidnote').readAsBytesSync();
  late Directory tmp;
  late FileService fs;

  NotebookMetadata metadata(ImportReport r) =>
      NotebookMetadata.fromJson(jsonDecode(File(
              p.join(fs.notebookStoreDir(r.notebookId), AppConfig.metadataFile))
          .readAsStringSync()) as Map<String, dynamic>);

  String dedupe(String t) => '$t (2)';

  test('the file stem drops .zip and .squidnote but keeps a copy number', () {
    expect(squidFileStem('x.squidnote(3).zip'), 'x(3)');
    expect(squidFileStem('Maths.SquidNote.zip'), 'Maths');
    expect(squidFileStem('Maths.squidnote'), 'Maths');
    expect(squidFileStem('notes'), 'notes');
  });

  // PDFium is a native library the test runner doesn't ship: point
  // ABELNOTES_PDFIUM at a built bundle's lib/libpdfium.so to run these.
  final pdfium = Platform.environment['ABELNOTES_PDFIUM'];
  group('importSquidFiles', () {
    setUpAll(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      Pdfrx.cacheDirectoryPath =
          Directory.systemTemp.createTempSync('pdfrx').path;
      Pdfrx.pdfiumModulePath = pdfium;
      await pdfrxFlutterInitialize();
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('squid_flow_test');
      PathProviderPlatform.instance = _FakePathProvider(tmp.path);
      fs = FileService();
      await fs.init();
    });

    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    test('notes become notebooks, a bad file only fails itself', () async {
      final progress = <ImportProgress>[];
      final results = await importSquidFiles(
        [
          (name: 'Mini.squidnote', bytes: mini),
          (name: 'notes.manifest', bytes: _manifest()),
          (name: 'broken.squidnote', bytes: Uint8List.fromList([1, 2, 3])),
          (name: 'x.squidnote(3).zip', bytes: _untitled(mini)),
        ],
        service: ImportService(fs),
        existingTitles: {'mini'},
        dedupe: dedupe,
        onProgress: progress.add,
      );
      expect(results.map((r) => (r.name, r.report?.notebookTitle, r.error)), [
        ('Mini.squidnote', 'Mini (2)', null),
        ('broken.squidnote', null, ImportErrorCode.zipUnreadable),
        ('x.squidnote(3).zip', 'x(3)', null),
      ]);
      for (final r in [results[0], results[2]]) {
        expect(r.report!.pageCount, 3);
        expect(metadata(r.report!).tags, ['Courses', 'Maths']);
      }
      expect(
          progress
              .where((e) => e.total == 4 && e.phase == ImportPhase.parsing)
              .map((e) => (e.current, e.detail)),
          containsAllInOrder([
            (0, 'Mini.squidnote'),
            (2, 'broken.squidnote'),
            (3, 'x.squidnote(3).zip'),
          ]));
    });

    test('a title taken earlier in the batch is deduplicated', () async {
      final results = await importSquidFiles(
        [
          (name: 'a.squidnote', bytes: mini),
          (name: 'b.squidnote', bytes: mini),
        ],
        service: ImportService(fs),
        existingTitles: const {},
        dedupe: dedupe,
      );
      expect(results.map((r) => r.report!.notebookTitle), ['Mini', 'Mini (2)']);
      expect(metadata(results[0].report!).tags, isEmpty);
    });

    test('cancelling stops between files', () async {
      var done = 0;
      final results = await importSquidFiles(
        [
          (name: 'a.squidnote', bytes: mini),
          (name: 'b.squidnote', bytes: mini),
        ],
        service: ImportService(fs),
        existingTitles: const {},
        dedupe: dedupe,
        onProgress: (e) {
          if (e.phase == ImportPhase.done) done++;
        },
        isCancelled: () => done > 0,
      );
      expect(results.map((r) => r.name), ['a.squidnote']);
      expect(results.single.report, isNotNull);
    });
  }, skip: pdfium == null ? 'set ABELNOTES_PDFIUM to run' : null);
}
