import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../reviews/support/review_repos.dart';
import '../../team/support/team_support.dart';
import 'fake_github.dart';
import 'pull_shapes.dart';

/// An open PR of harbor-dev/harbor, as a scenario puts it on a fake GitHub
/// (S556): [number] and [title] by [author], whose association with the
/// repository is [association], a [draft] or not, asking [requested] and
/// [teams] to review it, described by [body], opened [at]; its branch's one
/// commit over main writes [writes], each file's text by its path; GitHub
/// lists its files as [listed], else each written file with its lines
/// added; and its [timeline], its head's check [runs] and commit
/// [statuses], and its [reviews], each in GitHub's shape.
final class HarborPull {
  const HarborPull(
    this.number, {
    required this.title,
    required this.author,
    required this.association,
    this.draft = false,
    this.requested = const [],
    this.teams = const [],
    this.body,
    required this.at,
    this.writes = const {'lib/dock.dart': 'moor\n'},
    this.listed,
    this.timeline = const [],
    this.runs = const [],
    this.statuses = const [],
    this.reviews = const [],
  });

  final int number;
  final String title;
  final String author;
  final String association;
  final bool draft;
  final List<String> requested;
  final List<String> teams;
  final String? body;
  final DateTime at;
  final Map<String, String> writes;
  final List<Map<String, Object?>>? listed;
  final List<Map<String, Object?>> timeline;
  final List<Map<String, Object?>> runs;
  final List<Map<String, Object?>> statuses;
  final List<Map<String, Object?>> reviews;
}

/// Project harbor, whose folder is a repository with GitHub's
/// harbor-dev/harbor as its remote origin, main's commit writing
/// lib/dock.dart; GitHub as gh reads it, a fake signed in as sam, whose git
/// commits name Sam Reed, cloning the repository from a bare one of its
/// own; the server reading a watched project's PRs again every
/// [DecisionWorld]'s `pullEvery`. Its PRs are put with [put].
final class HarborPulls {
  HarborPulls._({
    required this.world,
    required this.github,
    required this.gh,
    required this.checkout,
    required this.bare,
    required this.main,
    required this.projectId,
  });

  final DecisionWorld world;
  final FakeGitHub github;

  /// The gh GitHub's client asks for its login.
  final FakeGh gh;

  /// The project's folder, and the bare repository GitHub clones it from.
  final String checkout;
  final String bare;

  /// Main's commit.
  final String main;
  final int projectId;

  static const repository = 'harbor-dev/harbor';
  static const api = '/repos/$repository';

  /// Each PR's head, by its number, as [put] committed it.
  final heads = <int, String>{};

  /// The open PRs' entries of GitHub's list, by their numbers.
  final _listed = <int, Map<String, Object?>>{};

  /// Puts [pulls] on GitHub among its open PRs, the list last updated at
  /// [updated]: each PR's branch committed and pushed as GitHub's
  /// `refs/pull/{n}/head`, and its parts put.
  Future<void> put(List<HarborPull> pulls, {required DateTime updated}) async {
    for (final pull in pulls) {
      await gitIn(checkout, ['checkout', '-q', main]);
      final head = await commitChanges(
        checkout,
        'feat: ${pull.title}',
        branch: 'pr-${pull.number}',
        at: gitHubTime(pull.at),
        files: pull.writes,
      );
      heads[pull.number] = head;
      await pushTo(checkout, bare, head, 'refs/pull/${pull.number}/head');
      _listed[pull.number] = listedPullShape(
        repository: repository,
        number: pull.number,
        title: pull.title,
        author: pull.author,
        association: pull.association,
        at: pull.at,
        updated: updated,
        draft: pull.draft,
        requested: pull.requested,
        teams: pull.teams,
        body: pull.body,
        head: head,
        headRef: 'pr-${pull.number}',
        base: main,
        baseRef: 'main',
        cloneUrl: bare,
      );
      final number = pull.number;
      github
        ..putList(
          '$api/issues/$number/timeline',
          pull.timeline,
          modified: updated,
        )
        ..putList(
          '$api/pulls/$number/files',
          pull.listed ??
              [
                for (final MapEntry(key: path, value: text)
                    in pull.writes.entries)
                  pullFileShape(path, added: '\n'.allMatches(text).length),
              ],
          modified: updated,
        )
        ..putList('$api/pulls/$number/reviews', pull.reviews, modified: updated)
        ..put('$api/commits/$head/check-runs?per_page=100', {
          'total_count': pull.runs.length,
          'check_runs': pull.runs,
        }, modified: updated)
        ..put('$api/commits/$head/status?per_page=100', {
          'state': 'success',
          'sha': head,
          'statuses': pull.statuses,
        }, modified: updated);
    }
    _putList(updated);
  }

