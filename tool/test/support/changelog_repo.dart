import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The tool, compiled once for every run.
late String tool;

/// A scratch git repository on a `main` branch, with an empty
/// `changelog.d`, where the tool runs.
late Directory repo;

/// Compiles the tool once for a file's tests, and gives each its own [repo],
/// with no settings of the machine's.
void useChangelogRepo() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('changelog-tool-');
    addTearDown(() => build.delete(recursive: true));
    tool = '${build.path}/changelog.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'changelog.dart',
      '-o',
      tool,
    ]);
    if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
  });

  setUp(newChangelogRepo);
}

/// Makes [repo] anew, gone after the test or group that made it.
Future<void> newChangelogRepo() async {
  final made = await Directory.systemTemp.createTemp('changelog-repo-');
  addTearDown(() => made.delete(recursive: true));
  repo = made;
  await git(['init', '--quiet', '--initial-branch=main']);
  write('changelog.d/README.md', '# Changelog.d\n');
}

/// Runs the tool in [repo] with [arguments].
Future<ProcessResult> changelog(List<String> arguments) => Process.run(
  Platform.resolvedExecutable,
  [tool, ...arguments],
  workingDirectory: repo.path,
);

/// Runs git in [repo], with no settings of the machine's.
Future<ProcessResult> git(
  List<String> arguments, {
  Map<String, String> environment = const {},
}) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: repo.path,
    environment: {
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
      ...environment,
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git $arguments: ${result.stderr}');
  }
  return result;
}

/// Commits everything in [repo] as landed [at].
Future<void> commit({required String at}) async {
  await git(['add', '--all']);
  await git(
    ['commit', '--quiet', '--message', 'Land'],
    environment: {'GIT_AUTHOR_DATE': at, 'GIT_COMMITTER_DATE': at},
  );
}

void write(String path, String content) {
  File('${repo.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
}

String read(String path) => File('${repo.path}/$path').readAsStringSync();

/// The entry files in `changelog.d`, by name.
List<String> entryFiles() => [
  for (final entity in Directory('${repo.path}/changelog.d').listSync())
    if (entity.uri.pathSegments.last != 'README.md')
      entity.uri.pathSegments.last,
]..sort();

List<Map<String, Object?>> baked(ProcessResult result) => [
  for (final entry in jsonDecode(result.stdout as String) as List)
    entry as Map<String, Object?>,
];

List<Object?> units(ProcessResult result) => [
  for (final entry in baked(result)) entry['unit'],
];

/// 0.1.0's one entry, as a changelog names its file.
const adds79 = '- feat: Adds A. <!-- 20261111080000-L79.md -->';

/// The commit [repo] is at.
Future<String> headCommit() async =>
    (await git(['rev-parse', 'HEAD'])).stdout.toString().trim();
