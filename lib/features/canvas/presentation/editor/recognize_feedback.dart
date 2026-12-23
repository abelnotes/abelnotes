// What Recognize tells the user: a busy line while it works, a note when
// nothing changed, and when the one-time "lasso, then Recognize" hint shows.

import 'package:flutter/material.dart';

import 'package:abelnotes/features/modules/recognize_route.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

/// The message for a Recognize that changed nothing.
String recognizeNoteText(AppLocalizations l10n, RecognizeNote note) =>
    switch (note) {
      RecognizeNote.nothingToRecognize => l10n.csRecognizeDrawing,
      RecognizeNote.nothingRecognized => l10n.csRecognizeNothingFound,
      RecognizeNote.formulaOff =>
        l10n.csRecognizeModuleOff(l10n.modMathInkName),
      RecognizeNote.circuitOff =>
        l10n.csRecognizeModuleOff(l10n.modCircuitsName),
      RecognizeNote.textOff => l10n.csRecognizeModuleOff(l10n.modTextInkName),
      RecognizeNote.unavailable => l10n.csRecognizeModelMissing,
    };

/// A snackbar with a spinner that stays until the work is done; whoever
/// shows the result hides it.
SnackBar busySnackBar(BuildContext context, String message) {
  final fg = Theme.of(context).snackBarTheme.contentTextStyle?.color;
  return SnackBar(
    content: Row(children: [
      SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2, color: fg),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(message)),
    ]),
    duration: const Duration(minutes: 1),
    behavior: SnackBarBehavior.floating,
  );
}

/// When the one-time Recognize hint may show: after some real writing,
/// never early in a session and never mid-stroke.
class RecognizeHintRule {
  static const minStrokes = 10;
  static const minSession = Duration(seconds: 20);

  /// Quiet time after the last stroke before the hint is considered.
  static const idle = Duration(milliseconds: 2500);

  static bool shouldShow({
    required bool seen,
    required bool recognizerReady,
    required int strokes,
    required Duration sinceOpen,
    required bool writing,
  }) =>
      !seen &&
      recognizerReady &&
      !writing &&
      strokes >= minStrokes &&
      sinceOpen >= minSession;
}
