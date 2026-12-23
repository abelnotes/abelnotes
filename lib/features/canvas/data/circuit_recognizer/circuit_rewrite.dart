part of 'circuit_graph.dart';

/// One tidy-up of a circuit, step by step; the steps run in the order of [run].
class _Rewrite {
  _Rewrite(this.strokes, this.detected);

  final List<List<Pt>> strokes;
  final List<Detection> detected;

  late final List<Detection> dets, comps;
  late final Map<int, Set<String>> sourceKinds;
  late final List<String> kindOf;
  late final List<_Box> cbox, texts, nodeBoxes;

  /// The typical size of a part, and CircuiTikZ's basic length for it.
  late final double unit, rl;

  final added = <OutStroke>[];
  final parts = <CircuitPart>[];

  final keptOf = <int, List<OutStroke>>{}; // component -> its ink, if kept
  final inkOf = <int, List<Pt>>{}; // component -> all ink inside its box
  final sourceInk = <int, List<List<Pt>>>{}; // dc/ac source -> the marks inside its ring
  final compStrokes = <int>{};

  /// A tap, or a zero-length leftover of an earlier tidy-up: takes no part,
  /// swept away if it sits on the circuit.
  final specks = <int>[];
  final arrowOf = <int, Pt>{};

  final pieces = <_Piece>[];
  late final List<bool> wirelike;
  late final _Dsu dsu;
  late final _Grid grid;
  final tJoin = <(int, bool), int>{}; // (piece, isEnd) -> piece it lands on
  final attach = <(int, bool), int>{}; // (piece, isEnd) -> component
  final nodes = <_Box>[];
  final dotPieces = <int>{};

  final terminalsOf = <int, List<Pt>>{};
  final axisOf = <int, (bool, double)>{}; // component -> (vertical, line)

  late final Map<(int, bool), Pt> endAt;
  late final straight = List<List<Pt>?>.filled(pieces.length, null);
  late final Set<int> live;
  late final _Grid wireGrid;
  final removed = <int>{};

  final ringInk = <int>{};
  final rings = <Pt>[], dots = <Pt>[];
  double get ringR => 0.04 * rl;

  /// Ends of the wires actually drawn; one collapsed to nothing joins nothing.
  final drawnEnds = <Pt>[];

  CircuitRewrite run() {
    _readDetections();
    _fitSourceBoxes();
    _splitStrokes(_sourceLabels());
    _settleSources();
    _findWires();
    _joinNets();
    _attachEnds();
    _placeAxes();
    _layOutParts();
    _aimWires();
    _straightenWires();
    _findLiveNets();
    _extendFreeEnds();
    _removeOldInk();
    _levelWires();
    _markNodes();
    _sweepSpecks();
    _drawNodes();
    _drawWires();
    _bridgeTouchingParts();
    final nets = {for (var i = 0; i < pieces.length; i++) dsu.find(i)}.length;
    return CircuitRewrite(removed, _joinLines(_dropCovered(_tidyEnds(added))), comps, nets, rl, parts);
  }

  /// The parts, labels and nodes the detector found, and one scale for all.
  void _readDetections() {
    dets = _withSupplyArrows(strokes, _withCoils(strokes, detected));
    final merged = _mergeSources(dets.where((d) => !_nonComponent.contains(d.cls)).toList());
    comps = merged.$1;
    sourceKinds = merged.$2;
    kindOf = [for (final d in comps) d.cls];
    cbox = comps.map(_Box.of).toList();
    // Annotation arrows stay as drawn, like text.
    texts = dets.where((d) => d.cls == 'text' || d.cls == 'arrow').map(_Box.of).toList();
    nodeBoxes = dets.where((d) => d.cls == 'junction' || d.cls == 'terminal').map(_Box.of).toList();
    // One scale for every redrawn symbol: the typical size of a part in this
    // drawing, so a big ring and a small zigzag come out in proportion.
    final sizes = [
      for (var c = 0; c < comps.length; c++)
        if (!_keepAsDrawn.contains(kindOf[c]) && kindOf[c] != 'gnd' && kindOf[c] != 'opamp')
          math.max(cbox[c].x1 - cbox[c].x0, cbox[c].y1 - cbox[c].y0)
    ]..sort();
    unit = sizes.isEmpty ? 50.0 : sizes[sizes.length ~/ 2].clamp(30.0, 90.0);
    rl = _rlenPerUnit * unit;
  }

  void addPart(CircuitPart part, List<OutStroke> ink) {
    for (final o in ink) {
      o.part = parts.length;
    }
    parts.add(part);
    added.addAll(ink);
  }

  int region(Pt p) {
    for (var i = 0; i < cbox.length; i++) {
      if (cbox[i].has(p)) return i;
    }
    return -1;
  }

  /// The detector's box can also fall short of the drawn symbol (a big ring,
  /// a square turned into a diamond): grow it to the closed outline that sits
  /// mostly inside, so the outline is not cut into wire pieces.
  void _fitSourceBoxes() {
    for (var c = 0; c < comps.length; c++) {
      if (!_sources.contains(kindOf[c])) continue;
      final b = cbox[c];
      final side = math.min(b.x1 - b.x0, b.y1 - b.y0);
      for (final st in strokes) {
        if (st.length < 5 || (st.first - st.last).len > 0.25 * side) continue;
        if (st.where((p) => b.has(p)).length * 2 < st.length) continue;
        final xs = st.map((p) => p.x), ys = st.map((p) => p.y);
        final x0 = xs.reduce(math.min), x1 = xs.reduce(math.max), y0 = ys.reduce(math.min), y1 = ys.reduce(math.max);
        if (math.max(x1 - x0, y1 - y0) < 0.8 * side || math.max(x1 - x0, y1 - y0) > 1.6 * side) continue;
        cbox[c] = _Box(math.min(b.x0, x0), math.min(b.y0, y0), math.max(b.x1, x1), math.max(b.y1, y1));
        break;
      }
      if (!identical(cbox[c], b)) continue;
      // A ring in several arcs (a traced picture splits it where wires meet
      // it): the circle the arcs lie on is the symbol, wherever the box sat.
      final ring = _ringFromArcs(strokes, b);
      if (ring != null) cbox[c] = ring;
    }
  }

