import 'dart:isolate';
import 'dart:typed_data';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/platform/io.dart' as io;
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/services/webdav_batch.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Status of every encryption failure: the engine treats it like a server
/// error (stop, delete nothing), never like 404.
const e2eStatus = 423;

/// Folder under the base path that holds the encrypted library. Builds
/// without encryption never look inside it, so they can't read, "repair"
/// or overwrite sealed files (lib/core/e2e/README.md, "Old builds").
const e2eTreeName = '.e2e';

/// This device has no key for an encrypted library, or the library is
/// being rewritten (sync waits for the pass to finish).
class E2eLockedException extends RemoteStoreException {
  E2eLockedException([String why = 'library is encrypted and locked'])
      : super(why, e2eStatus);
}

/// A file that should be encrypted with this library's key is not.
class E2eDecryptException extends RemoteStoreException {
  E2eDecryptException(String path, String why)
      : super('cannot decrypt $path: $why', e2eStatus);
}

/// Seals and opens whole files off the UI thread where that pays.
abstract final class E2eCipher {
  /// Above this size, desktop builds leave the UI isolate.
  static const isolateThreshold = 256 * 1024;

  /// Native code does the work on Android, iOS and macOS, WebCrypto on the
  /// web; elsewhere the pure Dart cipher would stall frames.
  static bool _offUiThread(int length) =>
      length >= isolateThreshold &&
      !kIsWeb &&
      (io.Platform.isLinux || io.Platform.isWindows);

  /// Whether the file at [path] is compressed before it is sealed: pages and
  /// the other JSON, a quarter of the size that way. Pictures, PDFs and
  /// archives already are, and the sync checks their sizes.
  static bool compresses(String path) =>
      path.endsWith('.json') && !path.contains('/${AppConfig.assetsDir}/');

  /// Whether it also goes in as the binary page form. Not from a browser,
  /// where that work would freeze the page while writing; it reads them.
  static bool packs(String path) =>
      !kIsWeb && compresses(path) && path.contains('/${AppConfig.pagesDir}/');

  static Future<Uint8List> seal(
      String path, Uint8List data, E2eLibraryKey k) {
    final key = k.key, id = k.id, compress = compresses(path);
    final page = packs(path);
    return _offUiThread(data.length)
        ? Isolate.run(() => E2eFormat.encrypt(data,
            libraryKey: key, keyId: id, compress: compress, page: page))
        : E2eFormat.encrypt(data,
            libraryKey: key, keyId: id, compress: compress, page: page);
  }

  static Future<Uint8List> open(Uint8List data, E2eLibraryKey k) {
    final key = k.key;
    return _offUiThread(data.length)
        ? Isolate.run(() => E2eFormat.decrypt(data, libraryKey: key))
        : E2eFormat.decrypt(data, libraryKey: key);
  }
}

