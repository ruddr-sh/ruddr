import 'package:ruddr_server/src/generated/protocol.dart';

import '../../decisions/support/decision_world.dart';
import '../../github/support/fake_github.dart';
import '../../github/support/pull_shapes.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import 'review_repos.dart';

/// PR acme/rocket-sled#7 on a fake GitHub (S258), from its repository's
/// branch "brakes" onto main, whose one commit, "chore: Lay the sled out",
/// writes lib/sled.dart's five numbered lines; a coordinator's chat in
/// another folder opens its review. Its timeline, review comments and
/// reviews start empty, each a list the scenario puts in [github].
final class PullOnGitHub {
  PullOnGitHub._({
    required this.world,
    required this.github,
    required this.first,
    required this.main,
    required this.commits,
  });

  final DecisionWorld world;
  final FakeGitHub github;

  /// The coordinator whose chat opens the review.
  final Teammate first;

  /// Main's commit, and the branch's, oldest first.
  final String main;
  final List<String> commits;

  /// The PR's head: the branch's last commit.
  String get head => commits.last;

  /// Its review's page, once [open] opened it.
  late final int pageId;

  static const repository = 'acme/rocket-sled';
  static const number = 7;
  static const url = 'https://github.com/acme/rocket-sled/pull/7';

  /// Where its parts are read: `/repos/acme/rocket-sled`.
  static const api = '/repos/$repository';

  /// Its review's topic.
  static const topic = 'pr-rocket-sled-7';

  /// Opens its review with `ruddr review open`, on [first]'s chat.
  Future<void> open() async {
    await world.reviews.openFor(first.token, url);
    pageId = (await world.pageRowsOf(first)).single.id!;
  }

  /// What a device following its review is told: its snapshot, then each
  /// event, followed until the test ends, once a GitHub event came, as it
  /// does once its GitHub parts are first read.
  Future<List<ReviewEvent>> readByDevice() async {
    final events = await world.reviewViewing(pageId);
    await until(
      () => events.any((event) => event.kind == ReviewEventKind.github),
      what: 'the review\'s GitHub parts',
    );
    return events;
  }
}

/// [PullOnGitHub] by [author], described [description], whose branch's
/// [commits] each change lib/sled.dart's lines as their map says, over
/// those before them, written an hour apart from 09:00 on 2026-11-29;
/// its decisions typing your notes into the agents with [typesNotes]; gh
/// signed in as [login].
Future<PullOnGitHub> pullOnGitHub(
  TestSessionBuilder sessionBuilder, {
  required String author,
  required String? description,
  required List<({String message, Map<int, String> lines})> commits,
  bool typesNotes = false,
  String login = 'you',
}) async {
  final repository = await gitRepository(name: 'rocket-sled');
  final main = await commitChanges(
    repository,
    'chore: Lay the sled out',
    branch: 'main',
    at: '2026-11-29T08:00:00Z',
    files: {'lib/sled.dart': numberedLines(5)},
  );
  final lines = <int, String>{};
  final shas = <String>[];
  for (final (index, commit) in commits.indexed) {
    lines.addAll(commit.lines);
    shas.add(
      await commitChanges(
        repository,
        commit.message,
        branch: 'brakes',
        at: gitHubTime(DateTime.utc(2026, 11, 29, 9 + index)),
        files: {
          'lib/sled.dart': numberedLines(5, replaced: {...lines}),
        },
      ),
    );
  }
  final bare = await bareRepository();
  await pushTo(repository, bare, main, 'refs/heads/main');
  await pushTo(repository, bare, shas.last, 'refs/pull/7/head');
  final gh = await FakeGh.make(token: 'gho_reviews');
  final github = await FakeGitHub.start(token: 'gho_reviews', login: login);
  final modified = DateTime.utc(2026, 11, 29, 9);
  const api = PullOnGitHub.api;
  github
    ..put(
      '$api/pulls/7',
      pullShape(
        repository: PullOnGitHub.repository,
        number: PullOnGitHub.number,
        title: 'Tune the sled\'s brakes',
        author: author,
        at: DateTime.utc(2026, 11, 29, 8, 30),
        body: description,
        head: shas.last,
        headRef: 'brakes',
        base: main,
        baseRef: 'main',
        cloneUrl: bare,
      ),
      modified: modified,
    )
    ..putList('$api/pulls/7/commits', [
      for (final (index, sha) in shas.indexed)
        pullCommitShape(
          sha,
          parent: index == 0 ? main : shas[index - 1],
          message: commits[index].message,
          author: author,
          at: DateTime.utc(2026, 11, 29, 9 + index),
        ),
    ], modified: modified)
    ..putList('$api/issues/7/timeline', [], modified: modified)
    ..putList('$api/pulls/7/comments', [], modified: modified)
    ..putList('$api/pulls/7/reviews', [], modified: modified);
  final world = await DecisionWorld.start(
    sessionBuilder,
    github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
    typesNotes: typesNotes,
  );
  return PullOnGitHub._(
    world: world,
    github: github,
    first: await world.coordinatorOf('desk'),
    main: main,
    commits: shas,
  );
}
