/// What a store's release script reads of its checkout (S577, S638): its
/// changelog, whose newest release the app carries, and its commit.
library;

import 'dart:io';

import '../../../tool/test/support/changelog_tool.dart';
import 'scratch_files.dart';

/// Makes [checkout] one whose changelog's newest release is [version], with
/// one line, `Draws atlas's maps.`, over an install, 0.1.0, whose one entry is
/// `Opens harbor.`: two commits, with the changelog's own tool as it is here,
/// and a dart that runs it in [tools].
Future<void> cutRelease(
  String checkout, {
  required String version,
  required String tools,
}) async {
  await Link('$tools/dart').create(Platform.resolvedExecutable);
  const installed =
      '## 0.1.0\n\n'
      '- feat: Opens harbor. <!-- 20261111080000-L79.md -->\n';
  await writeFiles(checkout, {
    ...await changelogTool(),
    'changelog.d/README.md': '# Changelog.d\n',
    'CHANGELOG.md': '# Changelog\n\n$installed',
  });
  await _git(checkout, ['init', '--quiet', '--initial-branch=main']);
  await _commit(checkout);
  await writeFiles(checkout, {
    'CHANGELOG.md':
        '# Changelog\n\n'
        '## $version\n'
        '<!-- at ${headOf(checkout).substring(0, 8)} -->\n'
        '<!-- released 2026-12-23T12:00:00Z -->\n\n'
        "- feat: Draws atlas's maps.\n\n"
        '$installed',
  });
  await _commit(checkout);
}

/// A stand-in flutter of [version], as `flutter --version --machine` says its
/// own, standing in [root]'s `sdk`; for anything else it runs [builds], a
/// script, or says that it ran, in [root]'s `flutter-ran`.
String flutterOf(String version, {required String root, String? builds}) =>
    '#!/bin/sh\n'
    'if [ "\$1" = --version ]; then\n'
    '  printf \'{\\n  "frameworkVersion": "$version",\\n  "flutterRoot": "$root/sdk"\\n}\\n\'\n'
    '  exit 0\n'
    'fi\n'
    '${builds ?? 'echo "\$*" > "$root/flutter-ran"\n'}';

/// The commit [checkout] is at.
String headOf(String checkout) => Process.runSync('git', [
  'rev-parse',
  'HEAD',
], workingDirectory: checkout).stdout.toString().trim();

/// Commits [checkout]'s changelog.
Future<void> _commit(String checkout) async {
  await _git(checkout, ['add', 'CHANGELOG.md', 'changelog.d', 'tool']);
  await _git(checkout, ['commit', '--quiet', '--message', 'Land']);
}

/// Runs git in [checkout], with no settings of the machine's.
Future<void> _git(String checkout, List<String> arguments) async {
  final ran = await Process.run(
    'git',
    arguments,
    workingDirectory: checkout,
    environment: {
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
    },
  );
  if (ran.exitCode != 0) throw StateError('git $arguments: ${ran.stderr}');
}
