// Features that ship with the app, expressed through the module API so the
// API is exercised before any third party relies on it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_strokes.dart';
import 'package:abelnotes/features/canvas/data/ink_recognizer/ink_recognizer_service.dart';
import 'package:abelnotes/features/latex/app_readers.dart';
import 'package:abelnotes/features/latex/read_ink.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

import 'module_manifest.dart';
import 'selection_action.dart';

/// A catalog entry, compiled into the app.
class AppModule {
  const AppModule({
    required this.manifest,
    required this.name,
    required this.description,
    this.runtime,
    this.actions = _noActions,
    this.beta = false,
  });

  final ModuleManifest manifest;
  final String Function(AppLocalizations l10n) name;
  final String Function(AppLocalizations l10n) description;

  /// Resolves to null when the module cannot run (e.g. no model file).
  /// Null means the module has nothing to load and is always ready.
  final ProviderListenable<AsyncValue<Object?>>? runtime;
  final List<SelectionAction> Function(Ref ref) actions;

  /// Still in testing: Settings marks it as Beta.
  final bool beta;
}

List<SelectionAction> _noActions(Ref _) => const [];

const kCircuitsModuleId = 'abelnotes.circuits';
const kMathInkModuleId = 'abelnotes.math-ink';
const kTextInkModuleId = 'abelnotes.text-ink';

final List<AppModule> builtinModules = [
  AppModule(
    manifest: const ModuleManifest(
      id: kCircuitsModuleId,
      version: '1.0.0',
      license: 'AGPL-3.0-or-later AND GPL-3.0-only',
      permissions: {
        ModulePermission.selectionRead,
        ModulePermission.selectionWrite,
        ModulePermission.modelRun,
      },
      assets: [
        ModuleAsset(
          kCircuitModelFileName,
          sha256: kBundledCircuitModelSha256,
          license: 'AGPL-3.0, with CC BY 4.0 attribution to CGHD',
        ),
      ],
      selectionActions: ['abelnotes.circuits.tidy'],
    ),
    name: (l) => l.modCircuitsName,
    description: (l) => l.modCircuitsDesc,
    runtime: circuitRecognizerProvider,
    actions: (ref) => [_TidyCircuit(ref)],
    beta: true,
  ),
  AppModule(
    manifest: const ModuleManifest(
      id: kMathInkModuleId,
      version: '1.0.0',
      license: 'AGPL-3.0-or-later',
      permissions: {
        ModulePermission.selectionRead,
        ModulePermission.selectionWrite,
        ModulePermission.modelRun,
      },
      assets: [
        ModuleAsset(kInkModelFileName, sha256: kBundledInkModelSha256, license: 'CC-BY-SA-4.0'),
      ],
      selectionActions: ['abelnotes.math-ink.recognize'],
    ),
    name: (l) => l.modMathInkName,
    description: (l) => l.modMathInkDesc,
    runtime: inkRecognizerProvider,
    actions: (ref) => [_RecognizeMath(ref)],
    beta: true,
  ),
  // Its model is the search one, opened when it is asked for.
  AppModule(
    manifest: const ModuleManifest(
      id: kTextInkModuleId,
      version: '1.0.0',
      license: 'AGPL-3.0-or-later',
      permissions: {
        ModulePermission.selectionRead,
        ModulePermission.selectionWrite,
        ModulePermission.modelRun,
      },
      selectionActions: ['abelnotes.text-ink.recognize'],
    ),
    name: (l) => l.modTextInkName,
    description: (l) => l.modTextInkDesc,
    actions: (ref) => [_RecognizeText(ref)],
    beta: true,
  ),
];

class _RecognizeMath extends SelectionAction {
  const _RecognizeMath(this._ref);
  final Ref _ref;

  @override
  String get id => 'abelnotes.math-ink.recognize';
  @override
  IconData get icon => Icons.functions_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.csRecognize;
  @override
  String busyLabel(AppLocalizations l10n) => l10n.csRecognizeBusy;
  @override
  String failedLabel(AppLocalizations l10n) => l10n.csRecognizeMathFailed;
  @override
  bool appliesTo(SelectionSummary selection) => selection.hasInk;

