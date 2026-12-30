import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// A clone keeps each commit a force push replaced (S863), which its review's
/// History shows and no ref holds: git drops none by itself, and what makes its
/// packs one takes them along.
void main() {
  late String repository;
  late String github;
  late String clone;
  late String main;
  late ReviewGit git;

  setUp(() async {
    repository = await gitRepository(name: 'sleds');
    main = await commitChanges(
      repository,
      'chore: Lay the sleds out',
      branch: 'main',
      at: '2026-12-01T08:00:00Z',
      files: {'brakes.txt': 'none\n'},
    );
    github = await bareRepository();
    clone = await bareRepository();
    git = ReviewGit(environment: scratchGit);
  });

  /// Pushes [brakes] as PR #7's one commit, over the one before by force, and
  /// fetches it into the clone; returns the commit (mechanics only).
  Future<String> pushedOver(String brakes) async {
    await gitIn(repository, ['checkout', '-q', '--detach', main]);
    final head = await commitChanges(
      repository,
      'feat: Tune the brakes',
      branch: 'brakes-$brakes',
      at: '2026-12-01T09:00:00Z',
      files: {'brakes.txt': '$brakes\n'},
    );
    await pushTo(repository, github, head, 'refs/pull/7/head');
    await git.fetch(
      clone,
      github,
      ['+refs/pull/7/head:refs/ruddr/pull/7/head'],
      gh: 'gh',
      counted: (_) {},
    );
    return head;
  }

  test(
    'Given a clone where git would tidy from its second pack on, and drop at once what no ref holds, with PR #7\'s commit "soft" fetched, '
    'when "hard" is pushed over it by force and fetched, '
    'then "soft" is there still.',
    () async {
      for (final (name, value) in [
        ('gc.autoPackLimit', '1'),
        ('gc.autoDetach', 'false'),
        ('gc.pruneExpire', 'now'),
      ]) {
        await gitIn(clone, ['config', name, value]);
      }
      final soft = await pushedOver('soft');
      await pushedOver('hard');

      expect(await gitIn(clone, ['show', '$soft:brakes.txt']), 'soft');
    },
  );

  test(
    'Given a clone with PR #7\'s commits "soft", "hard" and "harder" fetched, each pushed over the one before by force, a pack each, '
    'when it\'s packed, '
    'then it holds one pack, and all three in it.',
    () async {
      final commits = [
        for (final brakes in ['soft', 'hard', 'harder'])
          await pushedOver(brakes),
      ];
      final before = await git.piecesIn(clone);
      await git.pack(clone);
      final after = await git.piecesIn(clone);
      final brakes = [
        for (final commit in commits)
          await gitIn(clone, ['show', '$commit:brakes.txt']),
      ];

      expect((before.packs, after), (3, (loose: 0, packs: 1)));
      expect(brakes, ['soft', 'hard', 'harder']);
    },
  );
}
