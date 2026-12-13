// Entry to the scanner: the live camera where there is one, else a picked
// picture; both end in the review (corners, look, insert or ink).

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

import 'scan_camera.dart';
import 'scan_review_screen.dart';
import 'scan_screen.dart';

/// What the user came for: the picture itself, or its writing as ink.
enum ScanGoal { picture, ink }

/// A finished scan: an encoded JPEG and whether to convert it to ink.
class ScanOutcome {
  ScanOutcome(this.jpeg, this.width, this.height, {required this.asInk});
  final Uint8List jpeg;
  final int width, height;
  final bool asInk;
}

/// Runs the scanner; null when the user leaves without a scan.
Future<ScanOutcome?> scanNotes(BuildContext context, {ScanGoal goal = ScanGoal.picture}) async {
  final camera = ScanCamera.create();
  if (camera != null) {
    return Navigator.of(context).push<ScanOutcome>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScanScreen(camera: camera, goal: goal),
    ));
  }
  final picked = await pickScanPicture();
  if (picked == null || !context.mounted) return null;
  return Navigator.of(context).push<ScanOutcome>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ScanReviewScreen(bytes: picked, goal: goal),
  ));
}

Future<Uint8List?> pickScanPicture() async {
  final r = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'bmp'],
    withData: true,
  );
  return r?.files.firstOrNull?.bytes;
}

/// Round glass button of the scanner's chrome.
class ScanGlassButton extends StatelessWidget {
  const ScanGlassButton({super.key, required this.icon, required this.tooltip, this.onTap, this.selected = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        excludeSemantics: true,
        child: HwPressable(
          child: GestureDetector(
            onTap: onTap,
            child: HwGlass(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(icon, size: 22, color: selected ? p.accent : p.ink0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
