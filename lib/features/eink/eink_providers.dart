import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/platform/eink_display.dart';

/// Auto-detection result; asked once per launch.
final einkDetectedProvider =
    FutureProvider<bool>((ref) => EinkDetector.detect());

/// The e-ink look is on (setting plus detection).
final einkActiveProvider = Provider<bool>((ref) {
  final setting =
      ref.watch(appSettingsProvider.select((s) => s.einkSetting));
  final detected = ref.watch(einkDetectedProvider).valueOrNull ?? false;
  return resolveEink(setting, detected: detected);
});
