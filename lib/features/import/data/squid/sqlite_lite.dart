import 'dart:convert';
import 'dart:typed_data';

/// Minimal read-only SQLite reader, enough for Squid Notes databases: small
/// rowid tables, no overflow pages, no index pages needed.
///
/// Pure Dart (no FFI) so it works on every platform including web. Every
/// malformed or truncated input surfaces as a [FormatException].
class SqliteLite {
  /// Parses the file header and `sqlite_master`. Throws [FormatException]
  /// when [bytes] is not a readable SQLite database.
  ///
  /// A table with more than [maxRows] rows is rejected, as is a page that
  /// claims more cells than fit in it.
  SqliteLite(Uint8List bytes, {int maxRows = 1000000})
      : _data = bytes,
        _maxRows = maxRows,
        _view = ByteData.sublistView(bytes) {
    _guard(() {
      const magic = 'SQLite format 3\u0000';
      if (bytes.length < 100 ||
          latin1.decode(bytes.sublist(0, 16), allowInvalid: true) != magic) {
        throw const FormatException('Not a SQLite database');
      }
      final raw = _view.getUint16(16);
      _pageSize = raw == 1 ? 65536 : raw;
      if (_pageSize < 512 || _pageSize & (_pageSize - 1) != 0) {
        throw const FormatException('Invalid SQLite page size');
      }
      _usable = _pageSize - bytes[20];
      if (_usable < 480) throw const FormatException('Invalid reserved size');
      for (final row in _readTree(1, null)) {
        if (row.length >= 5 && row[0] == 'table' && row[1] is String) {
          _schema[row[1] as String] = _TableInfo(
            row[3] is int ? row[3] as int : 0,
            row[4] is String ? row[4] as String : '',
          );
        }
      }
    });
  }

  final Uint8List _data;
  final ByteData _view;
  final int _maxRows;
  late final int _pageSize;
  late final int _usable;
  final Map<String, _TableInfo> _schema = {};

  /// Rows of table [name] keyed by column name; `[]` when the table does not
  /// exist. Values are `int`, `double`, `String`, `Uint8List` or `null`.
  List<Map<String, Object?>> table(String name) {
    final info = _schema[name];
    if (info == null) return const [];
    return _guard(() {
      final cols = _columns(info.sql);
      final aliasIdx = _rowidAlias(info.sql);
      final out = <Map<String, Object?>>[];
      for (final r in _readTree(info.rootPage, aliasIdx)) {
        final m = <String, Object?>{};
        for (var i = 0; i < cols.length; i++) {
          m[cols[i]] = i < r.length ? r[i] : null;
        }
        out.add(m);
      }
      return out;
    });
  }

  T _guard<T>(T Function() body) {
    try {
      return body();
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Corrupt SQLite database: $e');
    }
  }

  /// All records of the table b-tree at [rootPage]. [rowidCol] is the index
  /// of an INTEGER PRIMARY KEY column stored as null that takes the rowid.
  List<List<Object?>> _readTree(int rootPage, int? rowidCol) {
    final rows = <List<Object?>>[];
    final seen = <int>{};
    void walk(int page) {
      if (page < 1 || page * _pageSize > _data.length) {
        throw const FormatException('Page out of range');
      }
      if (!seen.add(page) || seen.length > 100000) {
        throw const FormatException('Cyclic or oversized b-tree');
      }
      final base = (page - 1) * _pageSize;
      final h = base + (page == 1 ? 100 : 0);
      final type = _data[h];
      final cells = _view.getUint16(h + 3);
      if (cells > (_pageSize - 8) ~/ 2) {
        throw const FormatException('Cell count exceeds page');
      }
      if (type == 0x0d) {
        for (var i = 0; i < cells; i++) {
          var p = base + _view.getUint16(h + 8 + i * 2);
          final size = _varint(p);
          p += size.$2;
          final rowid = _varint(p);
          p += rowid.$2;
          if (size.$1 > _usable - 35) {
            throw const FormatException('Overflow pages are unsupported');
          }
          if (p + size.$1 > base + _pageSize) {
            throw const FormatException('Cell exceeds page');
          }
          final rec = _record(p, size.$1);
          if (rowidCol != null &&
              rowidCol < rec.length &&
              rec[rowidCol] == null) {
            rec[rowidCol] = rowid.$1;
          }
          rows.add(rec);
          if (rows.length > _maxRows) {
            throw const FormatException('Too many rows');
          }
        }
      } else if (type == 0x05) {
        for (var i = 0; i < cells; i++) {
          final p = base + _view.getUint16(h + 12 + i * 2);
          walk(_view.getUint32(p));
        }
        walk(_view.getUint32(h + 8));
      } else {
        throw FormatException('Unsupported b-tree page type $type');
      }
    }

    walk(rootPage);
    return rows;
  }

