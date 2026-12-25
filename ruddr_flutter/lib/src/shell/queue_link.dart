import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/palette.dart';
import '../widgets/first_click.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';

/// A link on the line under a message you sent, as Interrupt and send and
/// Cancel are (the chat page's `.qlink`): plain words in ink-2, with a
/// little room at their sides, that come to ink under the pointer.
class QueueLink extends HookWidget {
  const QueueLink({
    super.key,
    required this.label,
    required this.style,
    this.firstClickOnly = false,
    this.onTap,
  });

  /// What it says.
  final String label;

  /// The line's words, whose colour it takes over.
  final TextStyle style;

  /// Whether it takes a click only as its first ([FirstClickOnly]).
  final bool firstClickOnly;

  final VoidCallback? onTap;

  /// The room it takes beside its words, at both sides together.
  static const room = 2 * _side;

  /// The room at each side of its words, which takes its taps too.
  static const _side = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final link = MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: Unselected(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _side),
            // A hover's colour takes 160 ms (motion.md).
            child: StateFade(
              on: hovered.value && onTap != null,
              builder: (context, t, _) => Text(
                label,
                style: style.copyWith(
                  color: Color.lerp(palette.ink2, palette.ink, t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return TouchTarget(
      child: firstClickOnly ? FirstClickOnly(child: link) : link,
    );
  }
}
