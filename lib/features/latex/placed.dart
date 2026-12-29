// A child at a part of the width from the left, moved back where it would run
// out on the right: what `\placeat` does in the exported document.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class Placed extends SingleChildRenderObjectWidget {
  const Placed({super.key, required this.at, required Widget super.child});

  /// 0 to 1.
  final double at;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPlaced(at);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderPlaced).at = at;
}

class _RenderPlaced extends RenderShiftedBox {
  _RenderPlaced(this._at) : super(null);

  double _at;
  set at(double v) {
    if (v == _at) return;
    _at = v;
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size(constraints.maxWidth, child!.getDryLayout(constraints.loosen()).height));

  @override
  void performLayout() {
    final c = child!..layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(Size(constraints.maxWidth, c.size.height));
    (c.parentData! as BoxParentData).offset = Offset(math.max(0, math.min(_at * size.width, size.width - c.size.width)), 0);
  }
}
