import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'keyboard_pull.dart';
import 'least_height.dart';

/// [child] standing on the phone's keyboard while it is up: the room the
/// keyboard takes at its foot left out of it. It is the one place on a
/// screen that reads the keyboard's inset, so that each step of the
/// keyboard as it rises or goes lays [child] out again and rebuilds none of
/// it (A178). With [least], it keeps that much over the keyboard however
/// little room the keyboard leaves, its top going out of sight above, as
/// [LeastHeight] does.
class OverKeyboard extends StatelessWidget {
  const OverKeyboard({super.key, this.least, required this.child});

  /// How tall it keeps [child] over the keyboard at the least; none keeps
  /// no height.
  final double? least;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final padded = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: child,
    );
    return switch (least) {
      final least? => LeastHeight(least: least + keyboard, child: padded),
      null => padded,
    };
  }
}

/// [child] under the window's insets as zero at the least: as its keyboard
/// goes, iOS tells a height just under zero for a frame (L511), and a
/// padding under zero, as [OverKeyboard] would make of it, is an error
/// Flutter asserts on. The app's root holds it over every screen, so that
/// no reader of the keyboard's inset under it meets one under zero. It
/// rebuilds none of [child] as the keyboard moves: only what reads the
/// inset does (A178).
class KeyboardFromZero extends StatelessWidget {
  const KeyboardFromZero({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => KeyboardPull(
    child: Builder(
      builder: (context) {
        final pull = KeyboardPull.insetOf(context);
        if (pull == null) return _WithKeyboard(child: child);
        return ValueListenableBuilder(
          valueListenable: pull,
          builder: (context, height, child) =>
              _WithKeyboard(height: height, child: child!),
          child: child,
        );
      },
    ),
  );
}

class _WithKeyboard extends StatelessWidget {
  const _WithKeyboard({this.height, required this.child});

  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    var media = MediaQuery.of(context);
    if (height case final height?) {
      media = media.copyWith(
        viewInsets: media.viewInsets.copyWith(bottom: height),
        padding: media.padding.copyWith(
          bottom: math.max(0, media.viewPadding.bottom - height),
        ),
      );
    }
    final insets = media.viewInsets;
    return MediaQuery(
      data: insets.isNonNegative
          ? media
          : media.copyWith(
              viewInsets: EdgeInsets.fromLTRB(
                math.max(0, insets.left),
                math.max(0, insets.top),
                math.max(0, insets.right),
                math.max(0, insets.bottom),
              ),
            ),
      child: KeyboardUp(up: insets.bottom > 0, child: child),
    );
  }
}

/// Changes once as the keyboard comes or goes, while the inset itself lays
/// things out at every step of the platform's motion.
class KeyboardUp extends InheritedWidget {
  const KeyboardUp({super.key, required this.up, required super.child});

  final bool up;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KeyboardUp>()?.up ?? false;

  @override
  bool updateShouldNotify(KeyboardUp oldWidget) => up != oldWidget.up;
}
