import 'package:flutter/widgets.dart';

/// Whether the window has the focus, which a working avatar moves only with
/// (avatars.md, *Light on the GPU*): on the desktop, the window's own, and on
/// the phone, the app's, while it is in front. The app's root sets it; where
/// nothing above says, the window has it.
class WindowFocus extends InheritedWidget {
  const WindowFocus({super.key, required this.focused, required super.child});

  final bool focused;

  /// Whether the window of [context] has the focus.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowFocus>()?.focused ??
      true;

  @override
  bool updateShouldNotify(WindowFocus oldWidget) =>
      focused != oldWidget.focused;
}
