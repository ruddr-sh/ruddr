import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/found_words.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart' show KindTag;
import 'decision_card.dart' show CardFoot;
import 'thread_landing.dart' show CardRing;
import 'time.dart';

/// The frame of a card in a chat that opens something beside its words, as a
/// page's, a review's (decisions.md, *A page in the app*) or an issue's (A688)
/// does: [kind], what it is, with [head] after it and when it came at its
/// end; under them [title], after [glyph]; then its [foot], and what stands
/// [under] it.
class CardFrame extends StatelessWidget {
  const CardFrame({
    super.key,
    required this.item,
    required this.kind,
    required this.head,
    this.headSkips = 0,
    required this.at,
    required this.now,
    required this.glyph,
    required this.title,
    required this.foot,
    this.under,
    this.ringed = false,
  });

  /// The thread's item it stands for, by its id, whose found words it marks.
  final String item;

  /// What it is, as Review.
  final String kind;

  /// What stands beside that, whose first [headSkips] characters are the app's
  /// own, none of its name.
  final String head;
  final int headSkips;

  final DateTime at;
  final DateTime now;

  final GlyphData glyph;
  final List<InlineSpan> title;

  /// Its foot, which a new key turns into another ([CardFoot]).
  final Widget foot;
  final Widget? under;

  /// Whether it's ringed ([CardRing]).
  final bool ringed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final meta = TextStyle(
      fontSize: FontSizes.xs,
      height: 1,
      color: palette.ink3,
    );
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
        child: CardRing(
          on: ringed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    border: PixelBorder.of(
                      context,
                      bottom: BorderSide(color: palette.line),
                    ),
                  ),
                  child: Row(
                    children: [
                      KindTag(label: kind, dot: palette.kind3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: WholeLine(
                          child: FoundWords(
                            item: item,
                            skips: headSkips,
                            child: Text(
                              head,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: meta,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(stampLabel(at, now, Hours.of(context)), style: meta),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                  child: Row(
                    spacing: 8,
                    children: [
                      Glyph(glyph, size: 14, color: palette.ink3),
                      Expanded(
                        child: FoundWords(
                          item: item,
                          child: Text.rich(
                            TextSpan(children: title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: FontSizes.s,
                              height: 1.35,
                              color: palette.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                CardFoot(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: foot,
                ),
                ?under,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
