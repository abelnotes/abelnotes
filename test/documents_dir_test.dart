import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:abelnotes/core/platform/app_dirs.dart';

import 'support/sync_devices.dart' show SyncTestPaths;

/// Linux without `xdg-user-dirs`: the plugin has no documents folder to name.
class _NoDocuments extends SyncTestPaths {
  _NoDocuments(super.root);
  @override
  Future<String?> getApplicationDocumentsPath() async => null;
}

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('abel_documents'));
  tearDown(() => tmp.delete(recursive: true));

  test('the folder the system names', () async {
    PathProviderPlatform.instance = SyncTestPaths(tmp.path);
    expect((await getApplicationDocumentsDirectory()).path, startsWith(tmp.path));
  });

  test('~/Documents where it names none', () async {
    PathProviderPlatform.instance = _NoDocuments(tmp.path);
    // Never the real home of whoever runs the tests.
    final stand = Directory('${tmp.path}/Documents');
    final asked = <String>[];
    final got = await IOOverrides.runZoned(getApplicationDocumentsDirectory,
        createDirectory: (path) {
      asked.add(path);
      return stand;
    });
    expect(asked.first, '${Platform.environment['HOME']}/Documents');
    expect(got.path, stand.path);
    expect(stand.existsSync(), isTrue);
  }, skip: !Platform.isLinux);
}
