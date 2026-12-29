import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:ruddr_server/src/units/tries.dart';

import '../../hc/support/waits.dart' show until;
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../support/executables.dart' show writeExecutable;
import '../../support/put_executables.dart' show putExecutable;
import '../../team/support/team_support.dart';
import 'land_pulls.dart';
import 'stand_in_gh.dart';
import 'unit_world.dart' show HeldTimers, UnitWorld, briefOf;

/// A team whose project app runs its members' tests on GitHub, by its
/// workflow `try.yml` (S679; mechanics only): [PullLands]' team, its
/// repository's `origin` GitHub's `owner/app`, kept in a bare one here,
/// which notes each push it takes, and its units' clock and timers held.
final class TryTeam {
  TryTeam._(this.lands, this._sessionBuilder);

  final PullLands lands;
  final TestSessionBuilder _sessionBuilder;

  UnitWorld get world => lands.pool.world;
  StandInGh get gh => lands.gh;
  HeldTimers get timers => lands.timers;
  Teammate get coordinator => lands.pool.coordinator;
  Teammate get implementer => lands.pool.implementer;
  Teammate get reviewer => lands.pool.reviewer;

  /// GitHub's repository, as the project's folder names it.
  static const address = 'https://github.com/owner/app.git';

  /// Starts it, its settings' line for project app's tries [tries], main
  /// holding [committed]'s files, each of [passed] passed as
  /// [PullLands.start]'s, its units' clock [now], and its patches'
  /// migrations made again in [remakes].
  static Future<TryTeam> start(
    TestSessionBuilder sessionBuilder, {
    required String tries,
    required Map<String, String> committed,
    Map<String, Map<String, String>> passed = const {},
    DateTime Function()? now,
    MigrationRemakes? remakes,
  }) async {
    final lands = await PullLands.start(
      sessionBuilder,
      projects: (_) =>
          '''
projects:
  app:
    branch: main
    push: [main]
    $tries
''',
      passed: passed,
      committed: committed,
      now: now,
      remakes: remakes,
    );
    final team = TryTeam._(lands, sessionBuilder);
    await team._config(['remote.origin.url', address]);
    await team._config(['url.${lands.remote}.insteadOf', address]);
    await putExecutable(
      '${lands.remote}/hooks/post-receive',
      '#!/bin/sh\ncat >> "\$GIT_DIR/received"\n',
    );
    return team;
  }

  Future<void> _config(List<String> args) => world.git(
    world.repositoryOf(coordinator),
    ['config', ...args],
  );

  /// An address nothing answers at, which git finds GitHub at while it's
  /// lost.
  static const _nowhere = 'url.https://127.0.0.1:1/.insteadOf';

  /// Loses the connection to GitHub, for git, and for gh too unless [gh]
  /// keeps it, until [online].
  Future<void> offline({bool gh = true}) async {
    await _config(['--unset', 'url.${lands.remote}.insteadOf']);
    await _config([_nowhere, 'https://github.com/']);
    if (gh) await this.gh.offline();
  }

  /// Finds the connection to GitHub again.
  Future<void> online() async {
    await _config(['--unset', _nowhere]);
    await _config(['url.${lands.remote}.insteadOf', address]);
    await gh.online();
  }

  /// Has the repository's push hook refuse a commit whose files hold
  /// [word].
  void refuses(String word) => writeExecutable(
    '${world.repositoryOf(coordinator)}/.git/hooks/pre-push',
    '''
#!/bin/sh
while read -r _ sha name _; do
  if git grep -q '$word' "\$sha"; then
    echo "pre-push: refused: \$name holds a private word" >&2
    exit 1
  fi
done
''',
  );

  /// Has GitHub refuse each push of a branch, saying [words].
  void gitHubRefuses(String words) => writeExecutable(
    '${lands.remote}/hooks/pre-receive',
    '#!/bin/sh\necho "$words" >&2\nexit 1\n',
  );

  /// Holds each push of a branch as GitHub takes it, until [letPushes],
  /// which then refuses it, saying [refusing], when given.
  void holdPushes({String? refusing}) {
    File('${lands.remote}/held').createSync();
    writeExecutable(
      '${lands.remote}/hooks/pre-receive',
      '#!/bin/sh\ntouch "\$GIT_DIR/coming"\n'
          'while [ -f "\$GIT_DIR/held" ]; do sleep 0.05; done\n'
          '${refusing == null ? '' : 'echo "$refusing" >&2\nexit 1\n'}',
    );
  }

  /// Waits until a push is held by [holdPushes].
  Future<void> pushHeld() => until(
    () => File('${lands.remote}/coming').existsSync(),
    what: 'a push to be on its way',
  );

  /// Waits until GitHub holds [branch] no more, its push taken before.
  Future<void> gone(String branch) => until(
    () => pushesOf(branch).lastOrNull == 'gone',
    what: '$branch to be gone',
  );

  /// Lets the pushes held by [holdPushes] through, or refuses
  /// them, as it was told.
  void letPushes() => File('${lands.remote}/held').deleteSync();

