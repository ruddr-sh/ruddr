import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Who has the keys as the Windows runner's window comes and goes
// (window_keys.h; A552): the app's view whenever its window is the one in
// front, whichever way it came back, and never another window's. The rule is
// built here with this machine's C++ compiler, as the runner builds it with
// MSVC on Windows, on a desktop of window_keys_check.cpp's own.

/// The rule, built for this machine.
late String check;

late Directory built;

/// Who has the keys once each of [steps] came in turn, as
/// window_keys_check.cpp reads them.
String keysAfter(List<String> steps) =>
    (Process.runSync(check, steps).stdout as String).trim();

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('window_keys');
    check = '${built.path}/window_keys_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-Iwindows/runner',
      'windows/runner/window_keys.cpp',
      'test/runner/window_keys_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test('Given Ruddr minimized by Win+D, '
      'when Win+D brings it back, activated first and restored after, '
      'then what you type goes to Ruddr.', () {
    final keys = keysAfter(['minimize', 'desktop back']);

    expect(keys, 'Ruddr');
  });

  test('Given another program over Ruddr, '
      'when it closes, '
      'then what you type goes to Ruddr.', () {
    final keys = keysAfter(['other in front', 'other closes']);

    expect(keys, 'Ruddr');
  });

  test('Given another program in front, '
      "when Ruddr's window takes another size behind it, "
      'then what you type goes to that program still.', () {
    final keys = keysAfter(['other in front', 'resize']);

    expect(keys, 'the other program');
  });

  test("Given a dialog of Windows' own open over Ruddr, "
      "when Ruddr's window takes another size, "
      'then what you type goes to the dialog still.', () {
    final keys = keysAfter(['dialog', 'resize']);

    expect(keys, 'the dialog');
  });

  test("Given a web page open in Ruddr, its field with your keys, "
      "when Ruddr's window takes another size, "
      'then what you type goes to the page still.', () {
    final keys = keysAfter(['page', 'resize']);

    expect(keys, 'the page');
  });
}
