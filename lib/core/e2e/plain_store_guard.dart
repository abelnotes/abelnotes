import 'dart:typed_data';

import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/services/webdav_batch.dart';

/// The backend while encryption is off. Before anything is written it makes
/// sure encryption is still off ([requireOff]): a device that has not heard
/// of it yet must not put readable files beside an encrypted library.
class PlainStoreGuard implements RemoteStore, BatchingStore, ReachableStore, VersionedFolders {
  PlainStoreGuard(this.inner, this.requireOff);

  final RemoteStore inner;
  final Future<void> Function() requireOff;

  @override
  Future<String?> uploadFile(String remotePath, Uint8List data,
      {int? timeoutSeconds,
      bool criticalVerify = false,
      bool skipVerify = false}) async {
    await requireOff();
    return inner.uploadFile(remotePath, data,
        timeoutSeconds: timeoutSeconds,
        criticalVerify: criticalVerify,
        skipVerify: skipVerify);
  }

  @override
  Future<String?> uploadFileConditional(String remotePath, Uint8List data,
      {String? ifMatchVersion,
      bool ifAbsent = false,
      int? timeoutSeconds,
      bool skipVerify = false}) async {
    await requireOff();
    return inner.uploadFileConditional(remotePath, data,
        ifMatchVersion: ifMatchVersion,
        ifAbsent: ifAbsent,
        timeoutSeconds: timeoutSeconds,
        skipVerify: skipVerify);
  }

  @override
  Future<String?> uploadFileAtomic(String remotePath, Uint8List data,
      {String? ifMatchVersion,
      bool ifAbsent = false,
      int? timeoutSeconds}) async {
    await requireOff();
    return inner.uploadFileAtomic(remotePath, data,
        ifMatchVersion: ifMatchVersion,
        ifAbsent: ifAbsent,
        timeoutSeconds: timeoutSeconds);
  }

  @override
  Future<void> createDirectory(String remotePath) async {
    await requireOff();
    return inner.createDirectory(remotePath);
  }

  @override
  Future<void> rename(String fromPath, String toPath) async {
    await requireOff();
    return inner.rename(fromPath, toPath);
  }

  @override
  String get basePath => inner.basePath;
  @override
  bool get nullVersionMeansAbsent => inner.nullVersionMeansAbsent;
  @override
  Future<void> ensureBaseDirectory() => inner.ensureBaseDirectory();
  @override
  Future<List<RemoteItem>> listDirectory(String remotePath) =>
      inner.listDirectory(remotePath);
  @override
  Future<Uint8List> downloadFile(String remotePath,
          {int? timeoutSeconds, bool criticalVerify = false}) =>
      inner.downloadFile(remotePath,
          timeoutSeconds: timeoutSeconds, criticalVerify: criticalVerify);
  @override
  void forgetCached(String remotePath) => inner.forgetCached(remotePath);
  @override
  Future<void> delete(String remotePath) => inner.delete(remotePath);
  @override
  Future<({String? version, DateTime? lastModified})?> getFileInfo(
          String remotePath) =>
      inner.getFileInfo(remotePath);
  @override
  Future<String?> getVersion(String remotePath) => inner.getVersion(remotePath);
  @override
  Future<String?> folderVersion(String remotePath) =>
      folderVersionOf(inner, remotePath);
  @override
  Future<String?> getVersionFast(String remotePath) =>
      inner.getVersionFast(remotePath);
  @override
  Future<int?> getContentLength(String remotePath) =>
      inner.getContentLength(remotePath);
  @override
  Future<String?> baselineIdentity() => inner.baselineIdentity();

  @override
  Future<int> parallelCalls() => parallelCallsFor(inner, 1 << 30);
  @override
  DateTime? get lastAnswer => switch (inner) {
        final ReachableStore s => s.lastAnswer,
        _ => null,
      };
  @override
  Future<bool> reachable() async => switch (inner) {
        final ReachableStore s => await s.reachable(),
        _ => true,
      };
}
