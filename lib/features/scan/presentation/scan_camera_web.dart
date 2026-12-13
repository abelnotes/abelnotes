import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'package:abelnotes/features/scan/data/scan_frame.dart';

import 'scan_camera.dart';

ScanCamera? createScanCamera() {
  // No camera API (old browser, insecure origin): pick a picture instead.
  final md = web.window.navigator.mediaDevices as JSObject?;
  return md == null ? null : _BrowserCamera();
}

int _views = 0;

/// The browser's back camera in a <video>; frames are read by drawing it
/// small into a canvas a few times a second.
class _BrowserCamera implements ScanCamera {
  final _frames = StreamController<FramePlanes>.broadcast();
  web.MediaStream? _stream;
  late final web.HTMLVideoElement _video;
  late final String _viewType;
  Timer? _tick;
  bool _torch = false;
  bool _hasTorch = false;
  final _small = web.document.createElement('canvas') as web.HTMLCanvasElement;

  @override
  Future<void> start() async {
    final constraints = {
      'audio': false,
      'video': {
        'facingMode': {'ideal': 'environment'},
        'width': {'ideal': 1920},
        'height': {'ideal': 1080},
      },
    }.jsify()! as web.MediaStreamConstraints;
    try {
      _stream = await web.window.navigator.mediaDevices.getUserMedia(constraints).toDart;
    } catch (e) {
      final s = e.toString();
      if (s.contains('NotAllowed') || s.contains('Permission') || s.contains('Security')) {
        throw ScanCameraException(ScanCameraError.denied, s);
      }
      if (s.contains('NotFound') || s.contains('Overconstrained')) {
        throw ScanCameraException(ScanCameraError.missing, s);
      }
      throw ScanCameraException(ScanCameraError.failed, s);
    }
    _video = web.document.createElement('video') as web.HTMLVideoElement
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true');
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'fill'
      ..pointerEvents = 'none';
    _video.srcObject = _stream;
    _viewType = 'abelnotes-scan-video-${_views++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _video);
    try {
      await _video.play().toDart;
    } catch (_) {}
    // Wait for the stream's size.
    for (var i = 0; i < 50 && _video.videoWidth == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (_video.videoWidth == 0) throw ScanCameraException(ScanCameraError.failed, 'no video');
    try {
      final track = _stream!.getVideoTracks().toDart.first;
      final caps = (track.getCapabilities() as JSObject).dartify();
      _hasTorch = caps is Map && caps['torch'] == true;
    } catch (_) {}
    _tick = Timer.periodic(const Duration(milliseconds: 150), (_) => _grab());
  }

  void _grab() {
    if (_frames.isClosed || !_frames.hasListener) return;
    final vw = _video.videoWidth, vh = _video.videoHeight;
    if (vw == 0 || vh == 0) return;
    const side = 256;
    final s = side / (vw > vh ? vw : vh);
    final w = (vw * s).round(), h = (vh * s).round();
    _small
      ..width = w
      ..height = h;
    final ctx = _small.getContext('2d', {'willReadFrequently': true}.jsify()) as web.CanvasRenderingContext2D;
    ctx.drawImage(_video, 0, 0, w.toDouble(), h.toDouble());
    final data = ctx.getImageData(0, 0, w, h).data.toDart;
    final bytes = Uint8List.view(data.buffer, data.offsetInBytes, data.lengthInBytes);
    _frames.add(FramePlanes(FrameFormat.rgba, w, h, [bytes], [w * 4], [4]));
  }

  @override
  double get aspect {
    final vw = _video.videoWidth, vh = _video.videoHeight;
    return vw == 0 || vh == 0 ? 3 / 4 : vw / vh;
  }

  @override
  Widget preview() => HtmlElementView(viewType: _viewType);

  @override
  Stream<FramePlanes> get frames => _frames.stream;

  @override
  Future<Uint8List> capture() async {
    final vw = _video.videoWidth, vh = _video.videoHeight;
    final c = web.document.createElement('canvas') as web.HTMLCanvasElement
      ..width = vw
      ..height = vh;
    final ctx = c.getContext('2d') as web.CanvasRenderingContext2D;
    ctx.drawImage(_video, 0, 0, vw.toDouble(), vh.toDouble());
    final done = Completer<web.Blob?>();
    c.toBlob((web.Blob? b) {
      done.complete(b);
    }.toJS, 'image/jpeg', 0.92.toJS);
    final blob = await done.future;
    if (blob == null) throw ScanCameraException(ScanCameraError.failed, 'capture');
    return (await blob.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  bool get hasTorch => _hasTorch;

  @override
  Future<void> setTorch(bool on) async {
    if (!_hasTorch || _torch == on) return;
    try {
      final track = _stream!.getVideoTracks().toDart.first;
      await track
          .applyConstraints({
            'advanced': [
              {'torch': on}
            ]
          }.jsify()! as web.MediaTrackConstraints)
          .toDart;
      _torch = on;
    } catch (_) {}
  }

  @override
  Future<void> meterAt(double x, double y) async {}

  @override
  Future<void> setExposureBias(double ev) async {}

  @override
  Future<void> dispose() async {
    _tick?.cancel();
    await _frames.close();
    final s = _stream;
    _stream = null;
    if (s != null) {
      for (final t in s.getTracks().toDart) {
        t.stop();
      }
    }
    try {
      _video.srcObject = null;
    } catch (_) {}
  }
}
