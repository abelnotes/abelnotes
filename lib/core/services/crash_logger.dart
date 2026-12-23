import 'dart:async';
import 'package:abelnotes/core/platform/io.dart';

import 'package:flutter/foundation.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/platform/app_dirs.dart';
import 'package:abelnotes/core/services/session_health.dart';

/// File-backed crash / error logger for environments where a native crash
/// reporter isn't available (iPad sideloaded builds that don't produce
/// `.ips` files, headless Linux/Windows runs without Xcode Console, etc.).
///
/// Captures:
///   - uncaught Flutter framework errors (`FlutterError.onError`)
///   - platform-dispatcher errors (`PlatformDispatcher.onError`)
///   - zone-level async errors (via `runZonedGuarded` wrapper in `main.dart`)
///
/// The log is append-only to `<documents>/AbelNotes/abelnotes_crash.log`
/// (migrated once from the old `<documents>/handwriter_crash.log`), rotated
/// when it grows past [_maxBytes] so it doesn't balloon over time. The
/// library UI exposes a button that reads this file and copies it to the
/// clipboard so the user can forward it without Xcode / a Mac.
class CrashLogger {
  static const int _maxBytes = 256 * 1024; // 256 KB cap

  /// Verbose debug logging gate. When `false` (default), routine
  /// instrumentation tags ([Pull], [Mem], [StrokeDbg], [Retry]) are
  /// dropped at write time so the persisted log stays readable. Real
  /// errors (FlutterError, PlatformDispatcher, ZoneError, untagged
  /// messages, "[Tag] failed: …" lines) always go through. Flip this
  /// to `true` from the debugger or a settings switch when you need
  /// to investigate a pointer-pipeline / sync issue.
  static bool verboseEnabled = false;

  /// SharedPreferences key of the user's "Detailed log" setting.
  static const String detailedLogPref = 'detailed_log';

  /// Tag prefixes that count as "verbose / routine instrumentation"
  /// and are gated by [verboseEnabled]. Order: most-frequent first
  /// (short-circuit on the first match).
  static const List<String> _verboseTags = [
    '[Pull]',
    '[Mem]',
    '[StrokeDbg]',
    '[Retry]',
  ];

  static File? _logFile;
  static bool _initialised = false;

  // Web: every append rewrites the whole file into IndexedDB, which with
  // pen diagnostics on meant megabytes per second. Lines are batched there.
  static final StringBuffer _webPending = StringBuffer();
  static Timer? _webFlush;

  /// Must be called once at app startup (before `runApp`).
  static Future<void> init() async {
    if (_initialised) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      // Keep the log inside the app's own folder (not the Documents root) and
      // under the current product name. Runs before FileService.init, so
      // create the dir here rather than assume it exists.
      final appDir = Directory('${docs.path}/${AppConfig.appDirName}');
      if (!await appDir.exists()) {
        await appDir.create(recursive: true);
      }
      _logFile = File('${appDir.path}/abelnotes_crash.log');
      // One-time migration off the old HandWriter-era root path so existing
      // installs keep their history and the Documents root gets cleaned up.
      final legacy = File('${docs.path}/handwriter_crash.log');
      if (await legacy.exists() && !await _logFile!.exists()) {
        try {
          await legacy.rename(_logFile!.path);
        } catch (_) {
          // Cross-device or locked → leave the old file; a fresh log starts.
        }
      }
      _initialised = true;
      await _rotateIfTooBig();
      await append(
        '--- app start '
        '${DateTime.now().toIso8601String()} '
        'v${AppConfig.fullVersion} ${AppConfig.gitCommit} '
        '(${defaultTargetPlatform.name}) ---',
      );
    } catch (e) {
      // If even the logger can't initialise, swallow — we don't want the
      // logger itself to crash the app.
      debugPrint('[CrashLogger] init failed: $e');
    }

