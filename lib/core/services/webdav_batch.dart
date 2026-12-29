import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:abelnotes/core/platform/zip_entry.dart';

/// A store that can serve many small files in one request. Callers with a lot
/// to move keep this many calls in flight, so that there is something to join.
abstract interface class BatchingStore {
  Future<int> parallelCalls();
}

/// Calls to keep in flight on [store] for [count] files.
Future<int> parallelCallsFor(Object store, int count) async {
  if (count < 8 || store is! BatchingStore) return 6;
  return store.parallelCalls();
}

/// Joins small uploads and page downloads asked for at the same moment into
/// one request each, where the server is a Nextcloud that can: on those most
/// of a small file's time is the request, not its bytes. Design and numbers:
/// lib/core/sync/README.md, "Many files in one request".
///
/// Both calls answer null when the file has to go by itself: nothing to join
/// it with, a server without the feature, a batch that failed.
class WebDavBatch {
  WebDavBatch({
    required this.send,
    required this.davRoot,
    required this.filesUrl,
    required this.authHeaders,
    required this.serverUrl,
  });

  final Future<http.Response> Function(http.BaseRequest request, int bytes)
      send;
  final String serverUrl;

  /// `<server>/remote.php/dav`, and the encoded URL of a path in the files.
  final String davRoot;
  final String Function(String path) filesUrl;
  final Map<String, String> authHeaders;

  /// How long a file waits for others: a blink when nothing else is going
  /// on, longer in the middle of a long transfer, whose calls come back a
  /// few at a time. Never more than it takes for a batch to fill.
  static const _tick = Duration(milliseconds: 10);
  static const _amongBatches = Duration(milliseconds: 100);
  static const _amongUploads = Duration(seconds: 1);

  int _uploads = 0;

  /// Wraps a whole upload, of which [put] may be only the first step.
  Future<T> uploading<T>(Future<T> Function() upload) async {
    _uploads++;
    try {
      return await upload();
    } finally {
      _uploads--;
    }
  }

  /// Fewer than this go one by one: a batch costs about as much as two.
  static const _minFiles = 3;
  static const _maxFiles = 24;
  static const maxFileBytes = 1024 * 1024;
  static const _maxBatchBytes = 6 * 1024 * 1024;
  static const _maxBatches = 3;

  /// After failures on a server that claims support (a proxy with a small
  /// body limit, say), files go one by one for a while.
  static const _maxFailures = 2;
  static const _pause = Duration(minutes: 10);

  Future<({bool put, bool get})>? _support;
  ({bool put, bool get}) _known = (put: false, get: false);
  int _failures = 0;
  DateTime? _pausedUntil;

  bool get _paused {
    final until = _pausedUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  Future<bool> ready() async {
    final s = await (_support ??= _ask());
    _known = s;
    return (s.put || s.get) && !_paused;
  }

  Future<({bool put, bool get})> _ask() async {
    try {
      final r = await send(
          http.Request('GET',
              Uri.parse('$serverUrl/ocs/v2.php/cloud/capabilities?format=json'))
            ..headers.addAll({...authHeaders, 'OCS-APIRequest': 'true'}),
          0);
      if (r.statusCode != 200) return (put: false, get: false);
      final data = jsonDecode(utf8.decode(r.bodyBytes))['ocs']['data'] as Map;
      final dav = (data['capabilities'] as Map)['dav'];
      final major = (data['version'] as Map)['major'];
      return (
        put: dav is Map && dav['bulkupload'] == '1.0',
        // Folders as a zip of chosen files: Nextcloud 31.
        get: major is int && major >= 31,
      );
    } on TypeError {
      return (put: false, get: false); // not a Nextcloud answer
    } on FormatException {
      return (put: false, get: false);
    } catch (_) {
      _support = null; // no network: ask again next time
      return (put: false, get: false);
    }
  }

  late final _puts = _Queue<Uint8List, String>(_sendPuts, _done, () => _uploads);
  late final _gets = _Queue<void, Uint8List>(_sendGets, _done, () => 0);

  /// Writes [data] at [path], whatever is there; the server checks its MD5.
  /// Answers its version.
  Future<String?> put(String path, Uint8List data) async {
    if (!_known.put ||
        _paused ||
        data.isEmpty ||
        data.length > maxFileBytes ||
        !_headerSafe.hasMatch(path)) {
      return null;
    }
    return _puts.add('', path, data, data.length);
  }

  Future<Uint8List?> get(String path) async {
    if (!_known.get || _paused || !path.endsWith('.json')) return null;
    return _gets.add(
        path.substring(0, path.lastIndexOf('/') + 1), path, null, 0);
  }

  static final _headerSafe = RegExp(r'^[\x21-\x7E]+$');

  Future<Map<String, String>> _sendPuts(
      String _, Map<String, Uint8List> files) async {
    const boundary = 'abelnotes-batch';
    final body = BytesBuilder(copy: false);
    files.forEach((path, data) {
      body
        ..add(utf8.encode('--$boundary\r\n'
            'X-File-Path: $path\r\n'
            'X-File-MD5: ${md5.convert(data)}\r\n'
            'Content-Length: ${data.length}\r\n\r\n'))
        ..add(data)
        ..add(utf8.encode('\r\n'));
    });
    body.add(utf8.encode('--$boundary--\r\n'));
    final bytes = body.takeBytes();
    final r = await send(
        http.Request('POST', Uri.parse('$davRoot/bulk'))
          ..headers.addAll({
            ...authHeaders,
            'Content-Type': 'multipart/related; boundary=$boundary',
          })
          ..bodyBytes = bytes,
        bytes.length);
    if (r.statusCode != 200) throw http.ClientException('bulk ${r.statusCode}');
    final answer = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    return {
      for (final path in files.keys)
        if (answer[path] case {'error': false, 'etag': final String etag})
          path: etag.replaceAll('"', ''),
    };
  }

  Future<Map<String, Uint8List>> _sendGets(
      String dir, Map<String, void> files) async {
    final names = [for (final p in files.keys) p.substring(dir.length)];
    final url = Uri.parse(filesUrl(dir)).replace(
        queryParameters: {'accept': 'zip', 'files': jsonEncode(names)});
    final r = await send(
        http.Request('GET', url)..headers.addAll(authHeaders), _maxBatchBytes);
    if (r.statusCode != 200) throw http.ClientException('zip ${r.statusCode}');
    final out = <String, Uint8List>{};
    final busy = Stopwatch()..start();
    for (final f in ZipDecoder().decodeBytes(r.bodyBytes).files) {
      final data = await unpackedEntry(f);
      // A damaged or cut download is refused here.
      if (getCrc32(data) != f.crc32) throw const FormatException('zip CRC');
      // Not `f.size`: 0 here, the server writes sizes after each file.
      // A copy: the data can be a view of the whole answer.
      if (data.isNotEmpty) out['$dir${f.name}'] = Uint8List.fromList(data);
      if (busy.elapsedMilliseconds > 6) {
        await Future<void>.delayed(Duration.zero); // let a frame through
        busy.reset();
      }
    }
    return out;
  }

  void _done(bool ok) {
    if (ok) {
      _failures = 0;
    } else if (++_failures >= _maxFailures) {
      _failures = 0;
      _pausedUntil = DateTime.now().add(_pause);
    }
  }
}

class _Waiting<I, O> {
  _Waiting(this.path, this.input, this.bytes);
  final String path;
  final I input;
  final int bytes;
  final reply = Completer<O?>();
}

/// Holds calls until enough are there to go together, or nobody else is
/// expected, and sends those of one group in one request.
class _Queue<I, O> {
  _Queue(this._send, this._done, this._callers);

