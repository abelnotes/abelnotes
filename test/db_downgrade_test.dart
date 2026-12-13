// An older build reopening the database sets its version back without
// dropping columns; the next newer start must upgrade again without failing.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/file_service.dart';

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

void main() {
  late Directory tmp;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('db_downgrade_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
  });

  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  for (final older in [1, 2, 3, 4, 5]) {
    test('reopens after an older build set the version to $older', () async {
      final first = FileService();
      await first.init();
      await first.upsertNotebookMeta(
        id: 'nb',
        title: 'Kept',
        remotePath: '/AbelNotes/nb.abelnote',
        etag: 'e1',
        localModifiedAt: DateTime(2026, 12, 11),
        syncStatus: 'synced',
      );
      await first.dispose();

      // What an older build leaves behind: same tables, lower version.
      final path = p.join(tmp.path, AppConfig.appDirName, AppConfig.dbName);
      final db = await openDatabase(path);
      await db.setVersion(older);
      await db.close();

      final again = FileService();
      await again.init();
      final rows = await again.getAllNotebookMeta();
      expect(rows.single['title'], 'Kept');
      await again.dispose();

      final check = await openDatabase(path);
      expect(await check.getVersion(), AppConfig.dbVersion);
      await check.close();
    });
  }
}
