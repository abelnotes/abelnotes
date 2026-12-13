import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import 'package:abelnotes/features/scan/data/scan_frame.dart';

import 'scan_camera.dart';

/// Phones only: desktop camera plugins give no frames to look at.
ScanCamera? createScanCamera() => Platform.isAndroid || Platform.isIOS ? _PluginCamera() : null;

class _PluginCamera implements ScanCamera {
  CameraController? _c;
  final _frames = StreamController<FramePlanes>.broadcast();
  bool _streaming = false;
  int _rotation = 90;
  double _minEv = 0, _maxEv = 0;

  CameraDescription? _cam;
  bool _torch = false;
  double _ev = 0;

  @override
  Future<void> start() async {
    final List<CameraDescription> cams;
    try {
      cams = await availableCameras();
    } on CameraException catch (e) {
      throw ScanCameraException(ScanCameraError.failed, e.code);
    }
    if (cams.isEmpty) throw ScanCameraException(ScanCameraError.missing);
    final cam = _cam = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
    // Frames come in the sensor's orientation; the screen is held portrait.
    _rotation = cam.sensorOrientation;
    // 1080p for the live preview and frames; the still reopens at full size.
    final c = await _open(ResolutionPreset.veryHigh, stream: true);
    _c = c;
    try {
      _minEv = await c.getMinExposureOffset();
      _maxEv = await c.getMaxExposureOffset();
    } catch (_) {}
    await _startStream();
  }

  Future<CameraController> _open(ResolutionPreset preset, {required bool stream}) async {
    final c = CameraController(
      _cam!,
      preset,
      enableAudio: false,
      imageFormatGroup: stream ? (Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420) : null,
    );
    try {
      await c.initialize();
    } on CameraException catch (e) {
      await c.dispose();
      final denied = e.code.contains('Denied') || e.code.contains('denied') || e.code.contains('Permission');
      throw ScanCameraException(denied ? ScanCameraError.denied : ScanCameraError.failed, e.code);
    }
    return c;
  }

  Future<void> _startStream() async {
    final c = _c;
    if (c == null || _streaming) return;
    await c.startImageStream((img) {
      if (_frames.isClosed || !_frames.hasListener) return;
      final fmt = switch (img.format.group) {
        ImageFormatGroup.bgra8888 => FrameFormat.bgra,
        ImageFormatGroup.nv21 => FrameFormat.nv21,
        _ => FrameFormat.yuv420,
      };
      _frames.add(FramePlanes(
        fmt,
        img.width,
        img.height,
        [for (final p in img.planes) p.bytes],
        [for (final p in img.planes) p.bytesPerRow],
        [for (final p in img.planes) p.bytesPerPixel ?? 1],
        rotation: _rotation,
      ));
    });
    _streaming = true;
  }

  @override
  double get aspect {
    final c = _c;
    if (c == null || !c.value.isInitialized) return 3 / 4;
    return 1 / c.value.aspectRatio;
  }

  @override
  Widget preview() {
    final c = _c;
    if (c == null) return const SizedBox.shrink();
    return CameraPreview(c);
  }

  @override
  Stream<FramePlanes> get frames => _frames.stream;

  @override
  Future<Uint8List> capture() async {
    final live = _c!;
    if (_streaming) {
      await live.stopImageStream();
      _streaming = false;
    }
    // At the live 1080p a sheet is ~900 px wide: thin handwriting loses its
    // short marks. The camera reopens at full size for the still.
    _c = null;
    await live.dispose();
    Uint8List bytes;
    try {
      final full = await _open(ResolutionPreset.max, stream: false);
      try {
        if (_torch) await full.setFlashMode(FlashMode.torch);
        if (_ev != 0) await full.setExposureOffset(_ev).catchError((_) => 0.0);
        bytes = await (await full.takePicture()).readAsBytes();
      } finally {
        await full.dispose();
      }
    } finally {
      _c = await _open(ResolutionPreset.veryHigh, stream: true);
      if (_torch) await _c!.setFlashMode(FlashMode.torch).catchError((_) {});
      unawaited(_startStream().catchError((_) {}));
    }
    return bytes;
  }

  @override
  bool get hasTorch => _c?.value.isInitialized ?? false;

  @override
  Future<void> setTorch(bool on) async {
    try {
      _torch = on;
      await _c?.setFlashMode(on ? FlashMode.torch : FlashMode.off);
    } catch (_) {}
  }

  @override
  Future<void> meterAt(double x, double y) async {
    final c = _c;
    if (c == null) return;
    final p = Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
    try {
      if (c.value.focusPointSupported) await c.setFocusPoint(p);
      if (c.value.exposurePointSupported) await c.setExposurePoint(p);
    } catch (_) {}
  }

  @override
  Future<void> setExposureBias(double ev) async {
    try {
      _ev = ev.clamp(_minEv, _maxEv);
      await _c?.setExposureOffset(_ev);
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    final c = _c;
    _c = null;
    await _frames.close();
    if (c == null) return;
    try {
      if (_streaming) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }
}
