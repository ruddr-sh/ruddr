import 'package:ruddr_server/src/agents/screen_keys.dart';
import 'package:test/test.dart';

void main() {
  test(
    "Given Enter, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "enter";

      final press = pressOf(key);

      expect(press, "enter");
    },
  );

  test(
    "Given Escape, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "esc";

      final press = pressOf(key);

      expect(press, "esc");
    },
  );

  test(
    "Given Tab, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "tab";

      final press = pressOf(key);

      expect(press, "tab");
    },
  );

  test(
    "Given Backspace, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "backspace";

      final press = pressOf(key);

      expect(press, "backspace");
    },
  );

  test(
    "Given the up arrow, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "up";

      final press = pressOf(key);

      expect(press, "up");
    },
  );

  test(
    "Given the down arrow, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "down";

      final press = pressOf(key);

      expect(press, "down");
    },
  );

  test(
    "Given the left arrow, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "left";

      final press = pressOf(key);

      expect(press, "left");
    },
  );

  test(
    "Given the right arrow, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "right";

      final press = pressOf(key);

      expect(press, "right");
    },
  );

  test(
    "Given Ctrl+C, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "ctrl+c";

      final press = pressOf(key);

      expect(press, "ctrl+c");
    },
  );

  test(
    "Given a lowercase letter, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "a";

      final press = pressOf(key);

      expect(press, "a");
    },
  );

  test(
    "Given a capital letter, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "Z";

      final press = pressOf(key);

      expect(press, "shift+z");
    },
  );

  test(
    "Given a digit, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "7";

      final press = pressOf(key);

      expect(press, "7");
    },
  );

  test(
    "Given a space, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = " ";

      final press = pressOf(key);

      expect(press, "space");
    },
  );

  test(
    "Given a hyphen, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "-";

      final press = pressOf(key);

      expect(press, "-");
    },
  );

  test(
    "Given a slash, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "/";

      final press = pressOf(key);

      expect(press, "/");
    },
  );

  test(
    "Given an apostrophe, "
    'when its screen key is mapped, '
    'then hc receives its name for the key.',
    () {
      const key = "'";

      final press = pressOf(key);

      expect(press, "'");
    },
  );

  test(
    "Given a question mark, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "?";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given an exclamation mark, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "!";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given a quotation mark, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "\"";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given a tilde, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "~";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given a plus sign, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "+";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given an accented letter, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "é";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given two characters, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "ab";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given an empty key, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );

  test(
    "Given F5, "
    'when its screen key is mapped, '
    'then the key is refused.',
    () {
      const key = "f5";

      final press = pressOf(key);

      expect(press, isNull);
    },
  );
}
