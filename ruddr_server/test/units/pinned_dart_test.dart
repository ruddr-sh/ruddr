import 'dart:io';

import 'package:test/test.dart';

/// GitHub's jobs with no Flutter take their Dart by its own version, from
/// `.github/actions/dart` (S686), as nothing says there which Dart a Flutter
/// has: it's the one of the Flutter the repository pins (A379), which these
/// tests run on.
void main() {
  test(
    "Given the Dart these tests run on, the pinned Flutter's, "
    'when a job of GitHub takes Dart alone, '
    'then it takes that version.',
    () {
      final action = File('../.github/actions/dart/action.yml');

      final taken = RegExp(
        r'^ *sdk: (\S+)$',
        multiLine: true,
      ).firstMatch(action.readAsStringSync())?[1];

      expect(taken, Platform.version.split(' ').first);
    },
  );
}