  @override
  Future<SelectionOutcome> run(SelectionRequest request) async {
    final recognizer = _ref.read(inkRecognizerProvider).valueOrNull;
    if (recognizer == null) return const ActionFailed('model not loaded', reason: ActionFailReason.modelMissing);
    final ink = request.mathInk();
    if (ink.isEmpty) return const ActionFailed('no ink', reason: ActionFailReason.noInk);
    final result = await recognizer.recognize([for (final e in ink) e.$2]);
    debugPrint('[math] ${result.latex ?? result.error} in ${result.milliseconds} ms '
        '(confidence ${result.confidence.toStringAsFixed(2)})');
    if (!result.ok) return ActionFailed('${result.error}');
    return InsertMath({for (final e in ink) e.$1}, result.latex!);
  }
}

/// Lines of writing become text boxes; formulas among them become formulas.
class _RecognizeText extends SelectionAction {
  const _RecognizeText(this._ref);
  final Ref _ref;

  @override
  String get id => 'abelnotes.text-ink.recognize';
  @override
  IconData get icon => Icons.text_fields_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.csRecognize;
  @override
  String busyLabel(AppLocalizations l10n) => l10n.csRecognizeBusy;
  @override
  String failedLabel(AppLocalizations l10n) => l10n.csRecognizeNothingFound;
  @override
  bool appliesTo(SelectionSummary selection) => selection.hasInk;

  @override
  Future<SelectionOutcome> run(SelectionRequest request) async {
    final ink = request.mathInk();
    if (ink.isEmpty) return const ActionFailed('no ink', reason: ActionFailReason.noInk);
    final text = await openTextReader();
    if (text == null) return const ActionFailed('model not loaded', reason: ActionFailReason.modelMissing);
    final pages = await openPageGrouper();
    try {
      if (pages == null) return const ActionFailed('model not loaded', reason: ActionFailReason.modelMissing);
      final maths = _ref.read(inkRecognizerProvider).valueOrNull;
      final parts = await readInk(ink, group: pages.group, text: text.read, formula: mathReader(maths));
      return parts.isEmpty ? const ActionFailed('nothing read') : InsertRead(parts);
    } finally {
      text.close();
      pages?.close();
    }
  }
}

class _TidyCircuit extends SelectionAction {
  const _TidyCircuit(this._ref);
  final Ref _ref;

  @override
  String get id => 'abelnotes.circuits.tidy';
  @override
  IconData get icon => Icons.electrical_services_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.csRecognizeCircuit;
  @override
  String busyLabel(AppLocalizations l10n) => l10n.csRecognizeBusy;
  @override
  String failedLabel(AppLocalizations l10n) => l10n.csRecognizeCircuitFailed;
  @override
  bool appliesTo(SelectionSummary selection) => selection.hasInk;

  @override
  Future<SelectionOutcome> run(SelectionRequest request) async {
    final recognizer = _ref.read(circuitRecognizerProvider).valueOrNull;
    if (recognizer == null) return const ActionFailed('model not loaded', reason: ActionFailReason.modelMissing);
    final elements = request.ink();
    if (elements.isEmpty) return const ActionFailed('no ink', reason: ActionFailReason.noInk);
    final result = await recognizer.recognize([for (final e in elements) e.$2], request.pageWidth);
    debugPrint('[circuit] ${result.components} components, ${result.removed.length} strokes '
        'replaced in ${result.milliseconds} ms${result.error == null ? '' : ': ${result.error}'}');
    if (result.error != null) return ActionFailed(result.error!, reason: ActionFailReason.error);
    if (!result.ok || result.removed.isEmpty) return ActionFailed('${result.components} components, nothing replaced');
    final fallback = elements[result.removed.first].$2;
    return ReplaceInk(
      {for (final i in result.removed) elements[i].$1},
      circuitStrokes(result, [for (final src in result.sources) src >= 0 ? elements[src].$2 : fallback]),
    );
  }
}
