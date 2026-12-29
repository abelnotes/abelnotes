import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'package:abelnotes/core/platform/app_dirs.dart';

/// Preferences that several windows (engines) of one process can write. The
/// desktop plugin keeps a copy in memory and writes the whole file from it,
/// so the window that writes last would undo what the others stored. Here
/// every write starts from the file. Same file and format as the plugin's.
class SharedFilePrefs extends SharedPreferencesStorePlatform {
  SharedFilePrefs(this.file);

  final File file;

  /// Before the first `SharedPreferences.getInstance`.
  static Future<void> install() async {
    if (!Platform.isLinux) return;
    final dir = await getApplicationSupportDirectory();
    SharedPreferencesStorePlatform.instance =
        SharedFilePrefs(File(p.join(dir.path, 'shared_preferences.json')));
  }

  Map<String, Object> _read() {
    if (!file.existsSync()) return {};
    final text = file.readAsStringSync();
    if (text.isEmpty) return {};
    return (jsonDecode(text) as Map).cast<String, Object>();
  }

  /// Held for one read and one write. A crash can leave the lock behind:
  /// after [_patience] it is nobody's.
  static const _patience = Duration(seconds: 2);
  T _locked<T>(T Function() body) {
    final lock = File('${file.path}.lock');
    final waited = Stopwatch()..start();
    while (true) {
      try {
        lock.createSync(recursive: true, exclusive: true);
        break;
      } on FileSystemException {
        if (waited.elapsed > _patience) break;
        sleep(const Duration(milliseconds: 1));
      }
    }
    try {
      return body();
    } finally {
      try {
        lock.deleteSync();
      } on FileSystemException {
        // Taken over by who waited too long.
      }
    }
  }

  bool _change(void Function(Map<String, Object> all) change) => _locked(() {
        try {
          final all = _read();
          change(all);
          final tmp = File('${file.path}.tmp')
            ..writeAsStringSync(jsonEncode(all));
          tmp.renameSync(file.path);
          return true;
        } catch (e) {
          debugPrint('[Prefs] not saved: $e');
          return false;
        }
      });

  static bool _in(PreferencesFilter f, String key) =>
      key.startsWith(f.prefix) && (f.allowList?.contains(key) ?? true);

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      _change((all) => all[key] = value);

  @override
  Future<bool> remove(String key) async => _change((all) => all.remove(key));

  @override
  Future<bool> clear() =>
      clearWithParameters(ClearParameters(filter: PreferencesFilter(prefix: 'flutter.')));

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) async =>
      _change((all) => all.removeWhere((k, _) => _in(parameters.filter, k)));

  @override
  Future<Map<String, Object>> getAll() =>
      getAllWithParameters(GetAllParameters(filter: PreferencesFilter(prefix: 'flutter.')));

  @override
  Future<Map<String, Object>> getAllWithParameters(
          GetAllParameters parameters) async =>
      _read()..removeWhere((k, _) => !_in(parameters.filter, k));
}
