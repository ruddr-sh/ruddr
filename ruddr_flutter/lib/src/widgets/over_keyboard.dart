import 'package:flutter/widgets.dart';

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
