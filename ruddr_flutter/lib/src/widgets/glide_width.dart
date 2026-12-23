import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';

/// A width as it is drawn, at [left], the width it was left at: set at once
/// as a drag on its line moves it, and brought to [left] over [duration] as
/// that changes (motion.md); at once while it [jump]s, as what holds it
/// doesn't show.
AnimationController useGlideWidth(
  double left, {
  required Duration duration,
  bool jump = false,
}) {
  final width = useAnimationController(
    initialValue: left,
    upperBound: double.infinity,
  );
  useEffect(() {
    if (jump) {
      width.value = left;
    } else if (width.value != left) {
      unawaited(width.animateTo(left, duration: duration, curve: Motion.curve));
    }
    return null;
  }, [left]);
  return width;
}
