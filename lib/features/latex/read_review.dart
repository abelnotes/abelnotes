// The whole document as it was read, before it is saved. Unsure readings are
// marked; a piece that is tapped shows the ink it came from, and can be put
// right or kept as a picture.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import 'package:abelnotes/features/canvas/presentation/math_editor_dialog.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

import 'math_text.dart';
import 'page_reader.dart';

/// One page as it was read, and as the user leaves it.
class ReadPage {
  ReadPage(this.fileName, this.number, this.width, this.blocks);
  final String fileName;

  /// Its place in the notebook, from 1.
  final int number;
  final double width;
  final List<PageBlock> blocks;
}

class ReadReview extends StatefulWidget {
  const ReadReview({
    super.key,
    required this.title,
    required this.total,
    required this.read,
    required this.ink,
    required this.save,
    this.circuitsAsPictures = false,
  });

  final String title;

  /// Pages to read.
  final int total;

  /// Reads the pages in order, handing over each; stops once [stopped] says
  /// so. False when the notebook went away meanwhile.
  final Future<bool> Function(void Function(ReadPage page) add, bool Function() stopped) read;

  /// The ink of a block, as a PNG.
  final Future<Uint8List?> Function(ReadPage page, PageBlock block) ink;

  /// Writes the file; false when the user backed out of it.
  final Future<bool> Function(List<ReadPage> pages) save;
  final bool circuitsAsPictures;

  @override
  State<ReadReview> createState() => _ReadReviewState();
}

class _ReadReviewState extends State<ReadReview> {
  final _pages = <ReadPage>[];

  /// What stood where the user asked for a picture.
  final _before = <PageBlock, PageBlock>{};
  final _pictures = <PageBlock, Future<Uint8List?>>{};
  Future<void> _drawing = Future.value();
  var _reading = true, _saving = false, _edited = false, _onlyUnsure = false, _left = false;

  /// Save was pressed before the last page was read.
  var _saveNext = false;

  /// The piece shown with its ink.
  PageBlock? _open;

