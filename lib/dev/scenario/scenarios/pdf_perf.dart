// A long PDF through the real import: how long a page takes and how long the
// screen stops answering, then turning its pages.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/pdf_import_flow.dart';
import 'package:abelnotes/features/canvas/presentation/editor/pdf_range_dialog.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import '../scn_rss.dart';
import 'scn_support.dart';

const _scn = 'pdf_perf';
const _pages = int.fromEnvironment('ABEL_SCN_PAGES', defaultValue: 40);

Future<void> pdfPerf(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final nav = syncNavigatorKey.currentState!;
  NotebookEntry? entry;
  final sw = Stopwatch()..start();
  try {
    final doc = pw.Document();
    for (var i = 0; i < _pages; i++) {
      doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Column(children: [
                for (var l = 0; l < 45; l++)
                  pw.Text('Page $i line $l: the quick brown fox jumps over the lazy dog, twice'),
                pw.Container(height: 40, color: PdfColors.primaries[i % 12]),
              ])));
    }
    final bytes = await doc.save();
    entry = await library.createNotebook(title: 'scn-pdf-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    BuildContext? context;
    WidgetRef? ref;
    nav.push(MaterialPageRoute(builder: (_) => Scaffold(body: Consumer(builder: (c, r, _) {
          context = c;
          ref = r;
          return const SizedBox.expand();
        }))));
    await Future<void>.delayed(const Duration(seconds: 1));
    final flow = PdfImportFlow(
        context: context!, ref: ref!, getSharpener: () => null, reloadPdfSources: () async {});
    sw.reset();
    final stall = await scnLongestStall(() async {
      final done = flow.insertPdf(bytes, 'long', Offset.zero);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      nav.pop(const PdfImportRange.all());
      await done;
    });
    final n = container.read(canvasProvider)!.document.pages.length;
    scnStep(_scn, 'import', ok: n == _pages, extra: {
      'ms': sw.elapsedMilliseconds - 1500, 'stall_ms': stall, 'pages': n, 'rss_mb': scnRssMb()});
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future<void>.delayed(const Duration(seconds: 2));
    final turns = <int>[];
    final worst = await scnLongestStall(() async {
      for (var i = 0; i < 15; i++) {
        sw.reset();
        canvas.goToPage(i * 2 % n);
        while (true) {
          await Future<void>.delayed(const Duration(milliseconds: 4));
          final s = container.read(canvasProvider)!;
          final img = s.currentPage?.layers.content.whereType<ImageElement>().firstOrNull;
          if (img != null && s.imageCache[img.data.assetPath] != null || sw.elapsedMilliseconds > 4000) break;
        }
        turns.add(sw.elapsedMilliseconds);
      }
    });
    turns.sort();
    scnStep(_scn, 'turn', extra: {'p50': turns[7], 'max': turns.last, 'stall_ms': worst, 'shot': 'pdf_perf'});
    await Future<void>.delayed(const Duration(seconds: 1));
    nav.pop();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await canvas.closeNotebook();
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(3).join(' | ')}');
  }
  if (entry != null) await library.deleteNotebook(entry);
}
