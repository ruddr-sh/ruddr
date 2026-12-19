import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// What just came to you, for a moment (app.css's `--flash`): [child] under
/// the flash's colour, which fades out as [settle] goes from 0 to 1, gone
/// once it's there. A decision's patched block flashes so as its patch
/// lands (motion.md, *A decision*), and so do a change's lines in the
/// review as the code goes to it (motion.md, *The review*: going to a
/// change pulses it; A136). Lifted from the decision's patched block.
class FlashFade extends StatelessWidget {
  const FlashFade({
    super.key,
    required this.settle,
    this.radius = BorderRadius.zero,
    required this.child,
  });

  final Animation<double> settle;
  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final flash = Palette.of(context).flash;
    return AnimatedBuilder(
      animation: settle,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          color: flash.withValues(alpha: flash.a * (1 - settle.value)),
          borderRadius: radius,
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// Where the code just landed, for a moment (page 93's `.flash`, rule 11):
/// [child] with the accent's short mark at its left edge, which fades out
/// as [settle] goes from 0 to 1, gone once it's there. A change's first
/// line takes it as ↑ or ↓ in the path bar lands it under the bar, in place
/// of the flash a Go to puts on its lines (A360).
class EdgeFlash extends StatelessWidget {
  const EdgeFlash({super.key, required this.settle, required this.child});

  final Animation<double> settle;
  final Widget child;

  /// How wide the mark stands.
  static const width = 3.0;

  @override
  Widget build(BuildContext context) {
    final accent = Palette.of(context).accent;
    return AnimatedBuilder(
      animation: settle,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: accent.withValues(alpha: accent.a * (1 - settle.value)),
              width: width,
            ),
          ),
        ),
        child: child,
      ),
      child: child,
    );
  }
}
