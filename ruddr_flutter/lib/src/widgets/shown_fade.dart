import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';

/// [child], faded in while [shown] and out while not, on the one curve both
/// ways, in the time a small change of state takes (motion.md). Fading out,
/// it takes no taps, and screen readers don't find it.
///
/// With [rest], [child] is built only from the frame it starts to show until
/// it has faded out, [rest] standing in its place the rest of the time, as a
/// message's Copy is (A318): what stays hidden costs nothing to build.
class ShownFade extends HookWidget {
  const ShownFade({
    super.key,
    required this.shown,
    required this.child,
    this.rest,
    this.around,
  });

  final bool shown;
  final Widget child;

  /// What stands in [child]'s place while it is hidden and has faded out,
  /// such as what screen readers find of it; with none, [child] is built
  /// hidden too.
  final Widget? rest;

  /// What goes around [child] in its fade, [faded], while [child] is built,
  /// and goes with it at [rest], such as Copy's tip.
  final Widget Function(Widget faded)? around;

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
    // With a rest, built again once it has faded out, for the rest to stand
    // in.
    final rests = rest != null;
    final fadedOut = useState(controller.isDismissed);
    useEffect(() {
      if (!rests) return null;
      void ended(AnimationStatus status) => fadedOut.value = status.isDismissed;
      controller.addStatusListener(ended);
      return () => controller.removeStatusListener(ended);
    }, [controller, rests]);
    useEffect(() {
      shown ? controller.forward() : controller.reverse();
      return null;
    }, [shown]);
    // Read once the fade has started, which reduced motion ends at once.
    if (rest case final rest? when !shown && controller.isDismissed) {
      return rest;
    }
    final faded = IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: FadeTransition(opacity: opacity, child: child),
      ),
    );
    return around?.call(faded) ?? faded;
  }
}
