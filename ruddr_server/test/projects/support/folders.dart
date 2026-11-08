import 'dart:io';

import 'package:test/test.dart';

import '../../chats/support/chat_world.dart' show scratchGit;

/// A folder named [name] in a scratch folder of its own, outside every git
/// repository, as a test run's folder may not be; gone after the test.
Future<String> scratchFolder(String name) async {
  final parent = await Directory('/dev/shm').createTemp('folders.');
  addTearDown(() => parent.delete(recursive: true));
  final folder = '${parent.path}/$name';
  await Directory(folder).create();
  return folder;
}

/// A git repository named [name] whose git directory is kept beside it,
/// in `git-data` (`git init --separate-git-dir`); gone after the test.
Future<String> separateGitRepository(String name) async {
  final repository = await scratchFolder(name);
  final gitDir = '${Directory(repository).parent.path}/git-data';
  final init = await Process.run('git', [
    'init',
    '-q',
    '--separate-git-dir=$gitDir',
    repository,
  ], environment: scratchGit);
  if (init.exitCode != 0) throw StateError('git init: ${init.stderr}');
  return repository;
}
