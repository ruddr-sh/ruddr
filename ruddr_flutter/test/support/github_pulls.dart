import 'dart:io';

import '../../../ruddr_server/test/support/github_stand_in.dart';
import 'checkout.dart';

/// Puts pull request [number] of [repository], as `harbor-dev/harbor`, on
/// [github], GitHub's stand-in (S618), open, titled [title], by [author],
/// whom GitHub calls [association] there: its one commit writes [text] in
/// place of [before] at [path]. [folder], a new one, is a checkout of
/// [repository] on main, its origin GitHub's own address, as a project of
/// yours on it has. Your login there is `you`.
Future<void> putPull(
  GitHubStandIn github, {
  required String folder,
  required String repository,
  required int number,
  required String title,
  required String author,
  required String association,
  required String path,
  required String before,
  required String text,
}) async {
  final git = Checkout(folder);
  await Directory(folder).create(recursive: true);
  await git(['init', '-q', '-b', 'main']);
  await git.write(path, before);
  final main = await git.commit('chore: Lay it out');
  await git(['checkout', '-q', '-b', 'pull']);
  await git.write(path, text);
  final head = await git.commit(title);
  final bare = await github.bareOf(repository);
  await git([
    'push',
    '-q',
    bare,
    'main:refs/heads/main',
    'pull:refs/pull/$number/head',
  ]);
  await git(['checkout', '-q', 'main']);
  await git(['branch', '-q', '-D', 'pull']);
  await git(['remote', 'add', 'origin', 'https://github.com/$repository.git']);

  const at = '2026-12-20T09:00:00Z';
  final pull = {
    'number': number,
    'title': title,
    'state': 'open',
    'draft': false,
    'body': '',
    'user': {'login': author, 'avatar_url': ''},
    'author_association': association,
    'created_at': at,
    'updated_at': at,
    'head': {
      'sha': head,
      'ref': 'pull',
      'repo': {'clone_url': bare},
    },
    'base': {
      'sha': main,
      'ref': 'main',
      'repo': {'clone_url': bare},
    },
  };
  final api = '/repos/$repository';
  for (final MapEntry(key: route, value: json) in {
    '/user': {'login': 'you'},
    '$api/pulls': [pull],
    '$api/pulls/$number': pull,
    '$api/pulls/$number/commits': <Object>[],
    '$api/pulls/$number/files': [
      {
        'filename': path,
        'status': 'modified',
        'additions': 1,
        'deletions': 1,
        'changes': 2,
      },
    ],
    '$api/pulls/$number/reviews': <Object>[],
    '$api/pulls/$number/comments': <Object>[],
    '$api/issues/$number/timeline': <Object>[],
    '$api/commits/$head/check-runs': {
      'total_count': 0,
      'check_runs': <Object>[],
    },
    '$api/commits/$head/status': {'statuses': <Object>[]},
  }.entries) {
    await github.put(route, json);
  }
}
