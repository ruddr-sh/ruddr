import 'package:command_server/src/agents/screen_keys.dart';
import 'package:test/test.dart';

void main() {
  test(
    "Given Enter, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "enter";

      final press = pressOf(key);

      expect(press, (hc: "enter", shown: "Enter"));
    },
  );

  test(
    "Given Escape, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "esc";

      final press = pressOf(key);

      expect(press, (hc: "esc", shown: "Esc"));
    },
  );

  test(
    "Given Tab, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "tab";

      final press = pressOf(key);

      expect(press, (hc: "tab", shown: "Tab"));
    },
  );

  test(
    "Given Backspace, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "backspace";

      final press = pressOf(key);

      expect(press, (hc: "backspace", shown: "Backspace"));
    },
  );

  test(
    "Given the up arrow, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "up";

      final press = pressOf(key);

      expect(press, (hc: "up", shown: "Up"));
    },
  );

  test(
    "Given the down arrow, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "down";

      final press = pressOf(key);

      expect(press, (hc: "down", shown: "Down"));
    },
  );

  test(
    "Given the left arrow, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "left";

      final press = pressOf(key);

      expect(press, (hc: "left", shown: "Left"));
    },
  );

  test(
    "Given the right arrow, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "right";

      final press = pressOf(key);

      expect(press, (hc: "right", shown: "Right"));
    },
  );

  test(
    "Given Ctrl+C, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "ctrl+c";

      final press = pressOf(key);

      expect(press, (hc: "ctrl+c", shown: "Ctrl+C"));
    },
  );

  test(
    "Given a lowercase letter, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "a";

      final press = pressOf(key);

      expect(press, (hc: "a", shown: "\"a\""));
    },
  );

  test(
    "Given a capital letter, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "Z";

      final press = pressOf(key);

      expect(press, (hc: "shift+z", shown: "\"Z\""));
    },
  );

  test(
    "Given a digit, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "7";

      final press = pressOf(key);

      expect(press, (hc: "7", shown: "\"7\""));
    },
  );

  test(
    "Given a space, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = " ";

      final press = pressOf(key);

      expect(press, (hc: "space", shown: "Space"));
    },
  );

  test(
    "Given a hyphen, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "-";

      final press = pressOf(key);

      expect(press, (hc: "-", shown: "\"-\""));
    },
  );

  test(
    "Given a slash, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "/";

      final press = pressOf(key);

      expect(press, (hc: "/", shown: "\"/\""));
    },
  );

  test(
    "Given an apostrophe, "
    'when its screen key is mapped, '
    'then hc receives its key and the information line names the press.',
    () {
      const key = "'";

      final press = pressOf(key);

      expect(press, (hc: "'", shown: "\"'\""));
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
