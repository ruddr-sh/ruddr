import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import 'fold.dart';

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
/// [UnreadDot] level with their first line while [unread] (design page 9's
/// `.rep p .new`), which folds away once they no longer are; as wide as it
/// is given.
class UnreadLead extends StatefulWidget {
  const UnreadLead({super.key, required this.unread, required this.child});

  final bool unread;
  final Widget child;

  @override
  State<UnreadLead> createState() => _UnreadLeadState();
}

class _UnreadLeadState extends State<UnreadLead> {
  /// Whether a dot led them yet: they keep its place in the tree from then
  /// on, for it to leave by.
  var _led = false;

  @override
  Widget build(BuildContext context) {
    _led |= widget.unread;
    if (!_led) return widget.child;
    final style = DefaultTextStyle.of(context).style;
    final line = (style.fontSize ?? 14) * (style.height ?? 1.2);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Fold(
          axis: Axis.horizontal,
          fades: true,
          child: !widget.unread
              ? null
              : Padding(
                  padding: EdgeInsets.only(
                    top: math.max(0, (line - UnreadDot.size) / 2),
                    right: UnreadDot.gap,
                  ),
                  child: const UnreadDot(),
                ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
