import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/file_open_receiver.dart';

void main() {
  group('notebook file extension', () {
    test('exports, the file association, storage and remote share it', () {
      expect(AppConfig.fileExtension, '.abelnote');
      expect(AppConfig.storageExtension, '.abelnote');
    });

    test('recognised case-insensitively, the pre-rename name no more', () {
      expect(AppConfig.isNotebookPath('/tmp/Appunti.abelnote'), isTrue);
      expect(AppConfig.isNotebookPath(r'C:\Users\me\Appunti.ABELNOTE'), isTrue);
      expect(AppConfig.isNotebookPath('/tmp/Vecchio.nc' 'note'), isFalse);
    });

    test('unrelated files are rejected', () {
      expect(AppConfig.isNotebookPath('/tmp/report.pdf'), isFalse);
      expect(AppConfig.isNotebookPath('/tmp/archive.zip'), isFalse);
      expect(AppConfig.isNotebookPath('/tmp/abelnote'), isFalse);
      expect(AppConfig.isNotebookPath(''), isFalse);
    });

    test('the stem drops the extension only', () {
      expect(AppConfig.notebookStem('/AbelNotes/a_1.abelnote'), '/AbelNotes/a_1');
      expect(AppConfig.notebookStem('/AbelNotes/a_1.zip'), '/AbelNotes/a_1.zip');
    });
  });

  group('FileOpenReceiver.notebookPathFrom', () {
    test('ignores flags and files that do not exist', () {
      expect(
        FileOpenReceiver.notebookPathFrom(
            ['--observatory-port=0', '/does/not/exist.abelnote']),
        isNull,
      );
    });

    test('picks a real notebook', () async {
      final dir = await Directory.systemTemp.createTemp('abelnotes_ext_test');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/Nuovo.abelnote')..writeAsBytesSync([1]);
      expect(FileOpenReceiver.notebookPathFrom(['--flag', f.path]), f.path);
    });
  });
}
