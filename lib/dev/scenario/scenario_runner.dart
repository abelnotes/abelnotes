// In-app scenario runner: looks the ABEL_SCENARIO define up in the const
// registry and runs it. Never throws; every path ends with a done line.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';

import 'scn_log.dart';
import 'scenarios/big_open.dart';
import 'scenarios/dark_deep.dart';
import 'scenarios/dark_perf.dart';
import 'scenarios/lasso_tool.dart';
import 'scenarios/lib_perf.dart';
import 'scenarios/pdf_perf.dart';
import 'scenarios/page_chip.dart';
import 'scenarios/page_panel.dart';
import 'scenarios/page_codec.dart';
import 'scenarios/pen_perf.dart';
import 'scenarios/phone_library.dart';
import 'scenarios/phone_settings.dart';
import 'scenarios/phone_tour.dart';
import 'scenarios/photo_ink.dart';
import 'scenarios/big_image.dart';
import 'scenarios/sel_drag.dart';
import 'scenarios/still_perf.dart';
import 'scenarios/touch_dup.dart';
import 'scenarios/conflict_view.dart';
import 'scenarios/ui_check.dart';
import 'scenarios/dark_view.dart';
import 'scenarios/read_page.dart';
import 'scenarios/reload.dart';
import 'scenarios/smoke.dart';
import 'scenarios/two_tabs.dart';
import 'scenarios/windows.dart';

typedef Scenario = Future<void> Function(ProviderContainer container);

/// Only referenced under `if (kScenario.isNotEmpty)` in main.dart, so with
/// the define empty release builds tree-shake all of this away.
const Map<String, Scenario> scenarios = {
  'big_open': bigOpen,
  'dark_deep': darkDeep,
  'dark_perf': darkPerf,
  'lasso_tool': lassoTool,
  'lib_perf': libPerf,
  'pdf_perf': pdfPerf,
  'page_chip': pageChip,
  'page_panel': pagePanel,
  'page_codec': pageCodec,
  'pen_perf': penPerf,
  'still_perf': stillPerf,
  'phone_library': phoneLibrary,
  'phone_settings': phoneSettings,
  'phone_tour': phoneTour,
  'photo_ink': photoInk,
  'big_image': bigImage,
  'sel_drag': selDrag,
  'touch_dup': touchDup,
  'conflict_view': conflictView,
  'ui_check': uiCheck,
  'dark_view': darkView,
  'smoke': smoke,
  'read_page': readPageScenario,
  'reload': reload,
  'two_tabs': twoTabs,
  'windows': windows,
};

Future<void> runScenario(String name, ProviderContainer container) async {
  // ABEL_SCN_RESIDENCY runs the scenario with page residency on; without
  // the define nothing changes (the flag is the same static the app uses).
  if (const bool.fromEnvironment('ABEL_SCN_RESIDENCY')) {
    CanvasNotifier.pageResidency = true;
  }
  final sw = Stopwatch()..start();
  scnReset();
  final fn = scenarios[name];
  if (fn == null) {
    scnStep(name, 'lookup', ok: false, error: 'unknown scenario "$name"');
  } else {
    try {
      await fn(container);
    } catch (e, s) {
      scnStep(name, 'runner',
          ok: false, error: '$e', extra: {'stack': s.toString()});
    }
  }
  try {
    scnDone(name, ms: sw.elapsedMilliseconds);
  } catch (_) {}
}