  final Future<Map<String, O>> Function(String group, Map<String, I> files)
      _send;
  final void Function(bool ok) _done;

  /// Calls under way, waiting here or not: the others come back for more.
  final int Function() _callers;
  final _waiting = <String, List<_Waiting<I, O>>>{};
  final _pending = <String, Future<O?>>{};
  int _running = 0;
  Timer? _timer;
  DateTime _since = DateTime(0), _lastEnd = DateTime(0);

  bool get _due {
    final n = _waiting.values.fold(0, (n, l) => n + l.length);
    if (n >= WebDavBatch._maxFiles) return true;
    final now = DateTime.now();
    final patience = _callers() > n
        ? WebDavBatch._amongUploads
        : _running > 0 || now.difference(_lastEnd) < WebDavBatch._amongUploads
            ? WebDavBatch._amongBatches
            : WebDavBatch._tick;
    return now.difference(_since) >= patience;
  }

  Future<O?> add(String group, String path, I input, int bytes) async {
    final before = _pending[path];
    if (before != null) {
      // Same file twice: after the first one, never beside it.
      await before;
      return null;
    }
    final w = _Waiting<I, O>(path, input, bytes);
    _pending[path] = w.reply.future;
    if (_waiting.isEmpty) _since = DateTime.now();
    (_waiting[group] ??= []).add(w);
    _timer ??= Timer(WebDavBatch._tick, _flush);
    try {
      return await w.reply.future;
    } finally {
      _pending.remove(path);
    }
  }

  void _flush() {
    _timer = null;
    if (!_due) {
      _timer = Timer(WebDavBatch._tick, _flush);
      return;
    }
    while (_waiting.isNotEmpty && _running < WebDavBatch._maxBatches) {
      final group = _waiting.keys.first;
      final all = _waiting[group]!;
      final take = <_Waiting<I, O>>[];
      var size = 0;
      // A last one or two join this batch instead of going alone.
      bool room() =>
          take.length < WebDavBatch._maxFiles ||
          all.length < WebDavBatch._minFiles;
      while (all.isNotEmpty &&
          room() &&
          (take.isEmpty ||
              size + all.first.bytes <= WebDavBatch._maxBatchBytes)) {
        size += all.first.bytes;
        take.add(all.removeAt(0));
      }
      if (all.isEmpty) _waiting.remove(group);
      if (take.length < WebDavBatch._minFiles) {
        for (final w in take) {
          w.reply.complete(null);
        }
        continue;
      }
      _running++;
      unawaited(_run(group, take));
    }
  }

  Future<void> _run(String group, List<_Waiting<I, O>> files) async {
    Map<String, O> got = const {};
    try {
      got = await _send(group, {for (final w in files) w.path: w.input});
      _done(got.isNotEmpty);
    } catch (e) {
      debugPrint('[WebDAV] batch of ${files.length} failed, one by one: $e');
      _done(false);
    }
    _running--;
    _lastEnd = DateTime.now();
    for (final w in files) {
      w.reply.complete(got[w.path]);
    }
    if (_waiting.isNotEmpty) _timer ??= Timer(WebDavBatch._tick, _flush);
  }
}
