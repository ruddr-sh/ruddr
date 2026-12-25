import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// The ground a head paints under what it holds, for what is ringed in it
/// to stand apart, as its team's faces and its doors' counts are: the
/// page's, unless a head over them says another, as the phone's does while
/// the server can't be reached (L610).
class HeadGround extends InheritedWidget {
  const HeadGround({super.key, required this.color, required super.child});

  final Color color;

  static Color of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeadGround>()?.color ??
      Palette.of(context).page;

  @override
  bool updateShouldNotify(HeadGround oldWidget) => color != oldWidget.color;
}
