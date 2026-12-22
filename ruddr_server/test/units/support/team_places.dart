import 'dart:io';

import 'unit_world.dart';

/// The worktree [name] beside [repository], on [branch], a branch from
/// main, whose one commit, [message], writes [notes] as notes.txt; returns
/// its path (S134; mechanics only).
Future<String> worktreeWith(
  UnitWorld world,
  String repository, {
  required String name,
  required String branch,
  required String message,
  required String notes,
}) async {
  final worktree = '${Directory(repository).parent.path}/$name';
  await world.git(repository, [
    'worktree',
    'add',
    '-q',
    '-b',
    branch,
    worktree,
    'main',
  ]);
  await File('$worktree/notes.txt').writeAsString(notes);
  await world.git(worktree, ['commit', '-q', '-am', message]);
  return worktree;
}

/// The repository [name] beside [repository], one of its own, whose one
/// commit on main writes [notes] as notes.txt, and its remote, a bare
/// repository `<name>.git` beside it, its origin, holding that main;
/// returns both paths (S571; mechanics only).
Future<(String, String)> repositoryBeside(
  UnitWorld world,
  String repository, {
  required String name,
  required String notes,
}) async {
  final parent = Directory(repository).parent.path;
  final path = '$parent/$name';
  final remote = '$parent/$name.git';
  await world.git(parent, ['init', '-q', '-b', 'main', path]);
  await File('$path/notes.txt').writeAsString(notes);
  await world.git(path, ['add', 'notes.txt']);
  await world.git(path, ['commit', '-q', '-m', 'Notes']);
  await world.git(parent, ['init', '-q', '--bare', remote]);
  await world.git(path, ['remote', 'add', 'origin', remote]);
  await world.git(path, ['push', '-q', 'origin', 'main']);
  return (path, remote);
}
