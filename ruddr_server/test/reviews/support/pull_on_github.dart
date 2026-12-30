import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/team_units.dart';
import 'package:test/test.dart' show addTearDown;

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
    required this.gh,
    required this.first,
    required this.main,
    required this.commits,
    required this.shape,
    required this.commitShapes,
    required this.checkout,
    required this.bare,
  });

  final DecisionWorld world;
  final FakeGitHub github;

  /// The gh GitHub's client asks for its login.
  final FakeGh gh;

  /// The coordinator whose chat opens the review.
  final Teammate first;

  /// Main's commit, and the branch's, oldest first.
  final String main;

  /// The PR's repository, its branch "brakes" checked out, and the bare
  /// one GitHub clones it from, where its head is pushed (S291).
  final String checkout;
  final String bare;
  final List<String> commits;

  /// The PR's head: the branch's last commit.
  String get head => commits.last;

  /// The PR as GitHub gives it while it's open, and its commits' list.
  final Map<String, Object?> shape;
  final List<Map<String, Object?>> commitShapes;

  /// Its review's page, once [open] opened it.
  late final int pageId;

  static const repository = 'acme/rocket-sled';
  static const number = 7;
  static const url = 'https://github.com/acme/rocket-sled/pull/7';

  /// Where its parts are read: `/repos/acme/rocket-sled`.
  static const api = '/repos/$repository';

  /// Its review's topic.
  static const topic = 'pr-rocket-sled-7';

  /// The last word of git's fetch of its code, by which a [HeldGit] holds
  /// or fails that fetch (S712).
  static const fetch = '+refs/heads/main:refs/ruddr/pull/7/base';

  /// GitHub's thread [id] on lib/sled.dart's line [line] of its head, its
  /// one comment [body] by [who], the PR's only one, as gh reads it.
  void threadOn({
    required int id,
    required String who,
    required String body,
    required int line,
  }) => github.putList('$api/pulls/$number/comments', [
    reviewCommentShape(
      id: id,
      review: 41,
      who: who,
      at: DateTime.utc(2026, 11, 29, 11),
      body: body,
      path: 'lib/sled.dart',
      line: line,
      commit: head,
      repository: repository,
      number: number,
    ),
  ], modified: DateTime.utc(2026, 11, 29, 12));

  /// The PR closed on GitHub at [at], [merged] or not, at its [head] when
  /// given, else at its first, as gh reads it from then on (S291).
  void closeOnGitHub({
    required DateTime at,
    required bool merged,
    String? head,
  }) => github.put('$api/pulls/$number', {
    ...shape,
    if (head != null)
      'head': {...shape['head']! as Map<String, Object?>, 'sha': head},
    'state': 'closed',
    'closed_at': gitHubTime(at),
    'merged_at': merged ? gitHubTime(at) : null,
    'merged': merged,
  }, modified: at);

  /// PR #[number] of the same repository, a second from the same branch,
  /// as GitHub gives it, its timeline, review comments and reviews empty;
  /// its review opened with `ruddr review open` on [first]'s chat beside
  /// this one's. Returns that review's page.
  Future<int> openAnother(int number) async {
    await pushTo(checkout, bare, head, 'refs/pull/$number/head');
    final modified = DateTime.utc(2026, 11, 29, 9);
    final url = 'https://github.com/$repository/pull/$number';
    github
      ..put('$api/pulls/$number', {
        ...shape,
        'number': number,
        'html_url': url,
      }, modified: modified)
      ..putList('$api/pulls/$number/commits', commitShapes, modified: modified)
      ..putList('$api/issues/$number/timeline', [], modified: modified)
      ..putList('$api/pulls/$number/comments', [], modified: modified)
      ..putList('$api/pulls/$number/reviews', [], modified: modified);
    await world.reviews.openFor(first.token, url);
    return (await world.pageRowsOf(
      first,
    )).singleWhere((page) => page.topic == 'pr-rocket-sled-$number').id!;
  }

  /// Opens its review with `ruddr review open`, on [first]'s chat.
  Future<void> open() async {
    await world.reviews.openFor(first.token, url);
    pageId = (await world.pageRowsOf(first)).single.id!;
  }

  /// What a device following its review is told: its snapshot, then each
  /// event, followed until the test ends, once it has its GitHub parts: an
  /// event's as they are first read, or its snapshot's, for a second device.
  Future<List<ReviewEvent>> readByDevice() async {
    final events = await world.reviewViewing(pageId);
    await until(
      () => events.any((event) => event.github != null),
      what: 'the review\'s GitHub parts',
    );
    return events;
  }
}

