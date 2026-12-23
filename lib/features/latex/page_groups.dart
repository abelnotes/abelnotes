// Cuts a page's strokes into blocks: a small graph net says which strokes
// belong together and what each one looks like (README.md). It runs in the C
// engine, off the UI thread (page_net.dart).

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/ink_recognizer/model_file.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'page_net.dart';

const pageGroupsAsset = 'assets/models/page_groups.ablm';

/// Changes with the asset: pages are read again for search.
const pageGroupsVersion = 'pg4';

/// What a block is; [mark] is ink with no content of its own (a frame, an arrow).
enum BlockKind { text, formula, circuit, drawing, mark }

/// Strokes of one block, in writing order, and how sure the net is of each kind.
typedef StrokeGroup = ({List<int> ids, BlockKind kind, List<double> probs});

/// Added to every "same block" score: the net joins a little too eagerly.
const _joinBias = -2.0;

/// Without the net: all of the ink as one drawing.
Future<List<StrokeGroup>> wholePicture(List<StrokeData> strokes) async => [
      if (strokes.isNotEmpty)
        (ids: [for (var i = 0; i < strokes.length; i++) i], kind: BlockKind.drawing, probs: const [0, 0, 0, 1, 0])
    ];

const _kinds = 5;

/// Tensors in the order the engine takes them (page_groups.c).
List<String> _order(int rounds) => [
      for (final n in ['in1', 'in2', 'e1']) ...['$n.weight', '$n.bias'],
      for (var r = 0; r < rounds; r++)
        for (final n in [
          'hi.weight',
          'hi.bias',
          'hj.weight',
          'e.weight',
          'm.weight',
          'm.bias',
          'u.weight',
          'u.bias',
          'ua.weight'
        ])
          'r$r.$n',
      ...['qs.weight', 'qs.bias', 'qd.weight', 'qe.weight', 'q2.weight', 'q2.bias'],
      for (final n in ['k1', 'k2']) ...['$n.weight', '$n.bias'],
    ];

class PageGrouper {
  PageGrouper._(this._net);

  final PageNet _net;

  /// [bytes] of [pageGroupsAsset]; null where the engine cannot run. To be
  /// [close]d.
  static Future<PageGrouper?> open(Uint8List bytes) async {
    final f = ModelFile.parse(bytes), rounds = f.names.where((n) => n.endsWith('.ua.weight')).length;
    final parts = [for (final n in _order(rounds)) f[n].floats];
    final w = Float32List(parts.fold(0, (n, p) => n + p.length));
    var at = 0;
    for (final p in parts) {
      w.setAll(at, p);
      at += p.length;
    }
    final net = await PageNet.load(w, dim: f['in2.bias'].length, edge: f['e1.bias'].length, rounds: rounds);
    return net == null ? null : PageGrouper._(net);
  }

  void close() => _net.dispose();

  /// Every stroke in exactly one group.
  Future<List<StrokeGroup>> group(List<StrokeData> strokes) async {
    final n = strokes.length;
    if (n < 2) {
      return [
        if (n == 1) (ids: const [0], kind: BlockKind.mark, probs: const [0, 0, 0, 0, 1])
      ];
    }
    final starts = Int32List(n), xy = Float32List(2 * strokes.fold(0, (m, s) => m + s.points.length));
    var at = 0;
    for (var i = 0; i < n; i++) {
      starts[i] = at ~/ 2;
      for (final p in strokes[i].points) {
        xy[at++] = p.x;
        xy[at++] = p.y;
      }
    }
    final r = await _net.run(xy, starts, _joinBias);
    if (r == null) throw StateError('page net failed');
    final groups = <int, List<int>>{};
    for (var i = 0; i < n; i++) {
      (groups[r.ids[i]] ??= []).add(i);
    }
    return [for (final ids in groups.values) _group(ids, r.kinds)];
  }

  /// What the strokes [ids] look like together.
  static StrokeGroup _group(List<int> ids, Float32List kinds) {
    final s = [
      for (var c = 0; c < _kinds; c++)
        math.exp(ids.fold(0.0, (a, i) => a + math.log(kinds[i * _kinds + c] + 1e-6)) / ids.length)
    ];
    final all = s.reduce((a, b) => a + b);
    var top = 0;
    for (var c = 1; c < _kinds; c++) {
      if (s[c] > s[top]) top = c;
    }
    return (ids: ids, kind: BlockKind.values[top], probs: [for (final v in s) v / all]);
  }
}
