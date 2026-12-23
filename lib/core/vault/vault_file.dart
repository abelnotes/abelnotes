import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/core/vault/local_vault.dart';

/// From this size the work leaves the calling isolate: under it, sealing
/// costs less than the hop.
const _hop = 4 * 1024 * 1024;

/// How the app reads and writes what it keeps for itself. Files the user
/// picks or exports never go through here.
extension VaultFile on File {
  Future<Uint8List> openBytes() async {
    final b = await readAsBytes();
    if (b.length < _hop || !LocalVault.isSealed(b)) return LocalVault.open(b);
    return compute(LocalVault.open, b);
  }

  Uint8List openBytesSync() => LocalVault.open(readAsBytesSync());

  Future<String> openString() async => utf8.decode(await openBytes());

  Future<File> sealBytes(List<int> data, {bool flush = false}) async =>
      writeAsBytes(
          LocalVault.sealing && data.length >= _hop
              ? await compute(LocalVault.sealAlways, data)
              : LocalVault.seal(data),
          flush: flush);

  Future<File> sealString(String text, {bool flush = false}) =>
      sealBytes(utf8.encode(text), flush: flush);
}
