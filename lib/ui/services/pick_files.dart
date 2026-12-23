import 'package:file_picker/file_picker.dart';

import 'package:abelnotes/core/services/temp_copies.dart';

/// Lets the user pick files and returns them read into memory: the copy the
/// picker makes on a phone is deleted right away.
Future<List<PlatformFile>> pickFilesInMemory({
  FileType type = FileType.custom,
  List<String>? allowedExtensions,
  bool allowMultiple = false,
}) async {
  final picked = await FilePicker.platform.pickFiles(
    type: type,
    allowedExtensions: allowedExtensions,
    allowMultiple: allowMultiple,
    withData: true,
  );
  final files = picked?.files ?? const <PlatformFile>[];
  await TempCopies.drop([for (final f in files) f.path]);
  return files;
}
