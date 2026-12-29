import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:abelnotes/core/platform/io.dart';

/// The app's other windows (Android and Linux run one Flutter engine per
/// window). Answers as if this were the only window wherever there is no such
/// platform side, so single-window platforms behave as before.
class AppWindows {
  static const _channel = MethodChannel('abelnotes/windows');

  /// What [saved] carries besides notebook ids: things every window shows.
  static const settings = 'app:settings', library = 'app:library', tray = 'app:tray';

  static bool _started = false;
  static bool get supported => _started;

  /// Called once by main, before anything asks for the other windows.
  static void start() {
    if (_started || kIsWeb || !(Platform.isAndroid || Platform.isLinux)) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'saved' when call.arguments is String:
          _saved.add(call.arguments as String);
        case 'close':
          return await beforeClose?.call() ?? true;
      }
      return null;
    });
  }

  static Future<T?> _call<T>(String method, [Object? arg]) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<T>(method, arg);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Marks [notebookId] as open here; false when another window has it.
  static Future<bool> claim(String notebookId) async =>
      await _call<bool>('claim', notebookId) ?? true;

  static Future<void> release(String notebookId) =>
      _call<void>('release', notebookId);

  static Future<bool> heldElsewhere(String notebookId) async =>
      await _call<bool>('heldElsewhere', notebookId) ?? false;

  /// Only one window runs the library's background sync and the work that goes
  /// through every file.
  static Future<bool> isLeader() async => await _call<bool>('isLeader') ?? true;

  /// A new window, on [notebookId] when given.
  static Future<void> openInNewWindow([String? notebookId]) =>
      _call<bool>('openInNewWindow', notebookId);

  static final _saved = StreamController<String>.broadcast();

  /// Notebooks another window just saved to disk, or one of the names above.
  static Stream<String> get saved => _saved.stream;

  /// Tells the other windows [what] changed on disk.
  static Future<void> notifySaved(String what) =>
      _call<void>('notifySaved', what);

  /// The notebook this window was opened for, once.
  static Future<String?> takeLaunchNotebook() =>
      _call<String>('takeLaunchNotebook');

  /// Set by the open editor: puts everything on disk before the window goes
  /// (Linux). False keeps the window open.
  static Future<bool> Function()? beforeClose;
}

/// A notebook that another window of the app has open.
class NotebookOpenElsewhereException implements Exception {
  @override
  String toString() =>
      'NotebookOpenElsewhereException: notebook is open in another window';
}