  /// More ink pictures than this are drawn again when scrolled back to.
  static const _keptPictures = 60;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _left = true;
    super.dispose();
  }

  Future<void> _read() async {
    final whole = await widget.read((p) {
      if (mounted) setState(() => _pages.add(p));
    }, () => _left);
    if (!mounted) return;
    if (!whole) {
      Navigator.pop(context, false);
    } else {
      setState(() => _reading = false);
      if (_saveNext && _pages.isNotEmpty) await _save();
    }
  }

  Future<void> _save() async {
    if (_reading) {
      setState(() => _saveNext = !_saveNext);
      return;
    }
    setState(() {
      _saving = true;
      _saveNext = false;
    });
    final saved = await widget.save(_pages);
    if (!mounted) return;
    if (saved) {
      setState(() => _edited = false);
      Navigator.pop(context, true);
    } else {
      setState(() => _saving = false);
    }
  }

  /// One at a time: a fast scroll must not draw a page's worth at once.
  Future<Uint8List?> _inkOf(ReadPage page, PageBlock b) {
    final had = _pictures.remove(b);
    if (had != null) return _pictures[b] = had;
    while (_pictures.length >= _keptPictures) {
      _pictures.remove(_pictures.keys.first);
    }
    final made = _drawing.then((_) => _left ? null : widget.ink(page, b)).catchError((Object _) => null);
    _drawing = made;
    return _pictures[b] = made;
  }

  void _swap(ReadPage page, PageBlock from, PageBlock to) {
    final at = page.blocks.indexOf(from);
    if (at < 0) return;
    setState(() {
      page.blocks[at] = to;
      if (_open == from) _open = to;
      // Same ink, same picture.
      final drawn = _pictures[from];
      if (drawn != null) _pictures[to] = drawn;
      _edited = true;
    });
  }

  Future<void> _edit(ReadPage page, PageBlock b) async {
    switch (b) {
      case FormulaBlock():
        final latex = await showMathEditorDialog(context, initial: b.latex);
        if (latex != null && mounted) _swap(page, b, FormulaBlock(b.box, latex, ids: b.ids));
      case TextBlock():
        final text = await showDialog<String>(context: context, builder: (_) => _TextEditor(b.text));
        if (text != null && text.trim().isNotEmpty && mounted) _swap(page, b, TextBlock(b.box, text.trim(), ids: b.ids));
      case CircuitBlock() || PictureBlock():
        break;
    }
  }

  Future<void> _askToLeave() async {
    final l10n = AppLocalizations.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.csUnsavedChangesTitle),
        content: Text(l10n.rvLeaveBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.csCancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.csDiscard)),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    setState(() => _edited = false);
    Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), hw = HwThemeScope.of(context);
    final unsure = [for (final p in _pages) ...p.blocks.where(_isUnsure)].length;
    final only = _onlyUnsure && unsure > 0;
    final unsureRows = [
      if (only)
        for (final p in _pages)
          for (final b in p.blocks)
            if (_isUnsure(b)) (p, b)
    ];
    return PopScope(
      canPop: !_edited && !_saving,
      onPopInvokedWithResult: (did, _) {
        if (!did && !_saving) unawaited(_askToLeave());
      },
      child: Scaffold(
        backgroundColor: hw.paper1,
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            FilledButton(
              onPressed: _saving || (!_reading && _pages.isEmpty) ? null : _save,
              child: _saveNext || _saving
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox.square(
                          dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: hw.onAccent)),
                      const SizedBox(width: 8),
                      Text(l10n.csSave),
                    ])
                  : Text(l10n.csSave),
            ),
            const SizedBox(width: 12),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(44),
            child: _StatusStrip(
              text: _reading
                  ? l10n.csGeneratingLatex((_pages.length + 1).clamp(1, widget.total), widget.total)
                  : l10n.rvIntro,
              progress: _reading
                  ? (_pages.isEmpty ? null : _pages.length / widget.total)
                  : _saving
                      ? null
                      : 1,
              chip: unsure == 0
                  ? null
                  : FilterChip(
                      label: Text(l10n.rvToCheck(unsure)),
                      selected: only,
                      visualDensity: VisualDensity.compact,
                      onSelected: (v) => setState(() => _onlyUnsure = v),
                    ),
            ),
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: box.maxWidth > 1100 ? (box.maxWidth - 1068) / 2 : 16, vertical: 12),
              itemCount: only ? unsureRows.length : _pages.length,
              itemBuilder: (context, i) {
                final wide = box.maxWidth >= 720;
                if (only) return _row(unsureRows[i].$1, unsureRows[i].$2, wide);
                final page = _pages[i];
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, i == 0 ? 4 : 20, 4, 8),
                    child: Text(l10n.csPageNumber(page.number),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: hw.ink2)),
                  ),
                  _sheet(page, wide, hw),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }

  /// One page as it will come out.
  Widget _sheet(ReadPage page, bool wide, HwPalette hw) {
    Iterable<Widget> line(List<PageBlock> row) sync* {
      Widget piece(PageBlock b) => _Piece(
            key: ObjectKey(b),
            block: b,
            asPicture: _asPicture(b),
            // Typed on the page: nothing was read.
            onTap: b.ids.isEmpty ? null : () => setState(() => _open = _open == b ? null : b),
            open: _open == b,
            unsure: _isUnsure(b),
            ink: _asPicture(b) || b is CircuitBlock ? _inkOf(page, b) : null,
          );
      yield Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: row.length > 1
            ? Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final b in row) piece(b),
              ])
            : Align(
                alignment: row.single is TextBlock || _wasText(row.single) ? Alignment.centerLeft : Alignment.center,
                child: piece(row.single),
              ),
      );
      if (_open != null && row.contains(_open)) yield _row(page, _open!, wide);
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 12, vertical: wide ? 28 : 16),
      decoration: BoxDecoration(
        color: hw.paper0,
        borderRadius: BorderRadius.circular(HwTheme.rSm),
        border: Border.all(color: hw.paper3),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final part in flow(page.blocks))
          if (part.alone case final b?) ...line([b]) else for (final row in part.lines) ...line(row),
      ]),
    );
  }

  /// Writing kept as a picture stays at the margin.
  bool _wasText(PageBlock b) => _before[b] is TextBlock;

  bool _asPicture(PageBlock b) => b is PictureBlock || (b is CircuitBlock && widget.circuitsAsPictures);

  Widget _row(ReadPage page, PageBlock b, bool wide) => _BlockRow(
        key: ObjectKey((page, b)),
        block: b,
        wide: wide,
        ink: b.ids.isEmpty ? null : _inkOf(page, b),
        asPicture: _asPicture(b),
        onEdit: b is FormulaBlock || (b is TextBlock && !b.typed) ? () => _edit(page, b) : null,
        onRight: _isUnsure(b)
            ? () => _swap(
                page,
                b,
                b is FormulaBlock
                    ? FormulaBlock(b.box, b.latex, ids: b.ids)
                    : TextBlock(b.box, (b as TextBlock).text, ids: b.ids))
            : null,
        onPicture: b.ids.isEmpty || _asPicture(b)
            ? null
            : () {
                final picture = PictureBlock(b.box.inflate(3), b.ids);
                _before[picture] = b;
                _swap(page, b, picture);
              },
        onBack: _before[b] == null ? null : () => _swap(page, b, _before[b]!),
      );

  static bool _isUnsure(PageBlock b) => switch (b) {
        FormulaBlock(:final unsure) || TextBlock(:final unsure) => unsure,
        _ => false,
      };
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.text, required this.progress, this.chip});
  final String text;

  /// Null while there is no telling, 1 when done.
  final double? progress;
  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    final hw = HwThemeScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 41,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(
                child: Text(text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: hw.ink2)),
              ),
              if (chip != null) ...[const SizedBox(width: 12), chip!],
            ]),
          ),
        ),
        SizedBox(height: 3, child: progress == 1 ? null : LinearProgressIndicator(value: progress)),
      ],
    );
  }
}

