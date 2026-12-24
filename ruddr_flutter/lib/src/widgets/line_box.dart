import 'package:flutter/widgets.dart';

import '../theme/text_size.dart';
import '../theme/tokens.dart';

/// A line of text as tall as CSS makes it, [fontSize] times its [height],
/// with its text centred in it. Flutter rounds a paragraph's height to whole
/// pixels, so a list of lines left to it drifts from the page's. On the phone
/// it grows with the text's size ([TextSize]).
class LineBox extends StatelessWidget {
  const LineBox({
    super.key,
    required this.fontSize,
    this.height = Fonts.height,
    this.alignment = AlignmentDirectional.centerStart,
    required this.child,
  });

  final double fontSize;

  /// The line's height, a multiple of [fontSize]: the window's unless given.
  final double height;

  /// Where its text sits in it: centred down it, at its start unless given.
  final AlignmentDirectional alignment;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: TextSize.line(context, fontSize, height: height),
      child: OverflowBox(
        alignment: alignment,
        minHeight: 0,
        maxHeight: double.infinity,
        child: child,
      ),
    );
  }
}
