import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A small change of state, such as a hover or a choice, which takes 160 ms
/// (motion.md). It eases how far the state is on, from 0 to 1, and leaves the
/// colours to the theme: a theme that changes meanwhile is followed at once,
/// instead of being chased. While a finger holds it part of the way, [at],
/// it follows at once, and eases to [on] from there once let go.
class StateFade extends StatelessWidget {
  const StateFade({
    super.key,
    required this.on,
    required this.builder,
    this.child,
    this.at,
  });

  final bool on;

  /// How far on a finger holds it, from 0 to 1; null while none does.
  final double? at;

  /// Builds what the state shows, [on] by [t] from 0 to 1, around [child].
  final Widget Function(BuildContext context, double t, Widget? child) builder;

  /// What the state doesn't change, built once.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final at = this.at;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: at ?? (on ? 1 : 0)),
      duration: at == null ? Motion.of(context).short : Duration.zero,
      curve: Motion.curve,
      builder: builder,
      child: child,
    );
  }
}
