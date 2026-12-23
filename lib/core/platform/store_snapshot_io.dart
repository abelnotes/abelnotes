import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/named_folder.dart';
import 'package:abelnotes/core/vault/sealed_sink.dart';

/// Writes every file under [args] `[storeDir, destPath]` into a ZIP at
/// destPath, with paths relative to the store. Assets are stored, the JSON
/// deflated. Top-level so it can run in a background isolate. While files
/// are kept sealed the ZIP is sealed whole, as it is written.
Future<void> zipStoreToFile(List<String> args) async {
  final storeDir = args[0];
  final dest = args[1];
  final sealed = LocalVault.sealing ? SealedSink(dest) : null;
  final plain = sealed == null ? OutputFileStream(dest) : null;
  final encoder = ZipEncoder()..startEncode(sealed ?? plain);
  try {
    final entries = Directory(storeDir).listSync(recursive: true);
    for (final e in entries) {
      if (e is! File || e.path.endsWith('.tmp')) continue;
      final rel = p
          .split(NamedFolder.converted(
              p.relative(e.path, from: storeDir), false))
          .join('/');
      if (rel == AppConfig.syncBaselineFile) continue; // device-local
      final stat = e.statSync();
      final Uint8List bytes;
      try {
        bytes = e.openBytesSync();
      } on LocalVaultDamagedException {
        continue; // nothing left in it to back up
      }
      encoder.addFile(ArchiveFile(rel, bytes.length, bytes)
        ..compress = rel.endsWith('.json')
        ..lastModTime = stat.modified.millisecondsSinceEpoch ~/ 1000
        ..mode = stat.mode);
    }
    encoder.endEncode();
    sealed?.close();
  } finally {
    sealed?.abandon();
    await plain?.close();
  }
}
