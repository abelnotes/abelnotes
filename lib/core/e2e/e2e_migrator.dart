import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/e2e/e2e_names.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/webdav_batch.dart';
import 'package:flutter/foundation.dart' show listEquals, mergeSort;

/// What one pass did.
class E2eMigration {
  int copied = 0;
  int alreadyDone = 0;
  int renamed = 0;
  int removed = 0;

  /// Copies redone because the original was written again meanwhile.
  int refreshed = 0;

  /// Files left for the next pass (failed), in which case the source tree
  /// is kept.
  final List<String> pending = [];

  bool get complete => pending.isEmpty;

  @override
  String toString() => 'E2eMigration(copied $copied, done $alreadyDone, '
      'renamed $renamed, refreshed $refreshed, removed $removed, pending ${pending.length})';
}

/// Files done of [total], and the [share] of the whole work they are (0..1):
/// one file can be a page or a 200 MB archive.
typedef E2eProgress = void Function(int done, int total, double share);

/// Copies the plaintext library into `<base>/.e2e/` sealed ([encrypt]), or
/// back ([decrypt]), straight on the backend, then removes the source tree
/// once every file arrived and none changed since it was copied. A pass can
/// stop anywhere and the next one carries on. Design: lib/core/e2e/README.md.
class E2eMigrator {
  E2eMigrator(this.backend, this.key) : _names = E2eNames(key);

  /// The real store, not the encrypting wrapper.
  final RemoteStore backend;
  final E2eLibraryKey key;
  final E2eNames _names;

  String get _base => backend.basePath;
  String get _tree => '$_base$e2eTreeName/';
  String get _shared => '$_base${AppConfig.sharedDirName}/';
  bool _isKeyFile(String path) =>
      path == '$_base$e2eKeyFileName' || path == '$_base$e2eOffFileName';

  /// The app drops its connections when it comes back to the front, and Wi-Fi
  /// does it by itself: a call cut off midway gets two more tries. An answer
  /// from the server, whatever it says, is final.
  static Duration reconnectDelay = const Duration(seconds: 1);

