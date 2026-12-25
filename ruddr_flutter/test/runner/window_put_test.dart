import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// How the Windows runner stands the window where the app asks (window_put.h;
// A548). Windows tells a window that comes to a screen at another scale, and
// suggests it as many times bigger or smaller. The place the app gives is
// already in the pixels of the screen there, so the window keeps it; one you
// drag there takes what Windows suggests. The rule is built here with this
// machine's C++ compiler, as the runner builds it with MSVC on Windows, on two
// screens of window_put_check.cpp's own.

/// The rule, built for this machine.
late String check;

late Directory built;

/// The window's left, top, right and bottom after [steps], made on a screen
/// at the first of [scales] with one at the other to its right, and [told] the
/// scale of the one it comes to as window_put_check.cpp says.
String after(
  List<String> steps, {
  required (int, int) scales,
  required String told,
}) {
  final ran = Process.runSync(check, [
    '${scales.$1}',
    '${scales.$2}',
    told,
    ...steps,
  ]);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  return (ran.stdout as String).trim();
}

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('window_put');
    check = '${built.path}/window_put_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-Iwindows/runner',
      'windows/runner/window_put.cpp',
      'test/runner/window_put_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test('Given a window made on a screen at 100%, beside one at 150%, '
      'when the app puts it on that one and shows it, '
      'then it stands at the pixels the app gave.', () {
    final stands = after(
      ['put:2101,121,3902,1222', 'show'],
      scales: (100, 150),
      told: 'at-once',
    );

    expect(stands, '2101,121,3902,1222');
  });

  test('Given a window made on a screen at 175%, beside one at 125%, '
      'when the app puts it on that one and shows it, '
      'then it stands at the pixels the app gave.', () {
    final stands = after(
      ['put:2101,77,3702,1078', 'show'],
      scales: (175, 125),
      told: 'at-once',
    );

    expect(stands, '2101,77,3702,1078');
  });

  test(
    'Given a hidden window made on a screen at 100%, which Windows tells of a scale only once it shows, beside a screen at 150%, '
    'when the app puts it on that one and shows it, '
    'then it stands at the pixels the app gave.',
    () {
      final stands = after(
        ['put:2101,121,3902,1222', 'show'],
        scales: (100, 150),
        told: 'shown',
      );

      expect(stands, '2101,121,3902,1222');
    },
  );

  test(
    'Given a window made on a screen at 100%, beside one at 150%, from 1920 to 5760 across, '
    'when the app puts it on that one, and maximizes it, '
    'then it fills that screen.',
    () {
      final stands = after(
        ['put:2101,121,3902,1222', 'maximize'],
        scales: (100, 150),
        told: 'at-once',
      );

      expect(stands, '1920,0,5760,2160');
    },
  );

  test(
    'Given a hidden window made on a screen at 100%, which Windows tells of a scale only once it shows, beside a screen at 150%, from 1920 to 5760 across, '
    'when the app puts it on that one, and maximizes it, '
    'then it fills that screen.',
    () {
      final stands = after(
        ['put:2101,121,3902,1222', 'maximize'],
        scales: (100, 150),
        told: 'shown',
      );

      expect(stands, '1920,0,5760,2160');
    },
  );

  test(
    'Given a window the app put on a screen at 150%, 1800 by 1200, beside one at 100%, '
    'when you drag it there, '
    'then it is as big to the eye, at the size Windows suggests.',
    () {
      final stands = after(
        ['put:2100,120,3900,1320', 'show', 'drag:100'],
        scales: (100, 150),
        told: 'at-once',
      );

      expect(stands, '100,120,1300,920');
    },
  );

  test(
    'Given a window the app put on the screen it was made on, at 100%, 1200 by 800, beside one at 150%, '
    'when you drag it to that one, '
    'then it is as big to the eye, at the size Windows suggests.',
    () {
      final stands = after(
        ['put:100,120,1300,920', 'show', 'drag:2100'],
        scales: (100, 150),
        told: 'at-once',
      );

      expect(stands, '2100,120,3900,1320');
    },
  );
}
