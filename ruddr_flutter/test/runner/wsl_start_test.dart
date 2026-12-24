import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// How the Windows app's start at sign-in brings WSL up and keeps it up until
// Ruddr's server does (wsl_start.h; A481): what it does as a start is slow,
// ends at once, or is ended by you, and what it leaves in its file of that.
// The rule is built here with this machine's C++ compiler, as the runner
// builds it with MSVC on Windows, and run through wsl_start_check.cpp, on a
// WSL and a clock of its own.

/// The rule, built for this machine.
late String check;

late Directory built;

/// What the start says in its file, and last what became of the server, of a
/// distro that takes [reachesServer] seconds to reach it: each `wsl.exe` goes
/// as [wslExes] say, in turn, as wsl_start_check.cpp reads them.
List<String> signIn({
  required int reachesServer,
  required List<String> wslExes,
}) => (Process.runSync(check, ['$reachesServer', ...wslExes]).stdout as String)
    .trim()
    .split(RegExp('\r?\n'));

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('wsl_start');
    check = '${built.path}/wsl_start_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-Iwindows/runner',
      'windows/runner/wsl_start.cpp',
      'test/runner/wsl_start_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test("Given a distro that takes 90 s to reach Ruddr's server, "
      'when the start at sign-in starts it, '
      'then WSL is held for 10 minutes, until the server holds it.', () {
    final said = signIn(reachesServer: 90, wslExes: ['stays']);

    expect(said, [
      '0 s: Starting WSL: held for 10 minutes',
      'The server holds WSL.',
    ]);
  });

  test(
    'Given a WSL that updates itself, whose first two wsl.exe end within 3 s, '
    'when the start at sign-in starts it, '
    'then another runs a minute after each, until one stays.',
    () {
      final said = signIn(
        reachesServer: 20,
        wslExes: ['3:it updates itself', '3:it updates itself', 'stays'],
      );

      expect(said, [
        '0 s: Starting WSL: it updates itself, after 3 s',
        '63 s: Starting WSL: it updates itself, after 3 s',
        '126 s: Starting WSL: held for 10 minutes',
        'The server holds WSL.',
      ]);
    },
  );

  test('Given a distro that never starts, whose every wsl.exe ends at once, '
      'when the start at sign-in starts it, '
      'then it tries again 10 times, a minute apart, and no more.', () {
    final said = signIn(reachesServer: 20, wslExes: ['0:no such distro']);

    expect(said, [
      for (var minute = 0; minute <= 10; minute++)
        '${minute * 60} s: Starting WSL: no such distro',
      'WSL stopped before its server.',
    ]);
  });

  test('Given a WSL its owner shuts down 2 minutes after its start, '
      'when the start at sign-in has started it, '
      "then it isn't started again.", () {
    final said = signIn(
      reachesServer: 20,
      wslExes: ['120:wsl.exe ended with 1', 'stays'],
    );

    expect(said, [
      '0 s: Starting WSL: wsl.exe ended with 1, after 120 s',
      'The server holds WSL.',
    ]);
  });
}
