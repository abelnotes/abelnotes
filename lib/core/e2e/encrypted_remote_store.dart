import 'dart:isolate';
import 'dart:typed_data';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_names.dart';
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
    implements RemoteStore, BatchingStore, ReachableStore, VersionedFolders {
  EncryptedRemoteStore(this.inner, this.key, {required this.state})
      : _names = key == null ? null : E2eNames(key);

  final RemoteStore inner;

  /// Null: locked. Every call that touches content or listings throws.
  final E2eLibraryKey? key;
  final E2eNames? _names;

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
    final rel = path.substring(basePath.length);
    return '$treePath${_names?.sealPath(E2eNames.untitled(rel)) ?? rel}';
  }

  bool _inAssets(String path) =>
      path.startsWith(basePath) &&
      E2eNames.inAssets(path.substring(basePath.length));

  /// Where a build that left asset names readable put [path]; null if that
  /// is where it goes now too.
  String? _readable(String path) {
    if (!_inAssets(path)) return null;
    final old = '$treePath${path.substring(basePath.length)}';
    return old == _map(path) ? null : old;
  }

  /// Backend path or href -> app path, for listings.
  String _unmap(String path) {
    final i = path.indexOf(treePath);
    if (i < 0) return path;
    final rel = path.substring(i + treePath.length);
    return '${path.substring(0, i)}$basePath${_names?.openPath(rel) ?? rel}';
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
    final names = remotePath == basePath
        ? await _rootNames(items)
        : _inAssets(remotePath)
            ? await _assetNames(remotePath, items)
            : null;
    return [
      for (final i in items)
        if (names == null || names.containsKey(i.name))
        RemoteItem(
          path: names == null || names[i.name] == i.name
              ? _unmap(i.path)
              : '$remotePath${names[i.name]}',
          name: names?[i.name] ?? i.name,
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

  /// Listed name -> the app's name at the top of the library. A notebook
  /// whose name still has its title (sent by a device that knew it from
  /// before) loses it here. With both names there, the titled one is left out.
  Future<Map<String, String>> _rootNames(List<RemoteItem> items) async {
    final all = {for (final i in items) i.name};
    final out = <String, String>{};
    for (final i in items) {
      final name = i.isDirectory ? i.name : E2eNames.untitled(i.name);
      if (name != i.name) {
        if (!all.add(name)) continue;
        await inner.rename('$treePath${i.name}', '$treePath$name');
      }
      out[i.name] = name;
    }
    return out;
  }

  /// Listed name -> the app's name for the files of an assets folder. A name
  /// still readable is encrypted on the spot. Left out: unfinished uploads,
  /// and the readable twin of a file that is there under both names.
  Future<Map<String, String>> _assetNames(
      String dir, List<RemoteItem> items) async {
    final out = <String, String>{};
    final sealed = <String, RemoteItem>{};
    final readable = <RemoteItem>[];
    for (final i in items) {
      final name = _names!.open(i.name);
      if (name != null) {
        out[i.name] = name;
        sealed[name] = i;
      } else if (i.isDirectory || _readable('$dir${i.name}') == null) {
        out[i.name] = i.name;
      } else if (!i.name.contains(atomicUploadMarker)) {
        readable.add(i);
      }
    }
    for (var at = 0; at < readable.length; at += 6) {
      await Future.wait(readable.skip(at).take(6).map((i) async {
        final path = '$dir${i.name}', twin = sealed[i.name];
        if (twin == null) out[i.name] = i.name;
        try {
          if (twin == null) {
            await inner.rename(_readable(path)!, _map(path));
          } else if (twin.contentLength == i.contentLength) {
            await inner.delete(_readable(path)!);
          }
        } on Exception catch (_) {
          // The next listing tries again; downloads look under both names.
        }
      }));
    }
    return out;
  }

  @override
  Future<Uint8List> downloadFile(String remotePath,
      {int? timeoutSeconds, bool criticalVerify = false}) async {
    _ready(remotePath);
    Future<Uint8List> get(String path) => inner.downloadFile(path,
        timeoutSeconds: timeoutSeconds, criticalVerify: criticalVerify);
    Uint8List data;
    try {
      data = await get(_map(remotePath));
    } on RemoteStoreException catch (e) {
      final old = _readable(remotePath);
      if (e.statusCode != 404 || old == null) rethrow;
      data = await get(old);
    }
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
  Future<String?> folderVersion(String remotePath) async {
    _ready();
    return folderVersionOf(inner, _map(remotePath));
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
