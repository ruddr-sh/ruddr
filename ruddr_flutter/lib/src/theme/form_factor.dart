import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/phone_platform.dart';
import '../widgets/zoom.dart';

/// Whether the app runs on the phone, Android or iOS ([isPhone]), rather
/// than on the desktop, whatever size its window has: what the phone keeps
/// apart from the desktop, as its style of the lists of pages (pages.md,
/// *One style everywhere*), stays the phone's on a screen as big as a
/// desktop's window, and the desktop's when its window narrows or shortens
/// to the phone's ([FormFactor]).
final onPhoneProvider = Provider<bool>((ref) => isPhone(defaultTargetPlatform));

/// Which frame the app draws its shared widgets in: the phone's, or the
/// desktop's. The app's root decides it from the window's width and height
/// together, on the phone and the desktop alike (L122): a phone turned
/// sideways is too short for the desktop's, and a desktop window made
/// narrow or short gets the phone's too.
enum FormFactor {
  phone,
  desktop;

  /// The width from which a window can be a desktop's: Material's compact
  /// width.
  static const desktopFrom = 600.0;

  /// The height from which a window can be a desktop's: Material's compact
  /// height.
  static const desktopFromHeight = 480.0;

  /// The form factor of a window [size] logical px: the phone's when it is
  /// narrower than [desktopFrom] or shorter than [desktopFromHeight].
  static FormFactor ofSize(Size size) =>
      size.width < desktopFrom || size.height < desktopFromHeight
      ? phone
      : desktop;

  /// The form factor [context] is in, as the app's root decided it, or else
  /// from its window's size.
  static FormFactor of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FormFactorScope>()
          ?.formFactor ??
      switch (MediaQuery.maybeSizeOf(context)) {
        final size? => ofSize(size),
        null => desktop,
      };

  /// Whether [context]'s window is [desktopFrom] wide, whatever its height,
  /// as a phone turned sideways is: where the phone's frame draws what the
  /// desktop's width holds, as a chat's doors on its title's line (L140).
  /// The width is the window's, as the frame's is, not the phone's zoomed
  /// screen's.
  static bool wideOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width * Zoom.factorOf(context) >=
      desktopFrom - precisionErrorTolerance;
}

/// Holds the form factor the app's root decided for everything under it.
class FormFactorScope extends InheritedWidget {
  const FormFactorScope({
    super.key,
    required this.formFactor,
    required super.child,
  });

  final FormFactor formFactor;

  @override
  bool updateShouldNotify(FormFactorScope oldWidget) =>
      formFactor != oldWidget.formFactor;
}
