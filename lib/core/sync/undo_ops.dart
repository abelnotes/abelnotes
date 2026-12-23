// Undo and redo as element operations on the live page. Design:
// lib/core/sync/README.md ("Undo").
import 'dart:convert';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/shared/utils/stamp.dart';

/// Moves [current] from [from] toward [to], touching only what [current]
/// still holds as [from] had it: work another device did since stays.
PageData revertStep(PageData current,
    {required PageData from, required PageData to}) {
  if (identical(current, from)) return to;
  final fromById = {for (final e in from.layers.content) e.id: e};
  final toById = {for (final e in to.layers.content) e.id: e};
  bool same(ContentElement a, ContentElement b) =>
      identical(a, b) || a == b || sameOnTheWire(a, b);

  final out = <ContentElement>[];
  final have = <String>{};
  for (final e in current.layers.content) {
    final f = fromById[e.id];
    final t = toById[e.id];
    if (f != null && same(e, f)) {
      if (t == null) continue; // added by the step: removed
      out.add(t); // changed by the step: back to [to]
    } else {
      out.add(e); // untouched by the step, or changed since: kept
    }
    have.add(e.id);
  }
  // Removed by the step and not back since: restored after its neighbour.
  final toList = to.layers.content;
  for (var i = 0; i < toList.length; i++) {
    final e = toList[i];
    if (fromById.containsKey(e.id) || have.contains(e.id)) continue;
    var at = 0;
    for (var j = i - 1; j >= 0; j--) {
      final k = out.indexWhere((x) => x.id == toList[j].id);
      if (k >= 0) {
        at = k + 1;
        break;
      }
    }
    out.insert(at, e);
    have.add(e.id);
  }

  final sizeMoved = current.width == from.width && current.height == from.height;
  final refs = [
    for (final r in current.assetReferences)
      if (to.assetReferences.contains(r) || !from.assetReferences.contains(r)) r,
    for (final r in to.assetReferences)
      if (!from.assetReferences.contains(r) &&
          !current.assetReferences.contains(r))
        r,
  ];
  return current.copyWith(
    width: sizeMoved ? to.width : current.width,
    height: sizeMoved ? to.height : current.height,
    layers: RenderingLayers(
        background: current.layers.background == from.layers.background
            ? to.layers.background
            : current.layers.background,
        content: out),
    assetReferences: refs,
    pdfTextLayer: current.pdfTextLayer == from.pdfTextLayer
        ? to.pdfTextLayer
        : current.pdfTextLayer,
    modifiedAt: stampNow(),
  );
}

/// [a] and [b] equal up to the rounding of the page codecs: an element that
/// came back from the server through a pull is still the one this step made.
bool sameOnTheWire(ContentElement a, ContentElement b) {
  if (a.id != b.id || a.runtimeType != b.runtimeType) return false;
  return _close(jsonDecode(compactElementJson(a)),
      jsonDecode(compactElementJson(b)));
}

bool _close(Object? a, Object? b) {
  if (a is num && b is num) return (a - b).abs() <= 1e-2;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_close(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !_close(a[k], b[k])) return false;
    }
    return true;
  }
  return a == b;
}
