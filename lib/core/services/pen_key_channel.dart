import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Gestures a pen can send as key presses. Names match PenKeyBridge.kt.
enum PenGesture { doubleTap, swipeUp, swipeDown }

/// A known Android pen and the gestures it has.
@immutable
class GesturePen {
  const GesturePen(this.name, this.gestures);

  final String name;
  final Set<PenGesture> gestures;

  /// Null when [map] is no pen or has no gesture this build knows.
  static GesturePen? from(Object? map) {
    if (map is! Map) return null;
    final name = map['name'], list = map['gestures'];
    if (name is! String || list is! List) return null;
    final byName = PenGesture.values.asNameMap();
    final gestures = {for (final g in list) byName[g]}.nonNulls.toSet();
    return gestures.isEmpty ? null : GesturePen(name, gestures);
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'gestures': [for (final g in gestures) g.name],
      };

  @override
  bool operator ==(Object other) =>
      other is GesturePen && other.name == name && setEquals(other.gestures, gestures);

  @override
  int get hashCode => Object.hash(name, Object.hashAllUnordered(gestures));
}

/// Android-only: gestures of the pens listed in PenKeyBridge.kt.
/// Only the current registered editor owns the callback.
class PenKeyChannel {
  static const _channel = MethodChannel('abelnotes/pen_keys');
  static void Function(GesturePen, PenGesture)? _owner;
  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void register(void Function(GesturePen, PenGesture) callback) {
    if (!_supported) return;
    _owner = callback;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'gesture') return;
      final args = call.arguments;
      final pen = GesturePen.from(args);
      final gesture =
          args is Map ? PenGesture.values.asNameMap()[args['gesture']] : null;
      if (pen != null && gesture != null) _owner?.call(pen, gesture);
    });
    _invoke('attach');
  }

  static void unregister(void Function(GesturePen, PenGesture) callback) {
    if (!_supported || _owner != callback) return;
    _owner = null;
    _channel.setMethodCallHandler(null);
    _invoke('detach');
  }

  /// The known pen connected now, if any.
  static Future<GesturePen?> connectedPen() async =>
      _supported ? GesturePen.from(await _invoke('connectedPen')) : null;

  static Future<Object?> _invoke(String method) async {
    try {
      return await _channel.invokeMethod<Object?>(method);
    } on MissingPluginException {
      return null; // Tests have no bridge.
    }
  }
}