  /// A folder of its own for a member, [name], a worktree of the project's
  /// repository at main, with [files] written in it; those of [told] git is
  /// told of, by `git add -N`.
  Future<String> folder(
    String name, {
    Map<String, String> files = const {},
    List<String> told = const [],
  }) async {
    final repository = world.repositoryOf(coordinator);
    final folder = '${Directory(repository).parent.path}/$name';
    await world.git(repository, ['worktree', 'add', '-q', '--detach', folder]);
    await write(folder, files);
    if (told.isNotEmpty) await world.git(folder, ['add', '-N', ...told]);
    return folder;
  }

  /// Has the implementer hand unit [name] in with a patch at main that
  /// writes [files], main taking [meanwhile]'s once that patch is made,
  /// and waits till the reviewer has it to review, in the worktree Ruddr
  /// made of it. Returns that worktree.
  Future<String> inReview(
    String name,
    Map<String, String> files, {
    Map<String, String> meanwhile = const {},
  }) async {
    await world.units.add(
      coordinator.token,
      member: 'server-implementer',
      brief: briefOf(name, 'Reviewed'),
    );
    await world.watchWith(implementer, 'unit $name is yours');
    final patch = await world.patchWriting(coordinator, files);
    if (meanwhile.isNotEmpty) {
      await world.commitWriting(coordinator, meanwhile);
    }
    await world.units.done(implementer.token, name, patch, '');
    await world.endTurn(implementer);
    await world.watchWith(reviewer, 'unit $name to review, round 1');
    return world.units.worktrees.pathOf(world.repositoryOf(coordinator), name);
  }

  /// Writes [files], each its path and its text, in [folder].
  Future<void> write(String folder, Map<String, String> files) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      final file = File('$folder/$path');
      await file.create(recursive: true);
      await file.writeAsString(text);
    }
  }

  /// The tries as their rows hold them, the first asked first.
  Future<List<UnitTry>> rows() => UnitTry.db.find(
    _sessionBuilder.build(),
    orderBy: (t) => t.id,
  );

  /// The branches GitHub holds but main, by their names.
  Future<List<String>> branches() async => [
    for (final name in (await world.git(lands.remote, [
      'for-each-ref',
      '--format=%(refname:lstrip=2)',
      'refs/heads',
    ])).split('\n'))
      if (name.isNotEmpty && name != 'main') name,
  ];

  /// The pushes GitHub took of [branch], in their order: `made`, or `gone`
  /// for the one that took it away.
  List<String> pushesOf(String branch) {
    final received = File('${lands.remote}/received');
    if (!received.existsSync()) return const [];
    return [
      for (final line in received.readAsLinesSync())
        if (line.split(' ') case [
          _,
          final to,
          final name,
        ] when name == 'refs/heads/$branch')
          RegExp(r'^0+$').hasMatch(to) ? 'gone' : 'made',
    ];
  }

  /// Has GitHub start run [run] for [branch], as its push does, with its
  /// jobs as [jobs] gives them and, when given, its [conclusion] and its
  /// [failedSteps], as [StandInGh.jobsOf] says each.
  Future<void> runs(
    String branch, {
    required String run,
    required Map<String, String> jobs,
    String? conclusion,
    Map<String, String?> failedSteps = const {},
  }) async {
    await gh.startedBy(
      await lands.headOf(branch),
      run: run,
      workflow: 'try.yml',
    );
    await gh.jobsOf(
      run,
      jobs,
      conclusion: conclusion,
      failedSteps: failedSteps,
    );
  }

  /// Ends run [run], its report [report], each file its path and its text.
  Future<void> ends(String run, {required Map<String, String> report}) async {
    await gh.jobsOf(run, {'deal': 'pass', 'app 1': 'pass', 'result': 'pass'});
    await gh.artifactOf(run, 'try-result', report);
  }

  /// A minute passes: the tries' looks run, and what they start ends.
  Future<void> aMinutePasses() async {
    timers.fireFor(Tries.lookEvery);
    await world.tries.idle;
    await world.units.lands;
  }

  /// A minute passes, and the download of a report it starts is on its way,
  /// the [count]th asked for (L590).
  Future<void> aReportStarts({int count = 1}) async {
    timers.fireFor(Tries.lookEvery);
    await gh.downloadsStarted(count);
  }

  /// Waits until GitHub took [branch]'s push (mechanics only).
  Future<void> pushed(String branch) => until(
    () => pushesOf(branch).isNotEmpty,
    what: '$branch to be pushed',
  );

  /// The fired wakes typed into [teammate], each with the lines under it,
  /// once one was.
  Future<List<String>> told(Teammate teammate) async {
    await world.watchWith(teammate, 'wake w');
    return [
      for (final lines in world.watchesOf(teammate))
        if (lines.first.startsWith('wake w')) lines.join('\n'),
    ];
  }
}

/// The number a try's call printed, as `try 12 · …`.
int numberIn(String printed) =>
    int.parse(RegExp(r'^try (\d+) · ').firstMatch(printed)![1]!);

/// What a try whose [tests] all passed leaves as its `result.json`.
String passedWith({required int tests}) => jsonEncode({
  'passed': true,
  'tests': tests,
  'failed': const <Object?>[],
  'unfinished': const <Object?>[],
  'outside': const <Object?>[],
});
