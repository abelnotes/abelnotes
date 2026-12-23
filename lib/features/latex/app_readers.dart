// The app's own recognizers, opened for one export or one lasso and closed after it.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/notebook_provider.dart' show loadInkModel;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/features/canvas/data/ink_recognizer/ink_recognizer_service.dart' as math_ink;
import 'package:abelnotes/features/search/ink_decode.dart';
import 'package:abelnotes/features/search/ink_recognizer.dart';
import 'package:abelnotes/features/search/ink_text.dart';

import 'page_groups.dart';
import 'page_reader.dart';
import 'text_lines.dart' show LineReader;

/// The line reader search uses, opened for one job.
typedef TextReader = ({LineReader read, void Function() close});

/// Null where the engine cannot run.
Future<TextReader?> openTextReader() async {
  final m = await loadInkModel();
  final ocr = await InkRecognizer.load(m.bytes, InkModelMeta.fromJson(jsonDecode(m.metaJson) as Map<String, dynamic>),
      lexicon: m.lexicon == null
          ? null
          : await InkLexicon.parseAsync(m.lexicon!, () => Future<void>.delayed(Duration.zero)));
  if (ocr == null) return null;
  return (
    read: (InkSegment line) async {
      // A frame between lines: the OCR may run on this isolate.
      await Future<void>.delayed(Duration.zero);
      final l = (await ocr.recognizeAsync(line)).where((l) => !l.alt).firstOrNull;
      return l == null ? null : (text: l.text, sure: l.sure);
    },
    close: ocr.dispose,
  );
}

/// Null where the engine cannot run.
Future<PageGrouper?> openPageGrouper() async =>
    PageGrouper.open(Uint8List.sublistView(await rootBundle.load(pageGroupsAsset)));

/// [maths] as a reader; null reads nothing.
FormulaReader mathReader(math_ink.InkRecognizer? maths) => (strokes) async {
      final r = await maths?.recognize(strokes);
      return r == null || !r.ok ? null : (latex: r.latex!, confidence: r.confidence);
    };

/// Runs [body] with every recognizer this platform can load; a missing one
/// reads nothing, and what it would have read is exported as a picture.
Future<T> withPageReaders<T>(WidgetRef ref, Future<T> Function(PageReaders readers) body) async {
  // Listened to, so the auto-disposed recognizers live until the end.
  final circuitSub = ref.listenManual(circuitRecognizerProvider, (_, __) {});
  final mathSub = ref.listenManual(math_ink.inkRecognizerProvider, (_, __) {});
  TextReader? text;
  PageGrouper? pages;
  Future<R?> orNull<R>(Future<R?> f) => f.then<R?>((v) => v, onError: (Object e) {
        debugPrint('[latex] recognizer unavailable: $e');
        return null;
      });
  try {
    final circuit = await orNull(ref.read(circuitRecognizerProvider.future));
    final maths = await orNull(ref.read(math_ink.inkRecognizerProvider.future));
    text = await orNull(openTextReader());
    final cut = pages = await orNull(openPageGrouper());
    return await body(PageReaders(
      group: cut?.group ?? wholePicture,
      circuit: (strokes, width) async => circuit?.recognize(strokes, width),
      formula: mathReader(maths),
      text: text?.read ?? (_) async => null,
    ));
  } finally {
    text?.close();
    pages?.close();
    circuitSub.close();
    mathSub.close();
  }
}
