import 'dart:io';

import 'package:test/test.dart';

// The one place that tells an older server's answer that it lacks a call
// (A642; SPEC §12): what Serverpod answers for it depends on what else its
// endpoint has. The app's own test, of the same name, finds none in its code.

/// How Serverpod says that a server lacks a call or a stream, by its client's
/// exceptions, its stream's answer and its own words.
final _saidByServerpod = RegExp(
  'ServerpodClientNotFound|ServerpodClientBadRequest|endpointNotFound|'
  'not found in endpoint',
);

/// The files of the client's code, but for what's generated, that name how
/// Serverpod says it.
List<String> _namingIt() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File &&
        file.path.endsWith('.dart') &&
        !file.path.contains('/src/protocol/') &&
        file.readAsStringSync().contains(_saidByServerpod))
      file.path,
];

void main() {
  test("Given the client's code, "
      'when it is read for how Serverpod says that a server lacks a call, '
      'then one file alone names it.', () {
    final naming = _namingIt();

    expect(naming, ['lib/server_lacks.dart']);
  });
}
