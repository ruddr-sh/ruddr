import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// Runs [then] once what [context]'s next frame starts to move has moved:
/// [Motion]'s long time, the longest any screen takes to slide or a view to
/// fade in, from that frame, and after the frame drawn then, where what went
/// is gone. What it returns calls it off.
VoidCallback onceMoved(BuildContext context, VoidCallback then) {
  final binding = WidgetsBinding.instance;
  var off = false;
  Timer? moving;
  binding.addPostFrameCallback((_) {
    if (off || !context.mounted) return;
    moving = Timer(Motion.of(context).long, () {
      binding
        ..addPostFrameCallback((_) {
          if (!off && context.mounted) then();
        })
        ..ensureVisualUpdate();
    });
  });
  return () {
    off = true;
    moving?.cancel();
  };
}
