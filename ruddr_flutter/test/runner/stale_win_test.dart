import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The Windows runner's rule for a stale Windows key (stale_win.h; A261): a
// Win key the app's thread holds while the keyboard doesn't, as one whose
// release went to Win+V's clipboard history, is released in the thread's
// keyboard state before a key message goes on, so no shortcut after it
// reads Win held. Only the Win keys, never the key the message is of, and
// only for a key's message. The rule is built here with this machine's C++
// compiler, as the runner builds it with MSVC on Windows, and read one
// message at a time through stale_win_check.cpp, on a thread's state and a
// keyboard of its own, which say what it writes back.

/// The rule, built for this machine.
late String check;

late Directory built;

/// What the rule writes back once the thread reads [message] of [key],
/// holding [thread] while the keyboard holds [keyboard], each named as
/// stale_win_check.cpp names them, `-` for none: `wrote` and the keys the
/// state it wrote holds, or `untouched` and the keys the thread still holds.
String afterReading({
  required String message,
  required String thread,
  required String keyboard,
  required String key,
}) =>
    (Process.runSync(check, [message, thread, keyboard, key]).stdout as String)
        .trim();

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('stale_win');
    check = '${built.path}/stale_win_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-Iwindows/runner',
      'windows/runner/stale_win.cpp',
      'test/runner/stale_win_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test('Given the thread holding Left Win and the keyboard holding nothing, '
      "when it reads V's key down, "
      'then the state written back holds nothing.', () {
    final after = afterReading(
      message: 'KeyDown',
      thread: 'LWin',
      keyboard: '-',
      key: 'V',
    );

    expect(after, 'wrote -');
  });

  test(
    'Given the thread holding Right Win and Ctrl and the keyboard holding nothing, '
    "when it reads V's key down, "
    'then the state written back holds Ctrl alone.',
    () {
      final after = afterReading(
        message: 'KeyDown',
        thread: 'RWin,Ctrl',
        keyboard: '-',
        key: 'V',
      );

      expect(after, 'wrote Ctrl');
    },
  );

  test('Given the thread holding Left Win and the keyboard holding nothing, '
      "when it reads V's key down with Alt, "
      'then the state written back holds nothing.', () {
    final after = afterReading(
      message: 'SysKeyDown',
      thread: 'LWin',
      keyboard: '-',
      key: 'V',
    );

    expect(after, 'wrote -');
  });

  test('Given the thread and the keyboard both holding Left Win, '
      "when it reads V's key down, "
      'then nothing is written and Left Win stays held.', () {
    final after = afterReading(
      message: 'KeyDown',
      thread: 'LWin',
      keyboard: 'LWin',
      key: 'V',
    );

    expect(after, 'untouched LWin');
  });

  test('Given the thread holding Left Win and the keyboard holding nothing, '
      "when it reads Left Win's own key up, "
      'then nothing is written and Left Win stays held.', () {
    final after = afterReading(
      message: 'KeyUp',
      thread: 'LWin',
      keyboard: '-',
      key: 'LWin',
    );

    expect(after, 'untouched LWin');
  });

  test('Given the thread holding Left Win and the keyboard holding nothing, '
      "when it reads V's character, "
      'then nothing is written and Left Win stays held.', () {
    final after = afterReading(
      message: 'Char',
      thread: 'LWin',
      keyboard: '-',
      key: 'V',
    );

    expect(after, 'untouched LWin');
  });
}
