import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The client tells an older server's answer that it lacks a call, in one place
// (A642; SPEC §12): every fallback here catches its `ServerLacks`, so none
// names what Serverpod answers for it, which depends on what else its endpoint
// has. The client's own test, of the same name, finds that one place.

/// How Serverpod says that a server lacks a call or a stream, by its client's
/// exceptions, its stream's answer and its own words.
final _saidByServerpod = RegExp(
  'ServerpodClientNotFound|ServerpodClientBadRequest|endpointNotFound|'
  'not found in endpoint',
);

/// The files of the app's code that name how Serverpod says it.
List<String> _namingIt() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File &&
        file.path.endsWith('.dart') &&
        file.readAsStringSync().contains(_saidByServerpod))
      file.path,
];

void main() {
  test("Given the app's code, "
      'when it is read for how Serverpod says that a server lacks a call, '
      'then no file names it.', () {
    final naming = _namingIt();

    expect(naming, isEmpty);
  });
}
