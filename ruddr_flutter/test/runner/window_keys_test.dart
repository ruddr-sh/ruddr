import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Who has the keys as the Windows runner's window comes and goes
// (window_keys.h; A552, A562): what had them inside the app, its view or a web
// page's window in it, whenever its window is the one in front, whichever way
// it came back, and never another window's. The rule is
// built here with this machine's C++ compiler, as the runner builds it with
// MSVC on Windows, on a desktop of window_keys_check.cpp's own.

/// The rule, built for this machine.
late String check;

late Directory built;

/// Who has the keys once each of [steps] came in turn, as
/// window_keys_check.cpp reads them.
String keysAfter(List<String> steps) {
  final ran = Process.runSync(check, steps);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  return (ran.stdout as String).trim();
}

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
    final keys = keysAfter(['desktop', 'desktop back']);

    expect(keys, 'Ruddr');
  });

  test('Given another program over Ruddr, '
      'when it closes, '
      'then what you type goes to Ruddr.', () {
    final keys = keysAfter(['other in front', 'back']);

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

  group("Given a web page open in Ruddr, its field with your keys,", () {
    test('when you go to another program and come back, as by Alt+Tab, '
        'then what you type goes to the page (A562).', () {
      final keys = keysAfter(['page', 'other in front', 'back']);

      expect(keys, 'the page');
    });

    test('when you minimize Ruddr and bring it back, '
        'then what you type goes to the page (A562).', () {
      final keys = keysAfter(['page', 'minimize', 'desktop back']);

      expect(keys, 'the page');
    });

    test('when you press Win+D twice, '
        'then what you type goes to the page (A562).', () {
      final keys = keysAfter(['page', 'desktop', 'desktop back']);

      expect(keys, 'the page');
    });

    test("when a dialog of Windows' own opens over Ruddr and closes, "
        'then what you type goes to the page (A562).', () {
      final keys = keysAfter(['page', 'dialog', 'back']);

      expect(keys, 'the page');
    });

    test('when the page closes while you are in another program, '
        'and you come back, '
        'then what you type goes to Ruddr (A562).', () {
      final keys = keysAfter([
        ...['page', 'other in front'],
        ...['page closes', 'back'],
      ]);

      expect(keys, 'Ruddr');
    });

    test('when you minimize Ruddr, '
        'and another chat takes the page off its screen, '
        'and you bring Ruddr back, '
        'then what you type goes to Ruddr (A562).', () {
      final keys = keysAfter([
        ...['page', 'minimize'],
        ...['page sleeps', 'desktop back'],
      ]);

      expect(keys, 'Ruddr');
    });

    test("when a dialog of Windows' own opens over Ruddr, "
        'and another chat takes the page off its screen, '
        'and the dialog closes, '
        'then what you type goes to Ruddr (A562).', () {
      final keys = keysAfter([
        ...['page', 'dialog'],
        ...['page sleeps', 'back'],
      ]);

      expect(keys, 'Ruddr');
    });

    test("when a dialog of Windows' own opens over Ruddr, "
        'and you minimize Ruddr and bring it back, '
        'then what you type goes to the page (A562).', () {
      final keys = keysAfter(['page', 'dialog', 'minimize', 'desktop back']);

      expect(keys, 'the page');
    });
  });
}
