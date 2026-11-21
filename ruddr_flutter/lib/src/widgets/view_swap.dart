import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'glide_size.dart';

/// Another view in the place of the last (motion.md, *Another view fades
/// in*): the view that comes fades in as it moves [rise] of its height, up
/// from below for a positive one, going forward, and down from above for a
/// negative one, going back; the one that goes only fades. Each keeps its
/// shape, so neither is built anew as the other comes, and each needs a key
/// of its own.
///
/// [expand]ed, both fill the room it's given. Else it takes the size of the
/// view that comes, gliding there from the last one's, and the one that
/// goes is cut to it as it fades.
class ViewSwap extends StatelessWidget {
  const ViewSwap({
    super.key,
    required this.rise,
    this.expand = true,
    required this.child,
  });

  final double rise;
  final bool expand;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final swap = AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => expand
          ? Stack(fit: StackFit.expand, children: [...previous, ?current])
          : Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final view in previous)
                  Positioned(top: 0, left: 0, right: 0, child: view),
                ?current,
              ],
            ),
      // The view that comes moves too; the one that goes only fades.
      transitionBuilder: (view, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, view.key == child.key ? rise : 0),
            end: Offset.zero,
          ).animate(animation),
          child: view,
        ),
      ),
      child: child,
    );
    return expand
        ? swap
        // Only a swap glides its size: what the view does inside it, such
        // as a fold opening, moves as its own motion says.
        : GlideSize(
            alignment: Alignment.topCenter,
            glidesOn: child.key,
            child: swap,
          );
  }
}