/// [RemoteStore] that encrypts what goes up and decrypts what comes down,
/// in the `.e2e` folder of the backend. The app keeps addressing
/// `<base>/...`; this store maps it to `<base>/.e2e/...`. Design and
/// failure rules: lib/core/e2e/README.md.
class EncryptedRemoteStore
    implements RemoteStore, BatchingStore, ReachableStore {
  EncryptedRemoteStore(this.inner, this.key, {required this.state});

  final RemoteStore inner;

  /// Null: locked. Every call that touches content or listings throws.
  final E2eLibraryKey? key;

  /// Only `on` syncs: while a pass rewrites the library everything waits,
  /// so no device takes a half-copied library for deletions.
  E2eState state;

  /// Told about a plaintext file refused in the encrypted folder, so it
  /// can be sealed in place.
  void Function(String path)? onPlaintext;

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

  String get keyFilePath => '$basePath$e2eKeyFileName';
  bool _isKeyFile(String path) => path == keyFilePath;

  String get treePath => '$basePath$e2eTreeName/';

  /// App path -> backend path. The key file stays where unlocking finds it.
  String _map(String path) {
    if (_isKeyFile(path) || !path.startsWith(basePath)) return path;
    return '$treePath${path.substring(basePath.length)}';
  }

  /// Backend path or href -> app path, for listings.
  String _unmap(String path) {
    final i = path.indexOf(treePath);
    if (i < 0) return path;
    return path.replaceRange(i, i + treePath.length, basePath);
  }

  /// Throws unless this device can sync the library now; the key file is
  /// always reachable, it is what unlocking reads.
  void _ready([String? path]) {
    if (path != null && _isKeyFile(path)) return;
    if (key == null) throw E2eLockedException();
    if (state != E2eState.on) {
      throw E2eLockedException('library is being rewritten');
    }
  }

  Future<Uint8List> _seal(String path, Uint8List data) async {
    if (_isKeyFile(path)) return data;
    _ready();
    return E2eCipher.seal(path, data, key!);
  }

  Future<Uint8List> _open(String path, Uint8List data) async {
    if (_isKeyFile(path)) return data;
    _ready();
    final k = key!;
    if (!E2eFormat.looksEncrypted(data)) {
      onPlaintext?.call(_map(path));
      throw E2eDecryptException(path, 'plaintext in an encrypted library');
    }
    final id = E2eFormat.keyIdOf(data);
    if (id == null || !_same(id, k.id)) {
      throw E2eDecryptException(path, 'sealed with another key');
    }
    try {
      return await E2eCipher.open(data, k);
    } on E2eFormatException catch (e) {
      throw E2eDecryptException(path, e.message);
    }
  }

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  int? _plainSize(String path, int? length) {
    if (length == null || _isKeyFile(path)) return length;
    if (E2eCipher.compresses(path)) return null;
    return E2eFormat.plainLength(length) ?? length;
  }

  @override
  String get basePath => inner.basePath;

  @override
  Future<void> ensureBaseDirectory() async {
    await inner.ensureBaseDirectory();
    if (key != null && state == E2eState.on) {
      await inner.createDirectory(treePath);
    }
  }

  @override
  Future<List<RemoteItem>> listDirectory(String remotePath) async {
    _ready();
    final List<RemoteItem> items;
    try {
      items = await inner.listDirectory(_map(remotePath));
    } on RemoteStoreException catch (e) {
      // No `.e2e/` at all: turned off elsewhere, not an empty library to
      // recreate and sync against.
      if (e.statusCode == 404 && remotePath == basePath) {
        throw E2eLockedException('encrypted library folder is missing');
      }
      rethrow;
    }
    return [
      for (final i in items)
        RemoteItem(
          path: _unmap(i.path),
          name: i.name,
          isDirectory: i.isDirectory,
          contentLength: i.isDirectory
              ? i.contentLength
              : _plainSize('$remotePath${i.name}', i.contentLength),
          version: i.version,
          lastModified: i.lastModified,
          contentType: i.contentType,
        ),
    ];
  }

  @override
  Future<Uint8List> downloadFile(String remotePath,
      {int? timeoutSeconds, bool criticalVerify = false}) async {
    _ready(remotePath);
    final data = await inner.downloadFile(_map(remotePath),
        timeoutSeconds: timeoutSeconds, criticalVerify: criticalVerify);
    return _open(remotePath, data);
  }

  @override
  Future<String?> uploadFile(String remotePath, Uint8List data,
          {int? timeoutSeconds,
          bool criticalVerify = false,
          bool skipVerify = false}) async =>
      inner.uploadFile(_map(remotePath), await _seal(remotePath, data),
          timeoutSeconds: timeoutSeconds,
          criticalVerify: criticalVerify,
          skipVerify: skipVerify);

  @override
  Future<String?> uploadFileConditional(String remotePath, Uint8List data,
          {String? ifMatchVersion,
          bool ifAbsent = false,
          int? timeoutSeconds, bool skipVerify = false}) async =>
      inner.uploadFileConditional(
          _map(remotePath), await _seal(remotePath, data),
          ifMatchVersion: ifMatchVersion,
          ifAbsent: ifAbsent,
          timeoutSeconds: timeoutSeconds,
          skipVerify: skipVerify);

  @override
  Future<String?> uploadFileAtomic(String remotePath, Uint8List data,
          {String? ifMatchVersion,
          bool ifAbsent = false,
          int? timeoutSeconds}) async =>
      inner.uploadFileAtomic(_map(remotePath), await _seal(remotePath, data),
          ifMatchVersion: ifMatchVersion,
          ifAbsent: ifAbsent,
          timeoutSeconds: timeoutSeconds);

  @override
  Future<void> createDirectory(String remotePath) async {
    _ready();
    return inner.createDirectory(_map(remotePath));
  }

  @override
  void forgetCached(String remotePath) => inner.forgetCached(_map(remotePath));

  @override
  Future<void> delete(String remotePath) async {
    _ready();
    return inner.delete(_map(remotePath));
  }

  @override
  Future<void> rename(String fromPath, String toPath) async {
    _ready();
    return inner.rename(_map(fromPath), _map(toPath));
  }

  @override
  Future<({String? version, DateTime? lastModified})?> getFileInfo(
      String remotePath) async {
    _ready(remotePath);
    return inner.getFileInfo(_map(remotePath));
  }

  @override
  Future<String?> getVersion(String remotePath) async {
    _ready(remotePath);
    return inner.getVersion(_map(remotePath));
  }

  @override
  bool get nullVersionMeansAbsent => inner.nullVersionMeansAbsent;

  @override
  Future<String?> getVersionFast(String remotePath) async {
    _ready(remotePath);
    return inner.getVersionFast(_map(remotePath));
  }

  @override
  Future<int?> getContentLength(String remotePath) async {
    _ready(remotePath);
    return _plainSize(
        remotePath, await inner.getContentLength(_map(remotePath)));
  }

  @override
  Future<int> parallelCalls() => parallelCallsFor(inner, 1 << 30);

  @override
  Future<String?> baselineIdentity() => inner.baselineIdentity();
}