  /// PR [number] closed on GitHub, its list last updated at [updated].
  void close(int number, {required DateTime updated}) {
    _listed.remove(number);
    _putList(updated);
  }

  void _putList(DateTime updated) => github.putList('$api/pulls', [
    for (final number in _listed.keys.toList()..sort()) _listed[number],
  ], modified: updated);

  /// What a device watching the project's PRs is told, followed until the
  /// test or group ends, once their first reading ended.
  Future<List<PullRequestEvent>> watch() async {
    final events = <PullRequestEvent>[];
    final watching = world.reviews.pullRequests(projectId).listen(events.add);
    addTearDown(watching.cancel);
    await until(
      () => events.any((event) => event.kind == PullRequestEventKind.read),
      what: 'harbor\'s PRs read',
    );
    return events;
  }

  /// What a device that opens the project's PRs is told until their
  /// reading ends, as it leaves then, so the next one to open them reads
  /// them again.
  Future<List<PullRequestEvent>> readOnce() async {
    final events = <PullRequestEvent>[];
    final watching = world.reviews.pullRequests(projectId).listen(events.add);
    try {
      await until(
        () => events.any((event) => event.kind == PullRequestEventKind.read),
        what: 'harbor\'s PRs read',
      );
    } finally {
      await watching.cancel();
    }
    return events;
  }

  /// What a device watching the project's Collaborators list is told,
  /// followed until the test or group ends, once its first list came.
  Future<List<CollaboratorsEvent>> watchList() async {
    final lists = <CollaboratorsEvent>[];
    final watching = world.reviews.collaborators(projectId).listen(lists.add);
    addTearDown(watching.cancel);
    await until(() => lists.isNotEmpty, what: 'harbor\'s list');
    return lists;
  }
}

/// The rows [events] hold, by their PRs' numbers: the snapshot's, then
/// each that changed, came or went.
Map<int, PullRequestRow> rowsHeld(Iterable<PullRequestEvent> events) {
  final rows = <int, PullRequestRow>{};
  for (final event in events) {
    switch (event) {
      case PullRequestEvent(
        kind: PullRequestEventKind.snapshot,
        rows: final snapshot?,
      ):
        rows
          ..clear()
          ..addAll({for (final row in snapshot) row.number: row});
      case PullRequestEvent(
        kind: PullRequestEventKind.changed,
        row: final row?,
      ):
        rows[row.number] = row;
      case PullRequestEvent(
        kind: PullRequestEventKind.removed,
        number: final number?,
      ):
        rows.remove(number);
      default:
    }
  }
  return rows;
}

/// [HarborPulls], its PRs read again every [pullEvery], an hour unless
/// given, so that no read comes but the first watch's.
Future<HarborPulls> harborPulls(
  TestSessionBuilder sessionBuilder, {
  Duration pullEvery = const Duration(hours: 1),
}) async {
  final checkout = await gitRepository(name: 'harbor');
  final main = await commitChanges(
    checkout,
    'chore: Lay the harbor out',
    branch: 'main',
    at: '2026-12-01T08:00:00Z',
    files: {'lib/dock.dart': 'dock\n'},
  );
  await gitIn(checkout, [
    'remote',
    'add',
    'origin',
    'https://github.com/${HarborPulls.repository}.git',
  ]);
  final bare = await bareRepository();
  await pushTo(checkout, bare, main, 'refs/heads/main');
  final gh = await FakeGh.make(token: 'gho_harbor');
  final github = await FakeGitHub.start(token: 'gho_harbor', login: 'sam');
  addTearDown(github.close);
  final world = await DecisionWorld.start(
    sessionBuilder,
    github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
    pullEvery: pullEvery,
    gitEnvironment: const {
      'GIT_CONFIG_COUNT': '1',
      'GIT_CONFIG_KEY_0': 'user.name',
      'GIT_CONFIG_VALUE_0': 'Sam Reed',
    },
  );
  final project = await world.projects.make(checkout, name: 'harbor');
  return HarborPulls._(
    world: world,
    github: github,
    gh: gh,
    checkout: checkout,
    bare: bare,
    main: main,
    projectId: project.id,
  );
}
