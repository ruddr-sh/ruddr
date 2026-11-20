import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SingleActivator;

// The platform's primary key (A123): Ctrl, or ⌘ on macOS, which every key
// of the app's that takes Ctrl on Windows takes there ([Keys] in
// window_keys.dart), and which every label names ([keyName]).

/// Whether this platform's primary key is ⌘, as on macOS (and an iPad's
/// keyboard), rather than Ctrl (A123): every key of the app's that takes
/// Ctrl on Windows takes ⌘ there, and every label names ⌘ ([keyName]).
bool get primaryIsCommand => switch (defaultTargetPlatform) {
  TargetPlatform.macOS || TargetPlatform.iOS => true,
  _ => false,
};

/// [trigger] with the platform's primary key held ([primaryIsCommand]),
/// and Shift when [shift].
SingleActivator primaryKey(LogicalKeyboardKey trigger, {bool shift = false}) =>
    SingleActivator(
      trigger,
      control: !primaryIsCommand,
      meta: primaryIsCommand,
      shift: shift,
    );

/// Whether the platform's primary key is held on [keyboard], as a click
/// with it or a hold of it reads: ⌘ on macOS, else Ctrl.
bool primaryHeld([HardwareKeyboard? keyboard]) {
  final keys = keyboard ?? HardwareKeyboard.instance;
  return primaryIsCommand ? keys.isMetaPressed : keys.isControlPressed;
}

/// Whether [key] is the platform's primary key itself, either side.
bool isPrimary(LogicalKeyboardKey key) => primaryIsCommand
    ? key == LogicalKeyboardKey.metaLeft ||
          key == LogicalKeyboardKey.metaRight ||
          key == LogicalKeyboardKey.meta
    : key == LogicalKeyboardKey.controlLeft ||
          key == LogicalKeyboardKey.controlRight ||
          key == LogicalKeyboardKey.control;

/// Whether [key]'s modifiers, and those alone, are held on [keyboard],
/// whatever the event, for a field that reads its own keys.
bool heldAsIn(SingleActivator key, [HardwareKeyboard? keyboard]) {
  final keys = keyboard ?? HardwareKeyboard.instance;
  return keys.isControlPressed == key.control &&
      keys.isMetaPressed == key.meta &&
      keys.isShiftPressed == key.shift &&
      keys.isAltPressed == key.alt;
}

/// How the app writes a click with the platform's primary key held, where
/// it acts: Ctrl+click, or ⌘-click where ⌘ is the primary key, as macOS
/// writes it ([primaryIsCommand]).
String primaryClickName() => primaryIsCommand ? '⌘-click' : 'Ctrl+click';
