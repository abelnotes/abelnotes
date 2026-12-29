// The whole document as it will come out, before it is saved. Unsure readings
// are underlined; tapping anything opens it for writing under its line, beside
// the ink it came from, and the document follows as it is typed.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

import 'math_text.dart';
import 'circuit_drawing.dart';
import 'page_layout.dart';
import 'page_reader.dart';
import 'placed.dart';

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

  /// The piece being put right.
  PageBlock? _open;

  /// Taps on words inside a paragraph, by the ink they were read from.
  final _taps = <Set<String>, TapGestureRecognizer>{};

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
    for (final t in _taps.values) {
      t.dispose();
    }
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

  /// [text] typed over what [b] was read as; null for what cannot be typed.
  void _write(ReadPage page, PageBlock b, String text) {
    final PageBlock to;
    switch (b) {
      case FormulaBlock():
        final latex = bareMath(text);
        if (latex.isEmpty) return;
        to = FormulaBlock(b.box, latex, ids: b.ids);
      case TextBlock():
        if (text.trim().isEmpty) return;
        to = TextBlock(b.box, text.trim(), ids: b.ids);
      case CircuitBlock() || PictureBlock():
        return;
    }
    // Also in the list of unsure ones: it stays open while it is typed in.
    _open = b;
    _swap(page, b, to);
  }

  /// Leaves [b] out of the document, until it is asked back.
  void _remove(ReadPage page, PageBlock b) {
    final at = page.blocks.indexOf(b);
    if (at < 0) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      page.blocks.removeAt(at);
      if (_open == b) _open = null;
      _edited = true;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.rvLeftOut),
        action: SnackBarAction(
          label: l10n.csShortcutUndo,
          onPressed: () {
            if (mounted) setState(() => page.blocks.insert(at.clamp(0, page.blocks.length), b));
          },
        ),
      ));
  }

  void _toggle(PageBlock b) => setState(() => _open = _open == b ? null : b);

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
    final unsureRows = [
      if (_onlyUnsure)
        for (final p in _pages)
          for (final b in p.blocks)
            if (_isUnsure(b) || b == _open) (p, b)
    ];
    final only = unsureRows.isNotEmpty;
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
              chip: unsure == 0 && !only
                  ? null
                  : FilterChip(
                      label: Text(l10n.rvToCheck(unsure)),
                      selected: only,
                      visualDensity: VisualDensity.compact,
                      onSelected: (v) => setState(() {
                        _onlyUnsure = v;
                        _open = null;
                      }),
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
    Widget piece(PageBlock b) => _Piece(
          key: ObjectKey(b),
          block: b,
          asPicture: _asPicture(b),
          // Typed on the page: nothing was read.
          onTap: b.ids.isEmpty ? null : () => _toggle(b),
          open: _open == b,
          unsure: _isUnsure(b),
          ink: _asPicture(b) || (b is CircuitBlock && b.drawing == null) ? _inkOf(page, b) : null,
        );

    Widget line(List<PageBlock> row, Frame f) => Placed(
          at: indentOf(row.first, f),
          child: Text.rich(
            TextSpan(children: [
              for (final (i, b) in row.indexed) ...[
                if (i > 0) const TextSpan(text: ' '),
                if (b is TextBlock)
                  TextSpan(
                    text: b.text,
                    recognizer: b.ids.isEmpty
                        ? null
                        : ((_taps[b.ids] ??= TapGestureRecognizer())..onTap = () => _toggle(b)),
                    mouseCursor: b.ids.isEmpty ? null : SystemMouseCursors.click,
                    style: TextStyle(
                      backgroundColor: _open == b ? hw.accentSoft : null,
                      decoration: _isUnsure(b) ? TextDecoration.underline : null,
                      decorationColor: HwTheme.syncPending,
                      decorationThickness: 2,
                    ),
                  )
                else
                  WidgetSpan(alignment: PlaceholderAlignment.middle, child: piece(b)),
              ],
            ]),
            style: TextStyle(color: hw.ink0, fontSize: 16, height: 1.6),
          ),
        );

    // [open]: the piece being put right is shown under its own line.
    Iterable<Widget> bands(List<PageBlock> blocks, Frame f, {bool open = true}) sync* {
      Iterable<Widget> parts(List<PageBlock> blocks) sync* {
        for (final part in flow(blocks)) {
          final rows = part.alone == null ? part.lines : [[part.alone!]];
          yield SizedBox(height: part.alone == null ? 6 : 5);
          for (final row in rows) {
            yield part.alone == null ? line(row, f) : Placed(at: indentOf(row.single, f), child: piece(row.single));
            if (open && _open != null && row.contains(_open)) yield _row(page, _open!, wide);
          }
          yield SizedBox(height: part.alone == null ? 6 : 5);
        }
      }

      for (final band in pageBands(blocks, page.width)) {
        // A phone has no room for two things side by side.
        if (band.right.isEmpty || !wide) {
          yield* parts([...band.left, ...band.right]);
          continue;
        }
        final (left, right, part) = split(band, f);
        Widget stack(List<PageBlock> v, Frame f, double part) => Expanded(
              flex: (part * 100).round(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...bands(v, f, open: false)],
              ),
            );
        yield Row(
          crossAxisAlignment: startTogether(band) ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [stack(band.left, left, part), const SizedBox(width: 12), stack(band.right, right, 1 - part)],
        );
        if (open && _open != null && (band.left.contains(_open) || band.right.contains(_open))) {
          yield _row(page, _open!, wide);
        }
      }
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 12, vertical: wide ? 28 : 16),
      decoration: BoxDecoration(
        color: hw.paper0,
        borderRadius: BorderRadius.circular(HwTheme.rSm),
        border: Border.all(color: hw.paper3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [...bands(page.blocks, pageFrame(page.blocks, page.width))],
      ),
    );
  }

  bool _asPicture(PageBlock b) => b is PictureBlock || (b is CircuitBlock && widget.circuitsAsPictures);

  Widget _row(ReadPage page, PageBlock b, bool wide) => _BlockRow(
        // The same ink stays the same field while its reading changes.
        key: ObjectKey(b.ids),
        block: b,
        focus: _open == b && !_onlyUnsure,
        wide: wide,
        ink: b.ids.isEmpty ? null : _inkOf(page, b),
        asPicture: _asPicture(b),
        onWrite: b is FormulaBlock || (b is TextBlock && !b.typed) ? (text) => _write(page, b, text) : null,
        onRemove: () => _remove(page, b),
        onRight: _isUnsure(b)
            ? () {
                _swap(
                    page,
                    b,
                    b is FormulaBlock
                        ? FormulaBlock(b.box, b.latex, ids: b.ids)
                        : TextBlock(b.box, (b as TextBlock).text, ids: b.ids));
                setState(() => _open = null);
              }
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
          border: unsure ? const Border(bottom: BorderSide(color: HwTheme.syncPending, width: 1.5)) : null,
        ),
        child: ink != null
            ? _Ink(ink!, tall: true, hug: true)
            : switch (block) {
                TextBlock(:final text) => Text(text, style: TextStyle(color: hw.ink0, fontSize: 15, height: 1.45)),
                FormulaBlock(:final latex) => _Formula(latex),
                CircuitBlock(:final drawing?) => CircuitView(drawing, color: hw.ink0),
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

/// The ink on one side, a field with what it was read as on the other.
class _BlockRow extends StatefulWidget {
  const _BlockRow({
    super.key,
    required this.block,
    required this.wide,
    required this.asPicture,
    required this.focus,
    required this.onRemove,
    this.ink,
    this.onWrite,
    this.onRight,
    this.onPicture,
    this.onBack,
  });

  final PageBlock block;
  final bool wide, asPicture, focus;

  /// Null for what was typed: there is no ink to compare with.
  final Future<Uint8List?>? ink;
  final ValueChanged<String>? onWrite;
  final VoidCallback onRemove;
  final VoidCallback? onRight, onPicture, onBack;

  @override
  State<_BlockRow> createState() => _BlockRowState();
}

class _BlockRowState extends State<_BlockRow> {
  late final _text = TextEditingController(text: _said(widget.block));

  static String _said(PageBlock b) => switch (b) {
        TextBlock(:final text) => text,
        FormulaBlock(:final latex) => latex,
        _ => '',
      };

  @override
  void didUpdateWidget(_BlockRow old) {
    super.didUpdateWidget(old);
    // Back from a picture: the field was away meanwhile.
    if (old.onWrite == null && widget.onWrite != null) _text.text = _said(widget.block);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), hw = HwThemeScope.of(context);
    final block = widget.block, unsure = widget.onRight != null, wide = widget.wide;
    // A picture is already the ink, right above.
    final picture = widget.ink == null || (widget.asPicture && widget.focus) ? null : _Ink(widget.ink!, tall: widget.asPicture);
    Widget button(String tip, IconData icon, VoidCallback? onPressed, {Color? color}) => onPressed == null
        ? const SizedBox.shrink()
        : IconButton(tooltip: tip, color: color ?? hw.ink2, icon: Icon(icon), onPressed: onPressed);
    final said = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.onWrite != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _text,
            autofocus: widget.focus,
            minLines: 1,
            maxLines: 6,
            autocorrect: block is TextBlock,
            enableSuggestions: block is TextBlock,
            style: block is FormulaBlock
                ? TextStyle(fontFamily: HwTheme.fontMono, fontSize: 14, color: hw.ink0)
                : TextStyle(fontSize: 16, color: hw.ink0),
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: block is FormulaBlock ? 'LaTeX' : null,
              errorText: block is FormulaBlock && Math.tex(mathLines(block.latex)).parseError != null
                  ? l10n.mathEditInvalid
                  : null,
            ),
            onChanged: widget.onWrite,
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Row(children: [
            Icon(widget.asPicture ? Icons.image_outlined : Icons.electrical_services_rounded, size: 18, color: hw.ink2),
            const SizedBox(width: 8),
            Flexible(
                child: Text(widget.asPicture ? l10n.rvStaysPicture : l10n.rvCircuitCode,
                    style: TextStyle(color: hw.ink2))),
          ]),
        ),
      // In the list of unsure ones there is no document above to see it in.
      if (block case FormulaBlock(:final latex) when !widget.focus && !widget.asPicture)
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 0), child: _Formula(latex)),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        button(l10n.donMarkReviewed, Icons.check_rounded, widget.onRight, color: hw.accent),
        button(l10n.rvAsRead, Icons.undo_rounded, widget.onBack),
        button(l10n.rvAsPicture, Icons.image_outlined, widget.onPicture),
        button(l10n.csDelete, Icons.delete_outline_rounded, widget.onRemove),
      ]),
    ]);
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: hw.paper0,
        borderRadius: BorderRadius.circular(HwTheme.rMd),
        border: Border.all(color: unsure ? HwTheme.syncPending : hw.paper3, width: unsure ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (picture == null)
          said
        else if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: picture),
            Expanded(flex: 6, child: said),
          ])
        else ...[picture, said],
      ]),
    );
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
