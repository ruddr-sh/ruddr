import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// How the Windows runner asks Windows for what it waits for, as a
// notification shown or taken down (windows_asks.h; A549): off the window's
// thread, so the window goes on reading what comes to it, the taskbar's
// command to come back among it. The rule is built here with this machine's
// C++ compiler, as the runner builds it with MSVC on Windows, and run through
// windows_asks_check.cpp, on a Windows of its own.

/// The rule, built for this machine.
late String check;

late Directory built;

/// What happened, in its order, as each of [steps] came in turn on the
/// window's thread, as windows_asks_check.cpp reads them.
List<String> after(List<String> steps) =>
    (Process.runSync(check, steps).stdout as String).trim().split(
      RegExp('\r?\n'),
    );

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('windows_asks');
    check = '${built.path}/windows_asks_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-pthread',
      '-Iwindows/runner',
      'windows/runner/windows_asks.cpp',
      'test/runner/windows_asks_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test(
    'Given a Windows slow to take a notification down, '
    'when Ruddr asks for it as its window comes to the front, '
    "then the window reads the taskbar's command before Windows is done.",
    () {
      final happened = after([
        'ask slow take the call down',
        "read the taskbar's command to come back",
        'Windows goes on',
        'hear',
      ]);

      expect(happened, [
        "the window reads: the taskbar's command to come back",
        "Windows: take the call down, off the window's thread",
        'the app hears: take the call down, on it',
      ]);
    },
  );

  test('Given a Windows slow to show a notification, '
      'when it is taken down before it shows, '
      'then Windows shows it first and takes it down after.', () {
    final happened = after([
      'ask slow show the call',
      'ask take the call down',
      'Windows goes on',
      'hear',
      'hear',
    ]);

    expect(happened.where((line) => line.startsWith('Windows: ')), [
      "Windows: show the call, off the window's thread",
      "Windows: take the call down, off the window's thread",
    ]);
  });

  test('Given a Windows slow to take a notification down, '
      'when the window closes meanwhile, '
      'then it is taken down before the window has closed.', () {
    final happened = after(['ask slow take the call down', 'close']);

    expect(happened, [
      "Windows: take the call down, off the window's thread",
      'the window has closed',
    ]);
  });
}