/// [PullOnGitHub] by [author], described [description], whose branch's
/// [commits] each change lib/sled.dart's lines as their map says, over
/// those before them, written an hour apart from 09:00 on 2026-11-29;
/// its decisions typing your notes into the agents with [typesNotes], and
/// reading the PR again every [pullEvery] when given; gh signed in as
/// [login]. With [onto], the PR goes onto that branch, which holds the
/// first [onto.holds] of [commits], as one retargeted there, in place of
/// main. Your git email is [email] in every folder, when given (S374), as
/// `user.email` gives it, none without; and the units a team's land made
/// of a commit are [teamUnits]', when given. The server's git is [git]
/// when given, as one that holds or fails its fetch
/// ([PullOnGitHub.fetch]), and with [wakes] the lines it writes for an
/// agent are typed in, as [DecisionWorld.start]'s. The file is [long] lines
/// before any commit's. The decisions go by [now], this PC's clock unless given.
Future<PullOnGitHub> pullOnGitHub(
  TestSessionBuilder sessionBuilder, {
  required String author,
  required String? description,
  required List<({String message, Map<int, String> lines})> commits,
  bool typesNotes = false,
  String login = 'you',
  Duration? pullEvery,
  ({String branch, int holds})? onto,
  String? email,
  TeamUnits? teamUnits,
  HeldGit? git,
  bool wakes = false,
  int long = 5,
  DateTime Function()? now,
}) async {
  final repository = await gitRepository(name: 'rocket-sled');
  final main = await commitChanges(
    repository,
    'chore: Lay the sled out',
    branch: 'main',
    at: '2026-11-29T08:00:00Z',
    files: {'lib/sled.dart': numberedLines(long)},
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
          'lib/sled.dart': numberedLines(long, replaced: {...lines}),
        },
      ),
    );
  }
  final bare = await bareRepository();
  await pushTo(repository, bare, main, 'refs/heads/main');
  await pushTo(repository, bare, shas.last, 'refs/pull/7/head');
  final held = onto?.holds ?? 0;
  final base = held == 0 ? main : shas[held - 1];
  if (onto != null) {
    await pushTo(repository, bare, base, 'refs/heads/${onto.branch}');
  }
  final gh = await FakeGh.make(token: 'gho_reviews');
  final github = await FakeGitHub.start(token: 'gho_reviews', login: login);
  final modified = DateTime.utc(2026, 11, 29, 9);
  const api = PullOnGitHub.api;
  final shape = {
    ...pullShape(
      repository: PullOnGitHub.repository,
      number: PullOnGitHub.number,
      title: 'Tune the sled\'s brakes',
      author: author,
      at: DateTime.utc(2026, 11, 29, 8, 30),
      body: description,
      head: shas.last,
      headRef: 'brakes',
      base: base,
      baseRef: onto?.branch ?? 'main',
      cloneUrl: bare,
      association: 'MEMBER',
    ),
    'commits': shas.length - held,
    'changed_files': 1,
  };
  final commitShapes = [
    for (final (index, sha) in shas.indexed)
      if (index >= held)
        pullCommitShape(
          sha,
          parent: index == 0 ? main : shas[index - 1],
          message: commits[index].message,
          author: author,
          at: DateTime.utc(2026, 11, 29, 9 + index),
        ),
  ];
  github
    ..put('$api/pulls/7', shape, modified: modified)
    ..putList('$api/pulls/7/commits', commitShapes, modified: modified)
    ..putList('$api/issues/7/timeline', [], modified: modified)
    ..putList('$api/pulls/7/comments', [], modified: modified)
    ..putList('$api/pulls/7/reviews', [], modified: modified);
  // Its review closes as its case ends, once its world's server has
  // stopped, as a merged PR leaves it (L425): a file's cases share one
  // database, and the server a later case starts follows every review
  // left open, its clone fetched again, at that case's pace. Registered
  // before the world, so it runs after the world's own teardown.
  addTearDown(() => closeReviewsOf(sessionBuilder, [PullOnGitHub.url]));
  final world = await DecisionWorld.start(
    sessionBuilder,
    github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
    typesNotes: typesNotes,
    pullEvery: pullEvery,
    git: git?.git ?? 'git',
    // Git's configuration from its environment, which every folder's
    // reads take.
    gitEnvironment: {
      ...?git?.environment,
      if (email != null) ...{
        'GIT_CONFIG_COUNT': '1',
        'GIT_CONFIG_KEY_0': 'user.email',
        'GIT_CONFIG_VALUE_0': email,
      },
    },
    teamUnits: teamUnits,
    wakes: wakes,
    now: now,
  );
  return PullOnGitHub._(
    world: world,
    github: github,
    gh: gh,
    first: await world.coordinatorOf('desk'),
    main: main,
    commits: shas,
    shape: shape,
    commitShapes: commitShapes,
    checkout: repository,
    bare: bare,
  );
}

/// Closes each review of the PRs at [urls] left open, as its PR merged.
Future<void> closeReviewsOf(
  TestSessionBuilder sessionBuilder,
  Iterable<String> urls,
) async {
  final session = sessionBuilder.build();
  final open = await Review.db.find(
    session,
    where: (t) => t.url.inSet({...urls}) & t.closed.equals(null),
  );
  await Review.db.update(session, [
    for (final row in open) row.copyWith(closed: ReviewClose.merged),
  ]);
}
