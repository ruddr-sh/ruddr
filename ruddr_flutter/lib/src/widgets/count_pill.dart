import 'package:flutter/widgets.dart';

/// A count on a pill or in a ring (the design pages' `.cnt` and the doors'
/// counts): [count] centred, [across] high, and as wide as the number with
/// [side] on each side of it, [across] at the least. It keeps that width
/// whatever room it's offered, so a count beside a long time is as wide as
/// one beside a short one.
class CountPill extends StatelessWidget {
  const CountPill(
    this.count, {
    super.key,
    required this.across,
    required this.side,
    required this.style,
    required this.decoration,
  });

  final int count;

  /// How tall it is, and how wide at the least.
  final double across;

  /// The room on each side of the number.
  final double side;

  final TextStyle style;
  final Decoration decoration;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minWidth: across),
    height: across,
    padding: EdgeInsets.symmetric(horizontal: side),
    decoration: decoration,
    // A Container's own alignment would take all the width it's offered.
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: Text('$count', style: style),
    ),
  );
}
