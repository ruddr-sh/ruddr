import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';

/// A marker across the chat, as where the agent started fresh (design page
/// 17's `.fresh`): [words] in the middle, on whole pixels, and a line out to
/// each side.
class AcrossMarker extends StatelessWidget {
  const AcrossMarker({super.key, required this.words});

  final String words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final line = CustomPaint(
      painter: _SolidLine(color: palette.line2, ratio: ratio),
    );
    return SizedBox(
      height: FontSizes.xs * Fonts.height,
      child: CustomMultiChildLayout(
        delegate: _MarkerLayout(ratio: ratio),
        children: [
          LayoutId(id: _Part.start, child: line),
          LayoutId(
            id: _Part.words,
            child: WholeLine(
              child: Text(
                words,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  height: Fonts.height,
                  color: palette.ink3,
                ),
              ),
            ),
          ),
          LayoutId(id: _Part.end, child: line),
        ],
      ),
    );
  }
}

enum _Part { start, words, end }

/// The marker's words centred on whole pixels, cut short before they leave
/// no room for the lines, and each line from its edge to [_gap] from them.
class _MarkerLayout extends MultiChildLayoutDelegate {
  _MarkerLayout({required this.ratio});

  /// The screen's pixels a point.
  final double ratio;

  /// The room between the words and each line.
  static const _gap = 12.0;

  @override
  void performLayout(Size size) {
    final words = layoutChild(
      _Part.words,
      BoxConstraints(maxWidth: math.max(0, size.width - 2 * _gap)),
    );
    final left = onWholePixels((size.width - words.width) / 2, ratio);
    positionChild(
      _Part.words,
      Offset(left, onWholePixels((size.height - words.height) / 2, ratio)),
    );
    layoutChild(
      _Part.start,
      BoxConstraints.tight(Size(math.max(0, left - _gap), size.height)),
    );
    positionChild(_Part.start, Offset.zero);
    final right = left + words.width + _gap;
    layoutChild(
      _Part.end,
      BoxConstraints.tight(Size(math.max(0, size.width - right), size.height)),
    );
    positionChild(_Part.end, Offset(right, 0));
  }

  @override
  bool shouldRelayout(_MarkerLayout oldDelegate) => oldDelegate.ratio != ratio;
}

/// A line across the middle of its box, a pixel of the screen thick at the
/// least, as a browser draws a 1 px rule, not smoothed, as [DashedLine]
/// isn't.
class _SolidLine extends CustomPainter {
  _SolidLine({required this.color, required this.ratio});

  final Color color;

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    final thick = math.max(1, ratio.floorToDouble()) / ratio;
    canvas.drawRect(
      Rect.fromLTWH(0, (size.height - thick) / 2, size.width, thick),
      Paint()
        ..color = color
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_SolidLine oldDelegate) =>
      oldDelegate.color != color || oldDelegate.ratio != ratio;
}
