// Review of a captured or picked still: drag the sheet's corners (with a
// magnifier), then see it straightened in the scan or original look, turn
// it, and insert it as a picture or convert it to ink.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/features/canvas/data/circuit_recognizer/image_circuit.dart' show decodeRgba;
import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart' show sheetInPhoto;
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart' show photoSheetModel;
import 'package:abelnotes/features/scan/data/jpeg_encode.dart';
import 'package:abelnotes/features/scan/data/scan_process.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/primitives/hw_segmented.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

import 'scan_flow.dart';
import 'scan_overlay.dart';

enum _Step { edges, result }

class ScanReviewScreen extends StatefulWidget {
  const ScanReviewScreen(
      {super.key, required this.bytes, required this.goal, this.quadHint, this.hintAspect, this.fromCamera = false});

  /// The encoded photo.
  final Uint8List bytes;
  final ScanGoal goal;

  /// The live finder's sheet (fractions), used when the still finds none.
  final List<(double, double)>? quadHint;

  /// Width over height of the frame [quadHint] was found in, when the still
  /// was taken at another shape (full sensor 4:3 against a 16:9 preview).
  final double? hintAspect;
  final bool fromCamera;

  @override
  State<ScanReviewScreen> createState() => _ScanReviewScreenState();
}

class _ScanReviewScreenState extends State<ScanReviewScreen> {
  ScanStill? _still;
  ui.Image? _photo;
  List<(double, double)>? _quad;
  bool _found = false, _failed = false, _busy = false, _storing = false;
  _Step _step = _Step.edges;
  ScanLook _look = ScanLook.scan;
  int _turns = 0;
  ui.Image? _result;
  int? _drag;
  Offset? _dragAt;
  int _renderToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final px = await decodeRgba(widget.bytes);
    if (px == null) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    // On the web this runs on the UI thread: the spinner paints first.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final still = await compute(
        analyseStill, (px.$1, px.$2, px.$3, await sheetInPhoto(px.$1, px.$2, px.$3, await photoSheetModel())));
    final photo = await _image(still.rgba, still.width, still.height);
    if (!mounted) return;
    final hint = widget.quadHint;
    setState(() {
      _still = still;
      _photo = photo;
      _found = still.quad != null || hint != null;
      _quad = still.quad ??
          (hint == null ? _whole(still) : hintOnStill(hint, widget.hintAspect, still.width, still.height));
      // A found sheet goes straight to the result: the corners are only
      // for when it was missed or is off.
      if (_found) _step = _Step.result;
    });
    if (_found) _render();
    CrashLogger.append('[scan] still ${still.width}x${still.height} ${still.surface.name}, sheet ${still.quad != null}');
  }

  List<(double, double)> _whole(ScanStill s) =>
      [(0, 0), (s.width.toDouble(), 0), (s.width.toDouble(), s.height.toDouble()), (0, s.height.toDouble())];

  static Future<ui.Image> _image(Uint8List rgba, int w, int h) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  Future<void> _render() async {
    final still = _still, quad = _quad;
    if (still == null || quad == null) return;
    final token = ++_renderToken;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final small = ScanRender(still.small ?? still, still.onSmall(quad), _look, _turns);
    final rgba = await renderScan(small);
    final img = await _image(rgba.$1, rgba.$2, rgba.$3);
    if (!mounted || token != _renderToken) return;
    setState(() {
      _result = img;
      _busy = false;
    });
  }

  Future<void> _finish(bool asInk) async {
    final still = _still, quad = _quad;
    if (still == null || quad == null || _busy) return;
    setState(() => _busy = _storing = true);
    // On the web this runs on the UI thread: the spinner paints first.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final watch = Stopwatch()..start();
    try {
      final r = await renderScan(ScanRender(still, quad, _look, _turns));
      final tRender = watch.elapsedMilliseconds;
      final jpeg = await encodeJpeg(r.$1, r.$2, r.$3);
      CrashLogger.append('[scan] stored ${r.$2}x${r.$3} ${jpeg.length ~/ 1024} KB, '
          'render $tRender, jpeg ${watch.elapsedMilliseconds - tRender} ms');
      if (mounted) Navigator.of(context).pop(ScanOutcome(jpeg, r.$2, r.$3, asInk: asInk));
    } catch (e) {
      CrashLogger.append('[scan] not stored: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _goTo(_Step s) {
    if (s == _step) return;
    setState(() => _step = s);
    if (s == _Step.result) _render();
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final still = _still;
    return Scaffold(
      backgroundColor: p.paper1,
      body: SafeArea(
        // Nothing changes under the scan being stored.
        child: AbsorbPointer(absorbing: _storing && !_failed, child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Row(children: [
              HwButton.icon(
                icon: Icon(widget.fromCamera ? Icons.arrow_back_rounded : Icons.close_rounded, size: 20),
                tooltip: widget.fromCamera ? l10n.scanRetake : l10n.scanClose,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              HwSegmented<_Step>(
                segments: [HwSegment(_Step.edges, l10n.scanEdges), HwSegment(_Step.result, l10n.scanResult)],
                selected: _step,
                onChanged: still == null ? null : _goTo,
              ),
              const Spacer(),
              const SizedBox(width: 40),
            ]),
          ),
          Expanded(
            child: _failed
                ? Center(child: Text(l10n.scanReadFailed, style: HwType.body.copyWith(color: p.ink1)))
                : still == null || _photo == null
                    ? Center(child: CircularProgressIndicator(color: p.accent))
                    : _step == _Step.edges
                        ? _edges(p)
                        : _resultView(p),
          ),
          if (still != null && !_failed) _bar(p, l10n),
        ])),
      ),
    );
  }

  Widget _edges(HwPalette p) {
    final still = _still!, photo = _photo!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: LayoutBuilder(builder: (context, box) {
        final scale = math.min(box.maxWidth / still.width, box.maxHeight / still.height);
        final w = still.width * scale, h = still.height * scale;
        final origin = Offset((box.maxWidth - w) / 2, (box.maxHeight - h) / 2);
        final q = _quad!;
        Offset toView((double, double) c) => origin + Offset(c.$1 * scale, c.$2 * scale);
        int? nearest(Offset at) {
          var best = -1;
          var bd = 48.0 * 48.0;
          for (var i = 0; i < 4; i++) {
            final d = (toView(q[i]) - at).distanceSquared;
            if (d < bd) (best, bd) = (i, d);
          }
          return best < 0 ? null : best;
        }

        final active = _drag;
        final at = active == null ? null : toView(q[active]);
        // The loupe sits above the finger, below it near the top edge.
        final loupe = at == null
            ? null
            : Offset(at.dx.clamp(LoupePainter.radius, box.maxWidth - LoupePainter.radius),
                at.dy - 96 < LoupePainter.radius ? at.dy + 96 : at.dy - 96);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) {
            final i = nearest(d.localPosition);
            if (i != null) {
              setState(() {
                _drag = i;
                _dragAt = d.localPosition;
              });
            }
          },
          onPanUpdate: (d) {
            final i = _drag;
            if (i == null) return;
            final c = (d.localPosition - origin) / scale;
            setState(() {
              _dragAt = d.localPosition;
              _quad = [...q]..[i] = (c.dx.clamp(0.0, still.width.toDouble()), c.dy.clamp(0.0, still.height.toDouble()));
              _result = null;
            });
          },
          onPanEnd: (_) => setState(() => _drag = _dragAt = null),
          onPanCancel: () => setState(() => _drag = _dragAt = null),
          child: Stack(children: [
            Positioned(
              left: origin.dx,
              top: origin.dy,
              width: w,
              height: h,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(HwTheme.rSm),
                child: RawImage(image: photo, fit: BoxFit.fill),
              ),
            ),
            // Not clipped: corner handles on the picture's edge stay whole.
            Positioned(
              left: origin.dx,
              top: origin.dy,
              width: w,
              height: h,
              child: CustomPaint(
                painter: SheetOverlayPainter(
                  quad: [for (final (x, y) in q) (x / still.width, y / still.height)],
                  ink: p.accent,
                  paper: p.paper0,
                  active: active,
                ),
              ),
            ),
            if (loupe != null && _dragAt != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: LoupePainter(photo, Offset(q[active!].$1, q[active].$2), loupe,
                        math.max(2.5 * scale, 1.0), p.accent, p.paper0),
                  ),
                ),
              ),
          ]),
        );
      }),
    );
  }

  Widget _resultView(HwPalette p) {
    final img = _result;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Center(
        child: img == null
            ? CircularProgressIndicator(color: p.accent)
            : DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [for (final s in hwShadow2(p)) s],
                ),
                child: Stack(alignment: Alignment.center, children: [
                  RawImage(image: img, fit: BoxFit.contain),
                  // The full-size scan is being made.
                  if (_busy) CircularProgressIndicator(color: p.accent),
                ]),
              ),
      ),
    );
  }

  Widget _bar(HwPalette p, AppLocalizations l10n) {
    final edges = _step == _Step.edges;
    final hint = edges ? (_found ? l10n.scanDragCorners : l10n.scanNoSheet) : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Above the bar: what to do (edges) or how it looks (result).
        SizedBox(
          height: 40,
          child: Center(
            child: hint != null
                ? Text(hint, textAlign: TextAlign.center, style: HwType.footnote.copyWith(color: p.ink2))
                : _lookRow(l10n),
          ),
        ),
        // A phone's width, centred on wide windows.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: HwGlass(
            borderRadius: BorderRadius.circular(HwTheme.rXl),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: edges ? _edgesBar(p, l10n) : _resultBar(p, l10n),
          ),
        ),
      ]),
    );
  }

  Widget _lookRow(AppLocalizations l10n) => Row(mainAxisSize: MainAxisSize.min, children: [
        HwSegmented<ScanLook>(
          segments: [HwSegment(ScanLook.scan, l10n.scanLookScan), HwSegment(ScanLook.original, l10n.scanLookOriginal)],
          selected: _look,
          onChanged: (v) {
            setState(() {
              _look = v;
              _result = null;
            });
            _render();
          },
        ),
        const SizedBox(width: 8),
        HwButton.icon(
          icon: const Icon(Icons.rotate_90_degrees_cw_outlined, size: 20),
          tooltip: l10n.scanRotate,
          onPressed: () {
            setState(() {
              _turns = (_turns + 1) % 4;
              _result = null;
            });
            _render();
          },
        ),
      ]);

  Widget _edgesBar(HwPalette p, AppLocalizations l10n) {
    final still = _still!;
    return Row(children: [
      HwButton.icon(
        icon: const Icon(Icons.crop_free_rounded, size: 20),
        tooltip: l10n.scanWholePicture,
        onPressed: () => setState(() => _quad = _whole(still)),
      ),
      if (still.quad != null)
        HwButton.icon(
          icon: const Icon(Icons.document_scanner_outlined, size: 20),
          tooltip: l10n.scanFindSheet,
          onPressed: () => setState(() => _quad = still.quad),
        ),
      const Spacer(),
      HwButton(
        style: HwButtonStyle.primary,
        label: l10n.scanNext,
        trailing: const Icon(Icons.arrow_forward_rounded, size: 18),
        onPressed: () => _goTo(_Step.result),
      ),
    ]);
  }

  Widget _resultBar(HwPalette p, AppLocalizations l10n) {
    final ink = widget.goal == ScanGoal.ink;
    final ready = !_busy && _result != null;
    // Very narrow phones: the secondary action keeps only its icon.
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final secondary = ink
        ? (Icons.image_outlined, l10n.scanInsert, () => _finish(false))
        : (Icons.draw_rounded, l10n.scanAsInk, () => _finish(true));
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      if (narrow)
        HwButton.icon(icon: Icon(secondary.$1, size: 20), tooltip: secondary.$2, onPressed: ready ? secondary.$3 : null)
      else
        Flexible(
          child: HwButton(label: secondary.$2, leading: Icon(secondary.$1, size: 18), onPressed: ready ? secondary.$3 : null),
        ),
      const SizedBox(width: 8),
      HwButton(
        style: HwButtonStyle.primary,
        leading: Icon(ink ? Icons.draw_rounded : Icons.check_rounded, size: 18),
        label: ink ? l10n.scanAsInk : l10n.scanInsert,
        onPressed: ready ? () => _finish(ink) : null,
      ),
    ]);
  }
}

/// The live quad (fractions of the preview, aspect [previewAspect]) in
/// pixels of a [w] x [h] still: the preview is the still's centre, cropped
/// to the preview's shape.
List<(double, double)> hintOnStill(List<(double, double)> hint, double? previewAspect, int w, int h) {
  final as = w / h;
  var fx = 1.0, fy = 1.0;
  if (previewAspect != null && (previewAspect - as).abs() > 0.01) {
    if (as > previewAspect) {
      fx = previewAspect / as;
    } else {
      fy = as / previewAspect;
    }
  }
  return [for (final (x, y) in hint) ((0.5 + (x - 0.5) * fx) * w, (0.5 + (y - 0.5) * fy) * h)];
}
