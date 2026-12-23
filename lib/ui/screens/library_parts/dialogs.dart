part of '../library_screen.dart';

// ─── New notebook dialog ──────────────────────────────────────────
class _NewNotebookResult {
  final String title;
  final Color coverColor;
  final CoverStyle coverStyle;
  final String paperType;
  final Size pageSize;
  _NewNotebookResult(this.title, this.coverColor, this.coverStyle,
      this.paperType, this.pageSize);
}

class _NewNotebookDialog extends StatefulWidget {
  const _NewNotebookDialog({required this.defaultTitle});

  /// Used when the title is left empty.
  final String defaultTitle;
  @override
  State<_NewNotebookDialog> createState() => _NewNotebookDialogState();
}

class _NewNotebookDialogState extends State<_NewNotebookDialog> {
  final _titleCtrl = TextEditingController();
  Color _color = HwTheme.cover1;
  CoverStyle _style = CoverStyle.auto;
  String _paper = 'lined';
  Size _pageSize = pageSizePresetSize(PageSizePreset.a4);
  bool _patternsOpen = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final typed = _titleCtrl.text.trim();
    final t = typed.isEmpty ? widget.defaultTitle : typed;
    Navigator.of(context)
        .pop(_NewNotebookResult(t, _color, _style, _paper, _pageSize));
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    Widget label(String t) => Text(t,
        style: TextStyle(
            fontSize: 11,
            color: p.ink2,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w600));
    final texture = coverTextureFor(_paper);
    return AlertDialog(
      backgroundColor: p.paper0,
      title: Text(l10n.libNewNotebook),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The notebook as it will sit in the library, live. The top
              // gap keeps the field's floating label inside the scroll view.
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NotebookCover(
                    color: _color,
                    title: _titleCtrl.text.trim().isEmpty
                        ? widget.defaultTitle
                        : _titleCtrl.text.trim(),
                    texture: texture,
                    style: _style,
                    width: 96,
                    height: 128,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _titleCtrl,
                          autofocus: true,
                          onChanged: (_) => setState(() {}),
                          onEditingComplete: _submit,
                          decoration: InputDecoration(
                            labelText: l10n.libNotebookTitleLabel,
                            hintText: widget.defaultTitle,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        label(l10n.libCoverLabel),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final (i, c) in HwTheme.covers.indexed)
                              Semantics(
                        button: true,
                        selected: _color == c,
                        label: '${l10n.libCoverColor} ${i + 1}',
                        child: GestureDetector(
                                onTap: () => setState(() => _color = c),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: c,
                                    borderRadius: BorderRadius.circular(6),
                                    border: _color == c
                                        ? Border.all(color: p.ink0, width: 2)
                                        : null,
                                  ),
                                ),
                              )),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              label(l10n.libPaperLabel),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _paperSwatch(l10n.libPaperBlank, 'blank'),
                  _paperSwatch(l10n.libPaperLined, 'lined'),
                  _paperSwatch(l10n.libPaperGrid, 'grid'),
                  _paperSwatch(l10n.libPaperDotted, 'dotted'),
                ],
              ),
              const SizedBox(height: 20),
              PageSizePicker(
                label: label(l10n.pageSizeLabel),
                size: _pageSize,
                onChanged: (size) => setState(() => _pageSize = size),
              ),
              const SizedBox(height: 16),
              // Pattern folds away: the preview above already shows it.
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => setState(() => _patternsOpen = !_patternsOpen),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(child: label(l10n.libCoverPattern)),
                      Text(_coverStyleName(l10n, _style),
                          style: TextStyle(fontSize: 12, color: p.ink2)),
                      Icon(
                          _patternsOpen
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 20,
                          color: p.ink2),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: !_patternsOpen
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final st in CoverStyle.values)
                              Tooltip(
                                message: _coverStyleName(l10n, st),
                                child: Semantics(
                                  button: true,
                                  selected: st == _style,
                                  label: _coverStyleName(l10n, st),
                                  child: GestureDetector(
                                    onTap: () => setState(() => _style = st),
                                    child: _CoverStyleSwatch(
                                      color: _color,
                                      style: st,
                                      texture: texture,
                                      selected: st == _style,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.libCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.libCreate),
        ),
      ],
    );
  }

  /// A small page showing the paper itself, labelled underneath.
  Widget _paperSwatch(String label, String type) {
    final p = HwThemeScope.of(context);
    final selected = _paper == type;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: () => setState(() => _paper = type),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 48,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                    color: selected ? p.accent : p.paper3,
                    width: selected ? 2 : 1),
              ),
              child: CustomPaint(painter: _PaperMiniPainter(type)),
            ),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: selected ? p.ink0 : p.ink2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
          ],
        ),
      ),
    );
  }
}

/// Lines, grid or dots at a miniature scale, for the paper swatches.
class _PaperMiniPainter extends CustomPainter {
  final String type;
  _PaperMiniPainter(this.type);

  @override
  void paint(Canvas canvas, Size size) {
    const step = 7.0;
    final ink = Paint()
      ..color = const Color(0xFF9FB3C8)
      ..strokeWidth = 0.8;
    switch (type) {
      case 'lined':
        for (var y = step * 1.5; y < size.height - 3; y += step) {
          canvas.drawLine(Offset(4, y), Offset(size.width - 4, y), ink);
        }
      case 'grid':
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), ink);
        }
        for (var x = step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), ink);
        }
      case 'dotted':
        final dot = Paint()..color = const Color(0xFF8DA2B8);
        for (var y = step; y < size.height; y += step) {
          for (var x = step; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 0.9, dot);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_PaperMiniPainter old) => old.type != type;
}

/// Single-line name prompt with inline validation; Enter confirms.
class _NameDialog extends StatefulWidget {
  final String title;
  final String? hint;
  final String initial;
  final String confirmLabel;
  const _NameDialog({
    required this.title,
    this.hint,
    required this.initial,
    required this.confirmLabel,
  });

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _ctrl = TextEditingController(text: widget.initial);
  bool _showError = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final t = _ctrl.text.trim();
    if (t.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.of(context).pop(t);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        onChanged: (_) {
          if (_showError) setState(() => _showError = false);
        },
        onEditingComplete: _submit,
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: _showError ? l10n.qlNameRequired : null,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.libCancel)),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

/// "Choose a notebook": shown under the title while a tray is waiting.
class _TrayHint extends StatelessWidget {
  final PagesTray tray;
  final double hPad;
  const _TrayHint({required this.tray, required this.hPad});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: HwIcon(tray.isMove ? 'move' : 'paste',
              size: 16, color: p.accentDeep),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              tray.isMove
                  ? l.pgtLibHintMove(tray.count)
                  : l.pgtLibHintPaste(tray.count),
              style: TextStyle(fontSize: 13.5, height: 1.3, color: p.accentDeep)),
        ),
      ]),
    );
  }
}

/// Tag on the cover of the notebook a pending move comes from.
class _MovingBadge extends StatelessWidget {
  final int count;
  const _MovingBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
      decoration: BoxDecoration(
        color: p.paper0,
        borderRadius: BorderRadius.circular(12),
        border: hwEinkBorder(p),
        boxShadow: p.eink ? null : [
          BoxShadow(
              color: p.ink0.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        HwIcon('move', size: 13, color: p.accent),
        const SizedBox(width: 5),
        Text(AppLocalizations.of(context).pgtBadgeMoving(count),
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w600, color: p.ink0)),
      ]),
    );
  }
}
