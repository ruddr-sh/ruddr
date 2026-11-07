import 'package:flutter/widgets.dart';

/// The phone's app bar (app.css's `.appbar`): its title, then its actions at
/// its end, 8 px apart, in a bar 56 px tall with 16 px before the title and
/// 8 after the last action.
class PhoneAppBar extends StatelessWidget {
  const PhoneAppBar({super.key, required this.title, this.actions = const []});

  /// The type size of a title that is a heading, such as Home's Chats
  /// (`.appbar h4`).
  static const headingSize = 20.0;

  final Widget title;

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
      child: Row(
        children: [
          Expanded(child: title),
          for (final action in actions) ...[const SizedBox(width: 8), action],
        ],
      ),
    );
  }
}
