import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import 'state_fade.dart';

/// Your words while they wait to go (app.css's `.pending .bubble`): [child],
/// its ground and words alike, at the page's dim while [on], coming up to
/// full as they go, as a small change of state does (motion.md). A message
/// you queued in the chat and a note waiting for its page's Send notes
/// (S81) are dimmed alike. An Opacity takes a layer of its own even at
/// full, so only a dimmed child has one, and the others are drawn as they
/// were.
class PendingDim extends StatelessWidget {
  const PendingDim({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  /// How far it dims.
  static const dim = .45;

  @override
  Widget build(BuildContext context) => StateFade(
    on: on,
    builder: (context, t, drawn) => t == 0
        ? drawn!
        : Opacity(opacity: lerpDouble(1, dim, t)!, child: drawn),
    child: child,
  );
}
