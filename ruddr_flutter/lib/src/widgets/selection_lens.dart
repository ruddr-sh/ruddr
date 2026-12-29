import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoMagnifier, CupertinoTheme;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';

/// The platform lens with its sample taken from the selected line on screen.
TextMagnifierConfiguration get phoneReadingLens => TextMagnifierConfiguration(
  shouldDisplayHandlesInMagnifier: defaultTargetPlatform == TargetPlatform.iOS,
  magnifierBuilder: (context, controller, info) =>
      switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.iOS => _ReadingLens(
          source: context,
          controller: controller,
          info: info,
        ),
        _ => null,
      },
);

class _ReadingLens extends HookWidget {
  const _ReadingLens({
    required this.source,
    required this.controller,
    required this.info,
  });

  final BuildContext source;
  final MagnifierController controller;
  final ValueNotifier<MagnifierInfo> info;

  @override
  Widget build(BuildContext context) {
    // SelectableRegion reports a global gesture, but only adds the region's
    // origin to the other coordinates. Apply the full paint transform to
    // those rectangles before giving them to the root overlay's lens.
    MagnifierInfo onScreen() {
      final box = source.findRenderObject()! as RenderBox;
      final origin = box.localToGlobal(Offset.zero);
      final transform = box.getTransformTo(null);
      final value = info.value;
      Rect screenRect(Rect rect) =>
          MatrixUtils.transformRect(transform, rect.shift(-origin));

      return MagnifierInfo(
        globalGesturePosition: value.globalGesturePosition,
        caretRect: screenRect(value.caretRect),
        fieldBounds: screenRect(value.fieldBounds),
        currentLineBoundaries: screenRect(value.currentLineBoundaries),
      );
    }

    final corrected = useMemoized(() => ValueNotifier(onScreen()), [info]);
    useEffect(() {
      void moved() => corrected.value = onScreen();
      info.addListener(moved);
      return () {
        info.removeListener(moved);
        corrected.dispose();
      };
    }, [info, corrected]);

    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => _CupertinoReadingLens(
        controller: controller,
        info: corrected,
      ),
      _ => TextMagnifier(magnifierInfo: corrected),
    };
  }
}

/// Cupertino's lens tracks horizontally but can go off the top of the
/// viewport. Move its body inside the screen and keep its sample on the line.
class _CupertinoReadingLens extends HookWidget {
  const _CupertinoReadingLens({required this.controller, required this.info});

  final MagnifierController controller;
  final ValueNotifier<MagnifierInfo> info;

  @override
  Widget build(BuildContext context) {
    final value = useValueListenable(info);
    final movement = useAnimationController(duration: Motion.of(context).short);
    movement.duration = Motion.of(context).short;
    final motion = useMemoized(() => Motion.curved(movement), [movement]);
    useEffect(() => motion.dispose, [motion]);
    final progress = useAnimation(motion);

    useEffect(() {
      controller.animationController = movement;
      void moved() {
        final value = info.value;
        // Match Cupertino's downward drag threshold.
        if (value.globalGesturePosition.dy - value.caretRect.center.dy > 48) {
          if (controller.shown) movement.reverse();
        } else if (!controller.shown) {
          movement.forward();
        }
      }

      moved();
      info.addListener(moved);
      return () {
        info.removeListener(moved);
        controller.animationController = null;
      };
    }, [controller, info, movement]);

    const size = CupertinoMagnifier.kDefaultSize;
    const lift = -CupertinoMagnifier.kMagnifierAboveFocalPoint;
    final sample = Offset(
      value.globalGesturePosition.dx,
      value.caretRect.center.dy,
    );
    // A downward drag moves the lens less than the finger, as Cupertino's does.
    final resisted = math.max(
      0.0,
      (value.globalGesturePosition.dy - sample.dy) / 10,
    );
    final slide = Offset(0, lift * (1 - progress));
    final wanted =
        (sample.translate(-size.width / 2, resisted - size.height - lift) +
            slide) &
        size;
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    final rect = MagnifierController.shiftWithinBounds(
      bounds: const EdgeInsets.symmetric(horizontal: 10).deflateRect(screen),
      rect: wanted,
    );
    final position = rect.topLeft - slide;
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: CupertinoMagnifier(
        borderSide: BorderSide(
          color: CupertinoTheme.of(context).primaryColor,
          width: 2,
        ),
        inOutAnimation: motion,
        additionalFocalPointOffset:
            sample - rect.center - Offset(0, size.height / 2 + lift),
      ),
    );
  }
}
