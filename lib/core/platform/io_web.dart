// Web replacement for the slice of `dart:io` the app uses for local storage.
//
// The file index and small files live in memory (so the synchronous File API
// keeps working on them); notebook pages, assets and packages are read from
// IndexedDB when needed (see [WebFs]). Every mutation is written through to
// IndexedDB, which is what makes notebooks survive a reload and stay readable
// offline. Platform checks all
// answer "no", so desktop/mobile-only branches are skipped on the web.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' show min;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:web/web.dart' as web;

import 'package:abelnotes/core/platform/io.dart' as io;

export 'dart:io'
    hide File, Directory, Platform, FileSystemEntity, FileStat, Link;

// ───────────────────────── Platform ─────────────────────────

class Platform {
  static const bool isWindows = false;
  static const bool isLinux = false;
  static const bool isMacOS = false;
  static const bool isAndroid = false;
  static const bool isIOS = false;
  static const bool isFuchsia = false;
  static const String pathSeparator = '/';
  static const String operatingSystem = 'web';
  static const String resolvedExecutable = '';
  static const Map<String, String> environment = <String, String>{};
  static const int numberOfProcessors = 1;
}

// ───────────────────────── Virtual store ─────────────────────────

class _Entry {
  _Entry(this.key, this.size, this.modified, [this.bytes]);

  /// IndexedDB key of the bytes: renames move the index, never the bytes.
  final String key;
  int size;
  DateTime modified;

  /// Null when only IndexedDB holds the bytes (a cold file not read lately).
  Uint8List? bytes;

  /// Writes of this entry's bytes not yet committed: they stay in memory.
  int pending = 0;
}

/// Index in memory + IndexedDB. Small files keep their bytes in memory, so
/// the synchronous File API works on them; notebook pages, assets, source
/// PDFs, thumbnails and packages are "cold": in memory only while a recent
/// read or an uncommitted write needs them (LRU, [coldBudget] bytes), read
/// back from IndexedDB with the async API. A synchronous read of a cold file
/// that is not in memory throws. Call [WebFs.init] once at startup, before
/// anything touches a [File] or [Directory].
///
/// Keys: `d:<dir>`; `m:<file>` {s: size, m: millis, k: bytes key};
/// `b:<id>` {b: bytes}. Builds before the index kept `f:<file>` {b, m}: such
/// a file is indexed with its `f:` key as bytes key, read in place.
class WebFs {
  WebFs._();
  static final WebFs instance = WebFs._();

  static const _dbName = 'abelnotes_fs';
  static const _store = 'entries';

  /// Bytes of cold files kept in memory after their last use.
  static int coldBudget = 48 * 1024 * 1024;

  /// Folders whose files are cold, and the package extension.
  static const _coldFolders = {'pages', 'assets', 'sources', 'thumbnails', 'snapshots'};
  static const _coldExtension = '.abelnote';

  static bool isCold(String path) =>
      path.endsWith(_coldExtension) ||
      path.split('/').any(_coldFolders.contains);

  final Map<String, _Entry> files = {};
  final Set<String> dirs = {};
  web.IDBDatabase? _db;
  Future<void> _writes = Future.value();
  int _pending = 0;
  DateTime _lastWrite = DateTime.fromMillisecondsSinceEpoch(0);
  int _seq = 0;
  final String _session =
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  /// Cold paths whose bytes are in memory, least recently used first.
  final LinkedHashSet<String> _coldCached = LinkedHashSet();
  int _coldBytes = 0;

  /// Bytes handed to IndexedDB and not committed yet.
  int _pendingBytes = 0;

  /// Async writers wait here while too much is uncommitted, so a download
  /// faster than IndexedDB cannot pile its pages up in memory.
  Future<void> backpressure() async {
    // While writes fail there is nothing to wait for.
    while (_pendingBytes > coldBudget ~/ 2 && persistError.value == null) {
      await _writes;
    }
  }

  /// Everything written so far is in IndexedDB, and nothing was for [quiet]:
  /// a reload now loses nothing.
  bool settledFor(Duration quiet) =>
      _pending == 0 &&
      persistError.value == null &&
      DateTime.now().difference(_lastWrite) >= quiet;

  /// Waits for the writes made so far, at most [limit].
  Future<void> settle(Duration limit) async {
    final until = DateTime.now().add(limit);
    while (_pending > 0 &&
        persistError.value == null &&
        DateTime.now().isBefore(until)) {
      await _writes;
    }
  }

