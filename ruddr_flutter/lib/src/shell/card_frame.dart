import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/found_words.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show spanWidthOf;
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import 'attention.dart' show KindTag;
import 'decision_card.dart' show CardFoot;
import 'thread_landing.dart' show CardRing;
import 'time.dart';

/// The frame of a card in a chat that opens something beside its words, as a
/// page's, a review's (decisions.md, *A page in the app*) or an issue's (A688)
/// does: [kind], what it is, with [named] and [head] after it and when it came
/// at its end; under them [title], after [glyph], and [stands] at its end; what
/// it [says] under that; then its [foot], and what stands [under] it.
///
/// One with no foot is closed up to its title, as a settled decision's is, and
/// opens on a click anywhere on it, or by Enter, as [onOpen] does: what it says
/// and its foot fold away as it closes up, and open again if it's whole again
/// (motion.md, *Cards*).
class CardFrame extends StatelessWidget {
  const CardFrame({
    super.key,
    required this.item,
    required this.kind,
    this.named,
    required this.head,
    this.headSkips = 0,
    required this.at,
    required this.now,
    required this.glyph,
    required this.title,
    this.titleInWords = false,
    this.stands,
    this.says,
    required this.foot,
    this.onOpen,
    this.under,
    this.ringed = false,
  });

  /// The thread's item it stands for, by its id, whose found words it marks.
  final String item;

  /// What it is, as Review.
  final String kind;

  /// What tells it from another beside that, as `rocket-sled#212` (L752):
  /// always whole, on lines of its own where it's wider than one. Null for
  /// none.
  final String? named;

  /// What stands after those, cut at its end, whose first [headSkips] characters are the app's
  /// own, none of its name.
  final String head;
  final int headSkips;

  final DateTime at;
  final DateTime now;

  final GlyphData glyph;
  final List<InlineSpan> title;

  /// Whether [title] is words, as a PR's or an issue's is, in the app's own
  /// type; else it's names, as a file or a branch, in code's (L752, L754).
  final bool titleInWords;

  /// How what it's of stands, at its title's end, as a pull request's state,
  /// and what it says of it under the title; null for one that says neither.
  final Widget? stands;
  final Widget? says;

  /// Its foot, which a new key turns into another ([CardFoot]); null for one
  /// closed up to its title.
  final Widget? foot;

  /// What opens what it's of, as its foot's button does, for one closed up.
  final VoidCallback? onOpen;
  final Widget? under;

  /// Whether it's ringed ([CardRing]).
  final bool ringed;

  /// The room over and under its title's line, on its own and where [stands]
  /// makes the line taller than its words by [_taller] each way; what it [says]
  /// comes closer under it, by [_closer], and with nothing under it the card
  /// ends [_ends] further.
  static const _over = 10.0;
  static const _below = 8.0;
  static const _taller = 1.0;
  static const _closer = 3.0;
  static const _ends = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final foot = this.foot;
    final stands = this.stands;
    final taller = stands == null ? 0.0 : _taller;
    final opens = foot == null ? onOpen : null;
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
          child: Semantics(
            button: opens == null ? null : true,
            onTap: opens,
            child: MouseRegion(
              cursor: opens == null
                  ? MouseCursor.defer
                  : SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: opens,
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
                              child: FoundWords(
                                item: item,
                                skips: headSkips,
                                child: _HeadWords(
                                  named: named,
                                  head: head,
                                  style: meta,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              stampLabel(at, now, Hours.of(context)),
                              style: meta,
                            ),
                          ],
                        ),
                      ),
                      AnimatedPadding(
                        duration: Motion.of(context).medium,
                        curve: Motion.curve,
                        padding: EdgeInsets.fromLTRB(
                          12,
                          _over - taller,
                          12,
                          _below -
                              taller -
                              (says == null ? 0 : _closer) +
                              (foot == null ? _ends : 0),
                        ),
                        child: Row(
                          children: [
                            Glyph(glyph, size: 14, color: palette.ink3),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FoundWords(
                                item: item,
                                child: Text.rich(
                                  TextSpan(children: title),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: titleInWords
                                        ? null
                                        : Fonts.mono,
                                    fontSize: FontSizes.s,
                                    height: 1.35,
                                    color: palette.ink,
                                  ),
                                ),
                              ),
                            ),
                            Fold(
                              axis: Axis.horizontal,
                              cutsOpen: false,
                              child: stands == null
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: stands,
                                    ),
                            ),
                          ],
                        ),
                      ),
                      Fold(
                        cutsOpen: false,
                        child: switch (says) {
                          // Under the title's words, past its glyph.
                          final says? => Padding(
                            padding: const EdgeInsets.fromLTRB(34, 0, 12, 7),
                            child: says,
                          ),
                          null => null,
                        },
                      ),
                      Fold(
                        cutsOpen: false,
                        child: foot == null
                            ? null
                            : CardFoot(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  4,
                                  12,
                                  10,
                                ),
                                child: foot,
                              ),
                      ),
                      ?under,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card's [named], whole, then its [head], cut at its end: on one line, or,
/// where [named] alone is wider than it, on as many as [named] takes.
class _HeadWords extends StatelessWidget {
  const _HeadWords({
    required this.named,
    required this.head,
    required this.style,
  });

  final String? named;
  final String head;
  final TextStyle style;

  /// How far apart its lines stand, where it has several.
  static const _between = 1.35;

  @override
  Widget build(BuildContext context) {
    final named = this.named;
    if (named == null) return _line(TextSpan(text: head), style, 1);
    final name = TextSpan(
      text: named,
      style: TextStyle(
        color: Palette.of(context).ink2,
        fontWeight: FontWeight.w500,
      ),
    );
    final words = TextSpan(
      children: [
        name,
        if (head.isNotEmpty) TextSpan(text: ' · $head'),
      ],
    );
    return WidthBuilder(
      builder: (context, room) {
        if (spanWidthOf(context, name, style: style) <= room) {
          return _line(words, style, 1);
        }
        final painter = TextPainter(
          text: TextSpan(
            style: DefaultTextStyle.of(context).style.merge(style),
            children: [name],
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: room);
        final lines = painter.computeLineMetrics().length;
        painter.dispose();
        return _line(words, style.copyWith(height: _between), lines);
      },
    );
  }

  static Widget _line(TextSpan words, TextStyle style, int lines) => WholeLine(
    child: Text.rich(
      words,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  );
}
