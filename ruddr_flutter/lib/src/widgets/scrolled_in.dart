import 'package:flutter/widgets.dart';

import '../model/scroll_stretch.dart' show ScrolledView;

export '../model/scroll_stretch.dart' show ScrolledView;

/// Names the view that a scroll in [child] is of, for the count of its late
/// frames (A746): the nearest one around the scroll names it. It's read as a
/// scroll begins, so nothing builds for it.
class ScrolledIn extends InheritedWidget {
  const ScrolledIn({super.key, required this.view, required super.child});

  final ScrolledView view;

  /// The name around [context]; null for none.
  static ScrolledView? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ScrolledIn>()?.view;

  @override
  bool updateShouldNotify(ScrolledIn oldWidget) => false;
}

/// [child] in a sheet, a phone's or one over the desktop's window, whose scrolls
/// are the sheet's own, by whatever name they have inside it.
class ScrolledInSheet extends InheritedWidget {
  ScrolledInSheet({super.key, required Widget child})
    : super(
        child: ScrolledIn(view: ScrolledView.sheet, child: child),
      );

  /// Whether [context] is in a sheet.
  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ScrolledInSheet>() != null;

  @override
  bool updateShouldNotify(ScrolledInSheet oldWidget) => false;
}
