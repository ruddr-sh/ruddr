import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/semantics.dart' show Assertiveness;
import 'package:flutter_test/flutter_test.dart';

// What a screen reader says aloud as it changes (A775): what's announced, and the
// guard that keeps it to the one piece that says it.

/// The app as Windows runs it, whose engine says no live region.
final onWindows = TargetPlatformVariant.only(TargetPlatform.windows);

/// What was announced since it was last asked, and whether at once, over what was
/// being read.
List<({String words, bool atOnce})> announced(WidgetTester tester) => [
  for (final each in tester.takeAnnouncements())
    (
      words: each.message,
      atOnce: each.assertiveness == Assertiveness.assertive,
    ),
];

/// The one piece that marks a live region, and announces.
const saysAloud = 'lib/src/widgets/said_aloud.dart';

final _says = RegExp(r'\bliveRegion:|\bSemanticsService\.(?:send)?[aA]nnounce');

/// The lines of [source], the file at [path], that have a screen reader say something
/// by themselves, each as `path:line: words`; none in the piece's own.
List<String> saidIn(String path, String source) => [
  if (path != saysAloud)
    for (final (at, line) in source.split('\n').indexed)
      if (_says.hasMatch(line)) '$path:${at + 1}: ${line.trim()}',
];

/// Those of all the app's code, run from the package's folder.
List<String> saidInApp() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      ...saidIn(file.path.replaceAll(r'\', '/'), file.readAsStringSync()),
];