    // Flutter framework errors (build / layout / paint exceptions).
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      previousOnError?.call(details);
      SessionHealth.markTrouble();
      append(
        'FlutterError: ${details.exceptionAsString()}\n'
        '${details.stack ?? "(no stack)"}',
      );
    };

    // Errors coming from the platform dispatcher (e.g. async errors that
    // escape the framework).
    PlatformDispatcher.instance.onError = (error, stack) {
      SessionHealth.markTrouble();
      append('PlatformDispatcher: $error\n$stack');
      return false; // not handled — let default behaviour continue
    };
  }

  /// Append one line to the log with an ISO-8601 timestamp. Never throws.
  ///
  /// Gates routine-instrumentation tags via [verboseEnabled]: when off
  /// (default), messages starting with [_verboseTags] are dropped so the
  /// persisted log keeps only meaningful events (errors, lifecycle).
  /// Lines like "[Pull] download failed: …" still bypass the gate when
  /// they contain " failed" / " error" — a tagged routine line that
  /// reports an error is too important to silence.
  static Future<void> append(String message) async {
    final file = _logFile;
    if (file == null) return;
    message = withoutTitles(message);
    if (!verboseEnabled && _isVerboseRoutine(message)) return;
    if (kIsWeb) {
      _webPending.write('[${DateTime.now().toIso8601String()}] $message\n');
      _webFlush ??= Timer(const Duration(seconds: 1), _flushWeb);
      return;
    }
    try {
      final stamp = DateTime.now().toIso8601String();
      // flush:false intentionally — flush:true forces an fsync per
      // append, which on a slow disk can stall the main thread for
      // 5–30 ms. The OS will eventually flush the dirty pages on its
      // own. Crash-time loss of the last few buffered log lines is
      // acceptable; freezing the canvas mid-pan to fsync each
      // routine instrumentation line is not.
      await file.writeAsString(
        '[$stamp] $message\n',
        mode: FileMode.append,
        flush: false,
      );
      await _rotateIfTooBig();
    } catch (_) {
      // Never let logging failures propagate.
    }
  }

  static final _titled = RegExp(
      r'[^/\s]+_([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})');

  /// Server file names start with the notebook's title. The log is a plain
  /// file people also send around: only the id goes in.
  static String withoutTitles(String text) =>
      text.replaceAllMapped(_titled, (m) => '…_${m[1]}');

  /// [withoutTitles] on what older builds already logged.
  static Future<void> scrub() async {
    final file = _logFile;
    if (file == null || kIsWeb) return;
    try {
      if (!await file.exists()) return;
      final old = file.readAsStringSync();
      final next = withoutTitles(old);
      if (next != old) file.writeAsStringSync(next, flush: true);
    } catch (_) {}
  }

  static Future<void> _flushWeb() async {
    _webFlush = null;
    final file = _logFile;
    if (file == null || _webPending.isEmpty) return;
    final text = _webPending.toString();
    _webPending.clear();
    try {
      await file.writeAsString(text, mode: FileMode.append);
      await _rotateIfTooBig();
    } catch (_) {}
  }

  /// True if [message] is routine instrumentation that should be
  /// silenced when [verboseEnabled] is false. Messages that look like
  /// errors (failed / error / abort / crash / exception) always pass
  /// the gate even when their tag is in [_verboseTags].
  static bool _isVerboseRoutine(String message) {
    bool startsWithVerboseTag = false;
    for (final tag in _verboseTags) {
      if (message.startsWith(tag)) {
        startsWithVerboseTag = true;
        break;
      }
    }
    if (!startsWithVerboseTag) return false;
    final lower = message.toLowerCase();
    if (lower.contains(' failed') ||
        lower.contains(' error') ||
        lower.contains(' abort') ||
        lower.contains(' crash') ||
        lower.contains(' exception')) {
      return false; // tagged but reporting a real problem → keep
    }
    return true;
  }

  /// Returns the entire log contents or an empty string if nothing logged.
  static Future<String> read() async {
    final file = _logFile;
    if (file == null) return '';
    if (!await file.exists()) return _webPending.toString();
    try {
      return await file.readAsString() + _webPending.toString();
    } catch (_) {
      return '';
    }
  }

  /// [read] without awaiting, so a caller can hand the text to the clipboard
  /// inside the tap that asked for it (Safari refuses a copy made later).
  static String readNow() {
    final file = _logFile;
    if (file == null) return '';
    try {
      return (file.existsSync() ? file.readAsStringSync() : '') +
          _webPending.toString();
    } catch (_) {
      return '';
    }
  }

  /// Truncate the log file to zero bytes.
  static Future<void> clear() async {
    final file = _logFile;
    if (file == null) return;
    try {
      _webPending.clear();
      if (await file.exists()) {
        await file.writeAsString('', mode: FileMode.write, flush: true);
      }
    } catch (_) {}
  }

  /// Absolute file path (may be null before `init()` completes).
  static String? get path => _logFile?.path;

  static Future<void> _rotateIfTooBig() async {
    final file = _logFile;
    if (file == null) return;
    try {
      if (!await file.exists()) return;
      final stat = await file.stat();
      if (stat.size <= _maxBytes) return;
      // Keep only the tail (second half) — preserves recent entries.
      final content = await file.readAsString();
      final tailStart = content.length - (_maxBytes ~/ 2);
      final firstNewline = content.indexOf('\n', tailStart);
      final trimmed = firstNewline >= 0
          ? content.substring(firstNewline + 1)
          : content.substring(tailStart);
      await file.writeAsString(trimmed, mode: FileMode.write, flush: true);
    } catch (_) {}
  }
}
