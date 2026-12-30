import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'primary_key.dart';

/// [child], a field of one line beside a message box, as a note's title: Ctrl+
/// Enter in it, ⌘Enter on macOS, does [onPress], what it does in that box, but
/// not as it ends a word an input method is composing in [controller].
class PrimaryEnter extends StatelessWidget {
  const PrimaryEnter({
    super.key,
    required this.controller,
    required this.onPress,
    required this.child,
  });

  final TextEditingController controller;
  final VoidCallback onPress;
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (_, event) {
      final keys = HardwareKeyboard.instance;
      if (event is KeyUpEvent ||
          (event.logicalKey != LogicalKeyboardKey.enter &&
              event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
          !primaryHeld(keys) ||
          keys.isShiftPressed ||
          controller.value.composing.isValid) {
        return KeyEventResult.ignored;
      }
      onPress();
      return KeyEventResult.handled;
    },
    child: child,
  );
}
