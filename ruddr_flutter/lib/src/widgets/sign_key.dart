import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'key_layout.dart';

// The shortcuts of a sign, which keyboards keep in different places (L636).
// Flutter names a sign's key by what it types with Shift on a Mac and on
// Linux, as ~ for ` with Shift, and by the number Windows gives it there,
// which is a US key's: ' on a Brazilian keyboard is `. Where the keyboard's
// layout is read, its own key does it too, and names it ([KeyLayout]; L637).

/// A shortcut of a sign: its modifiers as a [SingleActivator]'s, and its key
/// any that [isIts] says is.
abstract class SignKey extends SingleActivator {
  const SignKey(super.trigger, {super.control, super.shift, super.meta});

  /// Whether Shift may be held or not, as where a layout types the sign with
  /// Shift.
  bool get eitherShift => false;

  /// Whether [event]'s key is the sign's, pressed with [shift] or not.
  bool isIts(KeyEvent event, {required bool shift});

  /// The key that does it on [layout], as its cap has it, and whether with
  /// Shift; a US keyboard's where [layout] has none.
  ({String cap, bool shift}) on(KeyLayout layout);

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      event is! KeyUpEvent &&
      state.isControlPressed == control &&
      state.isMetaPressed == meta &&
      state.isAltPressed == alt &&
      (eitherShift || state.isShiftPressed == shift) &&
      isIts(event, shift: state.isShiftPressed);
}

/// A shortcut of `, a terminal's: the key that types ` or ~, or the key left
/// of 1, which every keyboard has, whatever it types.
class BackquoteKey extends SignKey {
  const BackquoteKey({super.control, super.shift})
    : super(LogicalKeyboardKey.backquote);

  @override
  ({String cap, bool shift}) on(KeyLayout layout) => (
    cap: layout.typing('`') != null
        ? '`'
        : layout.capOf(layout.leftOfOne) ?? '`',
    shift: shift,
  );

  @override
  bool isIts(KeyEvent event, {required bool shift}) =>
      event.logicalKey == LogicalKeyboardKey.backquote ||
      event.logicalKey == LogicalKeyboardKey.tilde ||
      event.physicalKey == PhysicalKeyboardKey.backquote ||
      event.physicalKey == KeyLayout.now.value.typing('`') ||
      // The key left of 1 on a Mac's keyboard outside the US.
      defaultTargetPlatform == TargetPlatform.macOS &&
          event.physicalKey == PhysicalKeyboardKey.intlBackslash;
}

/// A shortcut of /, with Shift or without: the key that types / or ?, by
/// what it types or by Flutter's name for it.
class SlashKey extends SignKey {
  const SlashKey({super.control, super.meta}) : super(LogicalKeyboardKey.slash);

  /// Flutter's name for a Brazilian keyboard's / on Windows, whose number
  /// there, VK_ABNT_C1, it has no name for.
  static const _brazilian = LogicalKeyboardKey(0xe1);

  @override
  bool get eitherShift => true;

  @override
  ({String cap, bool shift}) on(KeyLayout layout) {
    if (layout.typing('/') == null) {
      if (layout.capOf(layout.typingShifted('/')) case final cap?) {
        return (cap: cap, shift: true);
      }
    }
    return (cap: '/', shift: false);
  }

  @override
  bool isIts(KeyEvent event, {required bool shift}) =>
      event.physicalKey == KeyLayout.now.value.typing('/') ||
      shift && event.physicalKey == KeyLayout.now.value.typingShifted('/') ||
      event.logicalKey == LogicalKeyboardKey.slash ||
      event.logicalKey == LogicalKeyboardKey.question ||
      event.character == '/' ||
      event.character == '?' ||
      event.physicalKey == PhysicalKeyboardKey.intlRo &&
          (event.logicalKey == _brazilian ||
              event.logicalKey == LogicalKeyboardKey.intlRo);
}

/// A key that types [character], as ? in a review, with AltGr too: Windows
/// tells of AltGr as Ctrl and Alt, both held, and gives a key pressed with
/// them a character only where AltGr types one.
class TypedKey extends CharacterActivator {
  const TypedKey(super.character);

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      super.accepts(event, state) ||
      defaultTargetPlatform == TargetPlatform.windows &&
          event is! KeyUpEvent &&
          event.character == character &&
          state.isControlPressed &&
          state.isAltPressed &&
          !state.isMetaPressed;
}
