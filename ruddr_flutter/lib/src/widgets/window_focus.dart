import 'package:flutter/widgets.dart';

/// Whether the window has the focus, on the desktop its own, and on the
/// phone the app's, while it is in front; and whether somebody has touched it
/// lately, which a working avatar moves only with (avatars.md, *Light on the
/// GPU*). The app's root sets both; where nothing above says, the window has
/// the focus and is in use.
class WindowFocus extends InheritedWidget {
  const WindowFocus({
    super.key,
    required this.focused,
    this.touched = true,
    required super.child,
  });

  final bool focused;

  /// Whether somebody has touched the window lately, as the app's root
  /// counts it.
  final bool touched;

  /// Whether the window of [context] has the focus.
  static bool of(BuildContext context) => _of(context)?.focused ?? true;

  /// Whether the window of [context] is in use: it has the focus, and
  /// somebody has touched it lately.
  static bool inUse(BuildContext context) => switch (_of(context)) {
    final window? => window.focused && window.touched,
    null => true,
  };

  static WindowFocus? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowFocus>();

  @override
  bool updateShouldNotify(WindowFocus oldWidget) =>
      focused != oldWidget.focused || touched != oldWidget.touched;
}
