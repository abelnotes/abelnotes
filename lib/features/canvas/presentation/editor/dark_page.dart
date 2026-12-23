import 'package:flutter/widgets.dart';

/// Inverts brightness and keeps hue: invert, then rotate hue 180 degrees.
/// Every row of the hue rotation sums to 1, so the product is
/// -hueRotation180 with a 255 offset.
const List<double> kDarkPageMatrix = <double>[
  0.574, -1.430, -0.144, 0, 255,
  -0.426, -0.430, -0.144, 0, 255,
  -0.426, -1.430, 0.856, 0, 255,
  0, 0, 0, 1, 0,
];

/// The same matrix as a [ColorFilter]; kept public so tests can check it.
const ColorFilter kDarkPageFilter = ColorFilter.matrix(kDarkPageMatrix);

/// Light grey under the page painting when dark: inverted it gives the dark
/// desk between pages (the area around the page is otherwise transparent and
/// shows the light app background).
const Color kDarkPageDeskBase = Color(0xFFD6D3CC);

/// Wraps the page painting in [kDarkPageFilter] when [on]. [desk] paints
/// [kDarkPageDeskBase] under it first: only for the full canvas, never for an
/// overlay that must stay see-through.
class DarkPage extends StatelessWidget {
  const DarkPage(
      {super.key, required this.on, required this.child, this.desk = false});
  final bool on;
  final bool desk;
  final Widget child;
  @override
  Widget build(BuildContext context) => on
      ? ColorFiltered(
          colorFilter: kDarkPageFilter,
          child: desk
              ? ColoredBox(color: kDarkPageDeskBase, child: child)
              : child)
      : child;
}