// Files an install from before 0.37.7 still calls `.ncnote` are renamed at
// startup: updating straight to this version must not hide any notebook.

import 'dart:io';

import 'package:abelnotes/core/services/file_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/sync_devices.dart' show SyncTestPaths;

void main() {
  test('notebooks, trash and snapshots take the new name', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('abel_legacy');
    PathProviderPlatform.instance = SyncTestPaths(dir.path);
    final root = '${dir.path}/AbelNotes';
    for (final f in ['notebooks/n1', 'trash/n2', 'snapshots/n1/1']) {
      final file = File('$root/$f.ncnote');
      await file.parent.create(recursive: true);
      await file.writeAsString(f);
    }
    await FileService().init();
    for (final f in ['notebooks/n1', 'trash/n2', 'snapshots/n1/1']) {
      expect(await File('$root/$f.abelnote').readAsString(), f);
      expect(File('$root/$f.ncnote').existsSync(), isFalse);
    }
    await dir.delete(recursive: true);
  });
}
