import 'package:flutter/services.dart';
import 'package:ruddr_flutter/src/shell/key_layout_reader.dart';
import 'package:ruddr_flutter/src/widgets/key_layout.dart';

// The keyboards people type on (L637): what each types on the keys that
// layouts put a shortcut's sign on, as Windows, macOS and Linux tell of it.

/// A keyboard whose [layout] the app reads, null for one the system doesn't
/// tell of; another once you turn to it.
class TypedOn implements KeyLayoutReader {
  TypedOn(this.layout);

  KeyLayout? layout;

  @override
  KeyLayout? read([KeyEvent? key]) => layout;
}

final usKeyboard = KeyLayout({
  PhysicalKeyboardKey.backquote: (alone: '`', shifted: '~'),
  PhysicalKeyboardKey.digit7: (alone: '7', shifted: '&'),
  PhysicalKeyboardKey.slash: (alone: '/', shifted: '?'),
});

final brazilianKeyboard = KeyLayout({
  PhysicalKeyboardKey.backquote: (alone: "'", shifted: '"'),
  PhysicalKeyboardKey.digit7: (alone: '7', shifted: '&'),
  PhysicalKeyboardKey.bracketLeft: (alone: '´', shifted: '`'),
  PhysicalKeyboardKey.slash: (alone: ';', shifted: ':'),
  PhysicalKeyboardKey.intlRo: (alone: '/', shifted: '?'),
});

final germanKeyboard = KeyLayout({
  PhysicalKeyboardKey.backquote: (alone: '^', shifted: '°'),
  PhysicalKeyboardKey.digit7: (alone: '7', shifted: '/'),
  PhysicalKeyboardKey.minus: (alone: 'ß', shifted: '?'),
  PhysicalKeyboardKey.equal: (alone: '´', shifted: '`'),
  PhysicalKeyboardKey.slash: (alone: '-', shifted: '_'),
});

final frenchKeyboard = KeyLayout({
  PhysicalKeyboardKey.backquote: (alone: '²', shifted: ''),
  PhysicalKeyboardKey.digit7: (alone: 'è', shifted: '7'),
  PhysicalKeyboardKey.keyM: (alone: ',', shifted: '?'),
  PhysicalKeyboardKey.period: (alone: ':', shifted: '/'),
  PhysicalKeyboardKey.slash: (alone: '!', shifted: '§'),
});

// A Mac's keyboard outside the US has its key left of 1 at another place, but
// for an ABNT2 one, which is a PC's.

final brazilianMac = KeyLayout({
  PhysicalKeyboardKey.backquote: (alone: "'", shifted: '"'),
  PhysicalKeyboardKey.intlBackslash: (alone: r'\', shifted: '|'),
  PhysicalKeyboardKey.digit7: (alone: '7', shifted: '&'),
  PhysicalKeyboardKey.bracketLeft: (alone: '´', shifted: '`'),
  PhysicalKeyboardKey.slash: (alone: ';', shifted: ':'),
  PhysicalKeyboardKey.intlRo: (alone: '/', shifted: '?'),
});

final germanMac = KeyLayout({
  PhysicalKeyboardKey.intlBackslash: (alone: '^', shifted: '°'),
  PhysicalKeyboardKey.backquote: (alone: '<', shifted: '>'),
  PhysicalKeyboardKey.digit7: (alone: '7', shifted: '/'),
  PhysicalKeyboardKey.minus: (alone: 'ß', shifted: '?'),
  PhysicalKeyboardKey.equal: (alone: '´', shifted: '`'),
}, leftOfOne: PhysicalKeyboardKey.intlBackslash);

final frenchMac = KeyLayout({
  PhysicalKeyboardKey.intlBackslash: (alone: '@', shifted: '#'),
  PhysicalKeyboardKey.backquote: (alone: '<', shifted: '>'),
  PhysicalKeyboardKey.backslash: (alone: '`', shifted: '£'),
  PhysicalKeyboardKey.keyM: (alone: ',', shifted: '?'),
  PhysicalKeyboardKey.period: (alone: ':', shifted: '/'),
}, leftOfOne: PhysicalKeyboardKey.intlBackslash);