  static Future<T> _again<T>(Future<T> Function() call) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await call();
      } on RemoteStoreException {
        rethrow;
      } on Exception catch (e) {
        if (e is E2eFormatException || attempt == 2) rethrow;
        await Future<void>.delayed(reconnectDelay * (attempt + 1));
      }
    }
  }

  /// Files in flight at once, and the bytes they may add up to: a few PDFs
  /// together would not fit in a phone's memory.
  int _parallel = 6;
  static const _maxBytesInFlight = 24 * 1024 * 1024;

  /// What the requests of one file cost next to its bytes, for the progress.
  static const _bytesPerFile = 256 * 1024;

  /// Slowest line a transfer is given time for: a fixed limit would cut the
  /// same big archive off every time.
  static const _slowestBytesPerSecond = 64 * 1024;
  static int _timeout(int bytes) =>
      AppConfig.webdavTimeoutSeconds + bytes ~/ _slowestBytesPerSecond;

  /// Limits of an unconditional upload, see [_copy].
  static const _smallUpload = 1024 * 1024;
  static const _freshFor = Duration(seconds: 15);

  /// Failures in a row that mean "no network", not "bad file".
  static const _giveUpAfter = 12;

  /// A copy made this close to the last write of its original may have
  /// missed it (server clocks tick in seconds): compared by content.
  static const _clockMargin = Duration(minutes: 2);

  /// Looks at the source before giving up on a library that keeps changing.
  static const _maxRounds = 6;

  int _failuresInARow = 0;
  bool _stopped = false;

  /// [beforeRemove] runs once every copy is confirmed, before the source
  /// goes. With [keepExisting] a copy already there always wins: for files
  /// an older build left beside a library that is in use.
  Future<E2eMigration> encrypt(
          {E2eProgress? progress,
          Future<void> Function()? beforeRemove,
          bool keepExisting = false}) =>
      _run(
          toEncrypted: true,
          progress: progress,
          beforeRemove: beforeRemove,
          keepExisting: keepExisting);

  Future<E2eMigration> decrypt({E2eProgress? progress}) =>
      _run(toEncrypted: false, progress: progress, keepExisting: true);

  Future<E2eMigration> _run(
      {required bool toEncrypted,
      E2eProgress? progress,
      Future<void> Function()? beforeRemove,
      required bool keepExisting}) async {
    final out = E2eMigration();
    _failuresInARow = 0;
    _stopped = false;
    final from = toEncrypted ? _base : _tree;
    final to = toEncrypted ? _tree : _base;
    await _again(backend.ensureBaseDirectory);
    await _again(() => backend.createDirectory(_tree));

    _parallel = await parallelCallsFor(backend, 1 << 30);
    final there = await _walk(to, skipTree: !toEncrypted);
    final made = <String>{to, ...there.dirs};
    // What each source file was when its copy was confirmed, and the version
    // of that copy (null: not known).
    final confirmed = <String, String>{};
    final copies = <String, String?>{
      for (final e in there.files.entries) e.key: e.value.version
    };
    final failed = <String, String>{};
    final seen = <String>{};
    // Nobody reads the sealed library before it is on, so its files go up in
    // one plain request each and one listing checks them all at the end.
    final direct = toEncrypted && !keepExisting;
    final put = <String, int>{};
    final broken = <String>{};

    for (var round = 0;; round++) {
      final src = await _walk(from,
          skipTree: toEncrypted, skipShared: toEncrypted);
      seen
        ..clear()
        ..addAll(src.files.keys)
        ..addAll(src.dirs);
      String target(String path) {
        final rel = path.substring(from.length);
        return '$to${toEncrypted ? _names.sealPath(E2eNames.untitled(rel)) : _names.openPath(rel)}';
      }

      // Two roots of one notebook (renamed by two devices) share a target:
      // the last one written goes.
      final source = <String, MapEntry<String, RemoteItem>>{};
      for (final e in src.files.entries) {
        final dst = target(e.key), other = source[dst];
        if (other == null || _newer(e.value, other.value)) source[dst] = e;
      }
      final todo = [
        for (final e in source.entries)
          if (confirmed[e.value.key] != _print(e.value.value)) e.value
      ];
      // Small ones first, so the count moves from the start.
      int weight(MapEntry<String, RemoteItem> e) =>
          _bytesPerFile + (e.value.contentLength ?? 0);
      mergeSort(todo, compare: (a, b) => weight(a).compareTo(weight(b)));
      if (round > 0 && todo.isEmpty && put.isNotEmpty) {
        final now = (await _walk(to, skipTree: !toEncrypted)).files;
        for (final e in source.entries) {
          final size = put[e.key], copy = now[e.key];
          if (size == null) continue;
          if (copy == null) {
            copies.remove(e.key);
          } else if ((copy.contentLength ??
                  await _again(() => backend.getContentLength(e.key))) !=
              size) {
            copies[e.key] = copy.version;
            broken.add(e.key);
          } else {
            continue;
          }
          todo.add(e.value);
        }
        put.clear();
      }
      if (round > 0 && todo.isEmpty) break;
      if (round == _maxRounds) {
        for (final e in todo) {
          failed[e.key] = 'keeps changing';
        }
        break;
      }
      // Empty folders too (a notebook's assets/): readers list them.
      await _mkdirs([
        for (final d in src.dirs) target(d),
      ], made, failed);

      final all = todo.fold(0, (n, e) => n + weight(e));
      var done = 0, moved = 0;
      await _pool(todo, (e) => e.value.contentLength ?? 0, (e) async {
        final dst = target(e.key);
        try {
          final existing = copies.containsKey(dst);
          final first = round == 0;
          if (existing &&
              (keepExisting && !confirmed.containsKey(e.key) ||
                  first &&
                      _younger(e.value, there.files[dst]!) &&
                      _wholeBySize(e.value, there.files[dst]!) ||
                  !broken.remove(dst) &&
                      !(first && _wrongSize(dst, e.value, there.files[dst]!)) &&
                      (first &&
                              _younger(e.value, there.files[dst]!) &&
                              await _opens(dst, e.value.contentLength) ||
                          await _sameContent(e.key, dst, e.value.contentLength)))) {
            if (first) out.alreadyDone++;
          } else {
            copies[dst] = await _copy(
                e.key, dst, e.value.contentLength, toEncrypted,
                over: existing ? copies[dst] : null,
                replace: existing,
                put: direct ? put : null);
            if (existing) {
              out.refreshed++;
            } else {
              out.copied++;
            }
            if (first &&
                E2eNames.untitled(e.key.substring(from.length)) !=
                    e.key.substring(from.length)) {
              out.renamed++;
            }
          }
          confirmed[e.key] = _print(e.value);
          failed.remove(e.key);
          _failuresInARow = 0;
        } on E2eFormatException catch (x) {
          failed[e.key] = x.message;
        } catch (x) {
          _noteFailure(e.key, x, failed);
        }
        if (round == 0) {
          moved += weight(e);
          progress?.call(++done, todo.length, moved / all);
        }
      });
      if (failed.isNotEmpty || _stopped) break;
    }

    out.pending.addAll([for (final e in failed.entries) '${e.key} (${e.value})']);
    if (_stopped && out.pending.isEmpty) out.pending.add('stopped');
    if (out.complete) {
      await beforeRemove?.call();
      await _removeSource(toEncrypted, out, seen);
    }
    return out;
  }

  void _noteFailure(String path, Object x, Map<String, String> failed) {
    final status = x is RemoteStoreException ? x.statusCode : null;
    failed[path] = '${status ?? x}';
    // Wrong password, throttled or full: the rest would fail the same way.
    if (status == 401 || status == 429 || status == 507 ||
        ++_failuresInARow >= _giveUpAfter) {
      _stopped = true;
    }
  }

  static bool _newer(RemoteItem a, RemoteItem b) {
    final x = a.lastModified, y = b.lastModified;
    return x != null && (y == null || x.isAfter(y));
  }

  /// Changes whenever the file does.
  static String _print(RemoteItem i) =>
      i.version ?? '${i.contentLength}|${i.lastModified}';

  /// The copy is clearly younger than the last write of its original. False
  /// means "look inside", not "stale".
  static bool _younger(RemoteItem src, RemoteItem copy) {
    final written = src.lastModified, copied = copy.lastModified;
    return written != null &&
        copied != null &&
        copied.isAfter(written.add(_clockMargin));
  }

  static bool _wholeBySize(RemoteItem src, RemoteItem copy) {
    final size = src.contentLength;
    return size != null && copy.contentLength == E2eFormat.cipherLength(size);
  }

  /// A compressed copy's size says nothing: it is whole if it opens.
  Future<bool> _opens(String dst, int? size) async {
    final b = await _again(() => backend.downloadFile(dst,
        timeoutSeconds: _timeout(size ?? 0), criticalVerify: true));
    final id = E2eFormat.keyIdOf(b);
    if (id == null || !listEquals(id, key.id)) return false;
    try {
      await E2eCipher.open(b, key);
      return true;
    } on E2eFormatException {
      return false;
    }
  }

  /// Cut short on its way up (a zero-byte file can't even be read back).
  static bool _wrongSize(String dst, RemoteItem src, RemoteItem copy) {
    final size = src.contentLength, sealed = copy.contentLength;
    if (E2eCipher.compresses(dst)) return sealed == 0;
    return size != null &&
        sealed != null &&
        sealed != size &&
        sealed != E2eFormat.cipherLength(size);
  }

  /// The whole of an original listed as [size] bytes. The original is
  /// removed later, so a body cut short must never pass for it.
  Future<Uint8List> _read(String path, int? size) => _again(() async {
        // The store takes an empty body for a failed download, rightly for a
        // page; here some files are empty (the mark of a deleted source).
        if (size == 0 && await backend.getContentLength(path) == 0) {
          return Uint8List(0);
        }
        // With a listed size there is no need to ask the server for it again.
        final data =
            await backend.downloadFile(path,
                timeoutSeconds: _timeout(size ?? 0),
                criticalVerify: size == null);
        if (size != null &&
            data.length != size &&
            data.length != await backend.getContentLength(path)) {
          throw Exception('incomplete download of $path');
        }
        return data;
      });

  /// Whether the sealed copy [dst] holds what [src] holds now.
  Future<bool> _sameContent(String src, String dst, int? size) async {
    final a = await _read(src, size);
    final b = await _again(() => backend.downloadFile(dst,
        timeoutSeconds: _timeout(size ?? 0), criticalVerify: true));
    if (listEquals(a, b)) return true;
    final id = E2eFormat.keyIdOf(b);
    if (id == null || !listEquals(id, key.id)) return false;
    try {
      return listEquals(a, await E2eCipher.open(b, key));
    } on E2eFormatException {
      return false;
    }
  }

  /// Runs [job] on every item, [_parallel] at a time within the byte budget,
  /// in order. Stops starting new ones once [_stopped].
  Future<void> _pool<T>(Iterable<T> items, int Function(T) bytes,
      Future<void> Function(T) job) async {
    final waiting = Queue<T>.of(items);
    final running = <Future<void>>{};
    var inFlight = 0;
    try {
      while (waiting.isNotEmpty || running.isNotEmpty) {
        while (!_stopped &&
            waiting.isNotEmpty &&
            running.length < _parallel &&
            (running.isEmpty ||
                inFlight + bytes(waiting.first) <= _maxBytesInFlight)) {
          final item = waiting.removeFirst();
          final size = bytes(item);
          inFlight += size;
          late final Future<void> f;
          f = job(item).whenComplete(() {
            inFlight -= size;
            running.remove(f);
          });
          running.add(f);
        }
        if (running.isEmpty) return;
        await Future.any(running);
      }
    } catch (_) {
      _stopped = true;
      await Future.wait([for (final f in running.toList()) f.catchError((_) {})]);
      rethrow;
    }
  }

  /// Every file and folder below [root]. Paths are built from the folder and
  /// names: a WebDAV listing reports each item's full href, which is not a
  /// path the store accepts back.
  Future<({Map<String, RemoteItem> files, List<String> dirs})> _walk(
      String root,
      {required bool skipTree, bool skipShared = false}) async {
    final files = <String, RemoteItem>{};
    final dirs = <String>[];
    var level = [root];
    while (level.isNotEmpty) {
      final next = <String>[];
      await _pool(level, (_) => 0, (dir) async {
        for (final i in await _again(() => backend.listDirectory(dir))) {
          final name = i.name.endsWith('/')
              ? i.name.substring(0, i.name.length - 1)
              : i.name;
          if (name.isEmpty || '$dir$name/' == dir) continue;
          if (i.isDirectory) {
            final sub = '$dir$name/';
            if (skipTree && sub == _tree || skipShared && sub == _shared) {
              continue;
            }
            next.add(sub);
            continue;
          }
          final path = '$dir$name';
          if (_isKeyFile(path) || name.contains(atomicUploadMarker)) continue;
          files[path] = i;
        }
      });
      dirs.addAll(next);
      level = next;
    }
    return (files: files, dirs: dirs);
  }

  /// Copies [src] to [dst] and returns the version of the copy. A copy being
  /// [replace]d must still be at version [over]. With [put] a new copy goes
  /// up without a size check of its own, its size noted there.
  Future<String?> _copy(String src, String dst, int? size, bool toEncrypted,
      {String? over, required bool replace, Map<String, int>? put}) async {
    final held = Stopwatch()..start();
    final data = await _read(src, size);
    final Uint8List next;
    if (toEncrypted) {
      next = E2eFormat.looksEncrypted(data)
          ? data
          : await E2eCipher.seal(src, data, key);
    } else {
      final id = E2eFormat.keyIdOf(data);
      if (id == null || !listEquals(id, key.id)) {
        throw const E2eFormatException('not sealed with this library key');
      }
      next = await E2eCipher.open(data, key);
    }
    final known = replace
        ? over ?? await _again(() => backend.getVersion(dst))
        : null;
    try {
      if (put != null && !replace) {
        // Unconditional, so that small ones can go up together, and for
        // that reason only right away: after a sleep or a lost connection
        // another device may have finished and be writing newer pages here.
        if (next.length <= _smallUpload && held.elapsed < _freshFor) {
          try {
            final v = await backend.uploadFile(dst, next,
                skipVerify: true, timeoutSeconds: _timeout(next.length));
            put[dst] = next.length;
            return v;
          } on RemoteStoreException {
            rethrow;
          } on Exception {
            await Future<void>.delayed(reconnectDelay);
          }
        }
      }
      final v = await _again(() => backend.uploadFileAtomic(dst, next,
          ifAbsent: !replace,
          ifMatchVersion: known,
          timeoutSeconds: _timeout(next.length)));
      if (v != null) return v;
    } on RemoteStoreException catch (e) {
      // Landed before its reply got lost, or another device did the same.
      if (e.statusCode != 412 ||
          !toEncrypted ||
          !await _sameContent(src, dst, size)) {
        rethrow;
      }
    }
    return _again(() => backend.getVersion(dst));
  }

  /// Makes the missing [dirs], parents first.
  Future<void> _mkdirs(Iterable<String> dirs, Set<String> made,
      Map<String, String> failed) async {
    final byDepth = SplayTreeMap<int, List<String>>();
    for (final d in dirs) {
      if (made.contains(d)) continue;
      byDepth.putIfAbsent('/'.allMatches(d).length, () => []).add(d);
    }
    for (final level in byDepth.values) {
      await _pool(level, (_) => 0, (dir) async {
        try {
          await _again(() => backend.createDirectory(dir));
          made.add(dir);
        } catch (x) {
          _noteFailure(dir, x, failed);
        }
      });
    }
  }

  /// Every file arrived: the source tree goes. Encrypting, that is the
  /// whole plaintext library except the key file; decrypting, `.e2e/`. What
  /// the last look had not [seen] stays: it was never copied.
  Future<void> _removeSource(
      bool toEncrypted, E2eMigration out, Set<String> seen) async {
    if (!toEncrypted) {
      await _again(() => backend.delete(_tree));
      out.removed++;
      return;
    }
    for (final i in await _again(() => backend.listDirectory(_base))) {
      final name = i.name.endsWith('/')
          ? i.name.substring(0, i.name.length - 1)
          : i.name;
      if (name.isEmpty || name == e2eTreeName || _isKeyFile('$_base$name')) {
        continue;
      }
      final path = i.isDirectory ? '$_base$name/' : '$_base$name';
      if (path == _base ||
          !seen.contains(path) && !name.contains(atomicUploadMarker)) {
        continue;
      }
      await _again(() => backend.delete(path));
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
            await E2eCipher.seal(path, data, key);
        await backend.uploadFileAtomic(path, sealed, ifMatchVersion: version);
        out.copied++;
      } on RemoteStoreException catch (e) {
        out.pending.add('$path (${e.statusCode})');
      }
    }
    return out;
  }
}