  bool _closed = false;

  /// Nothing is stored from here on: another tab has the library.
  void close() {
    _closed = true;
    _retry?.cancel();
    _db?.close();
    _db = null;
  }

  /// Last IndexedDB write failure (e.g. QuotaExceededError). The in-memory
  /// tree still has the data, but it won't survive a reload.
  final ValueNotifier<String?> persistError = ValueNotifier(null);

  static Future<void> init() => instance._init();

  Future<void> _init() async {
    if (_db != null) return;
    final factory = web.window.indexedDB;
    final req = factory.open(_dbName, 1);
    req.onupgradeneeded = ((web.Event _) {
      final db = req.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_store)) {
        db.createObjectStore(_store);
      }
    }).toJS;
    _db = await _await<web.IDBDatabase>(req);

    final legacy = <String>[];
    final blobs = <String>{};
    final index = <String, ({int size, int millis, String key})>{};
    await _cursor(web.IDBKeyRange.bound('d:'.toJS, 'd;'.toJS), keysOnly: true,
        (key, _) => dirs.add(key.substring(2)));
    await _cursor(web.IDBKeyRange.bound('f:'.toJS, 'f;'.toJS), keysOnly: true,
        (key, _) => legacy.add(key));
    await _cursor(web.IDBKeyRange.bound('b:'.toJS, 'b;'.toJS), keysOnly: true,
        (key, _) => blobs.add(key));
    await _cursor(web.IDBKeyRange.bound('m:'.toJS, 'm;'.toJS), (key, value) {
      final o = value as JSObject;
      final k = o['k'];
      index[key.substring(2)] = (
        size: (o['s'] as JSNumber).toDartInt,
        millis: (o['m'] as JSNumber).toDartInt,
        key: k.isUndefinedOrNull ? 'f:${key.substring(2)}' : (k as JSString).toDart,
      );
    });

    final live = {...legacy, ...blobs};
    final used = <String>{};
    for (final MapEntry(key: path, value: m) in index.entries) {
      if (!live.contains(m.key)) {
        _del('m:$path'); // its bytes are gone
        continue;
      }
      used.add(m.key);
      files[path] =
          _Entry(m.key, m.size, DateTime.fromMillisecondsSinceEpoch(m.millis));
    }
    // Files of older builds: measured and indexed once, read in place.
    for (final k in legacy) {
      if (used.contains(k)) continue;
      final path = k.substring(2);
      final v = await _get(k);
      if (v == null) continue;
      final bytes = (v['b'] as JSUint8Array).toDart;
      final millis = (v['m'] as JSNumber).toDartInt;
      files[path] = _Entry(k, bytes.length,
          DateTime.fromMillisecondsSinceEpoch(millis),
          isCold(path) ? null : bytes);
      _putIndex(path, files[path]!);
      used.add(k);
    }
    // Bytes nobody indexes (a crash between the two writes): dropped.
    for (final k in blobs) {
      if (!used.contains(k)) _del(k);
    }
    // Hot files bring their bytes into memory.
    for (final MapEntry(key: path, value: e) in files.entries) {
      if (isCold(path) || e.bytes != null) continue;
      final v = await _get(e.key);
      if (v != null) e.bytes = (v['b'] as JSUint8Array).toDart;
    }

    // Ask the browser not to evict the store under storage pressure. Not
    // awaited: Firefox holds the answer until the user replies to its prompt.
    try {
      unawaited(web.window.navigator.storage
          .persist()
          .toDart
          .then((_) {}, onError: (Object _) {}));
    } catch (_) {}
  }

  Future<void> _cursor(web.IDBKeyRange range,
      void Function(String key, JSAny? value) onEntry,
      {bool keysOnly = false}) {
    final store = _db!.transaction(_store.toJS, 'readonly').objectStore(_store);
    final req = keysOnly ? store.openKeyCursor(range) : store.openCursor(range);
    final done = Completer<void>();
    req.onsuccess = ((web.Event _) {
      final cursor = req.result as web.IDBCursor?;
      if (cursor == null) {
        if (!done.isCompleted) done.complete();
        return;
      }
      onEntry((cursor.key as JSString).toDart,
          keysOnly ? null : (cursor as web.IDBCursorWithValue).value);
      cursor.continue_();
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!done.isCompleted) done.complete();
    }).toJS;
    return done.future;
  }

  Future<JSObject?> _get(String key) async {
    final store = _db!.transaction(_store.toJS, 'readonly').objectStore(_store);
    final v = await _await<JSAny?>(store.get(key.toJS));
    return v.isUndefinedOrNull ? null : v as JSObject;
  }

  Future<T> _await<T extends JSAny?>(web.IDBRequest req) {
    final c = Completer<T>();
    req.onsuccess = ((web.Event _) => c.complete(req.result as T)).toJS;
    req.onerror = ((web.Event _) =>
        c.completeError(io.FileSystemException('IndexedDB error'))).toJS;
    return c.future;
  }

  /// Writes waiting for the next transaction: everything queued while one
  /// runs commits together in the next, so thousands of small writes (a
  /// download, a store swap) cost a few transactions, not thousands.
  final List<({void Function(web.IDBObjectStore) op, _Entry? entry, int bytes})>
      _batch = [];

  void _persist(void Function(web.IDBObjectStore s) op,
      [_Entry? entry, int bytes = 0]) {
    if (_db == null) return;
    _pending++;
    _pendingBytes += bytes;
    entry?.pending++;
    final first = _batch.isEmpty;
    _batch.add((op: op, entry: entry, bytes: bytes));
    if (first) _writes = _writes.then((_) => _flush());
  }

  Future<void> _flush() async {
    final db = _db;
    if (db == null || _batch.isEmpty) return;
    final ops = List.of(_batch);
    _batch.clear();
    final c = Completer<void>();
    String? error;
    try {
      if (debugFailWrites) throw StateError('debug: write refused');
      final tx = db.transaction(_store.toJS, 'readwrite');
      tx.oncomplete = ((web.Event _) => c.complete()).toJS;
      void failed(web.Event _) {
        error ??= tx.error?.name ?? 'transaction aborted';
        if (!c.isCompleted) c.complete();
      }
      tx.onerror = failed.toJS;
      tx.onabort = failed.toJS;
      final store = tx.objectStore(_store);
      for (final o in ops) {
        o.op(store);
      }
      await c.future;
    } catch (e) {
      // A throw here must not poison the chain: every later write would be skipped.
      error = '$e';
      if (!debugFailWrites) await _reopen();
    }
    _lastWrite = DateTime.now();
    if (error != null) {
      print('[WebFs] IndexedDB write failed: $error');
      persistError.value = error;
      // Kept, in order and ahead of what came later: the stored files stay as
      // they were until everything commits, and a page never loses its old
      // copy to a new one that was not stored. Still pending, so the bytes
      // stay in memory too.
      _batch.insertAll(0, ops);
      _retry?.cancel();
      _retry = Timer(Duration(seconds: _retrySeconds), () {
        _writes = _writes.then((_) => _flush());
      });
      _retrySeconds = min(_retrySeconds * 2, 60);
      return;
    }
    _retry?.cancel();
    _retry = null;
    _retrySeconds = 2;
    persistError.value = null;
    for (final o in ops) {
      _pending--;
      _pendingBytes -= o.bytes;
      o.entry?.pending--;
    }
    _trimCold();
  }

  Timer? _retry;
  int _retrySeconds = 2;

  /// Tests: every write is refused, as by a full disk.
  @visibleForTesting
  static bool debugFailWrites = false;

  /// Tests: what was refused is tried again now, not at the next timer.
  @visibleForTesting
  Future<void> debugRetryNow() => _writes = _writes.then((_) => _flush());

  /// Safari can drop the connection of a page left in the background; every
  /// transaction throws until the database is opened again.
  Future<void> _reopen() async {
    if (_closed) return;
    try {
      final next =
          await _await<web.IDBDatabase>(web.window.indexedDB.open(_dbName, 1));
      _db?.close();
      _db = next;
    } catch (_) {}
  }

  JSObject _indexValue(_Entry e) {
    final o = JSObject();
    o['s'] = e.size.toJS;
    o['m'] = e.modified.millisecondsSinceEpoch.toJS;
    o['k'] = e.key.toJS;
    return o;
  }

  void _putIndex(String path, _Entry e) {
    final v = _indexValue(e);
    _persist((s) => s.put(v, 'm:$path'.toJS));
  }

  /// Bytes first, then the index naming them: a crash in between leaves
  /// unindexed bytes, which the next start drops.
  void _putFile(String path, _Entry e) {
    final bytes = e.bytes!;
    final v = _indexValue(e);
    _persist((s) {
      final o = JSObject();
      o['b'] = bytes.toJS;
      s.put(o, e.key.toJS);
      s.put(v, 'm:$path'.toJS);
    }, e, bytes.length);
  }

  void _putDir(String path) =>
      _persist((s) => s.put(JSObject(), 'd:$path'.toJS));

  void _del(String key) => _persist((s) => s.delete(key.toJS));

  String _newKey() => 'b:$_session-${(++_seq).toRadixString(36)}';

  // ── Cold cache ──

  void _touchCold(String path) {
    _coldCached.remove(path);
    _coldCached.add(path);
  }

  void _forgetCold(String path, _Entry e) {
    if (_coldCached.remove(path) && e.bytes != null) {
      _coldBytes -= e.bytes!.length;
    }
  }

  void _trimCold() {
    if (_coldBytes <= coldBudget) return;
    for (final path in _coldCached.toList()) {
      if (_coldBytes <= coldBudget) break;
      final e = files[path];
      if (e == null || e.bytes == null) {
        _coldCached.remove(path);
        continue;
      }
      if (e.pending > 0) continue;
      _coldCached.remove(path);
      _coldBytes -= e.bytes!.length;
      e.bytes = null;
    }
  }

  /// The bytes of [path], from memory or IndexedDB.
  Future<Uint8List> load(String path) async {
    final e = files[path];
    if (e == null) {
      throw io.PathNotFoundException(path, const io.OSError('Not found', 2));
    }
    final b = e.bytes;
    if (b != null) {
      if (isCold(path)) _touchCold(path);
      return b;
    }
    final v = await _get(e.key);
    if (v == null) throw io.FileSystemException('missing from IndexedDB', path);
    final bytes = (v['b'] as JSUint8Array).toDart;
    // Still the same file (not rewritten or moved meanwhile): cache it.
    if (identical(files[path], e) && e.bytes == null && isCold(path)) {
      e.bytes = bytes;
      _coldBytes += bytes.length;
      _touchCold(path);
      _trimCold();
    }
    return bytes;
  }

  /// The bytes of [path] if they are in memory; throws for a cold file that
  /// is not (read it with the async API).
  Uint8List _bytesSync(String path, _Entry e) {
    final b = e.bytes;
    if (b == null) {
      throw io.FileSystemException(
          'cold file not in memory: read it asynchronously', path);
    }
    if (isCold(path)) _touchCold(path);
    return b;
  }

  // ── Path helpers ──

  static String norm(String path) {
    final parts = <String>[];
    for (final seg in path.split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (parts.isNotEmpty) parts.removeLast();
        continue;
      }
      parts.add(seg);
    }
    return '/${parts.join('/')}';
  }

  static String parentOf(String path) {
    final i = path.lastIndexOf('/');
    return i <= 0 ? '/' : path.substring(0, i);
  }

  bool dirExists(String path) {
    if (path == '/' || dirs.contains(path)) return true;
    final prefix = '$path/';
    return files.keys.any((k) => k.startsWith(prefix)) ||
        dirs.any((d) => d.startsWith(prefix));
  }

  void mkdirs(String path) {
    var cur = path;
    while (cur != '/' && dirs.add(cur)) {
      _putDir(cur);
      cur = parentOf(cur);
    }
  }

  /// Drops [path]'s entry from memory; its stored bytes go with [dropBytes].
  void _unlink(String path, {required bool dropBytes}) {
    final e = files.remove(path);
    if (e == null) return;
    _forgetCold(path, e);
    _del('m:$path');
    if (dropBytes) _del(e.key);
  }

  void writeFile(String path, Uint8List bytes) {
    mkdirs(parentOf(path));
    _unlink(path, dropBytes: true);
    final e = _Entry(_newKey(), bytes.length, DateTime.now(), bytes);
    files[path] = e;
    if (isCold(path)) {
      _coldBytes += bytes.length;
      _touchCold(path);
    }
    _putFile(path, e);
  }

  void deleteFile(String path) => _unlink(path, dropBytes: true);

  /// Rename: the index moves, the stored bytes stay where they are.
  void moveFile(String from, String to) {
    final e = files[from];
    if (e == null || from == to) return;
    _unlink(to, dropBytes: true);
    _unlink(from, dropBytes: false);
    mkdirs(parentOf(to));
    files[to] = e;
    _putIndex(to, e);
    if (e.bytes != null) {
      if (isCold(to)) {
        _coldBytes += e.bytes!.length;
        _touchCold(to);
      }
    } else if (!isCold(to)) {
      // A hot path must hold its bytes for the sync API.
      unawaited(load(to).then((b) {
        if (identical(files[to], e)) e.bytes = b;
      }, onError: (Object _) {}));
    }
  }

  void deleteTree(String path) {
    final prefix = '$path/';
    for (final k in files.keys.where((k) => k.startsWith(prefix)).toList()) {
      deleteFile(k);
    }
    for (final d
        in dirs.where((d) => d == path || d.startsWith(prefix)).toList()) {
      dirs.remove(d);
      _del('d:$d');
    }
  }

  void moveTree(String from, String to) {
    final prefix = '$from/';
    for (final k in files.keys.where((k) => k.startsWith(prefix)).toList()) {
      moveFile(k, '$to/${k.substring(prefix.length)}');
    }
    for (final d
        in dirs.where((d) => d == from || d.startsWith(prefix)).toList()) {
      dirs.remove(d);
      _del('d:$d');
      final nd = d == from ? to : '$to/${d.substring(prefix.length)}';
      dirs.add(nd);
      _putDir(nd);
    }
    mkdirs(to);
  }
}