  (int, int) _varint(int p) {
    var v = 0;
    for (var i = 0; i < 9; i++) {
      final b = _data[p + i];
      if (i == 8) return ((v << 8) | b, 9);
      v = (v << 7) | (b & 0x7F);
      if (b < 0x80) return (v, i + 1);
    }
    throw const FormatException('Bad varint');
  }

  List<Object?> _record(int start, int length) {
    final end = start + length;
    final hdr = _varint(start);
    var p = start + hdr.$2;
    final hdrEnd = start + hdr.$1;
    if (hdrEnd > end) throw const FormatException('Bad record header');
    final types = <int>[];
    while (p < hdrEnd) {
      final t = _varint(p);
      types.add(t.$1);
      p += t.$2;
    }
    var o = hdrEnd;
    final vals = <Object?>[];
    for (final t in types) {
      final n = _serialSize(t);
      if (o + n > end) throw const FormatException('Record truncated');
      vals.add(_value(t, o, n));
      o += n;
    }
    return vals;
  }

  int _serialSize(int t) {
    if (t < 12) {
      const sizes = [0, 1, 2, 3, 4, 6, 8, 8, 0, 0];
      if (t >= sizes.length) throw FormatException('Bad serial type $t');
      return sizes[t];
    }
    return (t - (t.isEven ? 12 : 13)) ~/ 2;
  }

  Object? _value(int t, int o, int n) {
    switch (t) {
      case 0:
        return null;
      case 8:
        return 0;
      case 9:
        return 1;
      case 7:
        return _view.getFloat64(o);
      case >= 1 && <= 6:
        return _signed(o, n);
      default:
        final bytes = Uint8List.fromList(_data.sublist(o, o + n));
        return t.isEven ? bytes : utf8.decode(bytes, allowMalformed: true);
    }
  }

  int _signed(int o, int n) {
    // Big-endian two's complement; avoids getInt64 (unsupported on web).
    var v = 0;
    for (var i = 0; i < n; i++) {
      v = v * 256 + _data[o + i];
    }
    if (_data[o] & 0x80 != 0) v -= _pow256(n);
    return v;
  }

  int _pow256(int n) {
    var r = 1;
    for (var i = 0; i < n; i++) {
      r *= 256;
    }
    return r;
  }

  /// Column names from a `CREATE TABLE` statement.
  List<String> _columns(String sql) =>
      _columnDefs(sql).map((d) => _firstToken(d)).toList();

  /// Index of the `INTEGER PRIMARY KEY` column, if any.
  int? _rowidAlias(String sql) {
    final defs = _columnDefs(sql);
    for (var i = 0; i < defs.length; i++) {
      if (RegExp(r'\binteger\s+primary\s+key\b', caseSensitive: false)
          .hasMatch(defs[i])) {
        return i;
      }
    }
    return null;
  }

  List<String> _columnDefs(String sql) {
    final open = sql.indexOf('(');
    final close = sql.lastIndexOf(')');
    if (open < 0 || close <= open) {
      throw const FormatException('Unparseable CREATE TABLE');
    }
    final defs = <String>[];
    var depth = 0;
    var start = open + 1;
    String? quote;
    for (var i = open + 1; i < close; i++) {
      final c = sql[i];
      if (quote != null) {
        if (c == quote) quote = null;
      } else if (c == '"' || c == "'" || c == '`') {
        quote = c;
      } else if (c == '[') {
        quote = ']';
      } else if (c == '(') {
        depth++;
      } else if (c == ')') {
        depth--;
      } else if (c == ',' && depth == 0) {
        defs.add(sql.substring(start, i).trim());
        start = i + 1;
      }
    }
    defs.add(sql.substring(start, close).trim());
    const constraints = {'primary', 'unique', 'check', 'foreign', 'constraint'};
    return defs
        .where((d) =>
            d.isNotEmpty &&
            !constraints.contains(d.split(RegExp(r'\s+')).first.toLowerCase()))
        .toList();
  }

  String _firstToken(String def) {
    final m =
        RegExp(r'''^(?:"([^"]*)"|`([^`]*)`|\[([^\]]*)\]|'([^']*)'|(\S+))''')
            .firstMatch(def);
    if (m == null) throw const FormatException('Bad column definition');
    return m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4) ?? m.group(5)!;
  }
}

class _TableInfo {
  const _TableInfo(this.rootPage, this.sql);
  final int rootPage;
  final String sql;
}
