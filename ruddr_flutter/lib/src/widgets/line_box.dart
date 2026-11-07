import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// A line of text as tall as CSS makes it, [fontSize] times its [height],
/// with its text centred in it. Flutter rounds a paragraph's height to whole
/// pixels, so a list of lines left to it drifts from the page's.
class LineBox extends StatelessWidget {
  const LineBox({
    super.key,
    required this.fontSize,
    this.height = Fonts.height,
    required this.child,
  });

  final double fontSize;

  /// The line's height, a multiple of [fontSize]: the window's unless given.
  final double height;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: fontSize * height,
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minHeight: 0,
        maxHeight: double.infinity,
        child: child,
      ),
    );
  }
}
