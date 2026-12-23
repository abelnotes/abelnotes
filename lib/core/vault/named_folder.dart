import 'package:path/path.dart' as p;

import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/core/vault/local_vault.dart';

/// A folder whose file names come from what the user imported, so they are
/// sealed like the files: a notebook's `assets/` and `sources/`, the tray's
/// `assets/`. Callers use the real names. A file has one name or the other
/// while the vault turns the folder over; its content never changes.
class NamedFolder {
  const NamedFolder(this.path);
  final String path;

  /// Folder names this applies to, for the vault's conversion.
  static const folders = {'assets', 'sources'};

  static String _each(String name, String Function(String) f) =>
      name.split('/').map(f).join('/');

  static String sealedName(String name) => _each(name, LocalVault.sealName);
  static String realName(String onDisk) => _each(onDisk, LocalVault.openName);

  String _at(String onDisk) => p.joinAll([path, ...onDisk.split('/')]);
  String _plain(String name) => _at(name);
  String _sealed(String name) => _at(sealedName(name));

  /// Where [name] is written now.
  File target(String name) =>
      File(LocalVault.sealing ? _sealed(name) : _plain(name));

  /// The same file under its other name, null when both are one.
  File? _other(String name) {
    final a = _plain(name), b = _sealed(name);
    return a == b ? null : File(LocalVault.sealing ? a : b);
  }

  /// [name] as it is on the disk, else where it would be.
  File file(String name) {
    final t = target(name);
    if (t.existsSync()) return t;
    final o = _other(name);
    return o != null && o.existsSync() ? o : t;
  }

  /// After writing [target]: one copy is enough.
  Future<void> dropOther(String name) async {
    final o = _other(name);
    if (o != null && await o.exists()) await o.delete();
  }

  Future<void> delete(String name) async {
    for (final f in [target(name), _other(name)]) {
      if (f != null && await f.exists()) await f.delete();
    }
  }

  /// Every finished file by its real name.
  Map<String, File> listSync() {
    final d = Directory(path);
    if (!d.existsSync()) return {};
    final out = <String, File>{};
    for (final e in d.listSync(recursive: true)) {
      if (e is! File || e.path.endsWith('.tmp')) continue;
      out[realName(p.split(p.relative(e.path, from: path)).join('/'))] = e;
    }
    return out;
  }

  /// [relative], a path below a store or the tray, with its name in the form
  /// asked for. Unchanged outside [folders].
  static String converted(String relative, bool seal) {
    final parts = p.split(relative);
    final at = parts.indexWhere(folders.contains);
    if (at < 0 || at == parts.length - 1) return relative;
    return p.joinAll([
      ...parts.take(at + 1),
      for (final n in parts.skip(at + 1))
        seal ? LocalVault.sealName(LocalVault.openName(n)) : LocalVault.openName(n)
    ]);
  }
}
