import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The computer waits for the app's word as it goes to sleep, and no longer
// than Windows does (machine.md, *Awake while your agents work*;
// windows/runner/sleep_wait.h; A667). The rule is built here with this
// machine's C++ compiler, as the runner builds it with MSVC on Windows.

/// The rule, built for this machine.
late String check;

late Directory built;

/// What each of [steps] came to, as sleep_wait_check.cpp says it.
String after(List<String> steps) {
  final ran = Process.runSync(check, steps);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  return (ran.stdout as String).trim();
}

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('sleep_wait');
    check = '${built.path}/sleep_wait_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-pthread',
      '-Iwindows/runner',
      'test/runner/sleep_wait_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test('Given a computer that goes to sleep, '
      'when the app has sent its word, '
      'then it sleeps at once.', () {
    final came = after(['sleep:answered']);

    expect(came, 'slept as the app let it');
  });

  test('Given a computer that goes to sleep, '
      "when the app's word can't go, "
      'then it sleeps once Windows waits no longer.', () {
    final came = after(['sleep:silent']);

    expect(came, 'slept, waiting no longer');
  });

  test('Given a computer that slept before the word of it went, '
      'when it sleeps again and that word goes then, '
      'then it waits for the new one.', () {
    final came = after(['sleep:silent', 'wake', 'sleep:late']);

    expect(
      came,
      'slept, waiting no longer; told awake; slept, waiting no longer',
    );
  });

  test('Given a computer that goes to sleep, '
      'when Ruddr ends meanwhile, '
      'then nothing waits for it.', () {
    final came = after(['sleep:ends']);

    expect(came, 'slept as the app let it');
  });

  test('Given a computer that slept, '
      'when Windows says twice that it is awake, '
      'then the app is told once.', () {
    final came = after(['sleep:answered', 'wake', 'wake']);

    expect(came, 'slept as the app let it; told awake; not told');
  });
}
