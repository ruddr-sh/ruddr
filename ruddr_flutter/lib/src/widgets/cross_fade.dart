import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// [child], cross-fading in over the one before it as its key changes, as
/// a small change of state does (motion.md), both at [alignment]: New
/// project's faces with each pick, and a new chat's face as you draw
/// another (A177).
///
/// A child goes with the time it came with ([AnimatedSwitcher]), so as
/// reduced motion turns on or off it is built anew, at rest, and the next
/// switch takes the time motion gives it now in both of its faces: at once
/// with reduced motion, a fade without.
class CrossFade extends StatelessWidget {
  const CrossFade({
    super.key,
    this.alignment = Alignment.center,
    required this.child,
  });

  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context).short;
    return AnimatedSwitcher(
      key: ValueKey(duration),
      duration: duration,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      child: child,
    );
  }
}
