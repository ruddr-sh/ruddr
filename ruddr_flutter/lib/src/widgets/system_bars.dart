import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/palette.dart';

/// Android's status and navigation bars over the app, whatever its frame:
/// clear over the page's ground, which runs under them, with their icons in
/// the theme's contrast. Where there are no such bars, as on a desktop, it
/// changes nothing.
class SystemBars extends StatelessWidget {
  const SystemBars({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final icons = switch (Theme.of(context).brightness) {
      Brightness.light => Brightness.dark,
      Brightness.dark => Brightness.light,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: icons,
        systemNavigationBarColor: Palette.of(context).page,
        systemNavigationBarIconBrightness: icons,
      ),
      child: child,
    );
  }
}

/// The page's ground under the whole screen, bars and all, and [child]
/// between Android's bars and clear of the camera's cutout. Unlike a
/// SafeArea, it leaves the bars' room in what the widgets under it know of
/// the screen, for a menu's sheet, which spans the screen over it, to keep
/// its menu out from under the bars. On a desktop the bars take no room.
class BetweenBars extends StatelessWidget {
  const BetweenBars({super.key, this.ground, required this.child});

  /// The ground it lays under the bars, the page's unless given, as Scan's
  /// camera's dark (A315).
  final Color? ground;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: ground ?? Palette.of(context).page,
      child: Padding(padding: MediaQuery.paddingOf(context), child: child),
    );
  }
}
