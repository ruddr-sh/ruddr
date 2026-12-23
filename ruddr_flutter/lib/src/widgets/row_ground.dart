import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'state_fade.dart';

/// A row's ground (`.wn.hv`), the raised hover's, reaching [out] past its
/// ends, fading in while it's [on] as a change of state does (motion.md),
/// under [child], which stands where it was: a window's in Providers and a
/// phone's in Pair a phone. A subscription's (design page 83's `.gs.hv`)
/// takes a [share] of it, with a row's [corner] (S411).
class RowGround extends StatelessWidget {
  const RowGround({
    super.key,
    required this.on,
    required this.out,
    this.share = 1,
    this.corner,
    required this.child,
  });

  final bool on;
  final double out;
  final double share;

  /// Its corner; else a control's of its height (ControlDecoration).
  final double? corner;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -out,
          right: -out,
          top: 0,
          bottom: 0,
          child: StateFade(
            on: on,
            builder: (context, t, _) {
              final color = palette.hoverRaised.withValues(
                alpha: palette.hoverRaised.a * share * t,
              );
              return DecoratedBox(
                decoration: switch (corner) {
                  final corner? => BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(corner),
                  ),
                  null => ControlDecoration(color: color),
                },
              );
            },
          ),
        ),
        child,
      ],
    );
  }
}