// ───────────────────────── Entities ─────────────────────────

class FileStat {
  FileStat._(this.size, this.modified, this.exists);
  final int size;
  final DateTime modified;
  DateTime get changed => modified;
  final bool exists;
  io.FileSystemEntityType get type =>
      exists ? io.FileSystemEntityType.file : io.FileSystemEntityType.notFound;
}

abstract class FileSystemEntity {
  FileSystemEntity(String path) : path = WebFs.norm(path);
  final String path;

  Directory get parent => Directory(WebFs.parentOf(path));
  FileSystemEntity get absolute => this;
  Uri get uri => Uri.file(path);

  WebFs get _fs => WebFs.instance;

  Future<FileSystemEntity> delete({bool recursive = false});
  void deleteSync({bool recursive = false});

  static bool isDirectorySync(String path) =>
      WebFs.instance.dirExists(WebFs.norm(path));
  static bool isFileSync(String path) =>
      WebFs.instance.files.containsKey(WebFs.norm(path));
  static Future<bool> isDirectory(String path) async => isDirectorySync(path);
  static Future<bool> isFile(String path) async => isFileSync(path);
}

class File extends FileSystemEntity {
  File(super.path);

  @override
  File get absolute => this;

  _Entry? get _e => _fs.files[path];

  Future<bool> exists() async => existsSync();
  bool existsSync() => _e != null;

