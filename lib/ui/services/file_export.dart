import 'package:abelnotes/core/platform/io.dart' as io;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'browser_download_stub.dart'
    if (dart.library.js_interop) 'browser_download_web.dart' as browser;

/// Sanitise a string for use inside a filename on every platform we ship on
/// (Windows is the strict one: no `\ / : * ? " < > |` and no trailing dots or
/// spaces). Returns a non-empty placeholder when nothing survives the filter.
String sanitiseForFilename(String raw) {
  var out = raw.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_').trim();
  while (out.endsWith('.') || out.endsWith(' ')) {
    out = out.substring(0, out.length - 1).trimRight();
  }
  return out.isEmpty ? 'AbelNotes' : out;
}

/// Write [data] wherever the user wants it. iOS/macOS go through the system
/// share sheet (FilePicker.saveFile is broken there); everything else gets a
/// browser download or native save dialog. On Android that dialog writes [data]
/// itself (the returned path is not writable from Dart); desktop dialogs only
/// pick a path. False when the user cancelled.
Future<bool> saveOrShareFile(
  BuildContext context, {
  required String fileName,
  required Uint8List data,
  required String mimeType,
}) async {
  if (kIsWeb) {
    // file_picker 8.x has no web saveFile implementation. Do not pass a
    // browser's bytes through a native path or its unimplemented save dialog.
    browser.downloadFile(fileName, data, mimeType);
    return true;
  }
  if (io.Platform.isIOS || io.Platform.isMacOS) {
    // Read the anchor before any await. iPad needs a non-zero rect for the
    // share-sheet popover or SharePlus throws, and MediaQuery must not be
    // touched across an async gap. The screen centre is always in view.
    final origin = _shareOriginRect(context);
    final dir = await io.Directory.systemTemp.createTemp('abelnotes_export');
    final file = io.File('${dir.path}/$fileName');
    await file.writeAsBytes(data, flush: true);
    final shared = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: fileName,
        sharePositionOrigin: origin,
      ),
    );
    return shared.status != ShareResultStatus.dismissed;
  }

  final savePath = await FilePicker.platform.saveFile(
    dialogTitle: AppLocalizations.of(context).csSaveFileDialogTitle(fileName),
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: [fileName.split('.').last],
    bytes: data,
  );
  if (savePath != null && !io.Platform.isAndroid) {
    await io.File(savePath).writeAsBytes(data, flush: true);
  }
  return savePath != null;
}

Rect _shareOriginRect(BuildContext context) {
  final size = MediaQuery.of(context).size;
  return Rect.fromCenter(
    center: Offset(size.width / 2, size.height / 2),
    width: 40,
    height: 40,
  );
}
