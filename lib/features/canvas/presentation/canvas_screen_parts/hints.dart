part of '../canvas_screen.dart';

extension _CanvasScreenHints on _CanvasScreenState {
  void _maybeHintMouseDraw(List<Offset> marquee) {
    final live = ref.read(canvasProvider);
    if (_mouseDrawHintShown ||
        live == null ||
        !EditorPointerController.mouseSelectTools.contains(live.currentTool) ||
        ref.read(appSettingsProvider).mouseDraws) {
      return;
    }
    var length = 0.0;
    for (var i = 1; i < marquee.length; i++) {
      length += (marquee[i] - marquee[i - 1]).distance;
    }
    if (length < 40) return;
    _mouseDrawHintShown = true;
    final l10n = AppLocalizations.of(context);
    final messenger = _hintMessenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.qcMouseSelectHint),
        persist: false,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: l10n.qcMouseDrawEnable,
          onPressed: () =>
              ref.read(appSettingsProvider.notifier).setMouseDraws(true),
        ),
      ));
  }

  /// A finger dragged the page: say how to write with it.
  void _hintFingerPan() {
    final tool = ref.read(canvasProvider)?.currentTool;
    if (tool == CanvasTool.pan) {
      _hintHandDrag();
    } else if (tool != null && EditorPointerController.isWritingTool(tool)) {
      _hintStylusOnlyDrag();
    }
  }

  /// A pen is armed but "stylus only" makes the finger pan. Never while a
  /// stylus is in use. Always right after a finger picked the pen; else the
  /// drag may be plain scrolling: once per notebook opened, a few times at most.
  void _hintStylusOnlyDrag() {
    if (_ptr.penUsedHere || !mounted) return;
    if (!_fingerPickedTool) {
      if (_stylusOnlyHintShown ||
          ref.read(appSettingsProvider).fingerPanHints >=
              AppSettings.maxFingerPanHints) {
        return;
      }
      ref.read(appSettingsProvider.notifier).countFingerPanHint();
    }
    _fingerPickedTool = false;
    _stylusOnlyHintShown = true;
    _showFingerMovesPage(AppLocalizations.of(context).qcStylusOnlyHint);
  }

  /// First finger drag in the Hand tool: say once how to write with a finger.
  void _hintHandDrag() {
    final settings = ref.read(appSettingsProvider);
    if (settings.handHintSeen || _ptr.stylusUsedOnHand || !mounted) return;
    if (ref.read(canvasProvider)?.currentTool != CanvasTool.pan) return;
    ref.read(appSettingsProvider.notifier).setHandHintSeen();
    final l10n = AppLocalizations.of(context);
    final messenger = _hintMessenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.qcHandHint),
        persist: false,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: l10n.qcHandHintAction,
          onPressed: () => _pickTool(CanvasTool.pen),
        ),
      ));
  }

  /// The first stylus switched fingers to moving the page: say so once,
  /// with a way back to finger drawing (an explicit choice from then on).
  void _onStylusSwitch() {
    if (!mounted) return;
    _showFingerMovesPage(AppLocalizations.of(context).qcStylusSwitched);
  }

  void _showFingerMovesPage(String text) {
    final l10n = AppLocalizations.of(context);
    final messenger = _hintMessenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        persist: false,
        actionOverflowThreshold: 1, // the action stays on the text's line
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: l10n.qcStylusKeepFinger,
          onPressed: () => ref
              .read(appSettingsProvider.notifier)
              .setStylusOnlyDrawing(false),
        ),
      ));
  }

  void _onContentGrew() {
    if (ref.read(appSettingsProvider).recognizeHintSeen) return;
    _sessionStrokes++;
    _recognizeHintTimer?.cancel();
    _recognizeHintTimer = Timer(RecognizeHintRule.idle, _maybeHintRecognize);
  }

  void _maybeHintRecognize() {
    if (!mounted || _presentationMode) return;
    final live = ref.read(canvasProvider);
    if (live == null ||
        ref.read(canvasProvider.notifier).isPreview ||
        live.currentTool == CanvasTool.lasso) {
      return;
    }
    final writing = _ptr.stylusDown || _ptr.activeStroke.isActive;
    final seen = ref.read(appSettingsProvider).recognizeHintSeen;
    // Reading the slots also starts loading the recognizers' models.
    final ready = RecognizerSlots.read(ref).any;
    final show = RecognizeHintRule.shouldShow(
      seen: seen,
      recognizerReady: ready,
      strokes: _sessionStrokes,
      sinceOpen: _openWatch.elapsed,
      writing: writing,
    );
    if (!show) {
      // Enough ink but mid-stroke, too early or models still loading: look
      // again shortly (a bounded number of times).
      if (!seen &&
          _sessionStrokes >= RecognizeHintRule.minStrokes &&
          _recognizeHintRetries++ < 30) {
        _recognizeHintTimer =
            Timer(RecognizeHintRule.idle, _maybeHintRecognize);
      }
      return;
    }
    ref.read(appSettingsProvider.notifier).setRecognizeHintSeen();
    final l10n = AppLocalizations.of(context);
    final messenger = _hintMessenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.qcRecognizeHint),
        persist: false,
        showCloseIcon: true,
        duration: const Duration(seconds: 12),
        action: SnackBarAction(
          label: l10n.csToolLasso,
          onPressed: () => _pickTool(CanvasTool.lasso),
        ),
      ));
  }
}
