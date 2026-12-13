import 'dart:typed_data';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';

/// What one pass did.
class E2eMigration {
  int copied = 0;
  int alreadyDone = 0;
  int renamed = 0;
  int removed = 0;

  /// Files left for the next pass (failed), in which case the source tree
  /// is kept.
  final List<String> pending = [];

  bool get complete => pending.isEmpty;

  @override
  String toString() => 'E2eMigration(copied $copied, done $alreadyDone, '
      'renamed $renamed, removed $removed, pending ${pending.length})';
}

/// Copies the plaintext library into `<base>/.e2e/` sealed ([encrypt]), or
/// back ([decrypt]), straight on the backend, then removes the source tree
/// once every file arrived. A copy that exists is done, so a pass can stop
/// anywhere and the next one carries on. Design: lib/core/e2e/README.md.
class E2eMigrator {
  E2eMigrator(this.backend, this.key);

  /// The real store, not the encrypting wrapper.
  final RemoteStore backend;
  final E2eLibraryKey key;

  /// Also legacy `.ncnote` roots (no longer read, kept as they are): the
  /// title must not stay readable in their name either.
  static final _titledRoot = RegExp(
      r'^.+_([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})(\.abelnote|\.ncnote)$',
      caseSensitive: false);

  String get _base => backend.basePath;
  String get _tree => '$_base$e2eTreeName/';
  String get _keyFile => '$_base$e2eKeyFileName';

  Future<E2eMigration> encrypt({void Function(int done, int total)? progress}) =>
      _run(toEncrypted: true, progress: progress);

  Future<E2eMigration> decrypt({void Function(int done, int total)? progress}) =>
      _run(toEncrypted: false, progress: progress);

  Future<E2eMigration> _run(
      {required bool toEncrypted,
      void Function(int done, int total)? progress}) async {
    final out = E2eMigration();
    final from = toEncrypted ? _base : _tree;
    final to = toEncrypted ? _tree : _base;
    await backend.ensureBaseDirectory();
    await backend.createDirectory(_tree);
    final files = <String>[];
    final dirs = <String>[];
    await _walk(from, files, dirs, skipTree: toEncrypted);
    final made = <String>{to};
    // Empty folders too (a notebook's assets/): readers list them.
    for (final d in dirs) {
      try {
        await _mkdirs('$to${d.substring(from.length)}', made);
      } on RemoteStoreException catch (e) {
        out.pending.add('$d (${e.statusCode})');
      }
    }
    var done = 0;
    for (final src in files) {
      final rel = src.substring(from.length);
      final dst = '$to${toEncrypted ? _untitled(rel) : rel}';
      try {
        await _copy(src, dst, toEncrypted, made, out);
        if (dst != '$to$rel') out.renamed++;
      } on RemoteStoreException catch (e) {
        out.pending.add('$src (${e.statusCode})');
      } on E2eFormatException catch (e) {
        out.pending.add('$src (${e.message})');
      }
      progress?.call(++done, files.length);
    }
    if (out.complete) await _removeSource(toEncrypted, out);
    return out;
  }

  /// A root's title leaves its name: `<title>_<id>.abelnote` -> `<id>...`,
  /// keeping the extension.
  String _untitled(String rel) {
    if (rel.contains('/')) return rel;
    final m = _titledRoot.firstMatch(rel);
    return m == null ? rel : '${m.group(1)}${m.group(2)!.toLowerCase()}';
  }

  /// Paths are built from [dir] and names: a WebDAV listing reports each
  /// item's full href, which is not a path the store accepts back.
  Future<void> _walk(String dir, List<String> into, List<String> dirs,
      {required bool skipTree}) async {
    for (final i in await backend.listDirectory(dir)) {
      final name = i.name.endsWith('/')
          ? i.name.substring(0, i.name.length - 1)
          : i.name;
      if (name.isEmpty || '$dir$name/' == dir) continue;
      if (i.isDirectory) {
        final sub = '$dir$name/';
        if (skipTree && sub == _tree) continue;
        dirs.add(sub);
        await _walk(sub, into, dirs, skipTree: skipTree);
        continue;
      }
      final path = '$dir$name';
      if (path == _keyFile || name.contains(atomicUploadMarker)) continue;
      into.add(path);
    }
  }

  Future<void> _copy(String src, String dst, bool toEncrypted,
      Set<String> made, E2eMigration out) async {
    if (await backend.getFileInfo(dst) != null) {
      out.alreadyDone++;
      return;
    }
    final data = await backend.downloadFile(src, criticalVerify: true);
    final Uint8List next;
    if (toEncrypted) {
      next = E2eFormat.looksEncrypted(data)
          ? data
          : await E2eFormat.encrypt(data, libraryKey: key.key, keyId: key.id);
    } else {
      final id = E2eFormat.keyIdOf(data);
      if (id == null || !_same(id, key.id)) {
        throw const E2eFormatException('not sealed with this library key');
      }
      next = await E2eFormat.decrypt(data, libraryKey: key.key);
    }
    await _mkdirs(dst, made);
    await backend.uploadFileAtomic(dst, next, ifAbsent: true);
    out.copied++;
  }

  /// Folders above [path]; a path ending in `/` is a folder and made too.
  Future<void> _mkdirs(String path, Set<String> made) async {
    final parts = path.split('/')..removeLast();
    var dir = '';
    for (final p in parts) {
      dir = '$dir$p/';
      if (dir.length <= _base.length || made.contains(dir)) continue;
      await backend.createDirectory(dir);
      made.add(dir);
    }
  }

  /// Every file arrived: the source tree goes. Encrypting, that is the
  /// whole plaintext library except the key file; decrypting, `.e2e/`.
  Future<void> _removeSource(bool toEncrypted, E2eMigration out) async {
    if (!toEncrypted) {
      await backend.delete(_tree);
      out.removed++;
      return;
    }
    for (final i in await backend.listDirectory(_base)) {
      final name = i.name.endsWith('/')
          ? i.name.substring(0, i.name.length - 1)
          : i.name;
      if (name.isEmpty || name == e2eTreeName || name == e2eKeyFileName) {
        continue;
      }
      final path = i.isDirectory ? '$_base$name/' : '$_base$name';
      if (path == _base) continue;
      await backend.delete(path);
      out.removed++;
    }
  }

  /// Seals in place plaintext files found in the encrypted folder.
  Future<E2eMigration> seal(Iterable<String> paths) async {
    final out = E2eMigration();
    for (final path in paths) {
      try {
        final version = await backend.getVersion(path);
        final data = await backend.downloadFile(path, criticalVerify: true);
        if (E2eFormat.looksEncrypted(data)) {
          out.alreadyDone++;
          continue;
        }
        final sealed =
            await E2eFormat.encrypt(data, libraryKey: key.key, keyId: key.id);
        await backend.uploadFileAtomic(path, sealed, ifMatchVersion: version);
        out.copied++;
      } on RemoteStoreException catch (e) {
        out.pending.add('$path (${e.statusCode})');
      }
    }
    return out;
  }

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
