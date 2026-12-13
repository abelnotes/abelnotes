import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Settings → E-ink display.
enum EinkSetting { auto, on, off }

/// Whether the e-ink look is in effect.
bool resolveEink(EinkSetting setting, {required bool detected}) =>
    switch (setting) {
      EinkSetting.on => true,
      EinkSetting.off => false,
      EinkSetting.auto => detected,
    };

/// One known e-ink vendor: [vendor] matches Build.MANUFACTURER or BRAND,
/// [model] (if set) must also match Build.MODEL.
class _Rule {
  final String vendor;
  final RegExp? model;
  const _Rule(this.vendor, [this.model]);
}

// The only list of e-ink vendors; README.md says how sure each entry is.
final _rules = <_Rule>[
  const _Rule('onyx'),
  const _Rule('boox'),
  const _Rule('bigme'),
  const _Rule('meebook'),
  const _Rule('boyue'),
  const _Rule('likebook'),
  // Their Android LCD tablets are SURFpad.
  _Rule('pocketbook', RegExp(r'^(?!.*surfpad)')),
  const _Rule('kobo'),
  const _Rule('hanvon'),
  const _Rule('ireader'),
  const _Rule('mobiscribe'),
  const _Rule('moaan'),
  const _Rule('readmoo'),
  // Hisense sells LCD phones too: only the e-ink A and Touch lines.
  _Rule('hisense', RegExp(r'^(a[5679]\w*|touch)\b')),
];

// Rebranded e-ink models whose vendor fields name someone else.
final _modelOnly = RegExp(r'inkpalm|mooink');

/// True when Android's Build fields name a known e-ink device.
bool isEinkDevice(
    {String manufacturer = '', String brand = '', String model = ''}) {
  final m = manufacturer.trim().toLowerCase();
  final b = brand.trim().toLowerCase();
  final mo = model.trim().toLowerCase();
  if (_modelOnly.hasMatch(mo)) return true;
  for (final r in _rules) {
    if (!m.contains(r.vendor) && !b.contains(r.vendor)) continue;
    if (r.model == null || r.model!.hasMatch(mo)) return true;
  }
  return false;
}

/// Debug builds only: `--dart-define=ABELNOTES_FAKE_BUILD=MANUFACTURER|BRAND|MODEL`
/// replaces the device's Build fields, to test Auto without the hardware.
const _fakeBuild = String.fromEnvironment('ABELNOTES_FAKE_BUILD');

class EinkDetector {
  static const _channel = MethodChannel('abelnotes/device_info');

  /// Auto detection: Android only, false everywhere else.
  static Future<bool> detect() async {
    if (kDebugMode && _fakeBuild.isNotEmpty) {
      final f = [..._fakeBuild.split('|'), '', '', ''];
      return isEinkDevice(manufacturer: f[0], brand: f[1], model: f[2]);
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final info = await _channel.invokeMapMethod<String, Object?>('build');
      if (info == null) return false;
      String s(String k) => info[k] as String? ?? '';
      return isEinkDevice(
          manufacturer: s('manufacturer'), brand: s('brand'), model: s('model'));
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
