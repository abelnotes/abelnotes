// Scenario log: one JSON object per line after "[SCN] ", printed (not
// debugPrint) so an external runner can parse it on every platform.
import 'dart:convert';

int scnPass = 0;
int scnFail = 0;

/// Zeroes the step counters; call before starting a scenario.
void scnReset() {
  scnPass = 0;
  scnFail = 0;
}

void scnLine(Map<String, Object?> fields) {
  print('[SCN] ${jsonEncode(fields)}');
}

/// Reports one step. Null values in [extra] are dropped from the line.
void scnStep(String scn, String step,
    {bool ok = true,
    String? error,
    Map<String, Object?> extra = const {}}) {
  ok ? scnPass++ : scnFail++;
  scnLine({
    'scn': scn,
    'step': step,
    'ok': ok,
    if (error != null) 'error': error,
    for (final e in extra.entries)
      if (e.value != null) e.key: e.value,
  });
}

/// The final line, printed even after an exception (the runner calls it in
/// a finally block).
void scnDone(String scn, {required int ms}) {
  scnLine({
    'scn': scn,
    'done': true,
    'pass': scnPass,
    'fail': scnFail,
    'ms': ms,
  });
}