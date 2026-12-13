// Live scanner: camera preview with the sheet found in real time, hints
// (hold still, too dark, glare) and an automatic capture once the sheet
// stays still. Design and thresholds: ../README.md.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart' show photoSheetModel;
import 'package:abelnotes/features/scan/data/scan_frame.dart';
import 'package:abelnotes/features/scan/data/scan_tracker.dart';
import 'package:abelnotes/features/scan/data/scan_worker.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

import 'scan_camera.dart';
import 'scan_flow.dart';
import 'scan_overlay.dart';
import 'scan_review_screen.dart';

const _kAutoPref = 'scan_auto_capture';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.camera, required this.goal, this.worker});

  final ScanCamera camera;
  final ScanGoal goal;

  /// Tests pass their own.
  final ScanWorker? worker;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  late final ScanWorker _worker = widget.worker ?? ScanWorker(photoSheetModel());
  final _tracker = ScanTracker();
  final _clock = Stopwatch()..start();
  StreamSubscription<FramePlanes>? _sub;
  late final Ticker _ticker;
  ScanCameraError? _error;
  bool _ready = false, _auto = true, _torch = false, _capturing = false;
  List<(double, double)>? _shown;
  PhotoSurface? _metered;
  Duration _lastMeter = Duration.zero;
  double _msSum = 0;
  int _msN = 0, _frames = 0;
  Timer? _noFrames;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_animate)..start();
    if (!kIsWeb) SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _auto = p.getBool(_kAutoPref) ?? true);
    }).catchError((_) {});
    _start();
  }

  Future<void> _start() async {
    try {
      await widget.camera.start();
    } on ScanCameraException catch (e) {
      CrashLogger.append('[scan] camera: $e');
      if (mounted) setState(() => _error = e.error);
      return;
    } catch (e) {
      CrashLogger.append('[scan] camera: $e');
      if (mounted) setState(() => _error = ScanCameraError.failed);
      return;
    }
    if (!mounted) return;
    setState(() => _ready = true);
    _sub = widget.camera.frames.listen(_onFrame);
    // A camera that never sends frames looks like "searching" forever.
    _noFrames = Timer(const Duration(seconds: 3), () {
      if (_frames == 0) CrashLogger.append('[scan] no camera frames after 3 s');
    });
  }

  Future<void> _onFrame(FramePlanes f) async {
    if (_frames++ == 0) {
      CrashLogger.append('[scan] first frame ${f.format.name} ${f.width}x${f.height} '
          'rot ${f.rotation} planes ${f.planes.length} strides ${f.rowStrides}/${f.pixelStrides}');
    }
    if (_capturing) return;
    final r = await _worker.look(f);
    if (r == null || !mounted || _capturing) return;
    _msSum += r.ms;
    if (++_msN == 30) {
      final line = '[scan] live look ${(_msSum / _msN).toStringAsFixed(1)} ms/frame '
          '(${r.look.width}x${r.look.height}, ${r.look.surface.name}, '
          'sheet ${r.look.quad != null}, hint ${_tracker.hint.name})';
      CrashLogger.append(line);
      debugPrint(line);
      _msSum = 0;
      _msN = 0;
    }
    final fire = _tracker.update(r.look, _clock.elapsed, auto: _auto);
    _tune();
    setState(() {});
    if (fire) _capture();
  }

  /// A dark board makes the camera overexpose the chalk: a stop down.
  /// Focus and exposure follow the sheet.
  void _tune() {
    final s = _tracker.surface;
    if (s != _metered) {
      _metered = s;
      widget.camera.setExposureBias(s == PhotoSurface.board ? -1.0 : 0);
    }
    final q = _tracker.quad;
    final now = _clock.elapsed;
    if (q != null && now - _lastMeter > const Duration(milliseconds: 1500)) {
      _lastMeter = now;
      final cx = (q[0].$1 + q[1].$1 + q[2].$1 + q[3].$1) / 4, cy = (q[0].$2 + q[1].$2 + q[2].$2 + q[3].$2) / 4;
      widget.camera.meterAt(cx, cy);
    }
  }

  /// The drawn sheet eases toward the found one every frame.
  void _animate(Duration _) {
    final t = _tracker.quad;
    if (t == null) {
      if (_shown != null) setState(() => _shown = null);
      return;
    }
    final s = _shown;
    if (s == null) {
      setState(() => _shown = t);
      return;
    }
    var moved = false;
    final next = [
      for (var i = 0; i < 4; i++)
        () {
          final dx = t[i].$1 - s[i].$1, dy = t[i].$2 - s[i].$2;
          if (dx.abs() > 1e-4 || dy.abs() > 1e-4) moved = true;
          return (s[i].$1 + 0.3 * dx, s[i].$2 + 0.3 * dy);
        }()
    ];
    if (moved) setState(() => _shown = next);
  }

  Future<void> _capture() async {
    if (_capturing || !_ready) return;
    setState(() => _capturing = true);
    HapticFeedback.mediumImpact();
    final hint = _tracker.quad;
    final aspect = widget.camera.aspect;
    Uint8List bytes;
    try {
      bytes = await widget.camera.capture();
    } catch (e) {
      CrashLogger.append('[scan] capture: $e');
      if (mounted) setState(() => _capturing = false);
      return;
    }
    if (!mounted) return;
    await _review(bytes, hint, aspect);
  }

  Future<void> _pick() async {
    final bytes = await pickScanPicture();
    if (bytes == null || !mounted) return;
    setState(() => _capturing = true);
    await _review(bytes, null, null);
  }

  Future<void> _review(Uint8List bytes, List<(double, double)>? hint, double? aspect) async {
    final out = await Navigator.of(context).push<ScanOutcome>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScanReviewScreen(bytes: bytes, goal: widget.goal, quadHint: hint, hintAspect: aspect, fromCamera: true),
    ));
    if (!mounted) return;
    if (out != null) {
      Navigator.of(context).pop(out);
      return;
    }
    // Retake.
    _tracker.reset();
    setState(() {
      _capturing = false;
      _shown = null;
    });
  }

  Future<void> _setAuto(bool v) async {
    setState(() => _auto = v);
    try {
      (await SharedPreferences.getInstance()).setBool(_kAutoPref, v);
    } catch (_) {}
  }

  @override
  void dispose() {
    _ticker.dispose();
    _noFrames?.cancel();
    _sub?.cancel();
    _worker.dispose();
    widget.camera.dispose();
    if (!kIsWeb) SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  String _hintText(AppLocalizations l10n) => switch (_tracker.hint) {
        ScanHint.searching => l10n.scanSearching,
        ScanHint.boardFills => l10n.scanBoardFills,
        ScanHint.holdStill => l10n.scanHoldStill,
        ScanHint.tooDark => l10n.scanTooDark,
        ScanHint.glare => l10n.scanGlare,
        ScanHint.ready => _auto ? l10n.scanReady : l10n.scanReadyTap,
      };

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final warn = _tracker.hint == ScanHint.holdStill || _tracker.hint == ScanHint.tooDark || _tracker.hint == ScanHint.glare;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_ready)
            Center(
              child: AspectRatio(
                aspectRatio: widget.camera.aspect,
                child: Stack(fit: StackFit.expand, children: [
                  // The camera reopens at full size for the still: no preview meanwhile.
                  if (!_capturing) widget.camera.preview() else const ColoredBox(color: Colors.black),
                  IgnorePointer(
                    child: CustomPaint(
                      painter: SheetOverlayPainter(
                        quad: _shown,
                        ink: warn ? HwTheme.syncPending : p.accent,
                        paper: p.paper0,
                        progress: _tracker.progress,
                        veil: 0.3,
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          if (_error != null) _errorCard(p, l10n),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(children: [
                    ScanGlassButton(
                        icon: Icons.close_rounded, tooltip: l10n.scanClose, onTap: () => Navigator.of(context).pop()),
                    const Spacer(),
                    if (_ready) _surfaceChip(p, l10n),
                    const Spacer(),
                    if (_ready && widget.camera.hasTorch)
                      ScanGlassButton(
                        icon: _torch ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
                        tooltip: l10n.scanTorch,
                        selected: _torch,
                        onTap: () {
                          setState(() => _torch = !_torch);
                          widget.camera.setTorch(_torch);
                        },
                      )
                    else
                      const SizedBox(width: 44),
                  ]),
                  const Spacer(),
                  if (_ready && _error == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: HwGlass(
                        borderRadius: BorderRadius.circular(18),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            _capturing ? l10n.scanWorking : _hintText(l10n),
                            key: ValueKey(_capturing ? -1 : _tracker.hint.index),
                            style: HwType.callout.copyWith(color: p.ink0),
                          ),
                        ),
                      ),
                    ),
                  HwGlass(
                    borderRadius: BorderRadius.circular(HwTheme.rXl + 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _plainButton(p, Icons.photo_library_outlined, l10n.scanPickPicture, _pick),
                        const SizedBox(width: 22),
                        _shutter(p, l10n),
                        const SizedBox(width: 22),
                        _autoToggle(p, l10n),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _surfaceChip(HwPalette p, AppLocalizations l10n) {
    final board = _tracker.surface == PhotoSurface.board;
    return HwGlass(
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        // Ink on light paper, or chalk on a dark board.
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: board ? const Color(0xFF1F3A30) : const Color(0xFFFCFAF6),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: p.ink2, width: 1),
          ),
          child: Center(
            child: Container(width: 8, height: 1.6, color: board ? Colors.white : p.ink0),
          ),
        ),
        const SizedBox(width: 8),
        Text(board ? l10n.scanBoard : l10n.scanPaper, style: HwType.footnote.copyWith(color: p.ink0)),
      ]),
    );
  }

  Widget _plainButton(HwPalette p, IconData icon, String tip, VoidCallback? onTap, {bool selected = false}) => Tooltip(
        message: tip,
        child: Semantics(
          button: true,
          selected: selected,
          label: tip,
          excludeSemantics: true,
          child: InkResponse(
            onTap: onTap,
            radius: 26,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, size: 24, color: selected ? p.accent : p.ink1),
            ),
          ),
        ),
      );

  /// Auto capture as a word, not an icon: an "A" in a ring read as nothing.
  Widget _autoToggle(HwPalette p, AppLocalizations l10n) => Tooltip(
        message: l10n.scanAuto,
        child: Semantics(
          button: true,
          toggled: _auto,
          label: l10n.scanAuto,
          excludeSemantics: true,
          child: InkResponse(
            onTap: _ready ? () => _setAuto(!_auto) : null,
            radius: 30,
            child: SizedBox(
              width: 56,
              height: 44,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(l10n.scanAutoShort,
                    style: HwType.footnote.copyWith(
                        color: _auto ? p.accent : p.ink2, fontWeight: _auto ? FontWeight.w600 : FontWeight.w400)),
                const SizedBox(height: 2),
                Text(_auto ? l10n.scanAutoOn : l10n.scanAutoOff,
                    style: HwType.footnote.copyWith(fontSize: 11, height: 1.1, color: _auto ? p.accent : p.ink2)),
              ]),
            ),
          ),
        ),
      );

  /// The shutter.
  Widget _shutter(HwPalette p, AppLocalizations l10n) => Tooltip(
        message: l10n.scanCapture,
        child: Semantics(
          button: true,
          label: l10n.scanCapture,
          excludeSemantics: true,
          child: HwPressable(
            child: GestureDetector(
              onTap: _ready && !_capturing ? _capture : null,
              child: SizedBox(
                width: 64,
                height: 64,
                child: CustomPaint(painter: _ShutterPainter(p.accent, p.paper0, p.ink2, _tracker.progress, _ready)),
              ),
            ),
          ),
        ),
      );

  Widget _errorCard(HwPalette p, AppLocalizations l10n) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: HwGlass(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.no_photography_outlined, size: 32, color: p.ink1),
                const SizedBox(height: 12),
                Text(
                  _error == ScanCameraError.denied ? l10n.scanCameraDenied : l10n.scanCameraMissing,
                  textAlign: TextAlign.center,
                  style: HwType.body.copyWith(color: p.ink0),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _pick,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(l10n.scanPickPicture),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// A written page on an ink disc; a paper ring closes around it as the
/// auto-capture countdown runs.
class _ShutterPainter extends CustomPainter {
  _ShutterPainter(this.ink, this.paper, this.edge, this.progress, this.enabled);
  final Color ink, paper, edge;
  final double progress;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, size.width / 2, Paint()..color = enabled ? ink : edge);
    final page = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 26, height: 32), const Radius.circular(3));
    canvas.drawRRect(page, Paint()..color = paper);
    final ring = Rect.fromCircle(center: c, radius: size.width / 2 - 3);
    if (progress > 0) {
      canvas.drawArc(
          ring,
          -1.5708,
          6.2832 * progress,
          false,
          Paint()
            ..color = paper
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round);
    }
    final lines = Paint()
      ..color = ink
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = c.dy - 7 + i * 6.0;
      canvas.drawLine(Offset(c.dx - 7, y), Offset(c.dx + (i == 2 ? 2 : 7), y), lines);
    }
  }

  @override
  bool shouldRepaint(_ShutterPainter o) => o.progress != progress || o.enabled != enabled || o.ink != ink;
}
