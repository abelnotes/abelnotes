import 'dart:typed_data';

/// For each stroke, the stroke that stands for its block, and 5 kind probabilities.
typedef PageNetResult = ({Int32List ids, Float32List kinds});

/// No engine on this platform.
class PageNet {
  PageNet._();

  static Future<PageNet?> load(Float32List weights, {required int dim, required int edge, required int rounds}) async =>
      null;

  Future<PageNetResult?> run(Float32List xy, Int32List starts, double bias) async => null;

  void dispose() {}
}