/// A block in its place in the document.
class _Piece extends StatelessWidget {
  const _Piece(
      {super.key, required this.block, required this.asPicture, required this.open, required this.unsure, this.onTap, this.ink});
  final PageBlock block;
  final bool asPicture, open, unsure;
  final VoidCallback? onTap;

  /// Set where the ink itself is shown.
  final Future<Uint8List?>? ink;

  @override
  Widget build(BuildContext context) {
    final hw = HwThemeScope.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(HwTheme.rXs),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: open ? hw.accentSoft : null,
          borderRadius: BorderRadius.circular(HwTheme.rXs),
          border: unsure ? Border.all(color: HwTheme.syncPending, width: 1.5) : null,
        ),
        child: ink != null
            ? _Ink(ink!, tall: true, hug: true)
            : switch (block) {
                TextBlock(:final text) => Text(text, style: TextStyle(color: hw.ink0, fontSize: 15, height: 1.45)),
                FormulaBlock(:final latex) => _Formula(latex),
                CircuitBlock() || PictureBlock() => const SizedBox.shrink(),
              },
      ),
    );
  }
}

class _Formula extends StatelessWidget {
  const _Formula(this.latex);
  final String latex;

  @override
  Widget build(BuildContext context) {
    final ink = HwThemeScope.of(context).ink0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Math.tex(
        mathLines(latex),
        mathStyle: MathStyle.display,
        textStyle: TextStyle(fontSize: 18, color: ink),
        onErrorFallback: (_) => Text(latex, style: TextStyle(fontFamily: HwTheme.fontMono, fontSize: 13, color: ink)),
      ),
    );
  }
}

