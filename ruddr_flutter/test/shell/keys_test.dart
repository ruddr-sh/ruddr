import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm2/xterm.dart' show TerminalKey;

/// A key going down, which types [character] when it has one.
KeyDownEvent down(
  PhysicalKeyboardKey physical,
  LogicalKeyboardKey logical, {
  String? character,
}) => KeyDownEvent(
  physicalKey: physical,
  logicalKey: logical,
  character: character,
  timeStamp: Duration.zero,
);

/// [key] pressed, typing [text] when given, with Ctrl, Alt and Shift as
/// held, as xterm's encoders take it.
({TerminalKey key, bool ctrl, bool alt, bool shift, String? text}) pressed(
  TerminalKey key, {
  bool ctrl = false,
  bool alt = false,
  bool shift = false,
  String? text,
}) => (key: key, ctrl: ctrl, alt: alt, shift: shift, text: text);

void main() {
  test('Given Esc, '
      'when the screen view asks what to press, '
      'then it presses Esc.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.escape, LogicalKeyboardKey.escape),
      shifted: false,
      ctrl: false,
      alt: false,
    );

    expect(key, pressed(TerminalKey.escape));
  });

  test('Given Tab with Shift held, '
      'when the screen view asks what to press, '
      'then it presses Tab with Shift.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.tab, LogicalKeyboardKey.tab),
      shifted: true,
      ctrl: false,
      alt: false,
    );

    expect(key, pressed(TerminalKey.tab, shift: true));
  });

  test('Given the keypad\'s Enter, '
      'when the screen view asks what to press, '
      'then it presses Enter.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.numpadEnter, LogicalKeyboardKey.numpadEnter),
      shifted: false,
      ctrl: false,
      alt: false,
    );

    expect(key, pressed(TerminalKey.enter));
  });

  test('Given C with Ctrl held, '
      'when the screen view asks what to press, '
      'then it presses C with Ctrl.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyC, LogicalKeyboardKey.keyC, character: 'c'),
      shifted: false,
      ctrl: true,
      alt: false,
    );

    expect(key, pressed(TerminalKey.keyC, ctrl: true, text: 'c'));
  });

  test(
    'Given V with Ctrl held, '
    'when the screen view asks what to press, '
    'then it presses V with Ctrl, as a terminal sends every Ctrl with a letter (A356).',
    () {
      final key = keyOf(
        down(PhysicalKeyboardKey.keyV, LogicalKeyboardKey.keyV, character: 'v'),
        shifted: false,
        ctrl: true,
        alt: false,
      );

      expect(key, pressed(TerminalKey.keyV, ctrl: true, text: 'v'));
    },
  );

  test('Given a key that types y, '
      'when the screen view asks what to press, '
      'then it presses Y, typing y.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyY, LogicalKeyboardKey.keyY, character: 'y'),
      shifted: false,
      ctrl: false,
      alt: false,
    );

    expect(key, pressed(TerminalKey.keyY, text: 'y'));
  });

  test('Given a key that types !, '
      'when the screen view asks what to press, '
      'then it presses 1 with Shift, typing !, which goes as its byte.', () {
    final key = keyOf(
      down(
        PhysicalKeyboardKey.digit1,
        LogicalKeyboardKey.exclamation,
        character: '!',
      ),
      shifted: true,
      ctrl: false,
      alt: false,
    );

    expect(key, pressed(TerminalKey.digit1, shift: true, text: '!'));
  });

  test('Given Q with Ctrl and Alt held, typing / as AltGr+Q does on Windows, '
      'when the screen view asks what to press, '
      'then it types / alone.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyQ, LogicalKeyboardKey.keyQ, character: '/'),
      shifted: false,
      ctrl: true,
      alt: true,
    );

    expect(key, pressed(TerminalKey.none, text: '/'));
  });

  test('Given W with Ctrl and Alt held, typing ? as AltGr+W does on Windows, '
      'when the screen view asks what to press, '
      'then it types ? alone, the character AltGr typed.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyW, LogicalKeyboardKey.keyW, character: '?'),
      shifted: false,
      ctrl: true,
      alt: true,
    );

    expect(key, pressed(TerminalKey.none, text: '?'));
  });

  test('Given C with Ctrl and Alt held, typing no character, '
      'when the screen view asks what to press, '
      'then it presses nothing, not C with Ctrl.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyC, LogicalKeyboardKey.keyC),
      shifted: false,
      ctrl: true,
      alt: true,
    );

    expect(key, isNull);
  });

  test(
    'Given D with Alt alone held, typing d, '
    'when the screen view asks what to press, '
    'then it presses D with Alt, typing d, which a terminal sends as Esc d (A356).',
    () {
      final key = keyOf(
        down(PhysicalKeyboardKey.keyD, LogicalKeyboardKey.keyD, character: 'd'),
        shifted: false,
        ctrl: false,
        alt: true,
      );

      expect(key, pressed(TerminalKey.keyD, alt: true, text: 'd'));
    },
  );
}