  Future<int> length() async => lengthSync();
  int lengthSync() => _need().size;

  Future<DateTime> lastModified() async => _need().modified;
  DateTime lastModifiedSync() => _need().modified;

  Future<FileStat> stat() async => statSync();
  FileStat statSync() {
    final e = _e;
    return e == null
        ? FileStat._(-1, DateTime.fromMillisecondsSinceEpoch(0), false)
        : FileStat._(e.size, e.modified, true);
  }

  _Entry _need() {
    final e = _e;
    if (e == null) {
      throw io.PathNotFoundException(path, const io.OSError('Not found', 2));
    }
    return e;
  }

  // Match dart:io's caller-owned read buffer. ZIP entries can be views into
  // an archive; Flutter's Firefox image-decoder fallback consumes .buffer,
  // so returning that view would decode the whole ZIP instead of the asset.
  Future<Uint8List> readAsBytes() async =>
      Uint8List.fromList(await _fs.load(path));
  Uint8List readAsBytesSync() =>
      Uint8List.fromList(_fs._bytesSync(path, _need()));

  Future<String> readAsString({Encoding encoding = utf8}) async =>
      encoding.decode(await _fs.load(path));
  String readAsStringSync({Encoding encoding = utf8}) =>
      encoding.decode(_fs._bytesSync(path, _need()));

