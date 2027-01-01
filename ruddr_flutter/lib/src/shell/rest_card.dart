import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'time.dart';

// The card that lists what waits as you rest on what counts it: a chat's row
// (needs-you/p2 E, the page's `.qpop`; L77), and Send notes (A710); and what a
// chat is on, as you rest on its Code door (A801).

/// What waits, in rows, beside or under what counts it as you rest on that
/// (the page's `.qpop`): its [title], if any, and its [counts], then its rows,
/// [child], which scroll under them past the window's height, or past [most],
/// with no scrollbar; then its [foot], if any, which stays. It's [across] wide.
class RestCard extends StatelessWidget {
  const RestCard({
    super.key,
    this.title,
    this.counts = '',
    this.across = width,
    this.most = double.infinity,
    required this.child,
    this.foot,
  });

  final String? title;
  final String counts;
  final double across;

  /// The tallest its rows stand.
  final double most;
  final Widget child;
  final Widget? foot;

  /// How wide it is, unless it says otherwise.
  static const width = 360.0;

  /// How far in from its sides its rows stand, their corners its own less
  /// that (look.md, *Corners*).
  static const side = 8.0;

  /// How thick its line is, which its rows' room holds, as a menu's does.
  static const _line = 1.0;

  /// The room between two rows.
  static const gap = 2.0;

  /// How far in from its rows' sides its own words stand.
  static const _in = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final title = this.title;
    return Container(
      width: across,
      padding: EdgeInsets.fromLTRB(
        side - _line,
        (title == null ? side : 10) - _line,
        side - _line,
        8 - _line,
      ),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line, width: _line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(_in, 0, _in, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  spacing: 8,
                  children: [
                    // A long title gives way, the counts kept whole.
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (counts.isNotEmpty)
                      Text(
                        counts,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: palette.ink3,
                        ),
                      ),
                  ],
                ),
              ),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: most),
                child: GlideScrollView(bars: BarsAt.head, child: child),
              ),
            ),
            if (foot case final foot?)
              Padding(
                padding: const EdgeInsets.fromLTRB(_in, 8, _in, 2),
                child: DefaultTextStyle.merge(
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                  child: foot,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A row of a [RestCard] that opens what it stands for (the page's
/// `.qrow`): on the hover's ground under the pointer, and [under] a page,
/// set in under its line, a line at its start.
class RestCardRow extends HookWidget {
  const RestCardRow({
    super.key,
    required this.onOpen,
    required this.child,
    this.under = false,
    this.padding = _padding,
  });

  final VoidCallback onOpen;
  final Widget child;
  final bool under;

  static const _padding = EdgeInsets.fromLTRB(10, 7, 8, 7);

  /// Its corners, its card's less how far in it stands (look.md,
  /// *Corners*), its left ones square [under] a page's line.
  static final _corner = Radius.circular(
    Radii.inside(Radii.float, RestCard.side),
  );
  final EdgeInsets padding;

  /// The room [rows] of two lines each ([RestCardLines]) take in [context],
  /// with what stands between them.
  static double roomOf(BuildContext context, int rows) {
    final line =
        MediaQuery.textScalerOf(context).scale(FontSizes.s) * Fonts.height;
    final row = _padding.vertical + 2 * line + RestCardLines.gap;
    return rows * row + (rows - 1) * RestCard.gap;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return Padding(
      padding: EdgeInsets.only(left: under ? 18 : 0),
      child: TouchTarget.heard(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: StateFade(
              on: hovered.value,
              builder: (context, t, row) => Container(
                padding: padding,
                decoration: BoxDecoration(
                  color: palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * t,
                  ),
                  borderRadius: under
                      ? BorderRadius.horizontal(right: _corner)
                      : BorderRadius.all(_corner),
                  border: under
                      ? PixelBorder.of(
                          context,
                          left: BorderSide(color: palette.line2, width: 2),
                        )
                      : null,
                ),
                child: row,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// A row's two lines in a [RestCard]: [what] it is and its age, [since], none
/// for none, then [under], muted.
class RestCardLines extends HookConsumerWidget {
  const RestCardLines({
    super.key,
    required this.what,
    this.since,
    required this.under,
  });

  final Widget what;
  final DateTime? since;
  final Widget under;

  /// The room between the two.
  static const gap = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final since = this.since;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : waitLabelChanges(since, now),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: what),
            if (since != null)
              Text(
                waitLabel(since, now),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  color: palette.ink3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        DefaultTextStyle.merge(
          style: TextStyle(color: palette.ink3),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: under,
        ),
      ],
    );
  }
}
