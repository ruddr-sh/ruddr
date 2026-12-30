import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import 'touch_target.dart';

/// A tab of a strip of them in a panel's head (design page 19's `.wh .wt
/// .tab`, a site's; page 38's `.ttab`, a terminal's): what [builder] draws
/// of it, as far as it has come to be the one on screen, [current], over a
/// short motion (motion.md), and whether the pointer rests on it, which
/// shows its ✕. A click on it shows it, [onShow], unless it's on screen
/// already, and a middle click closes it, [onClose], as a browser's tab
/// does (live.md, *Round 2*).
class HeadTab extends HookWidget {
  const HeadTab({
    super.key,
    required this.label,
    required this.current,
    required this.onShow,
    required this.onClose,
    required this.builder,
  });

  final String label;
  final bool current;
  final VoidCallback onShow;
  final VoidCallback onClose;

  /// What the tab draws, [shown] of the way to being the one on screen,
  /// with the pointer resting on it while [hovered].
  final Widget Function(BuildContext context, double shown, bool hovered)
  builder;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final hovered = useState(false);
    return TouchTarget.heard(
      child: Semantics(
        explicitChildNodes: true,
        role: SemanticsRole.tab,
        label: label,
        selected: current,
        onTap: () {
          if (!current) onShow();
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: current ? null : onShow,
            onTertiaryTapUp: (_) => onClose(),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: current ? 1 : 0),
              duration: motion.short,
              curve: Motion.curve,
              builder: (context, shown, _) =>
                  builder(context, shown, hovered.value),
            ),
          ),
        ),
      ),
    );
  }
}
