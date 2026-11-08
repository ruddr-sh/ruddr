import 'package:flutter/widgets.dart';

import '../widgets/buttons.dart';
import '../widgets/glyph.dart';

/// The phone's app bar (app.css's `.appbar`): ← when it goes back, its title,
/// then its actions at its end, 8 px apart, in a bar 56 px tall with 16 px
/// before the title, or 8 before ←, and 8 after the last action.
class PhoneAppBar extends StatelessWidget {
  const PhoneAppBar({
    super.key,
    this.onBack,
    required this.title,
    this.actions = const [],
  });

  /// The type size of a title that is a heading, such as Home's Chats
  /// (`.appbar h4`).
  static const headingSize = 20.0;

  /// How tall the bar is.
  static const height = 56.0;

  /// What ← does, when the bar has it (`.appbar .back`).
  final VoidCallback? onBack;

  final Widget title;

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final onBack = this.onBack;
    return Container(
      height: height,
      padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 8, 0, 8, 0),
      child: Row(
        children: [
          if (onBack != null) ...[
            IconButtonGhost(
              glyph: Glyphs.back,
              label: 'Back',
              small: false,
              onPressed: onBack,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(child: title),
          for (final action in actions) ...[const SizedBox(width: 8), action],
        ],
      ),
    );
  }
}