  Future<List<String>> readAsLines({Encoding encoding = utf8}) async =>
      const LineSplitter().convert(await readAsString(encoding: encoding));

  Future<File> writeAsBytes(List<int> bytes,
      {io.FileMode mode = io.FileMode.write, bool flush = false}) async {
    writeAsBytesSync(bytes, mode: mode);
    await _fs.backpressure();
    return this;
  }

  void writeAsBytesSync(List<int> bytes,
      {io.FileMode mode = io.FileMode.write, bool flush = false}) {
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    if (mode == io.FileMode.append && _e != null) {
      final old = _fs._bytesSync(path, _e!);
      final merged = Uint8List(old.length + data.length)
        ..setRange(0, old.length, old)
        ..setRange(old.length, old.length + data.length, data);
      _fs.writeFile(path, merged);
    } else {
      _fs.writeFile(path, data);
    }
  }

  Future<File> writeAsString(String contents,
      {io.FileMode mode = io.FileMode.write,
      Encoding encoding = utf8,
      bool flush = false}) async {
    writeAsBytesSync(encoding.encode(contents), mode: mode);
    return this;
  }

  void writeAsStringSync(String contents,
          {io.FileMode mode = io.FileMode.write,
          Encoding encoding = utf8,
          bool flush = false}) =>
      writeAsBytesSync(encoding.encode(contents), mode: mode);

  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    createSync();
    return this;
  }

  void createSync({bool recursive = false, bool exclusive = false}) {
    if (_e == null) _fs.writeFile(path, Uint8List(0));
  }

  Future<File> rename(String newPath) async {
    _need();
    final dest = WebFs.norm(newPath);
    _fs.moveFile(path, dest);
    return File(dest);
  }

  Future<File> copy(String newPath) async {
    final bytes = await _fs.load(path);
    final dest = WebFs.norm(newPath);
    _fs.writeFile(dest, Uint8List.fromList(bytes));
    return File(dest);
  }

  Future<File> delete({bool recursive = false}) async {
    deleteSync();
    return this;
  }

  void deleteSync({bool recursive = false}) {
    _need();
    _fs.deleteFile(path);
  }

  Stream<List<int>> openRead([int? start, int? end]) => Stream.fromFuture(
      _fs.load(path).then((b) => b.sublist(start ?? 0, end)));
}

