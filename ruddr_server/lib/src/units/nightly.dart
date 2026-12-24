import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart' show ColumnOrderingOperations;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../server_clock.dart';
import 'land_steps.dart';
import 'landing.dart';
import 'review_worktrees.dart';
import 'team_settings.dart';
import 'units.dart';

/// Each project's nightly (S473; lands-speed/p5 C; [LandNightly]): its
/// lands check the tests their parts reach, and every night, at its time,
/// all its tests run at its branch's tip, in a worktree of their own,
/// beside the checkers and under their own guard, so no land waits on
/// them. Its run is a land's check's: started by [Landing.start]'s runner,
/// which outlives the server, its steps [landStepsScript]'s, each failing
/// file run again by itself, and read back as [LandStepsRan] reads a
/// land's log.
///
/// A night is written as it starts and as it ends ([NightlyRun]): a start
/// takes up one under way as a land's check is, and runs a night it
/// missed, its time passed since the project's last, once. A night proves
/// it's clean from its reports, never from exit codes (the ruling on
/// S473's round 3): its files line lists its files before it starts, and
/// it's clean only when each of them passed whole in a json report of its
/// run or of its own rerun ([LandStepsRan.passedWhole]). At its end it
/// wakes the coordinators whose teams land on the project's branch
/// ([Units.coordinatorsLandingOn]) with one line, its row's end in the
/// same transaction ([Units.wakeWith]): clean, with the files that passed
/// alone, each a flake; or each listed file that didn't pass whole, with
/// the tests that failed of it, or as not run, and what came in since the
/// last clean night, each land by its units and its commits. A clean night
/// moves the project's last clean tip to its own; any other keeps it where
/// it was. Each says how long it took. Its worktree goes, and its log
/// stays beside it.
final class Nightlies {
  Nightlies({
    required this.withSession,
    required this.units,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// The units, whose settings, landing and worktrees it runs with, and
  /// whose wakes its lines go as.
  final Units units;

  Landing get landing => units.landing;
  ReviewWorktrees get worktrees => units.worktrees;

  /// How long it waits at most before it looks at the settings again: a
  /// nightly given or moved while the server runs runs at its next time.
  static const lookEvery = Duration(minutes: 10);

  final DateTime Function() _now;
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  Timer? _looks;

  /// When it last looked: a night whose time came since runs.
  DateTime? _lookedAt;

  /// The nights under way, by their projects' names.
  final _running = <String, Future<void>>{};

  final _closing = Completer<void>();
  var _closed = false;

  /// Takes up the nights a stop left under way, then runs each project's
  /// night it missed, and looks again at each one's time.
  Future<void> follow() async {
    if (_closed) return;
    final under = await withSession(
      (session) => NightlyRun.db.find(
        session,
        where: (t) => t.endedAt.equals(null),
        orderBy: (t) => t.id,
      ),
    );
    for (final run in under) {
      _keep(run.project, _ends(run));
    }
    await _look(starting: true);
  }

  /// Stops looking. A night under way runs on in its runner, and the next
  /// start takes it up.
  Future<void> close() async {
    _closed = true;
    if (!_closing.isCompleted) _closing.complete();
    _looks?.cancel();
    _looks = null;
  }

  /// Keeps [night], project [project]'s, as under way till it ends.
  void _keep(String project, Future<void> night) {
    late final Future<void> kept;
    kept = night
        .catchError((Object error) {
          _log('the nightly of $project: $error');
        })
        .whenComplete(() {
          if (identical(_running[project], kept)) _running.remove(project);
        });
    _running[project] = kept;
  }

  /// Completes once its last look, and each night under way then, ended:
  /// written and woken.
  Future<void> get settled async {
    await _looked;
    await Future.wait([..._running.values]);
  }

  /// Its last look, from its timer.
  Future<void> _looked = Future.value();

  /// Runs each project's night whose time came since its last look; at
  /// [starting], each one's last night whose time passed, unless it ran
  /// (S473's answer, 6), for a project that ran a night before: one with
  /// none waits for its time (S473's answer of 2026-12-16). Then it looks
  /// again at the soonest time, or [lookEvery].
  Future<void> _look({bool starting = false}) async {
    if (_closed) return;
    final now = _now().toLocal();
    final since = _lookedAt;
    _lookedAt = now;
    for (final MapEntry(key: name, value: land)
        in units.settings.current.projects.entries) {
      final nightly = land.nightly;
      if (nightly == null || _running.containsKey(name)) continue;
      final due = _lastTime(nightly, now);
      if (!starting && (since == null || !due.isAfter(since))) continue;
      final night = _nightOf(due);
      final last = await withSession(
        (session) => NightlyRun.db.findFirstRow(
          session,
          where: (t) => t.project.equals(name),
          orderBy: (t) => t.id.desc(),
        ),
      );
      if (last != null && last.night.compareTo(night) >= 0) continue;
      if (starting && last == null) continue;
      _keep(name, _night(name, land, nightly, night));
    }
    _arm(now);
  }

  void _arm(DateTime now) {
    _looks?.cancel();
    _looks = null;
    if (_closed) return;
    var wait = lookEvery;
    for (final land in units.settings.current.projects.values) {
      if (land.nightly case final nightly?) {
        final next = _nextTime(nightly, now).difference(now);
        if (next < wait) wait = next;
      }
    }
    _looks = _timer(wait, () {
      _looks = null;
      _looked = _look().catchError((Object error) {
        _log('could not look at the nightlies: $error');
        _arm(_now().toLocal());
      });
    });
  }

  /// [nightly]'s last time at or before [now], local.
  static DateTime _lastTime(LandNightly nightly, DateTime now) {
    final today = DateTime(
      now.year,
      now.month,
      now.day,
      nightly.hour,
      nightly.minute,
    );
    return today.isAfter(now)
        ? DateTime(
            now.year,
            now.month,
            now.day - 1,
            nightly.hour,
            nightly.minute,
          )
        : today;
  }

  /// [nightly]'s next time after [now], local.
  static DateTime _nextTime(LandNightly nightly, DateTime now) {
    final last = _lastTime(nightly, now);
    return DateTime(
      last.year,
      last.month,
      last.day + 1,
      nightly.hour,
      nightly.minute,
    );
  }

  /// The night [time] is of: its local date, as `2026-12-15`.
  static String _nightOf(DateTime time) =>
      '${time.year.toString().padLeft(4, '0')}-'
      '${time.month.toString().padLeft(2, '0')}-'
      '${time.day.toString().padLeft(2, '0')}';

  /// Runs project [name]'s [night] at its branch's tip, as its [land]'s
  /// [nightly] says, and ends it.
  Future<void> _night(
    String name,
    ProjectLand land,
    LandNightly nightly,
    String night,
  ) async {
    final project = await withSession(
      (session) => Project.db.findFirstRow(
        session,
        where: (t) => t.name.equals(name),
      ),
    );
    if (project == null) {
      _log('the nightly of $name: no project is named so');
      return;
    }
    final tip = await landing.tipOf(project.folder, land.branch);
    if (tip == null) {
      _log('the nightly of $name: its branch ${land.branch} is at no commit');
      return;
    }
    final key = Units.newKey();
    final tree = 'nightly-$key';
    final worktree = await worktrees.pathAt(project.folder, tree);
    // Written before its worktree is made, so a restart finds it.
    final run = await withSession(
      (session) => NightlyRun.db.insertRow(
        session,
        NightlyRun(
          project: name,
          night: night,
          key: key,
          folder: project.folder,
          worktree: worktree,
          tip: tip,
          startedAt: _now().toUtc(),
        ),
      ),
    );
    final (:log, :files) = _filesOf(run, guarded: false);
    try {
      await worktrees.prepareAt(
        run.folder,
        tree,
        tip,
        what: ReviewWorktrees.landOf(const []),
      );
      final script = landStepsScript(key, [
        (
          part: 'nightly',
          tests: true,
          command: nightly.tests,
          rerun: nightly.rerun,
          files: nightly.files,
          changed: const [],
          guard: null,
        ),
      ], alone: true);
      await landing.start(
        run.worktree,
        '(\n$script\n)',
        const [],
        files,
        environment: {
          if (nightly.cores case final cores?) 'MAX_CPUS': '$cores',
          if (nightly.jobs case final jobs?) 'RUDDR_TEST_JOBS': '$jobs',
          // Its runs under its own guard words, else its project's,
          // named for the guard's history as a nightly's (S537).
          landGuardVariable: nightly.guard ?? land.guard ?? '',
        },
      );
    } on Object catch (error) {
      final words = switch (error) {
        ReviewWorktreeException(:final message) ||
        LandException(:final message) => message,
        _ => '$error',
      };
      await _end(
        run,
        clean: false,
        line: 'the nightly of $name at ${_short(tip)} didn\'t start: $words',
      );
      return;
    }
    await _ends(run);
  }

  /// Where [run]'s log and its runner's files are: beside its worktree,
  /// named by it, its command's output its log, its guard's words among it
  /// (S537), or, [guarded], as a night started under a guard over its
  /// whole check before S537 kept them, the guard's own words apart, as
  /// the guard wrote the log.
  static ({String log, LandFiles files}) _filesOf(
    NightlyRun run, {
    required bool guarded,
  }) {
    final worktree = run.worktree;
    final log = '$worktree.log';
    return (
      log: log,
      files: (
        lock: '$worktree.lock',
        status: '$worktree.exit',
        output: guarded ? '$worktree.out' : log,
      ),
    );
  }

  /// Waits for [run]'s runner to end, then ends it: one started under a
  /// guard over its whole check, before S537, left the guard's words apart
  /// from its log.
  Future<void> _ends(NightlyRun run) async {
    final (:log, :files) = _filesOf(
      run,
      guarded: await File('${run.worktree}.out').exists(),
    );
    final ran = await Future.any<LandRun?>([
      landing.outcome(files),
      _closing.future.then((_) => null),
    ]);
    if (_closed) return;
    final steps = LandStepsRan.read(await _text(log), run.key);
    final clean = ran != null && steps.passedWhole;
    final since = clean ? null : await _sinceClean(run);
    await _end(
      run,
      clean: clean,
      line: _said(run, ran, steps, since, log),
    );
  }

  /// Ends [run], [clean] or not, and wakes its project's coordinators with
  /// [line], its row's end written with the first wake; then its worktree
  /// goes, with its runner's files, and its log stays.
  Future<void> _end(
    NightlyRun run, {
    required bool clean,
    required String line,
  }) async {
    final ended = run.copyWith(endedAt: _now().toUtc(), clean: clean);
    final project = await withSession(
      (session) => Project.db.findFirstRow(
        session,
        where: (t) => t.name.equals(run.project),
      ),
    );
    final coordinators = project == null
        ? const <int>[]
        : units.coordinatorsLandingOn(
            project.id!,
            run.project,
            folder: project.folder,
          );
    if (coordinators.isEmpty) {
      await withSession((session) => NightlyRun.db.updateRow(session, ended));
      _log('$line\n(no coordinator lands on ${run.project}\'s branch)');
    } else {
      for (final (index, chatId) in coordinators.indexed) {
        await units.wakeWith(chatId, line, (session, transaction) async {
          if (index == 0) {
            await NightlyRun.db.updateRow(
              session,
              ended,
              transaction: transaction,
            );
          }
        });
      }
    }
    final tree = 'nightly-${run.key}';
    await worktrees.sweep(
      run.folder,
      (name) =>
          name == tree || (name.startsWith('$tree.') && name != '$tree.log'),
    );
  }

  /// What came in at [run]'s project since its last clean night, oldest
  /// first, each commit with its land's units, if a land's, as the units
  /// read them ([Units.landedIn]): none for a project with no clean night
  /// yet.
  Future<
    ({
      String tip,
      List<({String commit, String subject, List<String> units})> commits,
    })?
  >
  _sinceClean(NightlyRun run) async {
    final clean = await withSession(
      (session) => NightlyRun.db.findFirstRow(
        session,
        where: (t) =>
            t.project.equals(run.project) &
            t.clean.equals(true) &
            t.id.notEquals(run.id),
        orderBy: (t) => t.endedAt.desc(),
      ),
    );
    if (clean == null) return null;
    final commits = await landing.commitsBetween(
      run.folder,
      clean.tip,
      run.tip,
    );
    final landed = await units.landedIn({
      for (final (:commit, subject: _) in commits) commit,
    });
    return (
      tip: clean.tip,
      commits: [
        for (final (:commit, :subject) in commits)
          (
            commit: commit,
            subject: subject,
            units: [
              for (final (:unit, patch: _)
                  in landed[commit] ??
                      const <({TeamUnit unit, String patch})>[])
                unit.name,
            ],
          ),
      ],
    );
  }

  /// [run]'s line, as it [ran], its [steps] as its [log] says them, with
  /// what came in [since] its project's last clean night when it failed.
  String _said(
    NightlyRun run,
    LandRun? ran,
    LandStepsRan steps,
    ({
      String tip,
      List<({String commit, String subject, List<String> units})> commits,
    })?
    since,
    String log,
  ) {
    final took = _took(_now().toUtc().difference(run.startedAt));
    final at = 'the nightly of ${run.project} at ${_short(run.tip)}';
    if (ran == null) {
      return '$at was lost, its runner gone with no exit, after $took: '
          'the last clean tip stays · its log $log';
    }
    final alone = [
      for (final rerun in steps.reruns)
        if (rerun.passed) ...rerun.files,
    ];
    final aloneLine = alone.isEmpty
        ? null
        : 'passed alone, each a flake: ${alone.join(', ')}';
    if (steps.passedWhole) {
      return [
        '$at is clean, in $took'
            '${alone.isEmpty ? '' : ': ${alone.length} ${alone.length == 1 ? 'file' : 'files'} failed, then passed alone'}'
            ' · its log $log',
        ?aloneLine,
      ].join('\n');
    }
    // Each listed file that passed whole in no report: the tests that
    // failed of it, those of its last rerun, else its first run's; or not
    // run.
    final failed = [
      for (final (:file, :failing) in steps.notWhole)
        '- $file: ${failing ? _tests(_failedOf(steps, file)) : 'not run'}',
    ];
    final listed = steps.whole?.listed ?? 0;
    final missing = steps.notWhole.length;
    final why = [
      if (missing > 0)
        '$missing of $listed ${listed == 1 ? 'file' : 'files'} didn\'t pass whole'
      else if (steps.noList case final noList?)
        'its files weren\'t listed: $noList'
      else
        'its tests ended with exit ${ran.exit}, and no report said its files passed whole',
      if (steps.noRerun case final noRerun?) 'nothing ran again: $noRerun',
    ].join('; ');
    return [
      '$at failed, in $took: $why · its log $log',
      ...failed,
      ?aloneLine,
      switch (since) {
        null => 'no night was clean before it',
        (:final tip, commits: []) =>
          'nothing came in since the last clean night, at ${_short(tip)}',
        (:final tip, :final commits) =>
          'since the last clean night, at ${_short(tip)}: ${[
            for (final each in commits) each.units.isEmpty ? '${_short(each.commit)} ${each.subject}' : '${each.units.join(' and ')} as ${_short(each.commit)}',
          ].join('; ')}',
      },
    ].join('\n');
  }

