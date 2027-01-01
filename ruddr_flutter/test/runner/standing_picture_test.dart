import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The page beside a chat never goes blank on Windows (motion.md, *Opening a
// chat*; third_party/flutter_inappwebview_windows/windows/custom_platform_view/
// standing_picture.h; A812). The rule is built here with this machine's C++
// compiler, as the plugin builds it with MSVC on Windows.

/// The rule, built for this machine.
late String check;

late Directory built;

/// What the view's texture shows after each of [steps], as
/// standing_picture_check.cpp says it.
String after(List<String> steps) {
  final ran = Process.runSync(check, steps);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  return (ran.stdout as String).trim();
}

void main() {
  setUpAll(() {
    built = Directory.systemTemp.createTempSync('standing_picture');
    check = '${built.path}/standing_picture_check';
    final made = Process.runSync('c++', [
      '-std=c++17',
      '-Ithird_party/flutter_inappwebview_windows/windows/custom_platform_view',
      'test/runner/standing_picture_check.cpp',
      '-o',
      check,
    ]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  });

  tearDownAll(() => built.deleteSync(recursive: true));

  test('Given a page whose view shows v1, '
      'when the view is hidden and WebView2 clears it, '
      'then it shows v1 still (A812).', () {
    final shows = after(['paints:v1', 'hides', 'clears']);

    expect(shows, 'v1, v1, v1');
  });

  test('Given a page whose view was hidden as it showed v1, '
      'when the view shows again, clear until the page paints, '
      'then it shows v1 until the page has painted (A812).', () {
    final shows = after([
      'paints:v1',
      'hides',
      'clears',
      'shows',
      'clears',
      'clears',
      'paints:v1 at noon',
    ]);

    expect(shows, 'v1, v1, v1, v1, v1, v1, v1 at noon');
  });

  test(
    'Given a page that changed to v2 while its view was hidden, '
    'when the view shows again and the page paints, '
    'then it shows v1 until v2 is painted, and nothing between them (A812).',
    () {
      final shows = after([
        'paints:v1',
        'hides',
        'paints:v2',
        'shows',
        'clears',
        'paints:v2',
      ]);

      expect(shows, 'v1, v1, v1, v1, v1, v2');
    },
  );

  test('Given a page that sets no ground, a line at its top alone, '
      'when its view was hidden, shows again and the line changes, '
      'then it shows the line as it is by then (A812).', () {
    final shows = after([
      'lines:Waiting',
      'hides',
      'clears',
      'shows',
      'clears',
      'lines:Done',
    ]);

    expect(shows, 'Waiting, Waiting, Waiting, Waiting, Waiting, Done');
  });

  test('Given a page hidden and shown again before it painted, '
      'when its view is hidden once more and cleared, '
      'then it shows the picture it had at first (A812).', () {
    final shows = after([
      'paints:v1',
      'hides',
      'shows',
      'clears',
      'hides',
      'clears',
    ]);

    expect(shows, 'v1, v1, v1, v1, v1, v1');
  });

  test('Given a page in front, painted again since it came back, '
      'when it draws on and clears its ground, '
      'then its view shows each frame as it comes.', () {
    final shows = after([
      'paints:v1',
      'hides',
      'shows',
      'paints:v2',
      'clears',
      'paints:v3',
    ]);

    expect(shows, 'v1, v1, v1, v2, nothing, v3');
  });
}
