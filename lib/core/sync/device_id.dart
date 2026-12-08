// This install's device tag: 8 base-36 characters, kept in prefs so chunk
// names (and later the live-collaboration session) name one install.
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/sync/stroke_ops.dart';

class DeviceId {
  static const prefKey = 'sync_device_id';
  static final _valid = RegExp(r'^[0-9a-z]{8}$');

  /// Null until [load] ran (tests): each SyncService then draws its own.
  static String? loaded;

  /// Reads the stored tag, or stores a new one. Never throws.
  static Future<String> load() async {
    if (loaded != null) return loaded!;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(prefKey);
      if (stored != null && _valid.hasMatch(stored)) return loaded = stored;
      final tag = newDeviceTag();
      await prefs.setString(prefKey, tag);
      return loaded = tag;
    } catch (_) {
      return loaded = newDeviceTag(); // no prefs: this run only
    }
  }

  static void resetForTest() => loaded = null;
}