  /// The tests of [file] that failed in [steps]: those its last rerun said
  /// again, else those its first run said.
  static List<LandTest> _failedOf(LandStepsRan steps, String file) {
    final rerun = steps.reruns
        .where((rerun) => rerun.files.contains(file))
        .lastOrNull;
    if (rerun != null && rerun.again.isNotEmpty) return rerun.again;
    return [
      for (final test in steps.failing)
        if (test.file == file) test,
    ];
  }

  /// [tests]' names, a file's that failed to load as `loading`.
  static String _tests(List<LandTest> tests) => tests.isEmpty
      ? 'a test its output doesn\'t name'
      : [
          for (final test in tests) test.name.isEmpty ? 'loading' : test.name,
        ].join('; ');

  /// [took] in words: `1 h 24 min`, `52 min`, `40 s`.
  static String _took(Duration took) {
    if (took.inMinutes < 1) return '${took.inSeconds} s';
    if (took.inHours < 1) return '${took.inMinutes} min';
    return '${took.inHours} h ${took.inMinutes % 60} min';
  }

  static String _short(String commit) =>
      commit.length > 9 ? commit.substring(0, 9) : commit;

  static Future<String> _text(String path) async {
    try {
      return await File(path).readAsString();
    } on FileSystemException {
      return '';
    }
  }
}
