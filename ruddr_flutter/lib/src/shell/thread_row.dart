import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import 'list_groups.dart' show ListButton;
import 'message_text.dart' show MessageLine, messageLineSpans;

// A thread, a question or GitHub's thread as each place that lists them
// draws it (A500): two lines, its words and what it's on, where it stands at
// their end. A margin's folded card holds the lines, the phone's sheet and a
// review's Threads the row.

/// A thread's or a question's two lines, its words first: the first line of
/// [text], as its bubble reads it (A69), after [lead], with [leading] before
/// them and [end], where it stands, at their end; under them what it's [on],
/// none for a card level with it. Its words are muted once it's [faded],
/// resolved or gone.
class ThreadLines extends StatelessWidget {
  const ThreadLines({
    super.key,
    required this.text,
    this.lead = '',
    this.leading,
    this.end,
    this.on,
    this.faded = false,
    this.weight,
    this.gap = 2,
  });

  final String text;
  final String lead;
  final Widget? leading;
  final Widget? end;
  final String? on;
  final bool faded;
  final FontWeight? weight;

  /// The room between its lines.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DefaultTextStyle.merge(
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [
          Row(
            spacing: 10,
            children: [
              ?leading,
              Expanded(
                child: MessageLine(
                  text,
                  lead: lead,
                  first: true,
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    height: 1.45,
                    fontWeight: weight,
                    color: faded ? palette.ink3 : palette.ink,
                  ),
                ),
              ),
              ?end,
            ],
          ),
          if (on case final on?)
            Text(
              on,
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
        ],
      ),
    );
  }
}

/// What a list's rows say first (A500): a page's and a file's sheet their
/// words, then what each is on (design page 9's `.dl-r`); a review's
/// Threads its place in the code, then its words and its latest reply's
/// (page 4's round 4, `.thr`).
enum ThreadOrder { wordsFirst, placeFirst }

/// A row of a list of threads, a page's, a file's or a review's, for a
/// thread, a question or GitHub's thread alike: its icon, two lines in its
/// list's [order], and where it stands, [end], at the end of them; the
/// raised hover's ground [selected], the hover's while the pointer is on
/// it.
class ThreadRow extends HookWidget {
  const ThreadRow({
    super.key,
    required this.order,
    required this.glyph,
    required this.text,
    required this.on,
    required this.onTap,
    this.lead = '',
    this.latest,
    this.onGitHub = false,
    this.place,
    this.since,
    this.end,
    this.accent = false,
    this.faded = false,
    this.selected = false,
  });

  final ThreadOrder order;
  final GlyphData glyph;

  /// Its words, the first line of which shows, after [lead], and its
  /// latest reply's, which a review's row shows after them.
  final String text;
  final String lead;
  final String? latest;

  /// Whether [text] was said on GitHub, whose tags it never shows (L772), as a
  /// review's row has it.
  final bool onGitHub;

  /// What it's on, in words, and as a review's row draws it, with its
  /// file's mark.
  final String on;
  final Widget? place;

  /// What a review's row says before its words of one whose lines changed,
  /// as a page's says it after what it's on.
  final String? since;

  /// Where it stands: none for nothing to say.
  final Widget? end;

  /// Whether its icon is in the accent, as an open question's.
  final bool accent;

  /// Whether it's done with, resolved or gone: its words muted.
  final bool faded;

  final bool selected;
  final VoidCallback onTap;

  /// Its words' size in a review's list on the phone (`_phoneRow`).
  static const _phoneWords = 14.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final placeFirst = order == ThreadOrder.placeFirst;
    final icon = Glyph(
      glyph,
      size: placeFirst ? 14 : 13,
      color: accent ? palette.accent : palette.ink3,
    );
    return ListButton(
      hovered: hovered,
      // A page's and a file's by all it says: its words, where it stands and
      // what it's on.
      label: placeFirst ? on : null,
      selected: placeFirst ? selected : null,
      onTap: onTap,
      child: StateFade(
        on: hovered.value || selected,
        builder: (context, t, row) => Container(
          constraints: placeFirst
              ? BoxConstraints(minHeight: phone ? 52 : 44)
              : null,
          padding: EdgeInsets.symmetric(
            horizontal: 8,
            vertical: placeFirst ? 6 : 7,
          ),
          decoration: ControlDecoration(
            color: selected
                ? palette.hoverRaised
                : palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: row,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: placeFirst ? 9 : 10,
          children: [
            // Level with its first line.
            if (placeFirst)
              Padding(padding: const EdgeInsets.only(top: 4), child: icon)
            else
              SizedBox(width: 16, height: 18, child: Center(child: icon)),
            Expanded(
              child: switch (order) {
                ThreadOrder.wordsFirst => ThreadLines(
                  text: text,
                  lead: lead,
                  end: end,
                  on: on,
                  faded: faded,
                  gap: 1,
                ),
                ThreadOrder.placeFirst => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: phone ? _phoneWords : FontSizes.s,
                        height: 1.35,
                        color: selected ? palette.ink : palette.ink2,
                      ),
                      child: place!,
                    ),
                    // Each message's words as its bubble reads them, never
                    // their marks ([MessageLine]).
                    Text.rich(
                      TextSpan(
                        children: [
                          if (since case final since?)
                            TextSpan(
                              text: '$since · ',
                              style: TextStyle(color: palette.ink3),
                            ),
                          for (final (at, words) in [
                            text,
                            ?latest,
                          ].indexed) ...[
                            if (at > 0) const TextSpan(text: ' '),
                            ...messageLineSpans(
                              words,
                              palette: palette,
                              fontSize: FontSizes.xs,
                              // The first alone: the latest is yours or your
                              // agent's.
                              onGitHub: onGitHub && at == 0,
                            ),
                          ],
                        ],
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        color: faded ? palette.ink4 : palette.ink2,
                      ),
                    ),
                  ],
                ),
              },
            ),
            if (placeFirst) ?end,
          ],
        ),
      ),
    );
  }
}
