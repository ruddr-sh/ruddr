import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A test's capture of the window, under the name its call gives.
final _capture = RegExp(r"captureWindow\(\s*tester,\s*'([^']+)'");

/// The names the package's tests write their captures under, once for each
/// capture: a run given a captures folder writes every test's there, one
/// file for each name.
List<String> captureNames() => [
  for (final file in Directory('test').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      for (final call in _capture.allMatches(file.readAsStringSync())) call[1]!,
];

void main() {
  test('Given the package\'s tests, '
      'when the names they write their captures under are read, '
      'then no two captures share a name.', () {
    final names = captureNames();

    final shared = {
      for (final name in names)
        if (names.where((other) => other == name).length > 1) name,
    };
    expect(shared, isEmpty);
  });
}
