part of '../canvas_screen.dart';

extension _CanvasScreenRecognize on _CanvasScreenState {
  /// Recognize: the region router picks the recognizer for the selection;
  /// unsure, the user picks. The chosen module action then runs as usual.
  Future<void> _recognizeSelection() async {
    if (_recognizing.value) return;
    ref.read(appSettingsProvider.notifier).setRecognizeHintSeen();
    _recognizing.value = true;
    try {
      await _recognizeSelectionBusy();
    } catch (e, st) {
      CrashLogger.append('[recognize] failed: $e\n$st');
      if (mounted) _toast(AppLocalizations.of(context).csRecognizeError);
    } finally {
      _recognizing.value = false;
      _endBusy();
    }
  }

  Future<void> _recognizeSelectionBusy() async {
    final notifier = ref.read(canvasProvider.notifier);
    notifier.applySelectionTransform();
    final slots = RecognizerSlots.read(ref);
    _busy(AppLocalizations.of(context).csRecognizeBusy);
    RegionClassifier? classify;
    try {
      classify = await ref.read(regionClassifierProvider.future);
    } catch (e) {
      CrashLogger.append('[recognize] router unavailable: $e');
    }
    if (!mounted) return;
    final probs =
        await classify?.call([for (final e in notifier.selectedInk()) e.$2]);
    if (!mounted) return;
    CrashLogger.append('[recognize] $probs');
    var step = decideRecognize(probs, slots);
    if (step is AskRecognizer) {
      // The user is choosing, nothing runs: no spinner under the sheet.
      _endBusy();
      _recognizing.value = false;
      final kind = await _askRecognizer();
      if (kind == null || !mounted) return;
      _recognizing.value = true;
      step = recognizeAs(kind, slots);
    }
    await _applyRecognizeStep(step);
  }

