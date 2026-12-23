import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:abelnotes/core/platform/app_dirs.dart';
import 'package:abelnotes/core/platform/io.dart';

/// On phones the file picker, the camera, sharing and exports leave readable
/// copies of notes in the app's temporary folder. On desktop that folder is
/// everyone's and the picker hands out the original file: nothing to do there.
class TempCopies {
  static bool get _ownTemp =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Deletes the copies at [paths], already read into memory.
  static Future<void> drop(Iterable<String?> paths) async {
    if (!_ownTemp) return;
    await dropIn((await getTemporaryDirectory()).path, paths);
  }

  /// At launch: deletes what earlier runs left. Files younger than [age] stay,
  /// they can be a share that is starting the app.
  static Future<void> sweep() async {
    if (!_ownTemp) return;
    await sweepIn((await getTemporaryDirectory()).path);
  }

  @visibleForTesting
  static Future<void> dropIn(String temp, Iterable<String?> paths) async {
    for (final path in paths) {
      if (path == null || !p.isWithin(temp, path)) continue;
      await _delete(File(path));
    }
  }

  @visibleForTesting
  static Future<void> sweepIn(String temp,
      {Duration age = const Duration(minutes: 10)}) async {
    final limit = DateTime.now().subtract(age);
    try {
      await for (final e in Directory(temp).list(recursive: true, followLinks: false)) {
        // The PDF engine's downloaded fonts: no notes in there.
        if (e is! File || p.split(p.relative(e.path, from: temp)).first == 'pdfrx.fonts') {
          continue;
        }
        // `changed`, not `modified`: a copy may carry the original's date.
        if ((await e.stat()).changed.isBefore(limit)) await _delete(e);
      }
    } catch (e) {
      debugPrint('[TempCopies] sweep stopped: ${e.runtimeType}');
    }
  }

  static Future<void> _delete(File f) async {
    try {
      await f.delete();
    } catch (e) {
      debugPrint('[TempCopies] not deleted: ${e.runtimeType}');
    }
  }
}
