import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What a key of the keyboard types: [alone], and with Shift ([shifted]);
/// empty for nothing. A key that waits for the letter after it, as ^ on a
/// German keyboard, types its accent.
typedef KeySigns = ({String alone, String shifted});

/// The layout of the keyboard you type on: the signs of each of its keys, by
/// which a shortcut of a sign finds its key and names it (L637). Flutter
/// tells an app of no layout; [KeyLayoutWatch] reads it from the system.
@immutable
class KeyLayout {
  const KeyLayout(
    this._signs, {
    this.leftOfOne = PhysicalKeyboardKey.backquote,
  });

  /// No layout read, as on the phone: each shortcut is named by a US
  /// keyboard's key.
  static const unread = KeyLayout({});

  /// The layout you type with now, which changes as you turn to another.
  static final now = ValueNotifier(unread);

  final Map<PhysicalKeyboardKey, KeySigns> _signs;

  /// The key left of 1, which a Mac's keyboard outside the US numbers as
  /// another.
  final PhysicalKeyboardKey leftOfOne;

  /// The key that types [sign] with nothing held; null for none.
  PhysicalKeyboardKey? typing(String sign) =>
      _keyWhere((signs) => signs.alone == sign);

  /// The key that types [sign] with Shift; null for none.
  PhysicalKeyboardKey? typingShifted(String sign) =>
      _keyWhere((signs) => signs.shifted == sign);

  /// What [key] types with nothing held, a letter as its cap has it; null
  /// for nothing.
  String? capOf(PhysicalKeyboardKey? key) => switch (_signs[key]?.alone) {
    null || '' => null,
    // ß has no capital of one letter.
    final sign when sign.toUpperCase().length > sign.length => sign,
    final sign => sign.toUpperCase(),
  };

  /// Whether [key] types [sign], alone or with Shift, whatever the case.
  bool types(PhysicalKeyboardKey key, String sign) {
    final signs = _signs[key];
    final low = sign.toLowerCase();
    return signs != null &&
        (signs.alone.toLowerCase() == low ||
            signs.shifted.toLowerCase() == low);
  }

  PhysicalKeyboardKey? _keyWhere(bool Function(KeySigns) types) {
    for (final MapEntry(:key, value: signs) in _signs.entries) {
      if (types(signs)) return key;
    }
    return null;
  }
}
