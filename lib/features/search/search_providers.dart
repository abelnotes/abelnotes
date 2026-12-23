import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/features/latex/page_groups.dart' show pageGroupsAsset;
import 'package:abelnotes/features/search/search_indexer.dart';

/// Keeps the search index current; started by the library screen.
final searchIndexerProvider = Provider<SearchIndexer>((ref) {
  final indexer =
      SearchIndexer(ref.watch(fileServiceProvider), inkModel: loadInkModel);
  ref.onDispose(indexer.dispose);
  return indexer;
});

/// The bundled handwriting model (runs on the C engine: native, or WebAssembly on the web).
Future<InkModel> loadInkModel() async {
  final meta =
      await rootBundle.loadString('assets/models/handwriting_text.json');
  final data = await rootBundle.load('assets/models/handwriting_text.abnn');
  final version =
      (jsonDecode(meta) as Map<String, dynamic>)['version'] as String;
  final lexicon =
      await rootBundle.loadString('assets/models/handwriting_lexicon.tsv');
  final pages = await rootBundle.load(pageGroupsAsset);
  return (
    bytes: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    metaJson: meta,
    version: version,
    lexicon: lexicon,
    pages: pages.buffer.asUint8List(pages.offsetInBytes, pages.lengthInBytes),
  );
}
