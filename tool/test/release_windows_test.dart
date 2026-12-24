import 'dart:io';

import 'package:test/test.dart';

/// What release.yml's Windows job packages (S586;
/// tool/ci/release_windows.sh), with ruddr_flutter/windows/package.sh stood
/// in for by one that says what it was given.
void main() {
  test("Given Partner Center's identity and a changelog on 1.1.0, "
      "when the release's Windows job runs, "
      "then it packages 1.1.0 as Partner Center's.", () async {
    final packaged = await _package(
      changelog: '# Changelog\n\n## 1.1.0\n\n- feat: Adds a window.\n',
      store: '12345Atlas.Ruddr',
    );

    expect(packaged, "1.1.0 as '12345Atlas.Ruddr'\n");
  });

  test(
    "Given Partner Center's identity and a changelog on 0.324.1, "
    "when the release's Windows job runs, "
    "then it packages 0.324.1 as a test's, which the Store takes none of.",
    () async {
      final packaged = await _package(
        changelog: '# Changelog\n\n## 0.324.1\n\n- fix: Fixes the tray.\n',
        store: '12345Atlas.Ruddr',
      );

      expect(packaged, "0.324.1 as ''\n");
    },
  );

  test('Given a changelog on 1.1.0-14, an install after 1.0.0, '
      "when the release's Windows job runs, "
      'then it packages 1.1.0, as Windows takes numbers alone.', () async {
    final packaged = await _package(
      changelog:
          '# Changelog\n\n## 1.1.0-14\n\n- feat: Adds a window.\n\n'
          '## 1.0.0\n\n- feat: Adds chats.\n',
      store: '12345Atlas.Ruddr',
    );

    expect(packaged, "1.1.0 as '12345Atlas.Ruddr'\n");
  });

  test(
    'Given a changelog still on 1.1.0, '
    "when the release 1.2.0's Windows job runs, "
    'then it asks for 1.2.0, which package.sh holds the changelog to.',
    () async {
      final packaged = await _package(
        changelog: '# Changelog\n\n## 1.1.0\n\n- feat: Adds a window.\n',
        store: '12345Atlas.Ruddr',
        release: '1.2.0',
      );

      expect(packaged, "1.2.0 as '12345Atlas.Ruddr'\n");
    },
  );
}

/// Runs the script in a checkout whose `CHANGELOG.md` is [changelog], with
/// [store] as the package's name at Partner Center, for the release [release]
/// or for none, and returns what package.sh was given: the version, and the
/// name.
Future<String> _package({
  required String changelog,
  required String store,
  String? release,
}) async {
  final checkout = await Directory.systemTemp.createTemp('windows-');
  addTearDown(() => checkout.delete(recursive: true));
  Future<void> put(String path, String text) async {
    final file = File('${checkout.path}/$path');
    await file.create(recursive: true);
    await file.writeAsString(text);
    await Process.run('chmod', ['755', file.path]);
  }

  await put('CHANGELOG.md', changelog);
  await put(
    'tool/ci/release_windows.sh',
    await File('ci/release_windows.sh').readAsString(),
  );
  await put(
    'ruddr_flutter/windows/package.sh',
    '#!/bin/sh\necho "\$2 as \'\${RUDDR_STORE_NAME:-}\'"\n',
  );
  final result = await Process.run(
    '${checkout.path}/tool/ci/release_windows.sh',
    ['${checkout.path}/out'],
    environment: {
      'PATH': '/usr/bin:/bin',
      'RUDDR_STORE_NAME': store,
      'RUDDR_RELEASE': ?release,
      'RUDDR_STORE_PUBLISHER': 'CN=01234567-89AB-CDEF-0123-456789ABCDEF',
      'RUDDR_STORE_PUBLISHER_NAME': 'Atlas Labs',
    },
    includeParentEnvironment: false,
  );
  if (result.exitCode != 0) throw StateError('${result.stderr}');
  return result.stdout as String;
}
