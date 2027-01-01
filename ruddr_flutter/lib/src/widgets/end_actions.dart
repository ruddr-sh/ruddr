import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import 'shown_fade.dart';

/// What a row's hover holds, [actions], over the end of [child], the cell of
/// the row that has the most room, its title's: in the middle of its height,
/// on the hover's own ground, so that what they cover doesn't show through
/// (github.md, *Pull requests, Collaborators*; L712). They cover the end of a
/// long title and of its line alone, never a column with a name, and nothing
/// moves as they come and go. Where something in the cell takes the pointer
/// under the title, as a pull request's badges do, [child] is the title's line
/// alone, and they stand [past] it. While [shown] says so, they fade in;
/// hidden, they're built as nothing.
class EndActions extends StatelessWidget {
  const EndActions({
    super.key,
    required this.shown,
    required this.actions,
    this.spacing = 4,
    this.past = 0,
    this.ground,
    required this.child,
  });

  final bool shown;
  final List<Widget> actions;
  final double spacing;

  /// How far they stand past [child]'s height, over it and under it, where
  /// it's a line less tall than they are.
  final double past;

  /// What the row stands on, under its hover: the page unless given.
  final Color? ground;
  final Widget child;

  /// The room their ground keeps before them (the GitHub page's `.acts`).
  static const room = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          top: -past,
          bottom: -past,
          child: Align(
            alignment: Alignment.centerRight,
            child: ShownFade(
              shown: shown,
              rest: const SizedBox.shrink(),
              child: Container(
                height: double.infinity,
                padding: const EdgeInsets.only(left: room),
                color: Color.alphaBlend(palette.hover, ground ?? palette.page),
                // Cut at the cell's start while the list narrows under a
                // review taking the window, never pressed into less room
                // than they take.
                child: UnconstrainedBox(
                  alignment: Alignment.centerRight,
                  constrainedAxis: Axis.vertical,
                  clipBehavior: Clip.hardEdge,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: spacing,
                    children: actions,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
