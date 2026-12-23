import 'dart:io';

/// Current RSS in MB, or null when the platform does not provide it.
double? scnRssMb() {
  try {
    return ProcessInfo.currentRss / (1024 * 1024);
  } catch (_) {
    return null;
  }
}