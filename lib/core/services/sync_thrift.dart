import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether background polling should slow down: metered network or the OS
/// battery saver. Android and iOS answer over a platform channel; desktop
/// and any channel failure answer "no".
class SyncThrift {
  SyncThrift._();

  static const _channel = MethodChannel('abelnotes/sync_thrift');
  static const _maxAge = Duration(seconds: 30);

  static bool _thrifty = false;
  static DateTime _checkedAt = DateTime.fromMillisecondsSinceEpoch(0);
  static bool _inFlight = false;
  static bool _known = false;

  /// Last known answer. Call [refresh] to update it.
  static bool get thrifty => _thrifty;

  /// Whether to download what nobody asked for yet: on a phone only once the
  /// system said the network is unmetered and the battery saver is off.
  static Future<bool> canDownloadAhead() async {
    if (kIsWeb) return false;
    await refresh();
    final phone = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return !phone || (_known && !_thrifty);
  }

  static Future<void> refresh() async {
    if (_inFlight) return;
    if (DateTime.now().difference(_checkedAt) < _maxAge) return;
    if (kIsWeb ||
        !(defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return;
    }
    _inFlight = true;
    try {
      final r = await _channel.invokeMapMethod<String, Object?>('state');
      _thrifty = r?['metered'] == true || r?['lowPower'] == true;
      _known = r != null;
    } catch (_) {
      _thrifty = false;
      _known = false;
    } finally {
      _checkedAt = DateTime.now();
      _inFlight = false;
    }
  }
}
