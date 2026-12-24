import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import 'whole_pixels.dart';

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

  /// How tall it is at 100 %, and how wide at the least.
  final double across;

  /// The room on each side of the number.
  final double side;

  final TextStyle style;
  final Decoration decoration;

  @override
  Widget build(BuildContext context) {
    final across = TextSize.box(
      context,
      this.across,
      fontSize: style.fontSize!,
      height: style.height ?? 1,
    );
    return Container(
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
}

/// How many things wait on you (app.css's `.badge.sm`): on gold, with
/// [gold], for what needs you, as a chat's row counts it (needs-you/p2
/// E); else in a ring, for what goes on without you (`.badge.sm.hollow`).
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.gold = false});

  final int count;

  /// Whether it counts what needs you, on gold.
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return CountPill(
      count,
      across: 16,
      side: 4,
      decoration: gold
          ? BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(Radii.round),
            )
          : BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.round),
              border: PixelBorder.allOf(context, color: palette.line2),
            ),
      style: TextStyle(
        fontSize: 10,
        height: 1,
        fontWeight: FontWeight.w600,
        color: gold ? palette.onAccent : palette.ink3,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
