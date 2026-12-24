import 'dart:io';

import '../../projects/support/folders.dart';

/// A repository whose checks have a server part, which runs
/// ruddr_server/test/chats, and an app part, which runs
/// ruddr_flutter/test/shell, each set up with what [serverNeeds] and
/// [appNeeds] say, and with [hcNeeds] a job hc too, set up with it, and
/// which holds [files], empty, and [written], each its path and its text.
Future<String> repositoryOfTwoParts({
  required String serverNeeds,
  required String appNeeds,
  required List<String> files,
  Map<String, String> written = const {},
  String? hcNeeds,
}) async {
  final repository = await scratchFolder('atlas');
  for (final tests in [
    'ruddr_server/test/chats',
    'ruddr_flutter/test/shell',
  ]) {
    await Directory('$repository/$tests').create(recursive: true);
  }
  for (final MapEntry(key: path, value: text) in {
    ...twoPartsChecks(
      serverNeeds: serverNeeds,
      appNeeds: appNeeds,
      hcNeeds: hcNeeds,
    ),
    for (final file in files) file: '',
    ...written,
  }.entries) {
    await File('$repository/$path').create(recursive: true);
    await File('$repository/$path').writeAsString(text);
  }
  return repository;
}

/// The files that say how the checks of [repositoryOfTwoParts] deal their
/// tests, each its path and its text.
Map<String, String> twoPartsChecks({
  required String serverNeeds,
  required String appNeeds,
  String? hcNeeds,
}) => {
  'tool/ci/parts.txt': 'server ruddr_server/\napp ruddr_flutter/\n',
  'tool/ci/server.sh': 'package=ruddr_server\ntests="test/chats"\n',
  'tool/ci/app.sh': 'package=ruddr_flutter\ntests="test/shell"\n',
  '.github/workflows/ci.yml':
      '''
name: Checks
jobs:
  server:
    steps:
      - uses: ./.github/actions/setup
        with: { needs: $serverNeeds, packages: ruddr_server }
  app:
    steps:
      - uses: ./.github/actions/setup
        with: { needs: $appNeeds, packages: ruddr_flutter }
${hcNeeds == null ? '' : '''
  hc:
    steps:
      - uses: ./.github/actions/setup
        with: { needs: $hcNeeds, packages: ruddr_client ruddr_server }
'''}''',
};

/// A test file with a test tagged hc and one with no tag, each passing.
const startsACoreToo = """
import 'package:test/test.dart';

void main() {
  test('counts', () {});

  test('starts a core', () {}, tags: ['hc']);
}
""";
