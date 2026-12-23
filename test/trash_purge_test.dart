// Emptying the trash forgets the star and the folder of what is gone for good,
// and of nothing else.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';

import 'support/fake_remote_store.dart';
import 'support/sync_devices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('purging forgets only notebooks that cannot come back', () async {
    final d = SyncDevice('a', DeviceStore(FakeRemoteStore()));
    syncDevices
      ..clear()
      ..add(d);
    await d.init();
    await d.run(() async {
      final settings = d.c.read(appSettingsProvider.notifier);
      await settings.ready;
      settings.createFolder('Uni');
      final folder = d.c.read(appSettingsProvider).folderDoc.folders.keys.single;
      final ids = <String>[];
      for (final title in ['Gone', 'Listed', 'Here']) {
        await d.library.createNotebook(title: title);
      }
      final list = d.c.read(notebookListProvider).valueOrNull ?? [];
      for (final title in ['Gone', 'Listed', 'Here']) {
        ids.add(list.singleWhere((e) => e.metadata.title == title).metadata.id);
        settings.toggleFavorite(ids.last);
        settings.setNotebookFolder(ids.last, folder);
      }
      final [gone, listed, here] = ids;
      await d.library
          .deleteNotebook(list.singleWhere((e) => e.metadata.id == gone));
      // In the trash and still in the library: restored on another device.
      await d.fs.moveNotebookToTrash(listed);
      expect((await d.fs.listTrash()).map((t) => t.originalId),
          unorderedEquals([gone, listed]));

      await d.library.emptyTrash();
      final s = d.c.read(appSettingsProvider);
      expect(s.favoriteNotebookIds, {listed, here});
      expect(s.folderDoc.assignments[gone]?.folderId, isNull);
      expect(s.folderDoc.assignments[listed]?.folderId, folder);
      expect(s.folderDoc.assignments[here]?.folderId, folder);
    });
    await d.dispose();
  });
}
