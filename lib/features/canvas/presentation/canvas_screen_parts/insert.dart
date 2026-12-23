part of '../canvas_screen.dart';

extension _CanvasScreenInsert on _CanvasScreenState {
  /// First URL found in [text], normalised to include a scheme, or null.
  String? _firstUrl(String text) {
    final m = _CanvasScreenState._urlPattern.firstMatch(text);
    if (m == null) return null;
    var url = m.group(0)!;
    // Trim trailing punctuation that's usually NOT part of the link.
    url = url.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), '');
    if (url.isEmpty) return null;
    if (!url.toLowerCase().startsWith('http')) url = 'https://$url';
    return url;
  }

  /// If a text element under [pagePos] contains a URL, open it and return
  /// true. Topmost element wins (reverse z-order, matching hit-testing).
  bool _tryOpenLinkAt(CanvasState state, Offset pagePos) {
    final page = state.currentPage;
    if (page == null) return false;
    for (int i = page.layers.content.length - 1; i >= 0; i--) {
      String? url;
      page.layers.content[i].maybeMap(
        text: (t) {
          final b =
              Rect.fromLTWH(t.data.x, t.data.y, t.data.width, t.data.height);
          if (b.inflate(5).contains(pagePos)) {
            url = _firstUrl(t.data.content);
          }
        },
        orElse: () {},
      );
      if (url != null) {
        _openUrl(url!);
        return true;
      }
    }
    return false;
  }

  /// Open [url] with the platform's default handler. Only http(s) URLs with
  /// a host are accepted: the text comes from note content.
  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    final ok = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!ok) {
      _toast(AppLocalizations.of(context).csCannotOpenLink);
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      _toast(opened ? l.csOpeningLink : l.csCannotOpenLink);
    } catch (e) {
      CrashLogger.append('[Link] failed to open: ${e.runtimeType}');
      if (!mounted) return;
      _toast(AppLocalizations.of(context).csCannotOpenLink);
    }
  }

  // ── Pointer handling ──

  /// True on a touch-primary platform (no mouse to speak of) — gates
  /// whether the top bar shows the mouse-mode toggle or the touch-mode one,
  /// and is the platform-default fallback for [_ptr.effectiveStylusOnly].
  void _onWebTouchDeviceChanged() {
    if (mounted) _set(() {});
  }

  void _onSystemFonts() {
    CanvasRenderEngine.fontsChanged();
    if (mounted) _set(() {});
  }

  // ── Pinch-to-zoom ──

  // ── Text insertion / editing ──

  /// Text tool tap: editing an existing text element when tapped on one,
  /// otherwise the rich editor for a brand-new element at that point.
  void _handleTextTool(
      Offset localPos, CanvasState state, Size canvasSize) async {
    final pagePos = _ptr.toPageCoords(localPos, state, canvasSize);
    final existing = ElementHitTest.findTextElementAt(state, pagePos);

    final result = await showTextEditorDialog(
      context,
      initial: existing?.data,
      defaultColor: state.toolSettings.color,
    );
    if (result == null || !mounted) return;

    final notifier = ref.read(canvasProvider.notifier);
    if (existing != null) {
      notifier.updateTextElement(
        existing.id,
        content: result.content,
        spans: result.spans,
        fontSize: result.fontSize,
        color: result.color,
        alignment: result.alignment,
      );
    } else {
      notifier.addTextElement(
        pagePos,
        result.content,
        spans: result.spans,
        fontSize: result.fontSize,
        color: result.color,
        alignment: result.alignment,
      );
    }

    // Confirming a text box ends the text gesture: fall back to pan.
    //
    // Staying armed meant the very next tap — to scroll, to look at what was
    // just written, to reach a control — reopened the editor on an empty box.
    // Writing two boxes in a row is the rare case and costs one dock tap;
    // pan is the neutral state that can't do anything destructive. (Restoring
    // the tool used *before* text was the alternative, but dropping the user
    // back into a pen after they finish typing invites accidental marks.)
    notifier.setTool(CanvasTool.pan);
  }

  // ── Image / PDF insertion ──

  /// Images and PDFs dragged in from the file manager, placed where dropped.
  Future<void> _onFilesDropped(List<String> paths, Offset local) async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    const kinds = {'pdf', 'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'};
    var pos = _ptr.toPageCoords(local, state, _ptr.lastCanvasSize);
    var inserted = false;
    for (final path in paths) {
      final ext = path.toLowerCase().split('.').last;
      if (!kinds.contains(ext)) continue;
      final Uint8List bytes;
      try {
        bytes = await io.File(path).readAsBytes();
      } catch (_) {
        continue;
      }
      if (!mounted) return;
      final name = path.split(RegExp(r'[\\/]')).last;
      if (ext == 'pdf') {
        await _pdfImport.insertPdf(bytes, name, pos);
      } else {
        _insertImage(bytes, name, pos);
      }
      inserted = true;
      pos += const Offset(24, 24); // several files: fanned out, not stacked
    }
    if (!inserted && mounted) {
      _toast(AppLocalizations.of(context).csDropUnsupported);
    }
  }

  Future<void> _pickAndInsertImage(Offset pagePos) async {
    final files = await pickFilesInMemory(
      allowedExtensions: ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'pdf'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = file.bytes;
    if (bytes == null) return;

    final ext = file.name.split('.').last.toLowerCase();
    if (ext == 'pdf') {
      await _pdfImport.insertPdf(bytes, file.name, pagePos);
    } else {
      _insertImage(bytes, file.name, pagePos);
    }
  }

  void _insertImage(Uint8List bytes, String name, Offset pagePos) {
    final dims = _decodeImageDimensions(bytes);
    double w = dims?.width.toDouble() ?? 300;
    double h = dims?.height.toDouble() ?? 200;
    // Scale to max 300px wide on page
    if (w > 300) {
      final s = 300 / w;
      w *= s;
      h *= s;
    }
    ref
        .read(canvasProvider.notifier)
        .addImageElement(pagePos, name, bytes, w, h);
  }

  Dims? _decodeImageDimensions(Uint8List b) {
    if (b.length > 24 && b[0] == 0x89 && b[1] == 0x50) {
      final w = (b[16] << 24) | (b[17] << 16) | (b[18] << 8) | b[19];
      final h = (b[20] << 24) | (b[21] << 16) | (b[22] << 8) | b[23];
      return Dims(w, h);
    }
    if (b.length > 4 && b[0] == 0xFF && b[1] == 0xD8) {
      int off = 2;
      while (off < b.length - 9) {
        if (b[off] != 0xFF) break;
        final m = b[off + 1];
        if (m == 0xC0 || m == 0xC2) {
          return Dims(
              (b[off + 7] << 8) | b[off + 8], (b[off + 5] << 8) | b[off + 6]);
        }
        off += 2 + ((b[off + 2] << 8) | b[off + 3]);
      }
    }
    return null;
  }

  Future<void> _showCommentDialog(String elementId) async {
    // Find current comment
    final st = ref.read(canvasProvider);
    if (st == null) return;
    String? currentComment;
    final pg = st.currentPage;
    if (pg != null) {
      for (final el in pg.layers.content) {
        final id = el.id;
        if (id == elementId) {
          el.map(
            unknown: (_) {},
            stroke: (_) {},
            text: (_) {},
            image: (e) => currentComment = e.data.comment,
            shape: (_) {},
            math: (_) {},
          );
          break;
        }
      }
    }
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => TextControllerScope(
          text: currentComment ?? '',
          builder: (_, controller) => AlertDialog(
                title: Text(AppLocalizations.of(ctx).csImageCommentTitle),
                content: TextField(
                  controller: controller,
                  decoration: InputDecoration(
                      hintText: AppLocalizations.of(ctx).csAddCommentHint),
                  maxLines: 3,
                  autofocus: true,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(null),
                    child: Text(AppLocalizations.of(ctx).csCancel),
                  ),
                  if (currentComment != null && currentComment!.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        ref
                            .read(canvasProvider.notifier)
                            .setImageComment(elementId, null);
                        Navigator.of(ctx).pop(null);
                      },
                      child: Text(AppLocalizations.of(ctx).csRemove,
                          style: const TextStyle(color: HwTheme.syncConflict)),
                    ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(controller.text),
                    child: Text(AppLocalizations.of(ctx).csSave),
                  ),
                ],
              )),
    );
    if (result != null && mounted) {
      ref
          .read(canvasProvider.notifier)
          .setImageComment(elementId, result.isEmpty ? null : result);
    }
  }

  // ── Crop dialog ──

  void _showCropDialog(String elementId) {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final page = state.currentPage;
    if (page == null) return;

    final element = page.layers.content.where((e) {
      return e.id == elementId;
    }).firstOrNull;
    if (element == null) return;

    ImageData? imageData;
    element.map(
        unknown: (_) {},
        stroke: (_) {},
        text: (_) {},
        image: (i) => imageData = i.data,
        shape: (_) {},
        math: (_) {});
    if (imageData == null) return;
    final imgData = imageData!;

    final cachedImage = state.imageCache[imgData.assetPath];
    if (cachedImage == null) return;

    // Show a dialog with crop handles
    showDialog(
      context: context,
      builder: (ctx) => CropDialog(
        image: cachedImage,
        imageData: imgData,
        onCrop: (cropRect) {
          // cropRect is in normalized 0..1 coordinates
          ref
              .read(canvasProvider.notifier)
              .cropImageElement(elementId, cropRect);
        },
      ),
    );
  }

  /// Runs an [_insertEntries] entry at canvas-local [localPos]; false for
  /// any other id.
  bool _runInsert(
      String id, Offset localPos, CanvasState state, Size canvasSize) {
    final pagePos = _ptr.toPageCoords(localPos, state, canvasSize);
    switch (id) {
      case 'paste':
        _clipboard.pasteFromClipboard(at: pagePos);
      case 'insert_file':
        _pickAndInsertImage(pagePos);
      case 'insert_scan':
        _scanNotes(pagePos);
      case 'insert_text':
        _handleTextTool(localPos, state, canvasSize);
      case 'symbols':
        _showSymbolsDialog(pagePos);
      default:
        return false;
    }
    return true;
  }

  /// Phone top bar: the insert entries, dropped where the user is looking.
  void _showInsertSheet(CanvasState state) {
    final size = _ptr.lastCanvasSize == Size.zero
        ? MediaQuery.of(context).size
        : _ptr.lastCanvasSize;
    final localPos =
        _ptr.toScreenCoords(_visibleCenterPagePos(state), state, size);
    showModalBottomSheet(
      context: context,
      backgroundColor: HwThemeScope.of(context).paper0,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in _insertEntries(state))
              ListTile(
                leading: Icon(e.icon),
                title: Text(e.label),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _runInsert(e.id, localPos, state, size);
                },
              ),
          ]),
        ),
      ),
    );
  }
}
