import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// A line of text as tall as CSS makes it, [fontSize] times the window's line
/// height, with its text centred in it. Flutter rounds a paragraph's height
/// to whole pixels, so a list of lines left to it drifts from the page's.
class LineBox extends StatelessWidget {
  const LineBox({super.key, required this.fontSize, required this.child});

  final double fontSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: fontSize * Fonts.height,
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minHeight: 0,
        maxHeight: double.infinity,
        child: child,
      ),
    );
  }
}
