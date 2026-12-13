// Offline replacement for pdfium_dart's download hook: copies libpdfium from
// hooks.user_defines.pdfium_dart.prebuilt_dir and never touches the network.
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

const _assetName = 'libpdfium';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final code = input.config.code;
    if (code.targetOS == OS.iOS) return;

    final raw = input.userDefines.path('prebuilt_dir');
    if (raw == null) {
      throw StateError(
          'pdfium_dart (FOSS): set hooks.user_defines.pdfium_dart.prebuilt_dir '
          'to a directory of locally built PDFium libraries '
          '(see tool/foss/README.md).');
    }
    final dir = Uri.directory(raw.toFilePath());
    final rel = _relativePath(code);
    final source = File.fromUri(dir.resolve(rel));
    if (!source.existsSync()) {
      throw StateError('pdfium_dart (FOSS): missing ${source.path}. '
          'Build it with tool/foss/build_pdfium.sh.');
    }

    final target = input.outputDirectory.resolve(rel.split('/').last);
    await source.copy(target.toFilePath());
    output.dependencies.add(source.uri);
    output.assets.code.add(CodeAsset(
      package: input.packageName,
      name: _assetName,
      linkMode: DynamicLoadingBundled(),
      file: target,
    ));
  });
}

/// `<abi>/libpdfium.so` on Android, `<os>-<arch>/<library>` elsewhere.
String _relativePath(CodeConfig code) {
  final arch = code.targetArchitecture;
  if (code.targetOS == OS.android) {
    final abi = switch (arch) {
      Architecture.arm64 => 'arm64-v8a',
      Architecture.arm => 'armeabi-v7a',
      Architecture.x64 => 'x86_64',
      Architecture.ia32 => 'x86',
      _ => throw UnsupportedError('PDFium: unsupported Android arch $arch'),
    };
    return '$abi/libpdfium.so';
  }
  final lib = code.targetOS.dylibFileName('pdfium');
  return '${code.targetOS.name}-${arch.name}/$lib';
}
