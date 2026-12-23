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

/// Wraps the page painting in [kDarkPageFilter] when [on].
class DarkPage extends StatelessWidget {
  const DarkPage({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      on ? ColorFiltered(colorFilter: kDarkPageFilter, child: child) : child;
}