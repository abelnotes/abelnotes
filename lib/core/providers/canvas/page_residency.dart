import 'dart:collection';
import 'dart:math' as math;

import 'package:abelnotes/shared/models/notebook_format.dart';

/// Which pages of the open notebook stay in memory (README: page residency).
/// Pure bookkeeping: it never loads or drops pages itself.
///
/// The policy keeps a window of [radius] pages on each side of the viewed
/// page hot, caps the resident count ([maxResident]) and the stroke points
/// held by resident pages ([maxPoints]), and never evicts pinned pages.
/// Callers drive it with [setOrder], [view], [loaded], [dropped] and
/// [pin]/[unpin], then act on [toLoad]/[toDrop].
class PageResidency {
  PageResidency({
    this.radius = 3,
    this.maxResident = 24,
    this.maxPoints = 400000,
  });

  /// Pages kept on each side of the viewed one.
  final int radius;

  /// Soft cap on resident pages (pins may exceed it).
  final int maxResident;

  /// Soft cap on stroke points held by resident pages.
  final int maxPoints;

  List<String> _order = const <String>[];
  int _viewIndex = 0;

  // fileName -> stroke point count (cost). Insertion order is the LRU order:
  // least recently used first, most recently used last.
  final LinkedHashMap<String, int> _resident = LinkedHashMap<String, int>();

  // fileName -> pin reasons. A page stays pinned while the set is non-empty.
  final Map<String, Set<String>> _pins = <String, Set<String>>{};

  /// File names of the notebook in document order. Call on open and whenever
  /// pages are added, removed or moved.
  ///
  /// A resident page that is no longer in the order is NOT dropped here;
  /// [toDrop] returns it (unless pinned).
  void setOrder(List<String> fileNames) {
    _order = List<String>.unmodifiable(fileNames);
    _viewIndex = _viewIndex.clamp(0, math.max(0, _order.length - 1));
  }

  /// The page the user looks at (index into the order). Clamped to the order.
  void view(int index) {
    _viewIndex = index.clamp(0, math.max(0, _order.length - 1));
  }

  /// Records that [fileName] is in memory, with its stroke point count
  /// (cost). Marks it most recently used. Unknown names are accepted: a page
  /// can be loaded before it appears in [setOrder].
  void loaded(String fileName, int points) {
    _resident.remove(fileName);
    _resident[fileName] = points;
  }

  /// Records that [fileName] left memory.
  void dropped(String fileName) {
    _resident.remove(fileName);
  }

  /// Pins keep a page resident whatever the window: reasons are free-form
  /// strings ('dirty', 'undo', 'conflict', 'selection'...). A page stays
  /// pinned while it has at least one reason.
  void pin(String fileName, String reason) {
    (_pins[fileName] ??= <String>{}).add(reason);
  }

  void unpin(String fileName, String reason) {
    final reasons = _pins[fileName];
    if (reasons == null) return;
    reasons.remove(reason);
    if (reasons.isEmpty) _pins.remove(fileName);
  }

  bool isPinned(String fileName) => (_pins[fileName]?.isNotEmpty) ?? false;

  /// Pages in the window around the viewed index that are not resident yet,
  /// viewed page first, then nearest first (ties: next page before previous).
  List<String> toLoad() {
    if (_order.isEmpty) return const <String>[];
    final lo = math.max(0, _viewIndex - radius);
    final hi = math.min(_order.length - 1, _viewIndex + radius);
    final result = <String>[];
    for (var d = 0; d <= radius; d++) {
      for (final index in (d == 0)
          ? <int>[_viewIndex]
          : <int>[_viewIndex + d, _viewIndex - d]) {
        if (index < lo || index > hi) continue;
        final name = _order[index];
        if (!_resident.containsKey(name)) result.add(name);
      }
    }
    return result;
  }

  /// Resident pages that should leave memory now: never pinned, never in the
  /// window. Least recently used first. Only as many as needed to get back
  /// under BOTH caps; when under both caps, returns the resident pages
  /// farther than 3 * radius from the viewed index (so memory still shrinks
  /// after a long scroll), plus any resident page no longer in the order.
  List<String> toDrop() {
    final window = <String>{};
    if (_order.isNotEmpty) {
      final lo = math.max(0, _viewIndex - radius);
      final hi = math.min(_order.length - 1, _viewIndex + radius);
      for (var i = lo; i <= hi; i++) {
        window.add(_order[i]);
      }
    }
    // Eviction candidates, least recently used first.
    final candidates = <String>[];
    for (final name in _resident.keys) {
      if (isPinned(name) || window.contains(name)) continue;
      candidates.add(name);
    }

    final result = <String>[];
    var count = _resident.length;
    var points = residentPoints;
    var i = 0;
    while (
        (count > maxResident || points > maxPoints) && i < candidates.length) {
      final name = candidates[i];
      result.add(name);
      count--;
      points -= _resident[name]!;
      i++;
    }
    if (result.isNotEmpty) return result;

    // Under both caps: still shrink by evicting pages farther than
    // 3 * radius from the viewed index (pages no longer in the order have no
    // position, so they go too).
    final far = 3 * radius;
    for (; i < candidates.length; i++) {
      final name = candidates[i];
      final index = _order.indexOf(name);
      if (index < 0 || (index - _viewIndex).abs() > far) result.add(name);
    }
    return result;
  }

  Set<String> get resident => Set<String>.unmodifiable(_resident.keys);

  int get residentPoints {
    var total = 0;
    for (final cost in _resident.values) {
      total += cost;
    }
    return total;
  }
}

/// Stroke points held by [page] (cost estimate used by [PageResidency]):
/// the `points.length` of each stroke element's `data`; every other element
/// counts 1.
int pagePointCount(PageData page) {
  var total = 0;
  for (final element in page.layers.content) {
    if (element is StrokeElement) {
      total += element.data.points.length;
    } else {
      total += 1;
    }
  }
  return total;
}
