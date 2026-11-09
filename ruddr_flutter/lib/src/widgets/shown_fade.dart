import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';

/// [child], faded in while [shown] and out while not, on the one curve both
/// ways, in the time a small change of state takes (motion.md). Fading out,
/// it takes no taps, and screen readers don't find it.
class ShownFade extends HookWidget {
  const ShownFade({super.key, required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context).short;
    final controller = useAnimationController(
      duration: duration,
      initialValue: shown ? 1 : 0,
    );
    // Reduced motion reaches a fade that starts after it.
    controller.duration = duration;
    final opacity = useMemoized(() => Motion.curved(controller), [controller]);
    useEffect(() => opacity.dispose, [opacity]);
    useEffect(() {
      shown ? controller.forward() : controller.reverse();
      return null;
    }, [shown]);
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: FadeTransition(opacity: opacity, child: child),
      ),
    );
  }
}
