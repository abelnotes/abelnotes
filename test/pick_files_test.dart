import 'package:abelnotes/ui/services/pick_files.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Picker extends FilePicker {
  FileType? type;
  List<String>? extensions;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    this.type = type;
    extensions = allowedExtensions;
    return null;
  }
}

void main() {
  late _Picker picker;
  setUp(() => FilePicker.platform = picker = _Picker());
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<void> pick(TargetPlatform on, List<String> extensions) async {
    debugDefaultTargetPlatformOverride = on;
    await pickFilesInMemory(allowedExtensions: extensions);
  }

  for (final on in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final own in [
      ['abelnote', 'zip'],
      ['sdocx'],
      ['squidnote', 'zip', 'manifest'],
    ]) {
      test('$on offers every file for $own', () async {
        await pick(on, own);
        expect(picker.type, FileType.any);
        expect(picker.extensions, isNull);
      });
    }

    test('$on keeps the filter for types it knows', () async {
      await pick(on, ['png', 'pdf']);
      expect(picker.type, FileType.custom);
      expect(picker.extensions, ['png', 'pdf']);
    });
  }

  test('a computer filters by extension', () async {
    await pick(TargetPlatform.linux, ['abelnote', 'zip']);
    expect(picker.type, FileType.custom);
    expect(picker.extensions, ['abelnote', 'zip']);
  });
}
