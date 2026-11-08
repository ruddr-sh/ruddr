import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A small change of state, such as a hover or a choice, which takes 160 ms
/// (motion.md). It eases how far the state is on, from 0 to 1, and leaves the
/// colours to the theme: a theme that changes meanwhile is followed at once,
/// instead of being chased.
class StateFade extends StatelessWidget {
  const StateFade({
    super.key,
    required this.on,
    required this.builder,
    this.child,
  });

  final bool on;

  /// Builds what the state shows, [on] by [t] from 0 to 1, around [child].
  final Widget Function(BuildContext context, double t, Widget? child) builder;

  /// What the state doesn't change, built once.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: Motion.of(context).short,
      curve: Motion.curve,
      builder: builder,
      child: child,
    );
  }
}
