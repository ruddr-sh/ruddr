import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// What just came to you, for a moment (app.css's `--flash`): [child] under
/// the flash's colour, which fades out as [settle] goes from 0 to 1, gone
/// once it's there. A decision's patched block flashes so as its patch
/// lands (motion.md, *A decision*), and nothing else does: code gone to
/// is told by what stays there (L723).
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
