import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/units/team_units.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../chats/support/model_world.dart';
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
/// commit writes [writes], each file's text by its path, over main, or, for
/// one stacked on another, over the head of PR [over], and it goes into main,
/// or [into] another branch, there once it's named; its branch is in [fork], as
/// `tove/harbor`, or in harbor itself with none, named [branch] there, or
/// `pr-<number>`, as the project's folder has it; GitHub
/// lists its files as [listed], else each written file with its lines
/// added; and its [timeline], its head's check [runs] and commit
/// [statuses], and its [reviews], each in GitHub's shape. Issues are [linked] to it
/// by hand on GitHub, each as `harbor-dev/harbor#5`, beside those its description
/// closes (S1027).
final class HarborPull {
  const HarborPull(
    this.number, {
    required this.title,
    required this.author,
    required this.association,
    this.fork,
    this.branch,
    this.draft = false,
    this.requested = const [],
    this.teams = const [],
    this.body,
    required this.at,
    this.writes = const {'lib/dock.dart': 'moor\n'},
    this.over,
    this.into = 'main',
    this.listed,
    this.timeline = const [],
    this.runs = const [],
    this.statuses = const [],
    this.reviews = const [],
    this.linked = const [],
  });

  final int number;
  final String title;
  final String author;
  final String association;
  final String? fork;
  final String? branch;
  final bool draft;
  final List<String> requested;
  final List<String> teams;
  final String? body;
  final DateTime at;
  final Map<String, String> writes;
  final int? over;
  final String into;
  final List<Map<String, Object?>>? listed;
  final List<Map<String, Object?>> timeline;
  final List<Map<String, Object?>> runs;
  final List<Map<String, Object?>> statuses;
  final List<Map<String, Object?>> reviews;
  final List<String> linked;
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
    required this.models,
    required this.github,
    required this.gh,
    required this.checkout,
    required this.bare,
    required this.main,
    required this.projectId,
    required this._gitHubNow,
  });

  final DecisionWorld world;

  /// The chats' models over [world], as `run` wires them, when it was made
  /// with them.
  final ModelWorld? models;
  final FakeGitHub github;

  /// The gh GitHub's client asks for its login.
  final FakeGh gh;

  /// The project's folder, and the bare repository GitHub clones it from.
  final String checkout;
  final String bare;

  /// Main's commit.
  final String main;
  final int projectId;

  /// The clock GitHub's client goes by, a restart's too.
  final DateTime Function() _gitHubNow;

  static const repository = 'harbor-dev/harbor';

  /// Another repository on GitHub, which the project's folder can name in
  /// place of [repository] ([remoteNames]).
  static const other = 'sam/harbor';
  static const api = '/repos/$repository';

  /// Each PR's head, by its number, as [put] committed it.
  final heads = <int, String>{};

  /// The open PRs' entries of GitHub's lists, by their repositories, then
  /// by their numbers.
  final _listed = <String, Map<int, Map<String, Object?>>>{};

  /// The bare repository GitHub clones [other] from, once it holds a PR.
  String? _otherBare;

  /// Puts [pulls] on GitHub among the open PRs of [repository], harbor's
  /// unless given, the list last updated at [updated]: each PR's branch
  /// committed and pushed as GitHub's `refs/pull/{n}/head`, and its parts
  /// put, its own read and its commits' as its review reads them (S567)
  /// among them. [heads] and that ref have the last one put of a number.
  Future<void> put(
    List<HarborPull> pulls, {
    required DateTime updated,
    String repository = HarborPulls.repository,
  }) async {
    final api = '/repos/$repository';
    final bare = repository == other
        ? _otherBare ??= await bareRepository()
        : this.bare;
    if (repository == other) {
      await pushTo(checkout, bare, main, 'refs/heads/main');
    }
    final listed = _listed[repository] ??= {};
    for (final pull in pulls) {
      final onto = heads[pull.over] ?? main;
      await gitIn(checkout, ['checkout', '-q', onto]);
      final head = await commitChanges(
        checkout,
        'feat: ${pull.title}',
        branch: 'pr-${pull.number}',
        at: gitHubTime(pull.at),
        files: pull.writes,
      );
      heads[pull.number] = head;
      await pushTo(checkout, bare, head, 'refs/pull/${pull.number}/head');
      if (pull.into != 'main') {
        await pushTo(checkout, bare, onto, 'refs/heads/${pull.into}');
      }
      listed[pull.number] = {
        'linked_issues': pull.linked,
        ...listedPullShape(
          repository: repository,
          number: pull.number,
          title: pull.title,
          author: pull.author,
          association: pull.association,
          headRepository: pull.fork ?? repository,
          at: pull.at,
          updated: updated,
          draft: pull.draft,
          requested: pull.requested,
          teams: pull.teams,
          body: pull.body,
          head: head,
          headRef: pull.branch ?? 'pr-${pull.number}',
          base: pull.into == 'main' ? main : onto,
          baseRef: pull.into,
          cloneUrl: bare,
        ),
      };
      final number = pull.number;
      github
        ..put('$api/pulls/$number', listed[number]!, modified: updated)
        ..putList('$api/pulls/$number/commits', [
          {
            'sha': head,
            'parents': [
              {'sha': onto},
            ],
            'commit': {
              'message': 'feat: ${pull.title}',
              'author': {'name': pull.author, 'date': gitHubTime(pull.at)},
            },
          },
        ], modified: updated)
        ..putList('$api/pulls/$number/comments', [], modified: updated)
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
        ..putCheckRuns(
          '$api/commits/$head/check-runs',
          pull.runs,
          modified: updated,
        )
        ..put('$api/commits/$head/status?per_page=100', {
          'state': 'success',
          'sha': head,
          'statuses': pull.statuses,
        }, modified: updated);
    }
    _putList(repository, updated);
  }

  /// Puts open PRs [numbers] on GitHub at once, among harbor's others, each
  /// "Mend pier" and its number, by tove, a CONTRIBUTOR, opened and last
  /// updated a minute before the next, the last at [updated], its one commit
  /// writing a file of its own, its one check, "test", passed (S720): for a
  /// repository with hundreds, which [put] would take minutes for.
  Future<void> putMany(
    Iterable<int> numbers, {
    required DateTime updated,
  }) async {
    final importing = await Process.start(
      'git',
      ['fast-import', '--quiet', '--force'],
      workingDirectory: bare,
      environment: scratchGit,
    );
    for (final number in numbers) {
      importing.stdin.write(
        'commit refs/pull/$number/head\n'
        'committer Tove <tove@example.com> '
        '${updated.millisecondsSinceEpoch ~/ 1000} +0000\n'
        'data 4\nfeat\n'
        'from $main\n'
        'M 100644 inline lib/pier_$number.dart\n'
        'data 5\nmoor\n\n',
      );
    }
    await importing.stdin.close();
    final said = await importing.stderr.transform(utf8.decoder).join();
    if (await importing.exitCode != 0) throw StateError(said);
    final refs = await gitIn(bare, [
      'for-each-ref',
      '--format=%(refname) %(objectname)',
      'refs/pull',
    ]);
    for (final line in refs.trim().split('\n')) {
      final [ref, head] = line.split(' ');
      heads[int.parse(ref.split('/')[2])] = head;
    }
    final listed = _listed[repository] ??= {};
    for (final (at, number) in numbers.toList().reversed.indexed) {
      final moved = updated.subtract(Duration(minutes: at));
      listed[number] = listedPullShape(
        repository: repository,
        number: number,
        title: 'Mend pier $number',
        author: 'tove',
        association: 'CONTRIBUTOR',
        at: moved,
        updated: moved,
        head: heads[number]!,
        headRef: 'pier-$number',
        base: main,
        baseRef: 'main',
        cloneUrl: bare,
      );
      github
        ..putList('$api/issues/$number/timeline', [], modified: moved)
        ..putList('$api/pulls/$number/files', [
          pullFileShape('lib/pier_$number.dart', added: 1),
        ], modified: moved)
        ..putList('$api/pulls/$number/reviews', [], modified: moved)
        ..putCheckRuns('$api/commits/${heads[number]}/check-runs', [
          checkRunShape('test', conclusion: 'success', completed: moved),
        ], modified: moved);
    }
    _putList(repository, updated);
  }

  /// Harbor's open PR [number] has the title [title] on GitHub from
  /// [updated] on, nothing else of it moved (S720).
  void rename(int number, String title, {required DateTime updated}) {
    final listed = _listed[repository]!;
    listed[number] = {
      ...listed[number]!,
      'title': title,
      'updated_at': gitHubTime(updated),
    };
    _putList(repository, updated);
  }

  /// PR [number]'s head's check runs on GitHub are [runs] now, last updated
  /// at [updated] (S698).
  void putRuns(
    int number,
    List<Map<String, Object?>> runs, {
    required DateTime updated,
  }) => github.putCheckRuns(
    '$api/commits/${heads[number]}/check-runs',
    runs,
    modified: updated,
  );

  /// [branch]'s commits on GitHub are [commits], the newest first, each by its sha
  /// with its parents and its check runs, last updated at [updated] (S970).
  void putBase(
    String branch,
    List<({String sha, List<String> parents, List<Map<String, Object?>> runs})>
    commits, {
    required DateTime updated,
  }) {
    github.putBranch(repository, branch, [
      for (final (:sha, :parents, runs: _) in commits)
        (sha: sha, parents: parents),
    ]);
    for (final (:sha, parents: _, :runs) in commits) {
      github
        ..putCheckRuns(
          '$api/commits/$sha/check-runs',
          runs,
          modified: updated,
        )
        ..put('$api/commits/$sha/status?per_page=100', {
          'state': 'success',
          'sha': sha,
          'statuses': const <Object?>[],
        }, modified: updated);
    }
  }

  /// Job [id]'s log on GitHub is [text] (S970).
  void putLog(int id, String text) =>
      github.putLog('$api/actions/jobs/$id/logs', text);

  /// The calls GitHub got for job [id]'s log, and for its file (S970).
  ({List<GitHubRequest> calls, List<GitHubRequest> files}) logReadsOf(int id) {
    final path = '$api/actions/jobs/$id/logs';
    return (
      calls: github.requestsOf(path),
      files: github.filesReadOf(path),
    );
  }

  /// What a device that opens the check of row [check] in review [pageId] is
  /// told, followed until the test or group ends, once it was told the check
  /// (S970).
  Future<List<ReviewCheckEvent>> openCheck(int pageId, String check) async {
    final events = <ReviewCheckEvent>[];
    final watching = world.reviews.watchCheck(pageId, check).listen(events.add);
    addTearDown(watching.cancel);
    await until(() => events.isNotEmpty, what: 'check $check');
    return events;
  }

  /// The reads GitHub got of the checks of PR [number]'s head, each page's
  /// of its check runs (S698).
  List<GitHubRequest> runsReadOf(int number) => [
    for (final request in github.requests)
      if (request.path.startsWith(
        '$api/commits/${heads[number]}/check-runs?',
      ))
        request,
  ];

  /// What a device that looks at PR [number]'s review is told, opened from
  /// its row, followed until the test or group ends, once its checks were
  /// read (S698).
  Future<List<ReviewEvent>> lookAt(int number) async {
    final page = await world.reviews.openPull(projectId, number);
    final events = await world.reviewViewing(page.id!, readsMoves: true);
    await until(
      () => events.any((event) => event.checks != null),
      what: '#$number\'s checks',
    );
    return events;
  }

  /// Harbor's PR [number] closed on GitHub, its list last updated at
  /// [updated].
  void close(int number, {required DateTime updated}) {
    _listed[repository]!.remove(number);
    _putList(repository, updated);
  }

  /// Harbor's PR [number] closed on GitHub at [at], [merged] or not, for
  /// its list and for its review's reads (S709).
  void closeWhole(int number, {required DateTime at, required bool merged}) {
    final shape = _listed[repository]![number]!;
    close(number, updated: at);
    github.put('$api/pulls/$number', {
      ...shape,
      'state': 'closed',
      'closed_at': gitHubTime(at),
      'merged_at': merged ? gitHubTime(at) : null,
      'merged': merged,
    }, modified: at);
  }

  /// Harbor's PR [number] goes into [branch], made at main's commit, since
  /// [at], its head as it was, for its list and for its review's reads (S970).
  Future<void> retarget(
    int number, {
    required String branch,
    required DateTime at,
  }) async {
    await pushTo(checkout, bare, main, 'refs/heads/$branch');
    final shape = _listed[repository]![number]!;
    final retargeted = {
      ...shape,
      'base': {...shape['base']! as Map<String, Object?>, 'ref': branch},
      'updated_at': gitHubTime(at),
    };
    _listed[repository]![number] = retargeted;
    _putList(repository, at);
    github.put('$api/pulls/$number', retargeted, modified: at);
  }

  void _putList(String repository, DateTime updated) {
    final listed = _listed[repository]!;
    github.putList('/repos/$repository/pulls', [
      for (final number in listed.keys.toList()..sort()) listed[number],
    ], modified: updated);
  }

  /// Puts [fork], your fork of harbor, with no open PR, on GitHub, its list
  /// last updated at [updated], and adds it to the project's folder as its
  /// remote [remote]; done once GitHub named the two (S673).
  Future<void> addFork(
    String fork, {
    required String remote,
    required DateTime updated,
  }) async {
    github
      ..putRepository(repository)
      ..putRepository(fork, parent: repository)
      ..putList('/repos/$fork/pulls', const [], modified: updated);
    await gitIn(checkout, [
      'remote',
      'add',
      remote,
      'https://github.com/$fork.git',
    ]);
    await world.projects.gitHubOf(projectId);
  }

  /// What a device watching the project's PRs is told, followed until the
  /// test or group ends, once its snapshot came, their first reading under
  /// way or not.
  Future<List<PullRequestEvent>> follow() async {
    final events = <PullRequestEvent>[];
    final watching = world.reviews.pullRequests(projectId).listen(events.add);
    addTearDown(watching.cancel);
    await until(() => events.isNotEmpty, what: 'harbor\'s snapshot');
    return events;
  }

  /// What a device watching the project's PRs is told, as [follow]'s, once
  /// their first reading ended.
  Future<List<PullRequestEvent>> watch() async {
    final events = await follow();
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

  /// What a device watching the PRs of the project, or of [project], is
  /// told (S672), followed until the test or group ends, once its snapshot
  /// came, whatever the read of GitHub its opening started does. A refusal
  /// of the watch goes in [refusals], when given, else fails the test.
  Future<List<PullRequestEvent>> watchShown({
    int? project,
    List<Object>? refusals,
  }) async {
    final events = <PullRequestEvent>[];
    final watching = world.reviews
        .pullRequests(project ?? projectId)
        .listen(events.add, onError: refusals?.add);
    addTearDown(watching.cancel);
    await until(
      () => events.any((event) => event.kind == PullRequestEventKind.snapshot),
      what: 'harbor\'s PRs shown',
    );
    return events;
  }

  /// Holds each of GitHub's answers from now on, as one slow to answer,
  /// until what it returns completes, or the test or group ends.
  Completer<void> holdGitHub() {
    final held = Completer<void>();
    addTearDown(() {
      if (!held.isCompleted) held.complete();
    });
    github.holdsAnswers = held.future;
    return held;
  }

  /// Puts issue [issue] of [repository], harbor's unless given, on GitHub,
  /// its number's, with [comments], oldest first, as an issue's glance reads
  /// them (S569), last modified at [modified].
  void putIssue(
    Map<String, Object?> issue, {
    List<Map<String, Object?>> comments = const [],
    required DateTime modified,
    String repository = HarborPulls.repository,
  }) {
    final api = '/repos/$repository';
    final number = issue['number']! as int;
    github
      ..put('$api/issues/$number', issue, modified: modified)
      ..putList('$api/issues/$number/comments', comments, modified: modified);
  }

  /// Puts issue [issue] of [repository], harbor's unless given, on GitHub with
  /// [comments], oldest first, for its list ([putRepoIssue]) and for its glance
  /// ([putIssue]) alike, last modified as it says it was updated (S986).
  void putIssueWhole(
    Map<String, Object?> issue, {
    List<Map<String, Object?>> comments = const [],
    String repository = HarborPulls.repository,
  }) {
    github.putRepoIssue(repository, issue, comments: comments);
    putIssue(
      issue,
      comments: comments,
      modified: DateTime.parse('${issue['updated_at']}'),
      repository: repository,
    );
  }

  /// What a device showing issue [number] at a glance is told (S569), of the
  /// repository the project reads, or of [repository] (S709),
  /// followed until the test or group ends, once its first glance came.
  Future<List<IssueGlance>> watchIssue(int number, {String? repository}) async {
    final glances = <IssueGlance>[];
    final watching = world.reviews
        .issue(projectId, number, repository: repository)
        .listen(glances.add);
    addTearDown(watching.cancel);
    await until(() => glances.isNotEmpty, what: 'harbor\'s #$number read');
    return glances;
  }

  /// Puts [issue] among harbor's issues on GitHub, as REST gives one, with
  /// [comments], oldest first, in place of what it held of it (S579): the
  /// issues' lists, their comments and GraphQL's open issues answer from
  /// them.
  void putRepoIssue(
    Map<String, Object?> issue, {
    List<Map<String, Object?>> comments = const [],
  }) => github.putRepoIssue(repository, issue, comments: comments);

  /// The project's folder names [repository] as its remote on GitHub from
  /// now on, in place of the one it named. Harbor's own stays beside it, which
  /// says the folder is the project's still: with [other] alone there, another
  /// repository has its place, and it waits for your yes (S837).
  Future<void> remoteNames(String repository) async {
    for (final (name, named) in [
      ('home', HarborPulls.repository),
      ('origin', repository),
    ]) {
      await gitIn(checkout, [
        'config',
        'remote.$name.url',
        'https://github.com/$named.git',
      ]);
    }
  }

  /// What a device watching the project's open issues is told (S579),
  /// followed until the test or group ends, once the read of GitHub its
  /// opening started ended.
  Future<List<IssuesEvent>> watchIssues() async {
    final events = <IssuesEvent>[];
    final watching = world.reviews.openIssues(projectId).listen(events.add);
    addTearDown(watching.cancel);
    await until(
      () => events.any((event) => event.kind == IssuesEventKind.reach),
      what: 'harbor\'s issues read',
    );
    return events;
  }

  /// What a device watching what you haven't posted in the project is told
  /// (S709), or in [every] project, followed until the test or group ends,
  /// once its snapshot came.
  Future<List<UnpostedEvent>> watchUnposted({bool every = false}) async {
    final events = <UnpostedEvent>[];
    final watching = world.reviews
        .unposted(every ? null : projectId)
        .listen(events.add);
    addTearDown(watching.cancel);
    await until(() => events.isNotEmpty, what: 'what you haven\'t posted');
    return events;
  }

  /// A second project named [name] on harbor's repository, in a checkout of
  /// its own: its id (S579). Its folder names that repository once the project
  /// is made, and it's done once the project reads it: a folder that names it
  /// before is a clone of harbor's, and so in harbor's project (S100).
  Future<int> projectOnRepository(String name) async {
    final folder = await _checkoutOf(name);
    final id = (await world.projects.make(folder, name: name)).id;
    await _remoteOf(folder, repository);
    await until(
      () async => (await world.projects.view(id)).gitHub == repository,
      what: '$name to read $repository',
    );
    return id;
  }

  /// A project named [name] on [repository], which no other is on, in a
  /// checkout of its own whose remote names it as the project is made: its id
  /// (S961).
  Future<int> projectOn(String repository, {required String name}) async {
    final folder = await _checkoutOf(name);
    await _remoteOf(folder, repository);
    return (await world.projects.make(folder, name: name)).id;
  }

  /// A checkout of its own for a project named [name], with no remote.
  Future<String> _checkoutOf(String name) async {
    final folder = await gitRepository(name: name);
    await commitChanges(
      folder,
      'chore: Lay the $name out',
      branch: 'main',
      at: '2026-12-01T08:00:00Z',
      files: {'lib/$name.dart': '$name\n'},
    );
    return folder;
  }

  /// [folder]'s remote origin is [repository] on GitHub from now on.
  Future<void> _remoteOf(String folder, String repository) => gitIn(folder, [
    'remote',
    'add',
    'origin',
    'https://github.com/$repository.git',
  ]);

  /// What a device that opens the project's open issues is told until the
  /// read of GitHub its opening started ends and #[number]'s row names PR
  /// #[pull], which its opening reads apart, as it leaves then (S579).
  Future<List<IssuesEvent>> issuesReadOnce({
    required int number,
    required int pull,
  }) async {
    final events = <IssuesEvent>[];
    final watching = world.reviews.openIssues(projectId).listen(events.add);
    try {
      await until(
        () =>
            events.any((event) => event.kind == IssuesEventKind.reach) &&
            events.any(
              (event) =>
                  event.kind == IssuesEventKind.changed &&
                  event.row!.number == number &&
                  event.row!.pulls.contains(pull),
            ),
        what: 'harbor\'s issues read, #$number naming PR #$pull',
      );
    } finally {
      await watching.cancel();
    }
    return events;
  }

  /// What a device watching the open issues of the project, or of
  /// [project], is told (S579), followed until the test or group ends,
  /// once its snapshot came, whatever the read of GitHub its opening
  /// started does.
  Future<List<IssuesEvent>> watchIssuesShown({int? project}) async {
    final events = <IssuesEvent>[];
    final watching = world.reviews
        .openIssues(project ?? projectId)
        .listen(events.add);
    addTearDown(watching.cancel);
    await until(
      () => events.any((event) => event.kind == IssuesEventKind.snapshot),
      what: 'harbor\'s issues shown',
    );
    return events;
  }

  /// Restarts the world's server as a new start does, on a new GitHub
  /// client, which has read no login yet (S579), on the clock the one
  /// before went by.
  Future<void> restart() => world.restart(
    github: clientOf(github, gh, now: _gitHubNow, log: <String>[]),
  );

  /// GitHub read again for the project's issues, as a device that opens
  /// them reads it, then leaves them: once [watching], another's watch,
  /// was told that read ended (S579).
  Future<void> readIssuesAgain(List<IssuesEvent> watching) async {
    int reaches() =>
        watching.where((event) => event.kind == IssuesEventKind.reach).length;
    final had = reaches();
    final opening = world.reviews.openIssues(projectId).listen((_) {});
    try {
      await until(() => reaches() > had, what: 'harbor\'s issues read again');
    } finally {
      await opening.cancel();
    }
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

/// Whether [events] told a device its PRs were read, since its last
/// snapshot (S672); false before one.
bool readHeld(List<PullRequestEvent> events) {
  final snapshot = events.lastIndexWhere(
    (event) => event.kind == PullRequestEventKind.snapshot,
  );
  return snapshot >= 0 &&
      events
          .skip(snapshot)
          .any((event) => event.kind == PullRequestEventKind.read);
}

/// The reach of the PRs that [events] last told (S672).
PullRequestEvent pullReachHeld(Iterable<PullRequestEvent> events) =>
    events.lastWhere((event) => event.kind == PullRequestEventKind.reach);

/// The issues' rows [events] hold, by their numbers: the snapshot's, then
/// each that changed, came or went (S579).
Map<int, IssueRow> issueRowsHeld(Iterable<IssuesEvent> events) {
  final rows = <int, IssueRow>{};
  for (final event in events) {
    switch (event) {
      case IssuesEvent(kind: IssuesEventKind.snapshot, rows: final snapshot?):
        rows
          ..clear()
          ..addAll({for (final row in snapshot) row.number: row});
      case IssuesEvent(kind: IssuesEventKind.changed, row: final row?):
        rows[row.number] = row;
      case IssuesEvent(kind: IssuesEventKind.removed, number: final number?):
        rows.remove(number);
      default:
    }
  }
  return rows;
}

/// The rows of what you haven't posted that [events] hold: the snapshot's,
/// then each that changed, came or went (S709).
List<UnpostedRow> unpostedHeld(Iterable<UnpostedEvent> events) {
  final rows = <String, UnpostedRow>{};
  for (final event in events) {
    switch (event) {
      case UnpostedEvent(
        kind: UnpostedEventKind.snapshot,
        rows: final snapshot?,
      ):
        rows
          ..clear()
          ..addAll({for (final row in snapshot) row.key: row});
      case UnpostedEvent(kind: UnpostedEventKind.changed, row: final row?):
        rows[row.key] = row;
      case UnpostedEvent(kind: UnpostedEventKind.removed, key: final key?):
        rows.remove(key);
      default:
    }
  }
  return [...rows.values];
}

/// The looks [events] last told, the snapshot's or a look's (S579).
IssueLooks looksHeld(Iterable<IssuesEvent> events) => [
  for (final event in events) ?event.looks,
].last;

/// The reach [events] last told (S579).
IssuesEvent reachHeld(Iterable<IssuesEvent> events) =>
    events.lastWhere((event) => event.kind == IssuesEventKind.reach);

/// [HarborPulls], its PRs read again every [pullEvery], an hour unless
/// given, so that no read comes but the first watch's, its chats starting
/// in [roles] when given, and with [typesNotes], what the decisions give
/// a chat typed into its agent, as [DecisionWorld.start] types it; with
/// [models], the chats' models over them too ([HarborPulls.models]); its
/// reviews reading code in [languages], none unless given, with no models;
/// its chats' pages read by what [pager] makes, when given; GitHub's client
/// on the clock [gitHubNow], the machine's unless given (S724); and its
/// decisions, with no models, on [now] and with their rows written through
/// [decisionSessions], as [DecisionWorld.start] takes them, running [git] when
/// given, their teams' units told by [teamUnits], when given, and with no models,
/// in [home], when given, where a chat of no project works (S1027).
Future<HarborPulls> harborPulls(
  TestSessionBuilder sessionBuilder, {
  Duration pullEvery = const Duration(hours: 1),
  Roles? roles,
  bool typesNotes = false,
  bool models = false,
  Languages languages = Languages.none,
  TranscriptPager Function(TranscriptAdapter adapter)? pager,
  DateTime Function() gitHubNow = DateTime.now,
  DateTime Function()? now,
  HeldGit? git,
  WithSession? decisionSessions,
  TeamUnits? teamUnits,
  String? home,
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
  // Each harbor's GitHub is a new one: the server's copy of its issues and
  // its PRs, kept by repository past each test's end, starts empty (S579;
  // S672).
  final session = sessionBuilder.build();
  const repositories = {HarborPulls.repository, HarborPulls.other};
  await PullCopy.db.deleteWhere(
    session,
    where: (t) => t.repository.inSet(repositories),
  );
  await IssueCopyComment.db.deleteWhere(
    session,
    where: (t) => t.repository.inSet(repositories),
  );
  await IssueCopy.db.deleteWhere(
    session,
    where: (t) => t.repository.inSet(repositories),
  );
  await IssueCopyRead.db.deleteWhere(
    session,
    where: (t) => t.repository.inSet(repositories),
  );
  final gh = await FakeGh.make(token: 'gho_harbor');
  final github = await FakeGitHub.start(token: 'gho_harbor', login: 'sam');
  addTearDown(github.close);
  final client = clientOf(github, gh, now: gitHubNow, log: <String>[]);
  const gitEnvironment = {
    'GIT_CONFIG_COUNT': '1',
    'GIT_CONFIG_KEY_0': 'user.name',
    'GIT_CONFIG_VALUE_0': 'Sam Reed',
  };
  final ModelWorld? modelWorld = models
      ? await ModelWorld.start(
          sessionBuilder,
          github: client,
          pullEvery: pullEvery,
          roles: roles,
          typesNotes: typesNotes,
          gitEnvironment: gitEnvironment,
          pager: pager,
        )
      : null;
  final world =
      modelWorld?.world ??
      await DecisionWorld.start(
        sessionBuilder,
        github: client,
        pullEvery: pullEvery,
        roles: roles,
        typesNotes: typesNotes,
        git: git?.git ?? 'git',
        gitEnvironment: {...gitEnvironment, ...?git?.environment},
        languages: languages,
        pager: pager,
        now: now,
        decisionSessions: decisionSessions,
        teamUnits: teamUnits,
        home: home,
      );
  // Before the world's stop, which waits for the git under way.
  if (git != null) addTearDown(git.release);
  final project = await world.projects.make(checkout, name: 'harbor');
  return HarborPulls._(
    world: world,
    models: modelWorld,
    github: github,
    gh: gh,
    checkout: checkout,
    bare: bare,
    main: main,
    projectId: project.id,
    gitHubNow: gitHubNow,
  );
}