/// The ink on one side, what it was read as on the other.
class _BlockRow extends StatelessWidget {
  const _BlockRow({
    super.key,
    required this.block,
    required this.wide,
    required this.asPicture,
    this.ink,
    this.onEdit,
    this.onRight,
    this.onPicture,
    this.onBack,
  });

  final PageBlock block;
  final bool wide, asPicture;

  /// Null for what was typed: there is no ink to compare with.
  final Future<Uint8List?>? ink;
  final VoidCallback? onEdit, onRight, onPicture, onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), hw = HwThemeScope.of(context);
    final unsure = onRight != null;
    final picture = ink == null ? null : _Ink(ink!, tall: asPicture);
    final said = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: InkWell(onTap: onEdit, borderRadius: BorderRadius.circular(HwTheme.rSm), child: _said(context))),
      if (onRight != null)
        IconButton(
            tooltip: l10n.donMarkReviewed, color: hw.accent, icon: const Icon(Icons.check_rounded), onPressed: onRight),
      if (onEdit != null)
        IconButton(tooltip: l10n.rvEdit, color: hw.ink2, icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
      if (onPicture != null)
        IconButton(
            tooltip: l10n.rvAsPicture, color: hw.ink2, icon: const Icon(Icons.image_outlined), onPressed: onPicture),
      if (onBack != null)
        IconButton(tooltip: l10n.rvAsRead, color: hw.ink2, icon: const Icon(Icons.undo_rounded), onPressed: onBack),
    ]);
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: hw.paper0,
        borderRadius: BorderRadius.circular(HwTheme.rMd),
        border: Border.all(color: unsure ? HwTheme.syncPending : hw.paper3, width: unsure ? 1.5 : 1),
      ),
      child: picture == null
          ? said
          : wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 5, child: picture),
                  Expanded(flex: 6, child: said),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [picture, said]),
    );
  }

  Widget _said(BuildContext context) {
    final l10n = AppLocalizations.of(context), hw = HwThemeScope.of(context);
    const pad = EdgeInsets.all(12);
    Widget note(IconData icon, String text) => Padding(
          padding: pad,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: hw.ink2),
            const SizedBox(width: 8),
            Flexible(child: Text(text, style: TextStyle(color: hw.ink2))),
          ]),
        );
    if (asPicture) return note(Icons.image_outlined, l10n.rvStaysPicture);
    return switch (block) {
      TextBlock(:final text) => Padding(padding: pad, child: Text(text, style: TextStyle(color: hw.ink0, height: 1.4))),
      FormulaBlock(:final latex) => Padding(padding: pad, child: _Formula(latex)),
      CircuitBlock() => note(Icons.electrical_services_rounded, l10n.rvCircuitCode),
      PictureBlock() => note(Icons.image_outlined, l10n.rvStaysPicture),
    };
  }
}

class _Ink extends StatelessWidget {
  const _Ink(this.png, {required this.tall, this.hug = false});
  final Future<Uint8List?> png;
  final bool tall;

  /// No wider than the ink, instead of filling its side.
  final bool hug;

  @override
  Widget build(BuildContext context) => Container(
        // Ink is drawn for white paper, in the dark theme too.
        color: Colors.white,
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(minHeight: 48, maxHeight: tall ? 300 : 220),
        child: FutureBuilder(
          future: png,
          builder: (_, s) => s.data == null
              ? const SizedBox(height: 32)
              : Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  widthFactor: hug ? 1 : null,
                  // Drawn at twice the page size, shown somewhat larger than on it.
                  child: Image.memory(s.data!, scale: 1.5, fit: BoxFit.scaleDown, gaplessPlayback: true),
                ),
        ),
      );
}

class _TextEditor extends StatefulWidget {
  const _TextEditor(this.initial);
  final String initial;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.rvEditText),
      content: SizedBox(
        width: 480,
        child: TextField(
          controller: _text,
          autofocus: true,
          minLines: 2,
          maxLines: 10,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.csCancel)),
        FilledButton(onPressed: () => Navigator.pop(context, _text.text), child: Text(l10n.csSave)),
      ],
    );
  }
}
