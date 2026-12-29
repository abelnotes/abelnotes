import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'package:abelnotes/core/services/temp_copies.dart';

/// Formats no phone or tablet knows a MIME type for: their pickers grey such
/// files out.
const _noMimeType = {'abelnote', 'sdocx', 'squidnote'};

/// Lets the user pick files and returns them read into memory: the copy the
/// picker makes on a phone is deleted right away. On a phone or tablet a format
/// of [_noMimeType] opens the picker on all files: the importer checks them.
Future<List<PlatformFile>> pickFilesInMemory({
  FileType type = FileType.custom,
  List<String>? allowedExtensions,
  bool allowMultiple = false,
}) async {
  final mobile = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final all = mobile && (allowedExtensions ?? const []).any(_noMimeType.contains);
  final picked = await FilePicker.platform.pickFiles(
    type: all ? FileType.any : type,
    allowedExtensions: all ? null : allowedExtensions,
    allowMultiple: allowMultiple,
    withData: true,
  );
  final files = picked?.files ?? const <PlatformFile>[];
  await TempCopies.drop([for (final f in files) f.path]);
  return files;
}