  /// A source's box can run past its ring over the label beside it ("v_s",
  /// the g of "g_m"). The ring is the widest stroke in the box; a stroke
  /// wholly outside it is a label and stays as drawn.
  Set<int> _sourceLabels() {
    final labelStrokes = <int>{};
    for (var c = 0; c < comps.length; c++) {
      if (!_sources.contains(kindOf[c])) continue;
      final b = cbox[c];
      final inBox = [
        for (var si = 0; si < strokes.length; si++)
          if (strokes[si].length > 1 && strokes[si].every((p) => b.has(p, _tol))) si
      ];
      double span(List<Pt> st) => math.max(st.map((p) => p.x).reduce(math.max) - st.map((p) => p.x).reduce(math.min),
          st.map((p) => p.y).reduce(math.max) - st.map((p) => p.y).reduce(math.min));
      if (inBox.isEmpty) continue;
      final ring = inBox.reduce((a, b) => span(strokes[a]) >= span(strokes[b]) ? a : b);
      final rs = strokes[ring];
      final xs = rs.map((p) => p.x), ys = rs.map((p) => p.y);
      final rc = Pt((xs.reduce(math.max) + xs.reduce(math.min)) / 2, (ys.reduce(math.max) + ys.reduce(math.min)) / 2);
      final rr = span(rs) / 2;
      // No ring drawn as one stroke (a diamond side by side, a ring in arcs).
      if (rr < 0.3 * math.min(b.x1 - b.x0, b.y1 - b.y0) || (rs.first - rs.last).len > 0.6 * rr) continue;
      for (final si in inBox) {
        if (si != ring && strokes[si].every((p) => (p - rc).len > 1.02 * rr)) labelStrokes.add(si);
      }
    }
    return labelStrokes;
  }

  /// Splits every non-text stroke into wire pieces and component parts.
  void _splitStrokes(Set<int> labelStrokes) {
    for (var si = 0; si < strokes.length; si++) {
      final st = strokes[si];
      if (st.isEmpty || labelStrokes.contains(si)) continue;
      if (st.every((p) => (p - st.first).len < 1.5)) {
        specks.add(si);
        continue;
      }
      final inText = st.where((p) => texts.any((t) => t.has(p))).length;
      // Signs inside an amplifier or a source ring are part of that symbol even
      // when the detector also reads them as text.
      final marks = cbox.indexed.any((e) =>
          (kindOf[e.$1] == 'opamp' || _sources.contains(kindOf[e.$1])) && st.every((p) => e.$2.has(p)));
      if (inText * 2 > st.length && !marks) continue;
      var run = <Pt>[];
      var reg = region(st.first);
      void flush() {
        if (run.isEmpty) return;
        if (reg < 0) {
          if (run.length >= 2) pieces.add(_Piece(run, si));
        } else {
          compStrokes.add(si);
          inkOf.putIfAbsent(reg, () => []).addAll(_densify(run, 2));
          final cls = comps[reg].cls;
          // Every part keeps its ink at hand: it is put back if the part ends
          // up not redrawn.
          keptOf.putIfAbsent(reg, () => []).add(OutStroke(run, si));
          if (_sources.contains(cls)) {
            final b = cbox[reg];
            final r = 0.5 * math.min(b.x1 - b.x0, b.y1 - b.y0);
            // The sign or arrow inside the ring gives kind and polarity: collect
            // whole pieces whose centre sits well inside, not the ring itself.
            final c = run.fold(const Pt(0, 0), (a, p) => a + p) * (1 / run.length);
            final reach = run.map((p) => (p - Pt(b.cx, b.cy)).len).reduce(math.max);
            if ((c - Pt(b.cx, b.cy)).len < 0.5 * r && reach < 0.85 * r && run.length >= 2) {
              sourceInk.putIfAbsent(reg, () => []).add(run);
            }
          }
        }
        run = <Pt>[];
      }

      Pt? prev;
      for (final p in st) {
        final r = region(p);
        if (r != reg) {
          // Cut exactly on the box border: stored strokes can be sparse on
          // straight runs, and the last point before a box may sit well short
          // of it.
          final edge = prev == null ? null : _crossing(prev, p, cbox[r >= 0 ? r : reg]);
          if (edge != null) run.add(edge);
          flush();
          reg = r;
          if (edge != null) run.add(edge);
        }
        run.add(p);
        prev = p;
      }
      flush();
    }
    pieces.removeWhere((pc) => (pc.b - pc.a).len <= 4 && pc.pts.length <= 6);
  }

  /// A ring the detector scored both ways is settled by what is drawn inside.
  void _settleSources() {
    for (var c = 0; c < comps.length; c++) {
      if (!_sources.contains(kindOf[c])) continue;
      final b = cbox[c];
      final arrow = _arrowDir(sourceInk[c], Pt(b.cx, b.cy), 0.5 * math.min(b.x1 - b.x0, b.y1 - b.y0));
      final kinds = sourceKinds[c] ?? {kindOf[c]};
      if (arrow != null && kinds.contains('current_source')) {
        kindOf[c] = 'current_source';
      } else if (arrow == null && kindOf[c] == 'current_source' && kinds.length > 1) {
        kindOf[c] = kinds.firstWhere((k) => k != 'current_source');
      }
      if (arrow != null) {
        arrowOf[c] = arrow;
      } else if (kindOf[c] == 'current_source') {
        // Only a head drawn (the wire itself is the shaft): it points to the
        // side of the ring it sits in. Nothing readable: keep the marks.
        final marks = sourceInk[c] ?? const [];
        final all = [for (final m in marks) ...m];
        final r = 0.5 * math.min(b.x1 - b.x0, b.y1 - b.y0);
        final off = all.isEmpty ? const Pt(0, 0) : all.fold(const Pt(0, 0), (a, p) => a + p) * (1 / all.length) - Pt(b.cx, b.cy);
        if (off.len > 0.2 * r) {
          arrowOf[c] = off.x.abs() > off.y.abs() ? Pt(off.x.sign, 0) : Pt(0, off.y.sign);
        } else {
          for (final m in marks) {
            added.add(OutStroke(m, -1));
          }
          arrowOf[c] = const Pt(0, 0);
        }
      }
    }
  }

