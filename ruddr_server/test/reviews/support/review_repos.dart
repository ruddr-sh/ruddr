import 'dart:io';

import 'package:test/test.dart';

import '../../chats/support/chat_world.dart' show scratchGit;

/// Runs git with [args] in [repository], as the tests' committer, its
/// dates [at] when given, as `2026-11-15T09:00:00Z`, and returns what it
/// printed, trimmed.
Future<String> gitIn(
  String repository,
  List<String> args, {
  String? at,
}) async {
  final result = await Process.run(
    'git',
    [
      '-C',
      repository,
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      ...args,
    ],
    environment: {
      ...scratchGit,
      'GIT_AUTHOR_DATE': ?at,
      'GIT_COMMITTER_DATE': ?at,
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git ${args.join(' ')}: ${result.stderr}');
  }
  return '${result.stdout}'.trim();
}

/// Commits [message] on [branch] of [repository], made from the commit
/// checked out when it is new, at [at]: each of [files] written with its
/// text, or removed with null, and each of [moves] renamed, from its key
/// to its value, first. Returns the commit's hash.
Future<String> commitChanges(
  String repository,
  String message, {
  required String branch,
  required String at,
  Map<String, String?> files = const {},
  Map<String, String> moves = const {},
}) async {
  await gitIn(repository, ['checkout', '-q', '-B', branch]);
  for (final MapEntry(key: from, value: to) in moves.entries) {
    await Directory(
      '$repository/$to',
    ).parent.create(recursive: true);
    await gitIn(repository, ['mv', from, to]);
  }
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('$repository/$path');
    if (text == null) {
      await gitIn(repository, ['rm', '-q', path]);
    } else {
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
      await gitIn(repository, ['add', path]);
    }
  }
  await gitIn(repository, [
    'commit',
    '-q',
    '--allow-empty',
    '-m',
    message,
  ], at: at);
  return gitIn(repository, ['rev-parse', 'HEAD']);
}

/// [count] numbered lines, as `line 1` to `line 5`, each ended by a
/// newline, with [replaced] in place of the lines it numbers.
String numberedLines(int count, {Map<int, String> replaced = const {}}) => [
  for (var line = 1; line <= count; line++)
    '${replaced[line] ?? 'line $line'}\n',
].join();

/// A bare repository of its own, as GitHub keeps a PR's repository, gone
/// after the test or group that made it. Returns its path.
Future<String> bareRepository() async {
  final parent = await Directory('/dev/shm').createTemp('bare.');
  addTearDown(() => parent.delete(recursive: true));
  final path = '${parent.path}/rocket-sled.git';
  await Directory(path).create();
  await gitIn(path, ['init', '-q', '--bare']);
  return path;
}

/// Pushes [commit] of [repository] to [bare] as its ref [ref], as
/// `refs/heads/main` or GitHub's `refs/pull/7/head`.
Future<void> pushTo(
  String repository,
  String bare,
  String commit,
  String ref,
) => gitIn(repository, ['push', '-q', '--force', bare, '$commit:$ref']);
