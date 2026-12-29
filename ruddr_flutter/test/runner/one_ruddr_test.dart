import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// One Ruddr a person, on Windows (platform.md; windows/runner/one_ruddr.h;
// A535). Opened again while it runs, its window comes forward and the new
// start ends, before any engine or window of its own is made. The rule is
// built here with this machine's C++ compiler, as the runner builds it with
// MSVC on Windows, on a Windows of one_ruddr_check.cpp's own.

/// The rule, built for this machine.
late String check;

late Directory built;

/// Each Ruddr that runs once [steps] happened, and how its window stands, as
/// one_ruddr_check.cpp says it.
String after(List<String> steps) {
  final ran = Process.runSync(check, steps);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  return (ran.stdout as String).trim();
}

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('one_ruddr');
    check = '${built.path}/one_ruddr_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-pthread',
      '-Iwindows/runner',
      'windows/runner/one_ruddr.cpp',
      'test/runner/one_ruddr_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test('Given no Ruddr runs, '
      'when five starts of it come at once, '
      'then one opens, in front.', () {
    final runs = after(['at-once:5']);

    expect(runs, '1 in front');
  });

  test('Given Ruddr runs behind another window, '
      'when five starts of it come at once, '
      'then it alone runs, in front.', () {
    final runs = after(['open', 'behind', 'at-once:5']);

    expect(runs, '1 in front');
  });

  test('Given Ruddr runs minimized, '
      'when you open it again, '
      'then it alone runs, restored and in front.', () {
    final runs = after(['open', 'minimize', 'open']);

    expect(runs, '1 in front');
  });

  test('Given Ruddr runs with its window hidden, '
      'when you open it again, '
      'then it alone runs, shown and in front.', () {
    final runs = after(['open', 'hide', 'open']);

    expect(runs, '1 in front');
  });

  test('Given Ruddr is opening, its window not drawn yet, '
      'when you open it again, '
      'then it alone runs, its window left to show once drawn.', () {
    final runs = after(['open', 'undrawn', 'open']);

    expect(runs, '1 not drawn yet');
  });

  test('Given no Ruddr runs, '
      'when your sign-in starts it after a restart it asked for, '
      'then it opens, in front.', () {
    final runs = after(['open:--sign-in-start']);

    expect(runs, '1 in front, given --sign-in-start');
  });

  test('Given Ruddr runs minimized, '
      'when your sign-in starts it, '
      'then it alone runs, minimized still.', () {
    final runs = after(['open', 'minimize', 'open:--sign-in-start']);

    expect(runs, '1 minimized');
  });

  test('Given Ruddr runs, '
      'when Reopen starts the installed one to chat 5, '
      'then the new one alone runs, given the chat and nothing else.', () {
    final runs = after(['open', 'reopen:--chat=5']);

    expect(runs, '2 in front, given --chat=5');
  });

  test('Given Reopen put a new Ruddr in the place of the old, minimized since, '
      'when you open it again, '
      'then the new one alone runs, in front.', () {
    final runs = after(['open', 'reopen', 'minimize', 'open']);

    expect(runs, '2 in front');
  });

  test('Given Ruddr is on its way to close, '
      'when you open it again and the first has closed, '
      'then the new one runs.', () {
    final runs = after(['open', 'close', 'open', 'closed']);

    expect(runs, '2 in front');
  });

  group('Given Ruddr goes on once its window is closed,', () {
    test('when you close it, '
        'then it runs on, hidden.', () {
      final runs = after(['open', 'goes-on', 'close', 'closed']);

      expect(runs, '1 hidden');
    });

    test('when you close it and open it again just then, '
        'then it alone runs, shown and in front.', () {
      final runs = after(['open', 'goes-on', 'close', 'open', 'closed']);

      expect(runs, '1 in front');
    });

    test('when you minimize it, close it from the taskbar and open it again, '
        'then it alone runs, in front, and its app has it open.', () {
      final runs = after(['open', 'goes-on', 'minimize', 'close', 'open']);

      expect(runs, '1 in front');
    });

    test('when Windows ends it for an update and asks it to close, '
        'then it closes.', () {
      final runs = after(['open', 'goes-on', 'windows-ends', 'close']);

      expect(runs, '1 closes');
    });
  });

  test('Given Ruddr ends as its window closes, '
      'when its window goes, '
      'then its app is not told that it goes on closed.', () {
    final runs = after(['open', 'close', 'goes']);

    expect(runs, '1 closes');
  });

  test('Given Ruddr goes on with its window closed, '
      'when it is asked to close once more, as another program does, '
      'then it closes.', () {
    final runs = after(['open', 'goes-on', 'close', 'close']);

    expect(runs, '1 closes');
  });

  group('Given Ruddr, its window closed, takes a new version by itself,', () {
    test('when the new one is drawn, '
        'then it alone runs, hidden.', () {
      final runs = after(['open', 'reopen:--closed', 'drawn']);

      expect(runs, '2 hidden, given --closed');
    });

    test('when you open it before it is drawn, '
        'then it alone runs, in front once it is.', () {
      final runs = after(['open', 'reopen:--closed', 'open', 'drawn']);

      expect(runs, '2 in front, given --closed');
    });

    test('when you open it after it is drawn, '
        'then it alone runs, shown and in front.', () {
      final runs = after(['open', 'reopen:--closed', 'drawn', 'open']);

      expect(runs, '2 in front, given --closed');
    });
  });

  group('Given Ruddr runs and hangs,', () {
    test('when you open it again, '
        'then a new one opens after 5 seconds.', () {
      final runs = after(['open', 'hang', 'open']);

      expect(runs, '1 hangs; 2 in front; after 5 s');
    });

    test('when you open it again and the first answers after all, '
        'then the first ends, and the new one alone runs.', () {
      final runs = after(['open', 'hang', 'open', 'behind', 'wake']);

      expect(runs, '2 behind; after 5 s');
    });
  });

  test('Given a start of Ruddr that hangs before its window is made, '
      'when you open it again, '
      'then a new one opens after 30 seconds.', () {
    final runs = after(['stuck', 'open']);

    expect(runs, '1 in front; after 30 s');
  });
}
