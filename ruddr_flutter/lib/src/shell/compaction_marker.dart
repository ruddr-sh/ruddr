import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/dashed_line.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import 'context_donut.dart';
import 'time.dart' show Hours;

/// A compaction, as a marker across the chat (the chat page's `.cmark`;
/// chat.md, *Build notes*, Compaction): the compaction's icon and its
/// [compactionWords] in the middle, on whole pixels, and a dashed line out to
/// each side. It stands outside any run, never a message of yours.
class CompactionMarker extends StatelessWidget {
  const CompactionMarker({
    super.key,
    required this.compaction,
    required this.now,
  });

  final Compaction compaction;
  final DateTime now;

  @override
  Widget build(BuildContext context) => AcrossMarker(
    glyph: Glyphs.compact,
    words: compactionWords(compaction, now, Hours.of(context)),
  );
}

/// A marker across the chat: [glyph], when it has one, and [words] in the
/// middle, on whole pixels, and a line out to each side, dashed as a
/// compaction's (the chat page's `.cmark`), or [solid] as where the agent
/// started fresh (design page 17's `.fresh`).
class AcrossMarker extends StatelessWidget {
  const AcrossMarker({
    super.key,
    this.glyph,
    required this.words,
    this.solid = false,
  });

  final GlyphData? glyph;
  final String words;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final line = CustomPaint(
      painter: solid
          ? _SolidLine(color: palette.line2, ratio: ratio)
          : DashedLine(color: palette.line2, ratio: ratio),
    );
    final glyph = this.glyph;
    return SizedBox(
      height: FontSizes.xs * Fonts.height,
      child: CustomMultiChildLayout(
        delegate: _MarkerLayout(ratio: ratio),
        children: [
          LayoutId(id: _Part.start, child: line),
          LayoutId(
            id: _Part.words,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (glyph != null) ...[
                  Glyph(glyph, size: 14, color: palette.ink3),
                  const SizedBox(width: 6),
                ],
                Flexible(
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
              ],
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
