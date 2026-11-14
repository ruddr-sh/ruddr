import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the app runs on the phone, Android, rather than on the desktop,
/// whatever width its window has: what the phone keeps apart from the
/// desktop, as its style of the lists of pages (pages.md, *One style
/// everywhere*), stays the phone's when it turns sideways and takes the
/// desktop's frame, and the desktop's when its window narrows to the
/// phone's ([FormFactor]).
final onPhoneProvider = Provider<bool>(
  (ref) => defaultTargetPlatform == TargetPlatform.android,
);

/// Which frame the app draws its shared widgets in: the phone's, or the
/// desktop's. The app's root decides it from the window's width, so a narrow
/// desktop window gets the phone's too.
enum FormFactor {
  phone,
  desktop;

  /// The width from which a window is a desktop's: Material's compact width.
  static const desktopFrom = 600.0;

  /// The form factor of a window [width] logical px wide.
  static FormFactor ofWidth(double width) =>
      width < desktopFrom ? phone : desktop;

  /// The form factor [context] is in, as the app's root decided it, or else
  /// from its window's width.
  static FormFactor of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FormFactorScope>()
          ?.formFactor ??
      switch (MediaQuery.maybeSizeOf(context)) {
        final size? => ofWidth(size.width),
        null => desktop,
      };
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