  /// Runs [step]; a conversion is followed by its kind and a "Change" action.
  Future<void> _applyRecognizeStep(RecognizeStep step) async {
    final l10n = AppLocalizations.of(context);
    switch (step) {
      case RunRecognizer(:final action, :final kind):
        final notifier = ref.read(canvasProvider.notifier);
        final before = ref.read(canvasProvider)?.undoStack.lastOrNull;
        final ids = await _runSelectionAction(action);
        if (ids == null || !mounted) return;
        final s = ref.read(canvasProvider);
        if (s == null) return;
        // Change undoes exactly this step, so only while it is still the last one.
        final page = s.currentPageFileName, top = s.undoStack.lastOrNull;
        if (top == null || identical(top, before)) {
          _note(recognizeNoteText(l10n, RecognizeNote.nothingRecognized));
          return;
        }
        _busySnack = null;
        final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
        messenger.showSnackBar(SnackBar(
          content: Text(switch (kind) {
            RegionKind.formula => l10n.csRecognizedAsFormula,
            RegionKind.text => l10n.csRecognizedAsText,
            _ => l10n.csRecognizedAsCircuit,
          }),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: l10n.csRecognizeChange,
            onPressed: () async {
              final now = ref.read(canvasProvider);
              if (!mounted ||
                  now == null ||
                  now.currentPageFileName != page ||
                  !identical(now.undoStack.lastOrNull, top)) {
                return;
              }
              notifier.undo();
              notifier.selectIds(ids);
              final kind = await _askRecognizer();
              if (kind == null || !mounted) return;
              await _applyRecognizeStep(
                  recognizeAs(kind, RecognizerSlots.read(ref)));
            },
          ),
        ));
      case NoteRecognizer(:final note):
        _note(recognizeNoteText(l10n, note));
      case AskRecognizer():
        break;
    }
  }

  /// The choice offered when the router is unsure.
  Future<RegionKind?> _askRecognizer() => showModalBottomSheet<RegionKind>(
        context: context,
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: hwEinkShape(
            context,
            const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            )),
        builder: (ctx) {
          final l10n = AppLocalizations.of(ctx);
          ListTile tile(IconData icon, String label, RegionKind kind) =>
              ListTile(
                key: Key('recognizeAs:${kind.name}'),
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.of(ctx).pop(kind),
              );
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(l10n.csRecognizeAs,
                      style: Theme.of(ctx).textTheme.titleSmall),
                ),
                tile(Icons.functions_rounded, l10n.csRecognizeAsFormula,
                    RegionKind.formula),
                tile(Icons.electrical_services_rounded,
                    l10n.csRecognizeAsCircuit, RegionKind.circuit),
                tile(Icons.text_fields_rounded, l10n.csRecognizeAsText,
                    RegionKind.text),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      );

  /// Opens the LaTeX editor on [element] and applies the result.
  Future<void> _editMath(MathElement element) async {
    final latex =
        await showMathEditorDialog(context, initial: element.data.latex);
    if (latex == null || !mounted) return;
    await ref.read(canvasProvider.notifier).updateMathLatex(element.id, latex);
  }

  /// Copies [element]'s LaTeX, ready to paste in another app.
  Future<void> _copyMath(MathElement element) async {
    final l10n = AppLocalizations.of(context);
    try {
      await Clipboard.setData(
          ClipboardData(text: mathToPaste(element.data.latex)));
      if (mounted) _toast(l10n.mathLatexCopied);
    } catch (e) {
      if (mounted) _toast(l10n.csCopyFailed('$e'));
    }
  }

  /// Redraws the circuit in image [elementId] as strokes in its place, one
  /// undo step. A miss is a toast, as for the lasso tidy-up.
  Future<void> _tidyImageCircuit(String elementId) async {
    final l10n = AppLocalizations.of(context);
    final s = ref.read(canvasProvider);
    final image = s?.currentPage?.layers.content
        .whereType<ImageElement>()
        .where((e) => e.id == elementId)
        .firstOrNull;
    final bytes = image == null ? null : s!.assetBytes[image.data.assetPath];
    final recognizer = ref.read(circuitRecognizerProvider).valueOrNull;
    if (image == null || bytes == null || recognizer == null) {
      CrashLogger.append(
          '[circuit] image $elementId: image=${image != null} bytes=${bytes != null} '
          'model=${recognizer != null}');
      _toast(recognizer == null
          ? l10n.csRecognizeModelMissing
          : l10n.csRecognizeImageMissing);
      return;
    }
    final fileName = s!.currentPageFileName;
    _busy(l10n.csRecognizeBusy);
    final (circuit, why) =
        await imageCircuitStrokes(recognizer, bytes, image.data);
    CrashLogger.append('[circuit] image $elementId: $why');
    if (!mounted) return;
    if (circuit == null) {
      _note(l10n.csRecognizeCircuitFailed);
      return;
    }
    _endBusy();
    final notifier = ref.read(canvasProvider.notifier);
    notifier.deselectElement();
    notifier.replaceStrokesWithDrawing(fileName, {elementId}, circuit.strokes,
        image: circuit.rest);
  }

  /// Traces the handwriting in image [elementId] into strokes in its place
  /// (printed text kept as clean pictures), one undo step. A picture with
  /// neither is left as it is, with a toast.
  Future<void> _convertImageToInk(String elementId) async {
    final l10n = AppLocalizations.of(context);
    final s = ref.read(canvasProvider);
    final image = s?.currentPage?.layers.content
        .whereType<ImageElement>()
        .where((e) => e.id == elementId)
        .firstOrNull;
    final bytes = image == null ? null : s!.assetBytes[image.data.assetPath];
    if (image == null || bytes == null) {
      _toast(l10n.csRecognizeImageMissing);
      return;
    }
    final fileName = s!.currentPageFileName;
    _busy(l10n.csPhotoInkBusy);
    // On the web the trace runs on this thread: the toast paints first.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final (result, why) = await photoInkStrokes(bytes, image.data);
    CrashLogger.append('[photo-ink] image $elementId: $why');
    if (!mounted) return;
    if (result == null) {
      _note(l10n.csPhotoInkFailed);
      return;
    }
    _endBusy();
    final notifier = ref.read(canvasProvider.notifier);
    notifier.deselectElement();
    // Printed text comes back as clean pictures under the traced handwriting.
    notifier.replaceStrokesWithDrawing(fileName, {elementId}, result.strokes,
        pictures: result.pictures);
  }

  /// Scans notes (live camera, or a picked picture where there is none),
  /// puts the straightened sheet on the page across the width and, when the
  /// review chose ink, converts it: undo brings the picture back.
  Future<void> _scanNotes(Offset pagePos) async {
    final out = await scanNotes(context);
    if (out == null || !mounted) return;
    final page = ref.read(canvasProvider)?.currentPage;
    if (page == null) return;
    final iw = out.width.toDouble(), ih = out.height.toDouble();
    final f = min(0.9 * page.width / iw, 0.9 * page.height / ih);
    final name = 'scan-${DateTime.now().millisecondsSinceEpoch}.jpg';
    // Returns the asset; the new element is the one left selected.
    final asset = ref.read(canvasProvider.notifier).addImageElement(
        Offset(0.05 * page.width,
            pagePos.dy.clamp(0, max(0, page.height - ih * f))),
        name,
        out.jpeg,
        iw * f,
        ih * f);
    final id = ref.read(canvasProvider)?.selectedElementId;
    if (out.asInk && asset != null && id != null) await _convertImageToInk(id);
  }

  /// Misc actions: insert image / change paper / save now.
  /// Runs on-device handwriting recognition on the current page and attaches
  /// the result as a searchable text layer (reusing the PDF text-layer model,
  /// so search and text-selection light up with no extra plumbing). Lazy:
  /// only runs on this explicit action, never per stroke.
  Future<void> _recognizeHandwriting(CanvasState state) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final page = state.currentPage;
    if (page == null) return;
    final pageFileName = state.currentPageFileName;

    messenger.showSnackBar(SnackBar(
        content: Text(l10n.csRecognizeInProgress),
        duration: const Duration(seconds: 30)));
    try {
      final layer = await _ocr.recognizePage(page);
      messenger.hideCurrentSnackBar();
      if (!mounted) return;
      if (layer == null || layer.runs.isEmpty) {
        messenger
            .showSnackBar(SnackBar(content: Text(l10n.csRecognizeNothing)));
        return;
      }
      ref.read(canvasProvider.notifier).setPageTextLayer(pageFileName, layer);
      await ref.read(canvasProvider.notifier).save();
      if (!mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.csRecognizeDone(layer.runs.length))));
    } catch (e) {
      messenger.hideCurrentSnackBar();
      if (!mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.csRecognizeFailed(e.toString()))));
    }
  }
}
