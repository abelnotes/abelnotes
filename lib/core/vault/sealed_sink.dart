import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';

import 'package:abelnotes/core/vault/local_vault_io.dart';

/// A sealed file written piece by piece, one segment in memory at a time, so
/// its content never touches the disk in the clear. A ZIP encoder can write
/// into it. Native only, for background isolates: every call is synchronous.
class SealedSink extends OutputStreamBase {
  SealedSink(String path) : _f = File(path).openSync(mode: FileMode.write) {
    _f.writeFromSync(_head);
  }

  final RandomAccessFile _f;
  final _head = LocalVault.newHead();
  final _buf = Uint8List(LocalVault.segmentLength);
  int _used = 0, _index = 0, _length = 0;
  bool _closed = false;

  @override
  int get length => _length;

  void add(Uint8List bytes) {
    var from = 0;
    while (from < bytes.length) {
      final n = min(_buf.length - _used, bytes.length - from);
      _buf.setRange(_used, _used + n, bytes, from);
      _used += n;
      from += n;
      // A full one is never the last: an empty one follows if need be.
      if (_used == _buf.length) _put(false);
    }
    _length += bytes.length;
  }

  void _put(bool last) {
    _f.writeFromSync(LocalVault.sealSegment(
        Uint8List.sublistView(_buf, 0, _used), _head, _index++, last));
    _used = 0;
  }

  /// Ends the file and puts it on the disk.
  void close() {
    if (_closed) return;
    try {
      add(LocalVault.trailer(_length));
      _closed = true;
      _put(true);
      _f.flushSync();
    } finally {
      _f.closeSync();
    }
  }

  /// Gives up: the file stays cut short, for the caller to delete.
  void abandon() {
    if (_closed) return;
    _closed = true;
    _f.closeSync();
  }

  @override
  void flush() {}
  @override
  void writeByte(int value) => add(Uint8List(1)..[0] = value);
  @override
  void writeBytes(List<int> bytes, [int? len]) {
    final b = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    add(len == null ? b : Uint8List.sublistView(b, 0, len));
  }

  @override
  void writeInputStream(InputStreamBase stream) => add(stream.toUint8List());
  void _int(int v, void Function(ByteData) set, int size) {
    final d = ByteData(size);
    set(d);
    add(d.buffer.asUint8List());
  }

  @override
  void writeUint16(int value) =>
      _int(value, (d) => d.setUint16(0, value, Endian.little), 2);
  @override
  void writeUint32(int value) =>
      _int(value, (d) => d.setUint32(0, value, Endian.little), 4);
  @override
  void writeUint64(int value) =>
      _int(value, (d) => d.setUint64(0, value, Endian.little), 8);
}
