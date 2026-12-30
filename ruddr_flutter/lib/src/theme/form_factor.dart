import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/phone_platform.dart';
import '../widgets/zoom.dart';

/// Whether the app runs on the phone, Android or iOS ([isPhone]), rather
/// than on the desktop, whatever size its window has: a tablet and an
/// unfolded phone too, whose frame is the phone's (A655). What the phone
/// keeps apart from the desktop, as its style of the lists of pages
/// (pages.md, *One style everywhere*), stays the desktop's when its window
/// narrows or shortens to the phone's frame ([FormFactor.ofWindow]).
final onPhoneProvider = Provider<bool>((ref) => isPhone(defaultTargetPlatform));

/// Which frame the app draws its shared widgets in: the phone's, or the
/// desktop's. The app's root decides it ([ofWindow]) from what the app runs
/// on: on the phone it's the phone's, whatever the room, as on a tablet or
/// an unfolded phone (A655); and on the desktop, from the window's width and
/// height together (L122), so one made narrow or short gets the phone's too.
enum FormFactor {
  phone,
  desktop;

  /// The width from which a window can be a desktop's: Material's compact
  /// width.
  static const desktopFrom = 600.0;

  /// The height from which a window can be a desktop's: Material's compact
  /// height.
  static const desktopFromHeight = 480.0;

  /// The form factor of the app's window, [size] logical px: the phone's
  /// wherever the app runs [onPhone] ([onPhoneProvider]), so that nothing
  /// changes frame as a phone unfolds, else its size's ([ofSize]).
  static FormFactor ofWindow(Size size, {required bool onPhone}) =>
      onPhone ? phone : ofSize(size);

  /// Whether the phone's frame in a window [size] logical px has more room
  /// than what you read and write takes: from [desktopFrom] on both its
  /// sides, as a tablet or an unfolded phone, and not as a phone turned
  /// sideways, whose height is short of lines already (A655).
  static bool roomy(Size size) => size.shortestSide >= desktopFrom;

  /// The form factor of a desktop's window [size] logical px: the phone's
  /// when it is narrower than [desktopFrom] or shorter than
  /// [desktopFromHeight].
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
    this.roomy = false,
    required super.child,
  });

  final FormFactor formFactor;

  /// Whether the window has the room of a tablet's ([FormFactor.roomy]).
  final bool roomy;

  /// Whether [context] is in a window with the room of a tablet's.
  static bool roomyOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FormFactorScope>()?.roomy ??
      false;

  @override
  bool updateShouldNotify(FormFactorScope oldWidget) =>
      formFactor != oldWidget.formFactor || roomy != oldWidget.roomy;
}
