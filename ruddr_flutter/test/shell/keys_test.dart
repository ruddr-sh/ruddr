import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  test('Given Esc, '
      'when the screen view asks what to press, '
      'then it presses esc.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.escape, LogicalKeyboardKey.escape),
      shifted: false,
      ctrl: false,
      alt: false,
    );

    expect(key, 'esc');
  });

  test('Given Tab with Shift held, '
      'when the screen view asks what to press, '
      'then it presses shift+tab.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.tab, LogicalKeyboardKey.tab),
      shifted: true,
      ctrl: false,
      alt: false,
    );

    expect(key, 'shift+tab');
  });

  test('Given the keypad\'s Enter, '
      'when the screen view asks what to press, '
      'then it presses enter.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.numpadEnter, LogicalKeyboardKey.numpadEnter),
      shifted: false,
      ctrl: false,
      alt: false,
    );

    expect(key, 'enter');
  });

  test('Given C with Ctrl held, '
      'when the screen view asks what to press, '
      'then it presses ctrl+c.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyC, LogicalKeyboardKey.keyC, character: 'c'),
      shifted: false,
      ctrl: true,
      alt: false,
    );

    expect(key, 'ctrl+c');
  });

  test('Given V with Ctrl held, '
      'when the screen view asks what to press, '
      'then it presses nothing.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyV, LogicalKeyboardKey.keyV, character: 'v'),
      shifted: false,
      ctrl: true,
      alt: false,
    );

    expect(key, isNull);
  });

  test('Given a key that types y, '
      'when the screen view asks what to press, '
      'then it presses y.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyY, LogicalKeyboardKey.keyY, character: 'y'),
      shifted: false,
      ctrl: false,
      alt: false,
    );

    expect(key, 'y');
  });

  test('Given a key that types !, '
      'when the screen view asks what to press, '
      'then it presses nothing, as hc can\'t.', () {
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

    expect(key, isNull);
  });

  test('Given the keys hc names, '
      'when asked whether they can be pressed, '
      'then each can.', () {
    final keys = [
      'enter',
      'esc',
      'tab',
      'shift+tab',
      'backspace',
      'up',
      'down',
      'left',
      'right',
      'ctrl+c',
    ];

    final pressable = keys.where(canPress);

    expect(pressable, keys);
  });

  test('Given a letter, a digit, a space and the punctuation hc types, '
      'when asked whether they can be pressed, '
      'then each can.', () {
    final keys = ['a', 'Z', '7', ' ', "-.,/';=[]`\\"];

    final pressable = [
      for (final key in keys)
        for (final character in key.split('')) canPress(character),
    ];

    expect(pressable, everyElement(isTrue));
  });

  test('Given !, é, two letters and ctrl+x, '
      'when asked whether they can be pressed, '
      'then none can.', () {
    final pressable = ['!', 'é', 'ab', 'ctrl+x'].map(canPress);

    expect(pressable, everyElement(isFalse));
  });

  test('Given Q with Ctrl and Alt held, typing / as AltGr+Q does on Windows, '
      'when the screen view asks what to press, '
      'then it presses /.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyQ, LogicalKeyboardKey.keyQ, character: '/'),
      shifted: false,
      ctrl: true,
      alt: true,
    );

    expect(key, '/');
  });

  test('Given W with Ctrl and Alt held, typing ? as AltGr+W does on Windows, '
      'when the screen view asks what to press, '
      'then it presses nothing, as hc can\'t.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyW, LogicalKeyboardKey.keyW, character: '?'),
      shifted: false,
      ctrl: true,
      alt: true,
    );

    expect(key, isNull);
  });

  test('Given C with Ctrl and Alt held, typing no character, '
      'when the screen view asks what to press, '
      'then it presses nothing, not ctrl+c.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyC, LogicalKeyboardKey.keyC),
      shifted: false,
      ctrl: true,
      alt: true,
    );

    expect(key, isNull);
  });

  test('Given D with Alt alone held, typing d, '
      'when the screen view asks what to press, '
      'then it presses nothing, Alt being no key of the terminal\'s.', () {
    final key = keyOf(
      down(PhysicalKeyboardKey.keyD, LogicalKeyboardKey.keyD, character: 'd'),
      shifted: false,
      ctrl: false,
      alt: true,
    );

    expect(key, isNull);
  });
}
