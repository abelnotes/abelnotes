// A live camera for the scanner: preview, frames for the sheet finder and a
// full-size capture. Android/iOS use the camera plugin, the web the
// browser's camera; desktops have none here and pick a picture instead.

import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'package:abelnotes/features/scan/data/scan_frame.dart';

import 'scan_camera_none.dart'
    if (dart.library.js_interop) 'scan_camera_web.dart'
    if (dart.library.io) 'scan_camera_native.dart' as impl;

/// Why the camera could not start.
enum ScanCameraError { denied, missing, failed }

class ScanCameraException implements Exception {
  ScanCameraException(this.error, [this.detail]);
  final ScanCameraError error;
  final String? detail;
  @override
  String toString() => 'ScanCameraException($error, $detail)';
}

abstract class ScanCamera {
  /// The platform's live camera, or null when it has none for scanning.
  static ScanCamera? create() => impl.createScanCamera();

  /// Opens the back camera; throws [ScanCameraException].
  Future<void> start();

  /// Width over height of the upright preview.
  double get aspect;

  /// The preview, sized by the caller to [aspect].
  Widget preview();

  /// Frames for the sheet finder, upright after their rotation.
  Stream<FramePlanes> get frames;

  /// A full-size still, encoded (JPEG or PNG).
  Future<Uint8List> capture();

  bool get hasTorch;
  Future<void> setTorch(bool on);

  /// Focus and exposure metered at a point of the preview (fractions).
  Future<void> meterAt(double x, double y);

  /// Exposure bias in stops, clamped to what the camera allows.
  Future<void> setExposureBias(double ev);

  Future<void> dispose();
}