class Directory extends FileSystemEntity {
  Directory(super.path);

  static Directory get systemTemp => Directory('/tmp');
  static Directory get current => Directory('/');

  @override
  Directory get absolute => this;

  Future<bool> exists() async => existsSync();
  bool existsSync() => _fs.dirExists(path);

  Future<Directory> create({bool recursive = false}) async {
    createSync(recursive: recursive);
    return this;
  }

  void createSync({bool recursive = false}) => _fs.mkdirs(path);

  Future<Directory> createTemp([String? prefix]) async {
    final d = Directory(
        '$path/${prefix ?? ''}${DateTime.now().microsecondsSinceEpoch}');
    d.createSync();
    return d;
  }

  Future<Directory> rename(String newPath) async {
    final dest = WebFs.norm(newPath);
    _fs.moveTree(path, dest);
    return Directory(dest);
  }

  Future<Directory> delete({bool recursive = false}) async {
    deleteSync(recursive: recursive);
    return this;
  }

  void deleteSync({bool recursive = false}) => _fs.deleteTree(path);

  List<FileSystemEntity> listSync(
      {bool recursive = false, bool followLinks = true}) {
    final prefix = path == '/' ? '/' : '$path/';
    final out = <FileSystemEntity>[];
    final seenDirs = <String>{};
    for (final k in _fs.files.keys) {
      if (!k.startsWith(prefix)) continue;
      final rest = k.substring(prefix.length);
      final slash = rest.indexOf('/');
      if (slash < 0) {
        out.add(File(k));
      } else if (recursive) {
        out.add(File(k));
      }
      if (slash >= 0) seenDirs.add('$prefix${rest.substring(0, slash)}');
    }
    for (final d in _fs.dirs) {
      if (!d.startsWith(prefix)) continue;
      final rest = d.substring(prefix.length);
      if (rest.isEmpty) continue;
      final slash = rest.indexOf('/');
      if (slash < 0 || recursive) seenDirs.add(d);
      if (slash >= 0) seenDirs.add('$prefix${rest.substring(0, slash)}');
    }
    if (recursive) {
      // every intermediate directory under a file
      for (final k in _fs.files.keys.where((k) => k.startsWith(prefix))) {
        var cur = WebFs.parentOf(k);
        while (cur.length > prefix.length) {
          seenDirs.add(cur);
          cur = WebFs.parentOf(cur);
        }
      }
    }
    out.addAll(seenDirs.map(Directory.new));
    return out;
  }

  Stream<FileSystemEntity> list(
          {bool recursive = false, bool followLinks = true}) =>
      Stream.fromIterable(listSync(recursive: recursive));
}