  /// Joins the pieces of one wire and tells wires from other ink.
  void _findWires() {
    _chainPieces(pieces, cbox, unit);
    // Wires run straight along the axes. A curve (a plot, a brace), a slanted
    // line or a zigzag the detector missed is something else: it keeps its
    // shape and connects nothing.
    wirelike = [for (final pc in pieces) _wirelike(pc.pts, unit)];
  }

  /// Nets: joints, facing ends, node dots/terminals, ground symbols.
  void _joinNets() {
    dsu = _Dsu(pieces.length);
    grid = _Grid([for (final pc in pieces) pc.pts]);
    for (var i = 0; i < pieces.length; i++) {
      for (final isEnd in [false, true]) {
        final e = isEnd ? pieces[i].b : pieces[i].a;
        for (final j in grid.near(e, _tol)) {
          if (i == j) continue;
          if (_polyDist(e, pieces[j].pts) <= _tol) {
            dsu.union(i, j);
            final pj = pieces[j];
            if ((e - pj.a).len > _tol && (e - pj.b).len > _tol) tJoin[(i, isEnd)] = j;
          }
        }
      }
    }
    final ends = <(int, bool, Pt, Pt)>[];
    for (var i = 0; i < pieces.length; i++) {
      final p = pieces[i].pts;
      ends.add((i, false, p.first, _along(p, _dirLen)));
      ends.add((i, true, p.last, _along(p.reversed.toList(), _dirLen)));
    }
    final endGrid = _Grid([for (final e in ends) [e.$3]]);
    for (final (i, _, e, ni) in ends) {
      final di = e - ni;
      for (final k in endGrid.near(e, _gapMax)) {
        final (j, _, f, nj) = ends[k];
        if (i == j) continue;
        final g = f - e;
        final gap = g.len;
        if (gap > _gapMax || gap < 1) continue;
        final dj = f - nj;
        if (di.dot(g) > 0.8 * di.len * gap && dj.dot(g * -1) > 0.8 * dj.len * gap) dsu.union(i, j);
      }
    }
    nodes.addAll(nodeBoxes);
    for (var i = 0; i < pieces.length; i++) {
      final xs = pieces[i].pts.map((p) => p.x), ys = pieces[i].pts.map((p) => p.y);
      final w = xs.reduce(math.max) - xs.reduce(math.min), h = ys.reduce(math.max) - ys.reduce(math.min);
      if (math.max(w, h) <= _nodeMax && math.min(w, h) >= 3) {
        dotPieces.add(i);
        nodes.add(_Box(xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max)));
      }
    }
    for (final nb in nodes) {
      final hit = <int>[
        for (final i in grid.box(nb.x0 - _tol - 3, nb.y0 - _tol - 3, nb.x1 + _tol + 3, nb.y1 + _tol + 3))
          if (nb.has(pieces[i].a, _tol + 3) || nb.has(pieces[i].b, _tol + 3) ||
              pieces[i].pts.any((p) => nb.has(p, 1)))
            i
      ];
      for (final i in hit.skip(1)) {
        dsu.union(hit.first, i);
      }
    }
  }

  /// Where each wire end lands on a component, and on which side.
  void _attachEnds() {
    for (var i = 0; i < pieces.length; i++) {
      if (dotPieces.contains(i) || !wirelike[i]) continue;
      for (final isEnd in [false, true]) {
        final e = isEnd ? pieces[i].b : pieces[i].a;
        // A wire end on a drawn node (a junction on a rail) belongs to the
        // node, not to a part merely nearby.
        final onNode = nodes.any((n) => n.has(e, 2));
        // Nearest box wins: a short wire between two parts touches both pads.
        var bd = onNode ? 0.0 : _tol + 2;
        for (var c = 0; c < cbox.length; c++) {
          final d = cbox[c].dist(e);
          if (d <= bd) {
            bd = d;
            attach[(i, isEnd)] = c;
          }
        }
      }
    }
  }

  List<Pt> wireEnds(int c) => attach.entries.where((e) => e.value == c).map((e) {
        final pc = pieces[e.key.$1];
        return e.key.$2 ? pc.b : pc.a;
      }).toList();

  /// Puts each redrawn component on the line of the wires reaching it.
  void _placeAxes() {
    for (var c = 0; c < comps.length; c++) {
      final cls = kindOf[c];
      if (_keepAsDrawn.contains(cls) || cls == 'gnd' || cls == 'opamp' || _transistors.contains(cls)) continue;
      final b = cbox[c];
      final mine = wireEnds(c);
      final sides = mine.map(b.side).toSet();
      final vertical = sides.isEmpty
          ? (b.y1 - b.y0) > (b.x1 - b.x0)
          : (sides.containsAll(['N', 'S']) || (!sides.contains('E') && !sides.contains('W')));
      final along = vertical
          ? mine.where((p) => b.side(p) == 'N' || b.side(p) == 'S').map((p) => p.x)
          : mine.where((p) => b.side(p) == 'E' || b.side(p) == 'W').map((p) => p.y);
      axisOf[c] = (vertical, along.isEmpty ? (vertical ? b.cx : b.cy) : along.reduce((a, v) => a + v) / along.length);
    }
    // A transistor's gate wire joins the alignment as a horizontal line, so a
    // rail running into the gate past other parts stays level.
    for (var c = 0; c < comps.length; c++) {
      if (!_transistors.contains(kindOf[c])) continue;
      final b = cbox[c];
      final side = wireEnds(c)
          .where((p) => (p.y - b.cy).abs() < 0.3 * (b.y1 - b.y0) && (b.side(p) == 'W' || b.side(p) == 'E'))
          .toList();
      if (side.isEmpty || side.map(b.side).toSet().length != 1) continue;
      axisOf[c] = (false, side.map((p) => p.y).reduce((a, v) => a + v) / side.length);
    }
    _alignAxes(axisOf);
  }

  /// x of the terminal already laid out at the far end of a wire entering [c]
  /// from above, so a vertical run between two parts comes out straight.
  double? fromAbove(int c) {
    for (final e in attach.entries) {
      if (e.value != c) continue;
      final (i, isEnd) = e.key;
      final mineEnd = isEnd ? pieces[i].b : pieces[i].a;
      if (cbox[c].side(mineEnd) != 'N') continue;
      final o = attach[(i, !isEnd)];
      final ts = o == null ? null : terminalsOf[o];
      if (ts == null) continue;
      final far = isEnd ? pieces[i].a : pieces[i].b;
      return ts.reduce((a, v) => (a - far).len <= (v - far).len ? a : v).x;
    }
    return null;
  }

  /// A ground hangs straight below the wire that feeds it: the x of the last
  /// long upright run of an incoming wire. With several coming in (a stem off
  /// a rail next to its corner), only a run close by may move it.
  double? dropX(int c) {
    final ins = attach.keys.where((k) => attach[k] == c).toList();
    double? best;
    for (final (i, isEnd) in ins) {
      var pts = _simplify(pieces[i].pts, 4);
      if (isEnd) pts = pts.reversed.toList();
      for (var k = 0; k + 1 < pts.length; k++) {
        final d = pts[k + 1] - pts[k];
        final upright = d.y.abs() > 2 * d.x.abs();
        if (upright && d.len >= 0.4 * unit) {
          final x = (pts[k].x + pts[k + 1].x) / 2;
          if (best == null || (x - cbox[c].cx).abs() < (best - cbox[c].cx).abs()) best = x;
          break;
        }
        // Only a short hook may come between: a long sideways run means the
        // ground hangs where it was drawn.
        if (!upright && d.len >= 0.8 * unit) break;
      }
    }
    if (best == null) return null;
    return (best - cbox[c].cx).abs() <= (ins.length == 1 ? 2 : 0.6) * unit ? best : null;
  }

  /// A supply rail sits on the line of the upright part right below it.
  double? partBelow(int c) {
    final b = cbox[c];
    final mine = wireEnds(c);
    final x = mine.map((p) => p.x).reduce((a, v) => a + v) / mine.length;
    double? best, bestY;
    for (final e in axisOf.entries) {
      final ob = cbox[e.key];
      if (!e.value.$1 || ob.y0 < b.y1 - _tol || (e.value.$2 - x).abs() > 0.6 * unit) continue;
      if (bestY == null || ob.y0 < bestY) (best, bestY) = (e.value.$2, ob.y0);
    }
    return best;
  }

  /// Draws every part the detector is sure enough of; the rest keep their ink.
  void _layOutParts() {
    final order = List<int>.generate(comps.length, (i) => i)..sort((a, b) => cbox[a].y0.compareTo(cbox[b].y0));
    for (final c in order) {
      final cls = kindOf[c];
      final b = cbox[c];
      final mine = wireEnds(c);
      if (_keepAsDrawn.contains(cls)) continue;
      // Wires reaching a part confirm it; without them the detector must be
      // sure (stray shapes in a plot or a note get scored as parts too).
      // Batteries are its weakest class.
      final need = cls == 'voltage.battery' ? 0.5 : (mine.length >= 2 ? 0.0 : (mine.length == 1 ? 0.25 : 0.6));
      if (comps[c].score < need) continue;
      if (_transistors.contains(cls)) {
        _layOutTransistor(c, mine);
        continue;
      }
      if (cls == 'opamp') {
        _layOutAmplifier(c, mine);
        continue;
      }
      // A bar fed from below only is a supply rail: the detector reads it as a
      // ground, or, unsure, as a capacitor missing its second plate.
      final railLike = mine.isNotEmpty && mine.every((p) => b.side(p) == 'S');
      if (cls == 'gnd' || (cls == 'capacitor' && railLike && comps[c].score < 0.5)) {
        _layOutGround(c, mine, railLike);
        continue;
      }
      _layOutTwoTerminal(c, mine);
    }

    for (final e in keptOf.entries) {
      if (!terminalsOf.containsKey(e.key)) added.addAll(e.value);
    }
  }

  void _layOutTransistor(int c, List<Pt> mine) {
    final b = cbox[c];
    final cls = kindOf[c];
    // A part stacked right on top of the transistor sets its lead line.
    double? stacked;
    for (final o in axisOf.entries) {
      final ob = cbox[o.key];
      if (!o.value.$1 || o.value.$2 < b.x0 || o.value.$2 > b.x1) continue;
      if ((ob.y1 - b.y0).abs() <= _tol * 1.6 || (b.y1 - ob.y0).abs() <= _tol * 1.6) stacked = o.value.$2;
    }
    final above = fromAbove(c);
    if (above != null && above > b.x0 && above < b.x1) stacked = above;
    final t = _transistor(b, mine, [for (final o in keptOf[c] ?? const <OutStroke>[]) o.points], rl,
        stacked: stacked,
        bipolar: cls == 'transistor.bjt',
        gateLine: axisOf[c]?.$2,
        placed: [for (final ts in terminalsOf.values) ...ts]);
    terminalsOf[c] = t.$1;
    added.addAll(t.$2);
  }

  void _layOutAmplifier(int c, List<Pt> mine) {
    final b = cbox[c];
    final amp = _opamp(b, mine, [for (final o in keptOf[c] ?? const <OutStroke>[]) o.points], rl);
    if (amp != null) {
      terminalsOf[c] = amp.$1;
      added.addAll(amp.$2);
    }
  }

  /// A ground, or a supply rail read as one ([railLike]: fed from below only).
  void _layOutGround(int c, List<Pt> mine, bool railLike) {
    final b = cbox[c];
    final cls = kindOf[c];
    final ink = [for (final o in keptOf[c] ?? const <OutStroke>[]) o.points];
    // Shape tests look along the stem as drawn, not where it is snapped to.
    final drawnX = mine.isEmpty ? b.cx : mine.map((p) => p.x).reduce((a, v) => a + v) / mine.length;
    // A ground or a rail ends its wire: ink running on past the far side
    // (a wire through a label read as a ground) leaves it as drawn.
    bool runsPast(bool up, [double? at]) => strokes.any((st) => st.any((p) =>
        (p.x - (at ?? drawnX)).abs() <= _tol &&
        (up ? b.y0 - p.y : p.y - b.y1) > 2 &&
        (up ? b.y0 - p.y : p.y - b.y1) <= 0.4 * unit &&
        !texts.any((t) => t.has(p))));
    if (runsPast(railLike)) return;
    // ...and hangs off the circuit: some wire into it leads somewhere (an
    // annotation arrow's shaft beside a wire does not).
    final leads = attach.keys.where((k) => attach[k] == c).any((k) {
      final (i, isEnd) = k;
      if (attach.containsKey((i, !isEnd))) return true;
      final far = isEnd ? pieces[i].a : pieces[i].b;
      return grid
          .box(far.x - _tol, far.y - _tol, far.x + _tol, far.y + _tol)
          .any((j) => j != i && pieces[j].pts.any((p) => (p - far).len <= _tol));
    });
    if (!leads) return;
    if (railLike) {
      final x = partBelow(c) ?? mine.map((p) => p.x).reduce((a, v) => a + v) / mine.length;
      if (runsPast(true, x)) return;
      if (cls == 'gnd' && _headBars(ink, drawnX) != null && _pointsAway(ink, drawnX, -1)) {
        // An arrow or triangle up: CircuiTikZ's vcc.
        final apex = Pt(x, ink.expand((r) => r).map((p) => p.y).reduce(math.min));
        added
          ..add(OutStroke.line([Pt(x, b.y1), apex]))
          ..addAll(_supplyArrow(apex, -1, rl));
      } else {
        final w = 0.2 * rl;
        added
          ..add(OutStroke.line([Pt(x - w, b.cy), Pt(x + w, b.cy)], body: true))
          ..add(OutStroke.line([Pt(x, b.cy), Pt(x, b.y1)]));
      }
      terminalsOf[c] = [Pt(x, b.y1)];
      return;
    }
    // Redraw only a ground fed from above: wires from the top, or a rail
    // passing over it (its halves reach the box high on either side).
    // Anything else stays as drawn.
    bool rail(Pt p) => (b.side(p) == 'W' || b.side(p) == 'E') && p.y < b.y0 + 0.4 * (b.y1 - b.y0);
    if (mine.isEmpty || !mine.every((p) => b.side(p) == 'N' || rail(p))) return;
    final down = mine.where((p) => b.side(p) == 'N').toList(), across = mine.where(rail).toList();
    final above = fromAbove(c);
    var x = dropX(c) ??
        (above != null && b.has(Pt(above, b.cy), 0.25 * (b.x1 - b.x0))
            ? above
            : down.isEmpty
                ? b.cx
                : down.map((p) => p.x).reduce((a, v) => a + v) / down.length);
    // A hair off the terminal it hangs from is a wobble of the pen.
    if (above != null && (x - above).abs() <= _tol) x = above;
    // Where it would be drawn, the wire must end too.
    if (runsPast(false, x)) return;
    final topY = across.isEmpty ? b.y0 : across.map((p) => p.y).reduce((a, v) => a + v) / across.length;
    if (_headBars(ink, drawnX) != null && _pointsAway(ink, drawnX, 1)) {
      // A head down, open or closed, is a ground drawn as a triangle:
      // CircuiTikZ's sground (an open "v" is a quick one far more often
      // than a VEE arrow).
      final apex = ink.expand((r) => r).map((p) => p.y).reduce(math.max);
      final w = 0.15 * rl, base = math.max(topY + 0.1 * rl, apex - 0.25 * rl);
      added
        ..add(OutStroke.line([Pt(x, topY), Pt(x, base)]))
        ..add(OutStroke.line([Pt(x - w, base), Pt(x + w, base), Pt(x, base + 0.25 * rl), Pt(x - w, base)], body: true));
      terminalsOf[c] = [Pt(x, topY)];
      return;
    }
    // CircuiTikZ's ground: three bars 0.05 R apart, the top one 0.3 R wide.
    final top = Pt(x, topY), w = 0.15 * rl, step = 0.05 * rl;
    final barY = topY + math.max(0.3 * rl, (b.y1 - topY) * 0.35);
    addPart(CircuitPart('gnd', top, top), [
      OutStroke.line([top, Pt(x, barY)]),
      OutStroke.line([Pt(x - w, barY), Pt(x + w, barY)], body: true),
      OutStroke.line([Pt(x - w * 2 / 3, barY + step), Pt(x + w * 2 / 3, barY + step)], body: true),
      OutStroke.line([Pt(x - w * 5 / 12, barY + 2 * step), Pt(x + w * 5 / 12, barY + 2 * step)], body: true),
    ]);
    terminalsOf[c] = [top];
  }

  void _layOutTwoTerminal(int c, List<Pt> mine) {
    final b = cbox[c];
    final cls = kindOf[c];
    final (vertical, axisLine) = axisOf[c]!;
    final boxy = cls == 'resistor' && _looksLikeBox(inkOf[c] ?? const [], b);
    final kind = boxy
        ? 'resistor.box'
        : cls == 'capacitor' && _unevenPlates(inkOf[c] ?? const [], vertical)
            ? 'voltage.battery'
            : cls;
    // Short boxes grow a little along the axis to fit the symbol, but not
    // into their neighbours: past that the body shrinks instead.
    final mid = vertical ? b.cy : b.cx;
    final boxHalf = (vertical ? b.y1 - b.y0 : b.x1 - b.x0) / 2;
    var half = math.max(boxHalf, math.min(_minLength(kind, rl) / 2, boxHalf + 0.15 * unit));
    // A part laid out already right at one end, on this line give or take a
    // wobble: meet its terminal there instead of running past it.
    var line = axisLine;
    for (final ts in terminalsOf.values) {
      for (final t in ts) {
        final across = vertical ? t.x - axisLine : t.y - axisLine, along = ((vertical ? t.y : t.x) - mid).abs();
        if (across.abs() > _tol || along < boxHalf - 2 || along >= half) continue;
        half = along;
        line = vertical ? t.x : t.y;
      }
    }
    axisOf[c] = (vertical, line);
    final s = vertical ? Pt(line, mid - half) : Pt(mid - half, line);
    final e = vertical ? Pt(line, mid + half) : Pt(mid + half, line);
    terminalsOf[c] = [s, e];
    final flip = switch (kind) {
      'voltage.dc' => _plusTowardStart(sourceInk[c], s, e) ?? _outsideSignTowardStart(strokes, b, s, e) ?? true,
      'diode' => _cathodeAtStart(inkOf[c] ?? const [], s, e),
      'switch' => _inkSide(inkOf[c] ?? const [], s, e) > 0,
      'voltage.battery' => _widerAtStart(inkOf[c] ?? const [], s, e),
      _ => false,
    };
    final diamond =
        _sources.contains(kind) && _isDiamond([for (final o in keptOf[c] ?? const <OutStroke>[]) o.points], b);
    final arrow = arrowOf[c];
    final ink = _symbol(kind, s, e, rl, flip: flip, arrow: arrow, diamond: diamond);
    // An arrow that was not read, or runs across the part, has no CircuiTikZ
    // counterpart: that source is exported line by line.
    final along = arrow == null || arrow.len == 0 ? 0.0 : arrow.dot(e - s) / (arrow.len * (e - s).len);
    if (kind == 'current_source' && along.abs() < 0.9) {
      added.addAll(ink);
    } else {
      addPart(CircuitPart(kind, s, e, flip: flip, forward: along >= 0, diamond: diamond), ink);
    }
  }

  Pt target(int i, bool isEnd) {
    final pc = pieces[i];
    final e = isEnd ? pc.b : pc.a;
    final c = attach[(i, isEnd)];
    if (c == null) return e;
    final ts = terminalsOf[c];
    if (ts == null) {
      // Kept-as-drawn symbol: land on its box edge, wherever the wire meets it.
      final b = cbox[c];
      switch (b.side(e)) {
        case 'N':
          return Pt(e.x, b.y0);
        case 'S':
          return Pt(e.x, b.y1);
        case 'W':
          return Pt(b.x0, e.y);
        default:
          return Pt(b.x1, e.y);
      }
    }
    return ts.reduce((a, v) => (a - e).len <= (v - e).len ? a : v);
  }

  /// A straight drop from a rail onto a part: its rail end may slide along the
  /// rail, taking the node with it when every other wire there runs across, so
  /// the drop lines up with the part instead of jogging.
  void _aimWires() {
    endAt = {
      for (var i = 0; i < pieces.length; i++)
        if (!dotPieces.contains(i))
          for (final isEnd in [false, true]) (i, isEnd): target(i, isEnd),
    };
    for (var i = 0; i < pieces.length; i++) {
      if (dotPieces.contains(i)) continue;
      final fixedS = terminalsOf.containsKey(attach[(i, false)]), fixedE = terminalsOf.containsKey(attach[(i, true)]);
      if (fixedS == fixedE) continue;
      final pc = pieces[i];
      if (!pc.pts.every((p) => _segDist(p, pc.a, pc.b) <= _tol)) continue;
      final d = pc.b - pc.a;
      final upright = d.x.abs() < 0.3 * d.y.abs();
      if (!upright && d.y.abs() >= 0.3 * d.x.abs()) continue;
      final free = (i, fixedS), anchor = endAt[(i, !fixedS)]!;
      final raw = fixedS ? pc.b : pc.a;
      final partners = <(int, bool)>[];
      var ok = true;
      for (final j in grid.near(raw, _tol * 1.5)) {
        if (!ok) break;
        if (j == i || dotPieces.contains(j)) continue;
        for (final isEnd in [false, true]) {
          if (((isEnd ? pieces[j].b : pieces[j].a) - raw).len > _tol * 1.5) continue;
          final o = outward(j, isEnd);
          // Partners must run across the drop, and be free to stretch.
          if (attach.containsKey((j, isEnd)) || (upright ? o.y.abs() > 0.5 * o.x.abs() : o.x.abs() > 0.5 * o.y.abs())) {
            ok = false;
          } else {
            partners.add((j, isEnd));
          }
        }
      }
      // A dangling end (a port, a stub) has nothing to hold it: it lines up
      // too, unless it shares a drawn node with another wire.
      bool dangling() =>
          attach[free] == null &&
          !nodes.any((n) =>
              n.has(raw, _tol) &&
              grid
                  .box(n.x0 - _tol, n.y0 - _tol, n.x1 + _tol, n.y1 + _tol)
                  .any((j) => j != i && !dotPieces.contains(j) && (n.has(pieces[j].a, _tol) || n.has(pieces[j].b, _tol))));
      if (!ok || (partners.isEmpty && !tJoin.containsKey(free) && !dangling())) continue;
      Pt slide(Pt p) => upright ? Pt(anchor.x, p.y) : Pt(p.x, anchor.y);
      endAt[free] = slide(endAt[free]!);
      for (final k in partners) {
        endAt[k] = slide(endAt[k]!);
      }
    }
  }

  Pt outward(int i, bool isEnd) {
    final pts = isEnd ? pieces[i].pts.reversed.toList() : pieces[i].pts;
    return pts.first - _along(pts, _dirLen);
  }

  /// Straight wires, ending on terminals or on the wire they join.
  void _straightenWires() {
    for (var i = 0; i < pieces.length; i++) {
      if (dotPieces.contains(i)) continue;
      // A zigzag the detector missed is a part, not a wire: leave it as drawn.
      if (!wirelike[i]) continue;
      straight[i] = _manhattan(pieces[i].pts, endAt[(i, false)]!, endAt[(i, true)]!);
    }
    for (final entry in tJoin.entries) {
      final (i, isEnd) = entry.key;
      final host = straight[entry.value], mine = straight[i];
      if (host == null || mine == null || attach.containsKey(entry.key)) continue;
      final q = _project(isEnd ? mine.last : mine.first, host);
      if (isEnd) {
        mine[mine.length - 1] = q;
      } else {
        mine[0] = q;
      }
    }
  }

  /// Only nets that reach a component are wires; the rest (labels the detector
  /// missed, braces, arrows) stays exactly as drawn.
  void _findLiveNets() {
    live = {for (final k in attach.keys) dsu.find(k.$1)};
  }

  double runLength(List<Pt> st) {
    var len = 0.0;
    for (var k = 1; k < st.length; k++) {
      len += (st[k] - st[k - 1]).len;
    }
    return len;
  }

  /// A free end that stops short of a crossing wire (a rail drawn up to, but
  /// not onto, the wire it tees into) runs on until it meets it.
  void _extendFreeEnds() {
    wireGrid = _Grid(straight);
    for (var i = 0; i < pieces.length; i++) {
      final mine = straight[i];
      if (mine == null || mine.length < 2 || !live.contains(dsu.find(i)) || runLength(pieces[i].pts) < _tol * 2) continue;
      for (final isEnd in [false, true]) {
        if (attach.containsKey((i, isEnd)) || tJoin.containsKey((i, isEnd))) continue;
        final e = isEnd ? mine.last : mine.first;
        final out = e - (isEnd ? mine[mine.length - 2] : mine[1]);
        if (out.len < 1) continue;
        final dir = out * (1 / out.len);
        if (dir.x.abs() > 0.01 && dir.y.abs() > 0.01) continue;
        var reach = _reachMax;
        Pt? hit;
        var nearEnd = false;
        final far = e + dir * _reachMax;
        for (final j in wireGrid.box(math.min(e.x, far.x) - _tol, math.min(e.y, far.y) - _tol,
            math.max(e.x, far.x) + _tol, math.max(e.y, far.y) + _tol)) {
          final host = straight[j];
          if (j == i || host == null || !live.contains(dsu.find(j))) continue;
          if ((host.first - e).len <= _tol || (host.last - e).len <= _tol) nearEnd = true;
          for (var k = 0; k + 1 < host.length; k++) {
            final a = host[k], b = host[k + 1];
            final double t, lo, hi, across;
            if (dir.x != 0 && (a.x - b.x).abs() < 0.5) {
              t = (a.x - e.x) / dir.x;
              lo = math.min(a.y, b.y);
              hi = math.max(a.y, b.y);
              across = e.y;
            } else if (dir.y != 0 && (a.y - b.y).abs() < 0.5) {
              t = (a.y - e.y) / dir.y;
              lo = math.min(a.x, b.x);
              hi = math.max(a.x, b.x);
              across = e.x;
            } else {
              continue;
            }
            if (t > 0.2 && t < reach && across >= lo - 2 && across <= hi + 2) {
              reach = t;
              hit = e + dir * t;
            }
          }
        }
        // Already at another wire's end (a corner or a tee drawn as separate
        // strokes): close only the hair's gap between them, never run on.
        if (hit == null || (nearEnd && reach > _tol)) continue;
        if (isEnd) {
          mine[mine.length - 1] = hit;
        } else {
          mine[0] = hit;
        }
      }
    }
  }

  /// The strokes the redrawing replaces.
  void _removeOldInk() {
    removed.addAll(compStrokes);
    for (var i = 0; i < pieces.length; i++) {
      if (live.contains(dsu.find(i))) removed.addAll(pieces[i].drawn.map((d) => d.source));
    }
  }

  /// Level the wires: runs that continue each other a few pixels apart end up
  /// on one line, a part's terminal line winning when one sits on it.
  void _levelWires() {
    _snapRuns([for (var i = 0; i < pieces.length; i++) live.contains(dsu.find(i)) ? straight[i] : null],
        [for (final ts in terminalsOf.values) ...ts], math.max(2.5, 0.15 * unit));
  }

  Pt onWire(Pt c, double reach) {
    var best = c;
    var bd = reach;
    for (final j in wireGrid.near(c, reach)) {
      final st = straight[j];
      if (st == null || !live.contains(dsu.find(j))) continue;
      final q = _project(c, st);
      if ((q - c).len < bd) {
        bd = (q - c).len;
        best = q;
      }
    }
    return best;
  }

  /// Node marks, drawn clean on the straightened wires: open rings (port
  /// terminals) and filled junction dots. A ring is a small hollow loop, drawn
  /// on its own or into the wire's stroke; the wire stops at its rim.
  void _markNodes() {
    final terminalBoxes = dets.where((d) => d.cls == 'terminal').map(_Box.of).toList();
    for (var i = 0; i < pieces.length; i++) {
      if (!live.contains(dsu.find(i))) continue;
      final pc = pieces[i];
      final inTerminal = terminalBoxes.any((tb) => pc.pts.every((p) => tb.has(p, _tol * 0.5)));
      if (!dotPieces.contains(i) && !inTerminal) continue;
      final xs = pc.pts.map((p) => p.x), ys = pc.pts.map((p) => p.y);
      final c = Pt((xs.reduce(math.max) + xs.reduce(math.min)) / 2, (ys.reduce(math.max) + ys.reduce(math.min)) / 2);
      final size = math.max(xs.reduce(math.max) - xs.reduce(math.min), ys.reduce(math.max) - ys.reduce(math.min));
      // A dot is a blob (scribbled, or closed on itself); a short dash next to
      // a wire (a switch lever, a tick) is neither and stays as drawn.
      var len = 0.0;
      for (var k = 1; k < pc.pts.length; k++) {
        len += (pc.pts[k] - pc.pts[k - 1]).len;
      }
      final blob = (pc.pts.first - pc.pts.last).len < 0.5 * size || len >= 2.2 * size;
      // A port ring is small; a big circle in a "terminal" box is a symbol.
      if (!blob || size > math.max(14.0, 0.3 * unit)) continue;
      (_hollow(pc.pts, size) ? rings : dots).add(onWire(c, size / 2 + _tol));
      ringInk.add(i);
    }
    for (var i = 0; i < pieces.length; i++) {
      if (straight[i] == null || !live.contains(dsu.find(i))) continue;
      for (final (c, size) in _loops(pieces[i].pts, unit)) {
        (size >= 6 ? rings : dots).add(onWire(c, 0.2 * unit + _tol));
      }
    }
    for (final j in ringInk) {
      removed.addAll(pieces[j].drawn.map((d) => d.source));
    }
  }

  /// Specks on the drawing being replaced (or its terminals) go with it.
  void _sweepSpecks() {
    final terminalPts = [for (final ts in terminalsOf.values) ...ts];
    final replaced = _Grid([for (var si = 0; si < strokes.length; si++) removed.contains(si) ? strokes[si] : null]);
    for (final si in specks) {
      final p = strokes[si].first;
      // On the drawing being replaced (or its terminals): sweep it away.
      final onOld = replaced.near(p, _tol).any((k) => _polyDist(p, strokes[k]) <= _tol);
      if (onOld || terminalPts.any((t) => (t - p).len <= _tol)) removed.add(si);
    }
  }

  /// CircuiTikZ's ocirc/circ, radius 0.04 R.
  void _drawNodes() {
    final dotR = 0.04 * rl;
    for (final c in rings) {
      added.add(OutStroke.line(_circle(c, ringR, 20)));
    }
    for (final c in dots) {
      added.add(OutStroke.fill(_circle(c, dotR, 16)));
    }
  }

  /// Short stubs hanging off a part with a free end (an arrow head on a wire,
  /// a subscript next to it) are not wires: they stay as drawn.
  bool stub(int i) {
    final st = straight[i]!;
    if (runLength(pieces[i].pts) >= _tol * 2) return false;
    for (final isEnd in [false, true]) {
      if (attach.containsKey((i, isEnd))) continue;
      final e = isEnd ? st.last : st.first;
      if (nodes.any((n) => n.has(e, _tol))) continue;
      final touches = [
        for (final j in wireGrid.near(e, _tol))
          if (j != i && straight[j] != null && _polyDist(e, straight[j]!) <= _tol) j
      ];
      if (touches.isEmpty) return true;
    }
    return false;
  }

  /// A ring drawn bigger than the detector's box leaves arcs outside it: the
  /// redrawn source replaces those too.
  bool ringArc(int i) {
    if (wirelike[i]) return false;
    for (var c = 0; c < comps.length; c++) {
      if (!_sources.contains(kindOf[c]) || !terminalsOf.containsKey(c)) continue;
      final b = cbox[c], mid = Pt(b.cx, b.cy), r = 0.5 * math.min(b.x1 - b.x0, b.y1 - b.y0);
      if (pieces[i].pts.every((p) => (p - mid).len >= 0.7 * r && (p - mid).len <= 1.5 * r)) return true;
    }
    return false;
  }

  /// The straightened wires, cut at port rings; other pieces as drawn.
  void _drawWires() {
    for (var i = 0; i < pieces.length; i++) {
      if (ringInk.contains(i) || ringArc(i)) continue;
      final s = straight[i];
      if (live.contains(dsu.find(i)) && s != null) {
        if (!stub(i)) {
          var parts = [_orthogonal(s)];
          for (final c in rings) {
            parts = [for (final pl in parts) ..._cutCircle(pl, c, ringR)];
          }
          for (final pl in parts) {
            // A run collapsed to a point (both ends on one terminal) would
            // render as a stray dot.
            if (runLength(pl) >= 1.5) {
              added.add(OutStroke(pl, pieces[i].source, true));
              drawnEnds.addAll([pl.first, pl.last]);
            }
          }
          continue;
        }
      }
      for (final d in pieces[i].drawn) {
        if (removed.contains(d.source)) added.add(OutStroke(d.pts, d.source));
      }
    }
  }

  /// Parts drawn touching, with no wire between: join their facing terminals.
  void _bridgeTouchingParts() {
    final tlist = [for (final e in terminalsOf.entries) for (final t in e.value) (e.key, t)];
    for (var a = 0; a < tlist.length; a++) {
      for (var b = a + 1; b < tlist.length; b++) {
        final (ca, ta) = tlist[a];
        final (cb, tb) = tlist[b];
        if (ca == cb || (ta - tb).len > _tol * 2.5 || (ta - tb).len < 0.5) continue;
        if (drawnEnds.any((w) => (w - ta).len <= _tol) && drawnEnds.any((w) => (w - tb).len <= _tol)) continue;
        final dx = (ta.x - tb.x).abs(), dy = (ta.y - tb.y).abs();
        final mid = dy >= dx ? Pt(ta.x, (ta.y + tb.y) / 2) : Pt((ta.x + tb.x) / 2, ta.y);
        final mid2 = dy >= dx ? Pt(tb.x, mid.y) : Pt(mid.x, tb.y);
        added.add(OutStroke([ta, mid, mid2, tb], -1, true));
      }
    }
  }
}
