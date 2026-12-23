import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/named_folder.dart';
import 'package:abelnotes/core/vault/sealed_sink.dart';

/// What a batch came to. [failed]: still in their old form.
typedef ConvertResult = ({int converted, int failed, String? error});

/// Marks the temporary files below; a crash leaves one at most per batch.
const convertSuffix = '.vault.tmp';

/// Below this a file is turned over in memory, above it segment by segment.
const _inMemory = 4 * LocalVault.segmentLength;

/// A file to turn over: where it is and where it goes.
typedef Turn = (String from, String to);

/// The files of [args].$1 not yet in the wanted form ($2: sealed). Reads five
/// bytes of each. For a background isolate, like everything here.
List<Turn> vaultPending((List<String>, bool) args) {
  final (roots, seal) = args;
  final out = <Turn>[];
  for (final root in roots) {
    final List<FileSystemEntity> found;
    try {
      found = switch (FileSystemEntity.typeSync(root)) {
        FileSystemEntityType.file => [File(root)],
        FileSystemEntityType.directory =>
          Directory(root).listSync(recursive: true, followLinks: false),
        _ => const [],
      };
    } catch (_) {
      continue; // swapped away while listing: the next look finds it
    }
    for (final e in found) {
      if (e is! File) continue;
      if (e.path.endsWith(convertSuffix)) {
        _dropStale(e);
        continue;
      }
      if (e.path.endsWith('.tmp')) continue;
      try {
        // A root may be a file itself.
        final to = e.path == root
            ? root
            : p.join(
                root, NamedFolder.converted(p.relative(e.path, from: root), seal));
        if (to != e.path || _isSealed(e) != seal) out.add((e.path, to));
      } catch (_) {}
    }
  }
  return out;
}

void _dropStale(File f) {
  try {
    if (DateTime.now().difference(f.lastModifiedSync()).inMinutes >= 10) {
      f.deleteSync();
    }
  } catch (_) {}
}

bool _isSealed(File f) {
  final r = f.openSync();
  try {
    return LocalVault.isSealed(r.readSync(5));
  } finally {
    r.closeSync();
  }
}

/// Rewrites each file of [args].$1 sealed or in the clear ($2), keeping its
/// date: the search index goes by it. The new copy is written beside the old
/// one, read back and only then put in its place.
ConvertResult vaultConvert((List<Turn>, bool) args) {
  final (paths, seal) = args;
  var converted = 0, failed = 0;
  String? error;
  for (final (path, to) in paths) {
    final f = File(path);
    final tmp = File('$to.${Random().nextInt(1 << 31)}$convertSuffix');
    try {
      if (!f.existsSync()) continue;
      final before = f.statSync();
      if (path != to && File(to).existsSync()) {
        // Written again meanwhile, or a crash between the last two steps.
        // Files with such names never change, so either copy will do.
        f.deleteSync();
        converted++;
        continue;
      }
      if (path == to && _isSealed(f) == seal) continue;
      // The name of a folder in between may change too.
      final moves = p.dirname(to) != p.dirname(path);
      if (moves) Directory(p.dirname(to)).createSync(recursive: true);
      if (_isSealed(f) == seal) {
        f.renameSync(to);
        if (moves) _dropEmpty(p.dirname(path));
        converted++;
        continue;
      }
      if (before.size <= _inMemory) {
        _small(f, tmp, seal);
      } else {
        _large(f, tmp, seal);
      }
      tmp.setLastModifiedSync(before.modified);
      // Saved, replaced or deleted meanwhile: that one counts, not ours.
      final now = f.statSync();
      if (now.type == FileSystemEntityType.notFound) continue;
      if (now.size != before.size || now.modified != before.modified) {
        failed++;
        continue;
      }
      tmp.renameSync(to);
      if (path != to) f.deleteSync();
      if (moves) _dropEmpty(p.dirname(path));
      converted++;
    } on PathNotFoundException {
      continue; // the notebook was deleted or swapped
    } on LocalVaultDamagedException {
      continue; // nothing in it to turn over; whoever reads it recovers
    } catch (e) {
      failed++;
      error ??= '${e.runtimeType}';
    } finally {
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (_) {}
    }
  }
  return (converted: converted, failed: failed, error: error);
}

/// Removes [dir] if nothing is left in it.
void _dropEmpty(String dir) {
  try {
    Directory(dir).deleteSync();
  } catch (_) {}
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void _small(File f, File tmp, bool seal) {
  final old = f.readAsBytesSync();
  final next = seal ? LocalVault.sealAlways(old) : LocalVault.open(old);
  tmp.writeAsBytesSync(next, flush: true);
  final back = tmp.readAsBytesSync();
  if (!_same(seal ? LocalVault.open(back) : back, seal ? old : next)) {
    throw const FileSystemException('read back differently');
  }
}

/// Calls [each] with every piece of sealed [f], opened.
void _openPieces(File f, void Function(Uint8List) each) {
  final r = f.openSync();
  try {
    final size = r.lengthSync();
    final head = r.readSync(LocalVault.headLength);
    const full = LocalVault.segmentLength + LocalVault.tagLength;
    final body = size - LocalVault.headLength;
    final segments = (body + full - 1) ~/ full;
    final padded = body - segments * LocalVault.tagLength;
    Uint8List piece(int i) {
      r.setPositionSync(LocalVault.headLength + i * full);
      final b = r.readSync(min(full, body - i * full));
      if (b.length < LocalVault.tagLength) {
        throw const LocalVaultDamagedException();
      }
      return LocalVault.openSegment(b, head, i, i == segments - 1);
    }

    if (segments <= 0) throw const LocalVaultDamagedException();
    var left = LocalVault.trueLength(piece(segments - 1), padded);
    for (var i = 0; left > 0; i++) {
      final b = piece(i);
      final n = min(left, b.length);
      each(Uint8List.sublistView(b, 0, n));
      left -= n;
    }
  } finally {
    r.closeSync();
  }
}

void _large(File f, File tmp, bool seal) {
  if (!seal) {
    final w = tmp.openSync(mode: FileMode.write);
    try {
      _openPieces(f, w.writeFromSync);
      w.flushSync();
    } finally {
      w.closeSync();
    }
    return; // every piece was authenticated on the way
  }
  final sink = SealedSink(tmp.path);
  final r = f.openSync();
  try {
    for (;;) {
      final piece = r.readSync(LocalVault.segmentLength);
      if (piece.isEmpty) break;
      sink.add(piece);
    }
    sink.close();
  } finally {
    sink.abandon();
    r.closeSync();
  }
  final again = f.openSync();
  try {
    _openPieces(tmp, (piece) {
      if (!_same(piece, again.readSync(piece.length))) {
        throw const FileSystemException('read back differently');
      }
    });
    if (again.positionSync() != again.lengthSync()) {
      throw const FileSystemException('read back short');
    }
  } finally {
    again.closeSync();
  }
}
