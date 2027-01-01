import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/text_size.dart';
import 'shown_fade.dart';

/// The dot that marks a reply you haven't read (design page 9's `.new`):
/// small and round, in the accent, read out as what it marks.
class UnreadDot extends StatelessWidget {
  const UnreadDot({super.key});

  /// How wide it is.
  static const size = 6.0;

  /// How far what it marks stands after it.
  static const gap = 6.0;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: "A reply you haven't read",
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Palette.of(context).accent,
      ),
    ),
  );
}

/// [child], words in the type [DefaultTextStyle] gives, led by an
/// [UnreadDot] level with their first line, however large the phone's text,
/// while [unread] (design page 9's
/// `.rep p .new`), which fades out once they no longer are. It stands before
/// them, in room that what holds them keeps free beside them, at least the
/// dot's and its gap's, as [AgentNote] does under its face: they are as wide
/// with it as without it, so that no line of theirs changes as it comes or
/// goes (A798).
class UnreadLead extends StatefulWidget {
  const UnreadLead({super.key, required this.unread, required this.child});

  final bool unread;
  final Widget child;

  @override
  State<UnreadLead> createState() => _UnreadLeadState();
}

class _UnreadLeadState extends State<UnreadLead> {
  /// Whether a dot led them yet: they keep its place in the tree from then
  /// on, for it to fade out in.
  var _led = false;

  @override
  Widget build(BuildContext context) {
    _led |= widget.unread;
    if (!_led) return widget.child;
    final style = DefaultTextStyle.of(context).style;
    final line = TextSize.line(
      context,
      style.fontSize ?? 14,
      height: style.height ?? 1.2,
    );
    return Stack(
      clipBehavior: Clip.none,
      // As wide and as tall as they are alone.
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: -(UnreadDot.size + UnreadDot.gap),
          top: math.max(0, (line - UnreadDot.size) / 2),
          child: ShownFade(
            shown: widget.unread,
            rest: const SizedBox.shrink(),
            child: const UnreadDot(),
          ),
        ),
      ],
    );
  }
}
