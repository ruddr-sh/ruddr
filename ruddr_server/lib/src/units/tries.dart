import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;

import 'package:serverpod/serverpod.dart' show Column;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../projects/repositories.dart' show Repositories;
import '../projects/ruddr_folder.dart';
import '../serial.dart';
import '../team/team_service.dart';
import 'landing.dart';
import 'team_settings.dart' show LandTries;
import 'try_report.dart';
import 'units.dart';
import 'wakes.dart';
import 'word_list.dart';

/// The members' tests on GitHub's machines before a unit is handed in
/// (S679; team/p33 A), for a project whose settings name the workflow that
/// runs them ([LandTries]): `ruddr unit try <test files or folders…>`, from
/// a folder of its repository.
///
/// Each takes its folder's change as a unit's patch would, over its commit,
/// a unit's review worktree with the files its patch adds
/// ([Units.laidOutIn]), as one commit that names what to run, asks the
/// repository's push hook
/// what it holds, which refuses a private word before anything leaves this
/// machine, and pushes it as `try/<name>-<number>`, whose push starts the
/// workflow. The tries of a project hold no more of GitHub's machines
/// between them than its settings say, so a land's checks find the rest
/// free: one that finds too few free waits, the first asked first. Once a
/// run ended, its report is fetched into its folder's
/// `.ruddr/scratch/tries/<number>/`, its asker is woken with what it came
/// to ([Wakes.askTests]; [tryWords]), and its branch goes, whether or not
/// its report came (L590).
///
/// Each step is kept in its row ([UnitTry]) as it's done, and one that
/// can't reach GitHub is done again a minute later, so a lost connection,
/// or a restart, costs nothing, and no run is asked for twice: a branch
/// pushed already takes a second push of its commit as none.
final class Tries {
  Tries({
    required this.withSession,
    required this.team,
    required this.units,
    required this.wakes,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls (SPEC §20).
  final TeamService team;

  /// The units, whose teams' places and whose git and gh it runs with.
  final Units units;

  /// The agents' asks to be woken, one of which each try is.
  final Wakes wakes;

  final DateTime Function() _now;

  /// Makes the timer of the next look: [Timer.new]'s unless given.
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  Landing get _landing => units.landing;

  /// How often the tries are looked at, as a land's pull request is.
  static const lookEvery = Duration(minutes: 1);

  /// How long GitHub may take to list a try's run once its branch was
  /// pushed: past it, the try is told it never started.
  static const startWait = Duration(minutes: 10);

  /// How long after GitHub had a try's report a fetch of it that fails is
  /// taken again (L590): past it, the try ends without it.
  static const reportWait = Duration(minutes: 10);

  /// How long a call waits for its push, which goes on after it.
  static const pushWait = Duration(seconds: 30);

  /// How many of its files a try has a machine for at most, and how many
  /// machines more, as each part it touches takes one at least, and so do
  /// its files' tests that need another setup than their part's, as those
  /// that start hc's core (S704): what it may take, until its run says what
  /// it took.
  static const _filesAMachine = 20;
  static const _machinesMore = 5;

  /// How many machines the tries of a project have whatever its lands hold
  /// (S692), when GitHub runs as many for it.
  static const leastRoom = 12;

  /// How long a try stands first in line before nothing goes by it (S692).
  static const passedFor = Duration(minutes: 5);

  /// How long a folder's reports stay, as long as GitHub keeps them.
  static const _reportsStay = Duration(days: 3);

  /// The tries whose branches aren't gone, by their numbers.
  final _open = <int, UnitTry>{};

  /// The steps under way, by their tries' numbers: one at a time for each.
  final _moves = <int, Future<void>>{};

  /// The tries whose calls wait for their push still.
  final _calling = <int>{};

  /// What each try's last step that failed said, logged once.
  final _trouble = <int, String>{};

  /// One write of the tries' rows after another.
  final _writes = Serial('tries');

  Timer? _looks;
  var _closed = false;

  /// Reads the tries under way, and drops those a stop left before their
  /// calls answered.
  Future<void> start() async {
    final rows = await withSession((session) async {
      await UnitTry.db.deleteWhere(
        session,
        where: (t) => t.commit.equals(null),
      );
      return UnitTry.db.find(
        session,
        where: (t) => t.branchGoneAt.equals(null),
        orderBy: (t) => t.id,
      );
    });
    _open
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
  }

  /// Takes up the tries a stop left where they stood, and takes the
  /// machines the lands let go as they do.
  void follow() {
    units.landJobsFell = _start;
    _look();
  }

  /// Stops looking, once the steps under way ended. A report on its way is
  /// let go, and fetched as the server is back (L590).
  Future<void> close() async {
    _closed = true;
    _looks?.cancel();
    _looks = null;
    _landing.stopDownloads();
    await idle;
    await _writes.idle;
  }

  /// Done once no step is under way.
  Future<void> get idle async {
    while (_moves.isNotEmpty) {
      await Future.wait([..._moves.values]);
    }
  }

  // The call.

  /// Runs the tests at [paths], files or folders named from [folder], which
  /// the caller's agent runs in, on GitHub's machines, as `ruddr unit try`
  /// does. Returns the CLI's line, `try 12 · on GitHub · wakes you once it
  /// ends · …` and its runs' page, or that it waits for room, or for GitHub;
  /// a line under it names the files git doesn't track there, which it
  /// leaves out. One asked again while it runs is that one.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for a team whose project runs none there ([Units.triesOf]),
  /// a folder in another repository, one not on GitHub, or at a commit
  /// without the workflow, a path with nothing git tracks, a change its
  /// repository's push hook refuses, or one GitHub does.
  Future<String> ask(String token, String folder, List<String> paths) async {
    final caller = await team.callerOf(token);
    final place = await units.triesOf(caller);
    final change = await _changeOf(caller, place, folder, paths);
    final (:made, :again) = await _writes.run(() async {
      for (final each in _open.values) {
        if (each.endedAt == null && _isSame(each, change)) {
          return (made: each, again: true);
        }
      }
      final made = await _added(caller, place, change);
      _open[made.id!] = made;
      return (made: made, again: false);
    });
    final id = made.id!;
    if (!again) {
      _calling.add(id);
      try {
        await _asked(caller, made);
        _start();
        _arm();
        await _moves[id]?.timeout(pushWait, onTimeout: () {});
      } finally {
        _calling.remove(id);
      }
    }
    if (_refused.remove(id) case final words?) {
      throw _invalid('nothing was pushed: $words');
    }
    final url =
        'https://github.com/${change.onGitHub}/actions?query='
        '${Uri.encodeQueryComponent('branch:${made.branch}')}';
    return [
      [
        'try $id',
        if (again) 'asked for already',
        _standing(_open[id] ?? made),
        'wakes you once it ends',
        url,
      ].join(' · '),
      if (change.untracked.isNotEmpty)
        'left out, as git doesn\'t track them: '
            '${_some(change.untracked)} · git add -N takes one in',
    ].join('\n');
  }

  /// Where [row] stands, as its call says it.
  String _standing(UnitTry row) {
    if (row.pushedAt != null) return 'on GitHub';
    if (_trouble[row.id] case final words?) {
      return 'waits for GitHub, tried again each minute: '
          '${words.split('\n').first}';
    }
    if (row.commit == null || _moves.containsKey(row.id)) {
      return 'on its way to GitHub';
    }
    final before = _line(row.project).indexWhere((each) => each.id == row.id);
    return switch (before) {
      0 => 'waits for room, next in line',
      1 => 'waits for room, 1 try before it',
      _ => 'waits for room, $before tries before it',
    };
  }

  /// The first of [names], and how many more.
  static String _some(List<String> names) {
    const shown = 5;
    return [
      ...names.take(shown),
      if (names.length > shown) 'and ${names.length - shown} more',
    ].join(', ');
  }

  /// What a call asks to run, as its folder stands.
  Future<_Change> _changeOf(
    Chat caller,
    _Place place,
    String folder,
    List<String> paths,
  ) => _saying(() async {
    final (:project, folder: home, :branch, :tries) = place;
    final top = await _landing.topOf(folder);
    if (top == null) throw _invalid('$folder is in no git repository');
    final worktrees = units.worktrees;
    if (await worktrees.repositoryOf(top.top) !=
        await worktrees.repositoryOf(home)) {
      throw _invalid(
        '${top.top} isn\'t a folder of $project\'s repository: run its '
        'tests here, under its guard',
      );
    }
    final remote = Repositories.remoteKey(
      await _landing.remoteUrlOf(home, branch) ?? '',
    );
    const host = 'github.com/';
    if (_landing.gh == null || !remote.startsWith(host)) {
      throw _invalid(
        '${_landing.gh == null ? 'gh isn\'t on this machine' : '$project isn\'t on GitHub'}: '
        'run them here, under its guard',
      );
    }
    final asked = {
      for (final path in paths) _fromTop(path, top.top, top.prefix),
    }.toList();
    final (:tree, :untracked) = await _landing.trackedIn(
      top.top,
      added: await units.laidOutIn(caller, home, top.top),
    );
    final files = <String>{};
    for (final path in asked) {
      final held = await _landing.filesAt(top.top, tree, [path]);
      if (held.isEmpty) {
        final untold = untracked.any(
          (each) => each == path || each.startsWith('$path/'),
        );
        throw _invalid(
          untold
              ? 'git doesn\'t track $path: git add -N $path takes it in'
              : 'no $path in ${top.top}',
        );
      }
      files.addAll(held);
    }
    final workflow = '.github/workflows/${tries.workflow}';
    if ((await _landing.filesAt(top.top, tree, [workflow])).isEmpty) {
      throw _invalid(
        'your folder has no $workflow, so GitHub would run nothing: '
        'bring it to $branch\'s tip',
      );
    }
    return (
      folder: top.top,
      base: await _landing.headOf(top.top),
      tree: tree,
      untracked: untracked,
      paths: asked,
      machines: min(
        tries.machines,
        min(
          // One file's tests can need two setups.
          files.length + 1,
          (files.length / _filesAMachine).ceil() + _machinesMore,
        ),
      ),
      onGitHub: remote.substring(host.length),
    );
  });

  /// [path], named in a folder [prefix] from its worktree's top [top], from
  /// that top, as git names it.
  ///
  /// Throws [AgentException] `invalid` for one outside it, the top itself,
  /// or one a line can't hold.
  static String _fromTop(String path, String top, String prefix) {
    final from = switch (path) {
      _ when path.startsWith('$top/') => path.substring(top.length + 1),
      _ when path.startsWith('/') => null,
      _ => '$prefix$path',
    };
    final parts = <String>[];
    var inside = from != null && !from.contains(RegExp(r'[\x00-\x1f\x7f]'));
    for (final part in (from ?? '').split('/')) {
      switch (part) {
        case '' || '.':
          break;
        case '..' when parts.isEmpty:
          inside = false;
        case '..':
          parts.removeLast();
        case _:
          parts.add(part);
      }
    }
    if (!inside || parts.isEmpty) {
      throw _invalid(
        '$path isn\'t a test file or a folder of tests in $top',
      );
    }
    return parts.join('/');
  }

  static bool _isSame(UnitTry row, _Change change) =>
      row.folder == change.folder &&
      row.base == change.base &&
      row.tree == change.tree &&
      row.paths.length == change.paths.length &&
      row.paths.toSet().containsAll(change.paths);

  /// [change], asked by [caller], written as a try, which gives its number.
  Future<UnitTry> _added(Chat caller, _Place place, _Change change) =>
      withSession(
        (session) => session.db.transaction((transaction) async {
          final row = await UnitTry.db.insertRow(
            session,
            UnitTry(
              project: place.project,
              repository: place.folder,
              onto: place.branch,
              folder: change.folder,
              workflow: place.tries.workflow,
              branch: '',
              base: change.base,
              tree: change.tree,
              paths: change.paths,
              most: change.machines,
              machines: change.machines,
              askedAt: _now().toUtc(),
              review: units.reviews(caller),
            ),
            transaction: transaction,
          );
          final name = (caller.memberName ?? TeamService.coordinator)
              .replaceAll(RegExp('[^A-Za-z0-9_-]+'), '-');
          return UnitTry.db.updateRow(
            session,
            row.copyWith(branch: 'try/$name-${row.id}'),
            transaction: transaction,
          );
        }),
      );

  /// Makes [row]'s commit and has its repository's push hook read it, then
  /// keeps it with its asker's wake ([Wakes.askTests]). One refused goes.
  ///
  /// Throws [AgentException] `invalid` with the hook's or git's words.
  Future<void> _asked(Chat caller, UnitTry row) async {
    final id = row.id!;
    try {
      final commit = await _saying(() async {
        final commit = await _committed(row, row.folder);
        final refused = await _landing.pushRefused(
          row.folder,
          row.onto,
          row.branch,
          commit,
        );
        if (refused != null) throw _invalid('nothing was pushed: $refused');
        return commit;
      });
      await wakes.askTests(caller.id!, 'try $id', (session, tx, askId) async {
        _open[id] = await UnitTry.db.updateRow(
          session,
          row.copyWith(commit: commit, wakeId: askId),
          transaction: tx,
        );
      });
    } on Object {
      _open.remove(id);
      await withSession((session) => UnitTry.db.deleteRow(session, row));
      rethrow;
    }
  }

  /// The commit that asks for [row], made in [cwd], a worktree of its
  /// repository: its tree over its base, its message what to run and the
  /// machines it may take.
  ///
  /// Throws [LandException] with git's words.
  Future<String> _committed(UnitTry row, String cwd) => _landing.committedOn(
    cwd,
    row.tree,
    row.base,
    [
      'try: ${row.branch.substring('try/'.length)}',
      '',
      'machines ${row.most}',
      ...row.paths,
    ].join('\n'),
  );

  /// [work], what git says of its failure as the caller's.
  static Future<T> _saying<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on LandException catch (error) {
      throw _invalid(error.message);
    }
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  // The looks.

  /// Moves each try on from where it stands, those that wait as the
  /// machines let them, and looks again in a minute while one is open.
  void _look() {
    if (_closed) return;
    for (final row in [..._open.values]) {
      if (row.pushedAt != null) _move(row.id!);
    }
    _start(again: true);
    _arm();
  }

  void _arm() {
    if (_closed || _open.isEmpty) return;
    _looks ??= _timer(lookEvery, () {
      _looks = null;
      _look();
    });
  }

  /// Pushes the tries that wait, in each project's line ([_line]), while
  /// their machines fit beside those its tries hold, in the room its lands
  /// leave ([_roomIn]). One that doesn't fit lets those after it by, till it
  /// stood first for [passedFor]: nothing goes before it from then on, so
  /// it never waits for good. One larger than the room goes once no other
  /// runs, on the machines there are. One GitHub couldn't be reached for is
  /// pushed [again] at the next minute's look alone.
  void _start({bool again = false}) {
    if (_closed) return;
    for (final project in {for (final row in _open.values) row.project}) {
      final room = _roomIn(project);
      var first = true;
      for (final row in _line(project)) {
        if (!again && _trouble.containsKey(row.id)) continue;
        final held = _heldIn(project);
        if (held > 0 && held + row.machines > room) {
          if (first) _stoodFirst(row);
          first = false;
          if (_holdsLine(row)) break;
          continue;
        }
        if (room > 0 && row.machines > room) {
          _open[row.id!] = row.copyWith(machines: room);
        }
        _move(row.id!);
      }
    }
  }

  /// [project]'s tries that wait for room, in the order they go (S692):
  /// one nothing goes by any more, then those a review asked for, as its
  /// answer is all that stands between a unit and its land, then the
  /// members', each in the order they were asked.
  List<UnitTry> _line(String project) {
    int rank(UnitTry row) => _holdsLine(row)
        ? 0
        : row.review
        ? 1
        : 2;
    return [
      for (final row in _open.values)
        if (row.project == project &&
            row.commit != null &&
            row.pushedAt == null &&
            row.endedAt == null &&
            !_moves.containsKey(row.id))
          row,
    ]..sort(
      (a, b) => switch (rank(a).compareTo(rank(b))) {
        0 => a.id!.compareTo(b.id!),
        final order => order,
      },
    );
  }

  /// Whether nothing goes before [row] till it has its machines (S692), as
  /// it first stood first in line [passedFor] ago.
  bool _holdsLine(UnitTry row) => switch (row.firstAt) {
    final at? => _now().difference(at) >= passedFor,
    null => false,
  };

  /// Keeps when [row] first stood first in its line, through a restart too,
  /// and through one a review asked for since that went ahead of it, so
  /// those never have it wait for good.
  void _stoodFirst(UnitTry row) {
    if (row.firstAt != null) return;
    final stood = _open[row.id!] = row.copyWith(firstAt: _now().toUtc());
    unawaited(
      _writes
          .run(
            () => withSession(
              (session) => UnitTry.db.updateRow(
                session,
                stood,
                columns: (t) => [t.firstAt],
              ),
            ),
          )
          .then<void>(
            (_) {},
            onError: (Object error) => _log(
              'try ${row.id}: when it stood first wasn\'t written: $error',
            ),
          ),
    );
  }

  /// How many machines [project]'s tries may hold between them now (S692):
  /// those GitHub runs at once for it, as its settings say, less the ones
  /// its lands' jobs hold or wait for ([Units.landJobsOf]), and [leastRoom]
  /// at least.
  int _roomIn(String project) {
    final all = units.settings.current.projects[project]?.tries?.machines ?? 0;
    return max(
      min(leastRoom, all),
      all - units.landJobsOf(project, unknown: all),
    );
  }

  /// How many of GitHub's machines [project]'s tries hold: those pushed, or
  /// on their way there, whose runs haven't ended.
  int _heldIn(String project) => _open.values
      .where(
        (row) =>
            row.project == project &&
            row.endedAt == null &&
            (row.pushedAt != null || _moves.containsKey(row.id)),
      )
      .fold(0, (sum, row) => sum + row.machines);

  /// Takes try [id]'s next steps, unless one is under way: its push, a read
  /// of its run, its end or its branch's. One that fails is taken again at
  /// the next look.
  void _move(int id) {
    if (_moves.containsKey(id)) return;
    _moves[id] =
        () async {
          try {
            await _moved(_open[id]!);
            _trouble.remove(id);
          } on Object catch (error) {
            final words = '$error';
            if (_trouble[id] != words) _log('try $id: $words');
            _trouble[id] = words;
          }
        }().whenComplete(() {
          _moves.remove(id);
          // The machines it let go take the next.
          _start();
        });
  }

  Future<void> _moved(UnitTry row) async {
    if (row.pushedAt == null) {
      final pushed = await _pushed(row);
      if (pushed == null) return;
      row = pushed;
      // Its run is read from the next look on.
      if (row.endedAt == null) return;
    }
    if (row.endedAt == null) {
      final ended = await _read(row);
      if (ended == null) return;
      row = ended;
    }
    await _landing.removePushed(row.repository, row.onto, row.branch);
    await _save(
      row.copyWith(branchGoneAt: _now().toUtc()),
      (t) => [t.branchGoneAt],
    );
    _open.remove(row.id);
  }

  /// [row] pushed, which starts its run; or ended, for one its repository's
  /// hook or GitHub refuses since its call answered; null for one refused
  /// while its call waits, which goes ([_refused]).
  ///
  /// Throws [LandException] for one GitHub couldn't be reached with.
  Future<UnitTry?> _pushed(UnitTry row) async {
    // On fewer machines than it asked for ([_start]), which its message says.
    if (row.machines < row.most) {
      final fewer = row.copyWith(most: row.machines);
      row = await _save(
        fewer.copyWith(commit: await _committed(fewer, row.repository)),
        (t) => [t.commit, t.most, t.machines],
      );
    }
    final words = await _landing.push(row.repository, row.onto, [
      row.branch,
    ], row.commit!);
    if (words == null) {
      return _save(
        row.copyWith(pushedAt: _now().toUtc()),
        (t) => [t.pushedAt],
      );
    }
    final refused = Landing.remoteRefused(words)
        ? words
        : await _landing.pushRefused(
            row.repository,
            row.onto,
            row.branch,
            row.commit!,
          );
    if (refused == null) throw LandException(words);
    if (_calling.contains(row.id)) {
      _refused[row.id!] = refused;
      _open.remove(row.id);
      await wakes.unaskTests(
        row.wakeId,
        (session, tx) => UnitTry.db.deleteRow(session, row, transaction: tx),
      );
      return null;
    }
    return _ended(row, 'ran nothing, as its push was refused: $refused');
  }

  /// Why the tries refused as they were pushed were, for their calls.
  final _refused = <int, String>{};

  /// [row] ended, told, its report fetched, once its run ended; null while
  /// it runs, with its run found and the machines it holds now kept.
  ///
  /// Throws [LandException] with gh's words for a read that failed.
  Future<UnitTry?> _read(UnitTry row) async {
    if (row.run == null) {
      final started = await _landing.runStartedBy(
        row.repository,
        row.commit!,
        row.workflow,
      );
      if (started == null) {
        if (_now().difference(row.pushedAt!) < startWait) return null;
        return _ended(
          row,
          'never started: GitHub has no run of it '
          '${startWait.inMinutes} minutes after its push',
        );
      }
      row = await _save(
        row.copyWith(run: started.run, url: started.url),
        (t) => [t.run, t.url],
      );
    }
    final run = await _landing.runOf(row.repository, row.run!);
    if (!run.ended) {
      // More than its first job listed: its files are dealt, so its jobs
      // not ended are the machines it holds.
      if (run.listed > 1) {
        final holds = min(row.most, max(1, run.going));
        if (holds != row.machines) {
          await _save(row.copyWith(machines: holds), (t) => [t.machines]);
        }
      }
      return null;
    }
    // A machine that never got to its tests, as its setup's download failed
    // or GitHub lost it, says nothing of the change: GitHub runs those once
    // more, as a land's, and the member hears of it only if they fail again
    // (S694).
    if (run.goesAgain) {
      try {
        await _landing.rerunFailed(row.repository, row.run!);
        _log(
          'try ${row.id}: ${wordList(run.failed)} failed on GitHub with '
          'nothing of it run, so ${run.failed.length == 1 ? 'it runs' : 'they run'} '
          'once more · ${row.url}',
        );
        return null;
      } on LandException catch (error) {
        _log(
          'try ${row.id}: ${wordList(run.failed)} couldn\'t run once more on '
          'GitHub: $error',
        );
      }
    }
    return _ended(row, await _report(row, run));
  }

  /// What [row]'s run, ended as [run] says, came to, its report fetched
  /// into its folder, or read alone for a folder that's gone; or that the
  /// report didn't come, and where it is (L590).
  ///
  /// Throws [LandException] with gh's words for a report to ask for again.
  Future<String> _report(UnitTry row, PullRun run) async {
    final tries = '${RuddrFolder.name}/scratch/tries';
    final here = await Directory(row.folder).exists();
    final scratch = here
        ? null
        : await Directory.systemTemp.createTemp('ruddr-try.');
    try {
      final into = here
          ? '${row.folder}/$tries/${row.id}'
          : '${scratch!.path}/report';
      if (here) {
        await units.worktrees.keepOutOfStatus(row.folder);
        await _tidied('${row.folder}/$tries');
      }
      // Its machines are GitHub's again, and its report may take minutes.
      await _save(row.copyWith(machines: 0), (t) => [t.machines]);
      _start();
      final stops = {
        if (run.failed.isNotEmpty)
          for (final MapEntry(key: job, value: stop) in (await _landing.stopsOf(
            row.repository,
            row.run!,
          )).entries)
            // Its folder in the report, as ci_flakes.dart's flakeFolder names it.
            job.replaceAll(' ', '-'): stop,
      };
      // Green whatever its tests say, so green too where its last job
      // ended before it left what they came to.
      final how = switch (run.conclusion) {
        '' => 'over',
        'success' => 'green all the same',
        final other => other,
      };
      final report = await _landing.artifactOf(
        row.repository,
        row.run!,
        tryArtifact,
      );
      if (report == null) {
        return [
          'ended with no report, its run $how · ${row.url}',
          for (final MapEntry(key: machine, value: stop) in stops.entries)
            ...stopWords(machine, stop),
        ].join('\n');
      }
      try {
        await _landing.fetchArtifact(row.repository, row.run!, report, into);
      } on LandException catch (error) {
        final lost = switch (error) {
          _ when _closed => null,
          LateDownload(:final waited) =>
            'didn\'t come in ${(waited.inSeconds / 60).round()} minutes',
          _ when _now().difference(report.madeAt) >= reportWait =>
            'couldn\'t be fetched: ${error.message.split('\n').first}',
          _ => null,
        };
        if (lost == null) rethrow;
        return 'ended, its run $how · its report, '
            '${megabytes(report.bytes)}, $lost · ${row.url}\n'
            'to have it by hand: gh run download ${row.run} -n $tryArtifact';
      }
      return await tryWords(
        into,
        where: [
          here
              ? 'its report is in $tries/${row.id}'
              : 'its folder is gone, so its report is at ${row.url}',
          ?await trySize(into, report.bytes),
        ].join(' · '),
        stops: stops,
      );
    } finally {
      await scratch?.delete(recursive: true);
    }
  }

  /// Removes the reports in [folder], a worktree's, fetched longer ago than
  /// GitHub keeps them ([_reportsStay]).
  Future<void> _tidied(String folder) async {
    if (!await Directory(folder).exists()) return;
    final before = _now().subtract(_reportsStay);
    await for (final entry in Directory(folder).list(followLinks: false)) {
      if (entry is Directory &&
          int.tryParse(entry.path.split('/').last) != null &&
          (await entry.stat()).modified.isBefore(before)) {
        await entry.delete(recursive: true);
      }
    }
  }

  /// [row] ended as [words] say, its asker woken with them.
  Future<UnitTry> _ended(UnitTry row, String words) async {
    final ended = row.copyWith(endedAt: _now().toUtc(), machines: 0);
    await wakes.fireTests(
      row.wakeId,
      words,
      (session, tx) => UnitTry.db.updateRow(
        session,
        ended,
        columns: (t) => [t.endedAt, t.machines],
        transaction: tx,
      ),
    );
    return _open[row.id!] = ended;
  }

  /// Writes [row]'s [columns] alone, as its wake may have gone since, with
  /// its chat, and keeps it.
  Future<UnitTry> _save(
    UnitTry row,
    List<Column<Object?>> Function(UnitTryTable t) columns,
  ) async {
    await withSession(
      (session) => UnitTry.db.updateRow(session, row, columns: columns),
    );
    return _open[row.id!] = row;
  }
}

/// Where a team's tries run ([Units.triesOf]).
typedef _Place = ({
  String project,
  String folder,
  String branch,
  LandTries tries,
});

/// What a call asks to run (S679): its worktree's top [folder], at the
/// commit [base], its files' [tree], those git doesn't track left out,
/// [untracked]; the test files and folders, [paths], from its top; how many
/// [machines] it may take; and its repository's name on GitHub.
typedef _Change = ({
  String folder,
  String base,
  String tree,
  List<String> untracked,
  List<String> paths,
  int machines,
  String onGitHub,
});
