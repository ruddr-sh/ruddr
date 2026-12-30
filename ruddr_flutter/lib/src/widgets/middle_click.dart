import 'package:flutter/widgets.dart';

/// [child], a link's words or a door, which a click of the mouse's middle
/// button presses too, [onPressed], as it opens a link in a browser: only the
/// tap that [child] takes itself is told to the keys and to screen readers.
class MiddleClick extends StatelessWidget {
  const MiddleClick({super.key, required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onTertiaryTapUp: switch (onPressed) {
      final onPressed? => (_) => onPressed(),
      null => null,
    },
    child: child,
  );
}
