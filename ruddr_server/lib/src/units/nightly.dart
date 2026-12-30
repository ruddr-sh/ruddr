import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show min;

import 'package:serverpod/serverpod.dart' show ColumnOrderingOperations;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../said_time.dart';
import '../server_clock.dart';
import '../shell_word.dart';
import '../sleeps.dart';
import 'dart_reads.dart';
import 'land_steps.dart';
import 'landing.dart';
import 'review_worktrees.dart';
import 'team_runs.dart';
import 'team_settings.dart';
import 'units.dart';
import 'word_list.dart';

/// A file that failed in a night, or didn't run (S807): the [file], the one
/// of the night's list it's told by, [listed], itself or one that stands for
/// it, and what's [said] of it: its failing tests' names, or `not run`.
typedef _Failed = ({String file, String listed, String said});

/// An earlier night that files of a red one are told since (S807), by its
/// [tip]: they [passed] in it, or else it didn't hold them yet.
typedef _Since = ({String tip, bool passed});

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
/// alone, each a flake; or each file that failed, with the tests that
/// failed of it, or as not run, and what came in since it last passed, or
/// since the last night without it, each land by its units and its commits,
/// those that touch what it reads first, [mostNamed] of files and of lands at
/// most (S807). A clean night moves the project's
/// last clean tip to its own; any other keeps it where it was. Each says how
/// long it took. Its worktree goes, and its log stays beside it: what the
/// night found, which a later one reads.
///
/// A night whose files that didn't pass whole all couldn't start, as when
/// GitHub refuses its machines, didn't run: it's no red one (S807). Its line
/// says so, and why, and the nights after it whose files can't start for the
/// same reason don't say it again: only what failed here, passed alone or
/// changed.
///
/// What a file's report says changed and fails nothing, as an agent's new
/// version that its live run met, goes below all of it, a line each, on a clean
/// night too (S917; [LandStepsRan.changed]).
final class Nightlies {
  Nightlies({
    required this.withSession,
    required this.units,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {}) {
    units.nightlyOf = (project) => _files[project];
  }

  final WithSession withSession;

  /// The units, whose settings, landing and worktrees it runs with, and
  /// whose wakes its lines go as.
  final Units units;

  Landing get landing => units.landing;
  ReviewWorktrees get worktrees => units.worktrees;

  /// How long it waits at most before it looks at the settings again: a
  /// nightly given or moved while the server runs runs at its next time.
  static const lookEvery = Duration(minutes: 10);

  /// How many of a red night's files its line names, and how many of the
  /// lands since they last passed (S807): it counts the rest.
  static const mostNamed = 20;

  /// How many tests of a file that failed its line names.
  static const _testsNamed = 3;

  final DateTime Function() _now;
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  Timer? _looks;

  /// When it last looked: a night whose time came since runs.
  DateTime? _lookedAt;

  /// The nights under way, by their projects' names.
  final _running = <String, Future<void>>{};

  /// What each night under way runs with, by its project's name, for its
  /// stop (S905; [Units.stopLand]).
  final _files = <String, LandFiles>{};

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
        stops: true,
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

  /// Waits for [run]'s runner to end, its coordinators told once its log says
  /// nothing new for an hour (S905; [TeamRuns]), then ends it: one a
  /// coordinator stopped wakes them as stopped, never as red, and the last
  /// clean tip stays; one started under a guard over its whole check, before
  /// S537, left the guard's words apart from its log.
  Future<void> _ends(NightlyRun run) async {
    final (:log, :files) = _filesOf(
      run,
      guarded: await File('${run.worktree}.out').exists(),
    );
    _files[run.project] = files;
    final ended = await Future.any<TeamRunEnd?>([
      units.runs.ended(
        files,
        quiet: (
          says: (since) => Units.quietLine(
            'the nightly of ${run.project} at ${_short(run.tip)} says nothing '
            'new since ${timeNamed(since, _now())}',
            log,
            stop: 'nightly',
          ),
          tells: (line) async =>
              units.tellsQuiet(await _coordinatorsOf(run), line),
        ),
      ),
      _closing.future.then((_) => null),
    ]);
    if (_closed || ended == null) return;
    _files.remove(run.project);
    final (:ran, :stopped) = ended;
    if (stopped) {
      await _end(
        run,
        clean: false,
        line:
            'the nightly of ${run.project} at ${_short(run.tip)} was '
            'stopped: the last clean tip stays · its log $log',
      );
      return;
    }
    final steps = LandStepsRan.read(await _text(log), run.key);
    final clean = ran != null && steps.passedWhole;
    final said = await _saidWhy(run, steps);
    await _end(
      run,
      clean: clean,
      line: ran != null && steps.unstartedAlone
          ? _unrun(run, steps, log, said: said)
          : _said(
              run,
              ran,
              steps,
              clean || ran == null
                  ? const []
                  : await _sinces(run, _failedIn(steps)),
              log,
              said: said,
            ),
    );
  }

  /// Ends [run], [clean] or not, and wakes its project's coordinators with
  /// [line], its row's end written with the first wake, none for a night
  /// with nothing new to say (S807); then its worktree goes, with its
  /// runner's files, and its log stays.
  Future<void> _end(
    NightlyRun run, {
    required bool clean,
    required String? line,
  }) async {
    final ended = run.copyWith(endedAt: _now().toUtc(), clean: clean);
    final words = line == null ? null : _withDue(run, line);
    final coordinators = words == null
        ? const <int>[]
        : await _coordinatorsOf(run);
    if (words == null || coordinators.isEmpty) {
      await withSession((session) => NightlyRun.db.updateRow(session, ended));
      _log(
        words == null
            ? 'the nightly of ${run.project} didn\'t run again, for the '
                  'reason said · its log ${run.worktree}.log'
            : '$words\n(no coordinator lands on ${run.project}\'s branch)',
      );
    } else {
      for (final (index, chatId) in coordinators.indexed) {
        await units.wakeWith(chatId, words, (session, transaction) async {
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

  /// The coordinators whose teams land on the branch of [run]'s project.
  Future<List<int>> _coordinatorsOf(NightlyRun run) async {
    final project = await withSession(
      (session) => Project.db.findFirstRow(
        session,
        where: (t) => t.name.equals(run.project),
      ),
    );
    return project == null
        ? const []
        : units.coordinatorsLandingOn(
            project.id!,
            run.project,
            folder: project.folder,
          );
  }

  /// [line], [run]'s, saying when it was due where it began past
  /// [saysDuePast], as the computer slept over its time, or the server was
  /// stopped (S866): on its first line, the others after it.
  String _withDue(NightlyRun run, String line) {
    final nightly = units.settings.current.projects[run.project]?.nightly;
    final night = DateTime.tryParse(run.night);
    if (nightly == null || night == null) return line;
    final due = DateTime(
      night.year,
      night.month,
      night.day,
      nightly.hour,
      nightly.minute,
    );
    final began = run.startedAt.toLocal();
    if (began.difference(due) <= saysDuePast) return line;
    final [first, ...others] = line.split('\n');
    return [
      '$first · due at ${timeNamed(due, began)}, '
          'run at ${timeNamed(began, began)}',
      ...others,
    ].join('\n');
  }

  /// The nights of [run]'s project that ended before it, the newest first.
  Future<List<NightlyRun>> _before(NightlyRun run) => withSession(
    (session) => NightlyRun.db.find(
      session,
      where: (t) =>
          t.project.equals(run.project) &
          t.endedAt.notEquals(null) &
          (t.id < run.id!),
      orderBy: (t) => t.id.desc(),
    ),
  );

  /// How [night] ran, as its log says it, read a line at a time, as it may
  /// be megabytes: none of its output, which only its own line tells.
  static Future<LandStepsRan> _stepsOf(NightlyRun night) async {
    final mark = landStepsMark(night.key);
    final said = StringBuffer();
    try {
      await File('${night.worktree}.log')
          .openRead()
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .where((line) => line.startsWith(mark))
          .forEach(said.writeln);
    } on FileSystemException {
      // Gone, or never made: it says nothing of the night.
    }
    return LandStepsRan.read('$said', night.key);
  }

  /// The line of [run], none of whose files that didn't pass whole could
  /// start, as its [steps] and its [log] say (S807): why, unless a night
  /// [said] it before, with the files that passed alone and what changed; null
  /// for none of them.
  String? _unrun(
    NightlyRun run,
    LandStepsRan steps,
    String log, {
    required bool said,
  }) {
    final flakes = _alone(steps).length;
    final passed = steps.whole!.passed;
    if (said && flakes == 0 && steps.changed.isEmpty) return null;
    return [
      [
        if (said)
          'the nightly of ${run.project} at ${_short(run.tip)}'
              '${flakes == 0 ? ' didn\'t run, for the reason said' : ': ${_flaked(flakes)}'}'
        else ...[
          'the nightly of ${run.project} didn\'t run: ${_whyUnstarted(steps)}',
          if (passed > 0)
            'its other ${passed == 1 ? 'file' : '$passed files'} passed',
          'said once, till that changes',
        ],
        'its log $log',
      ].join(' · '),
      ?_aloneLine(steps),
      ..._changedLines(steps),
    ].join('\n');
  }

  /// Whether a night before [run] said why the files that couldn't start in
  /// its [steps] couldn't, and none since ran them or had another reason
  /// (S807): the last one whose log says how its files did.
  Future<bool> _saidWhy(NightlyRun run, LandStepsRan steps) async {
    if (steps.unstarted.isEmpty) return false;
    for (final night in await _before(run)) {
      final before = await _stepsOf(night);
      if (before.whole == null) continue;
      return _whyUnstarted(before) == _whyUnstarted(steps);
    }
    return false;
  }

  /// [files] that failed and then passed alone, in words.
  static String _flaked(int files) =>
      '$files ${files == 1 ? 'file' : 'files'} failed, then passed alone';

  /// Why the files that couldn't start in [steps] couldn't (S807): the one
  /// reason they share, else each reason with its files.
  static String _whyUnstarted(LandStepsRan steps) {
    final files = <String, List<String>>{};
    for (final (:file, :why) in steps.unstarted) {
      (files[why] ??= []).add(file);
    }
    return files.length == 1
        ? files.keys.single
        : [
            for (final MapEntry(key: why, value: those) in files.entries)
              '${wordList(those)}: $why',
          ].join('; ');
  }

  /// The files of [steps] that failed and then passed alone, each a flake;
  /// null for none.
  static String? _aloneLine(LandStepsRan steps) => switch (_alone(steps)) {
    [] => null,
    final alone => 'passed alone, each a flake: ${alone.join(', ')}',
  };

  /// What changed that fails nothing, as the reports of [steps] say it (S917).
  static List<String> _changedLines(LandStepsRan steps) => [
    for (final (file: _, :what) in steps.changed) what,
  ];

  static List<String> _alone(LandStepsRan steps) => [
    for (final rerun in steps.reruns)
      if (rerun.passed) ...rerun.files,
  ];

  /// Each file that failed in [steps], or didn't run, in their order: a
  /// listed file that passed whole in no report, and, for one that stands
  /// for others, as a run on GitHub does (tool/github_night.dart), each file
  /// its failing tests' names start with.
  static List<_Failed> _failedIn(LandStepsRan steps) {
    final failed = <_Failed>[];
    for (final (file: listed, :failing) in steps.notWhole) {
      final tests = <String, List<LandTest>>{};
      for (final test in _failedOf(steps, listed)) {
        final own = _named.firstMatch(test.name);
        (tests[own?[1] ?? listed] ??= []).add(
          own == null ? test : (file: own[1]!, name: own[2]!),
        );
      }
      if (tests.isEmpty) {
        failed.add((
          file: listed,
          listed: listed,
          said: failing ? _tests(const []) : 'not run',
        ));
      }
      for (final MapEntry(key: file, value: its) in tests.entries) {
        failed.add((file: file, listed: listed, said: _tests(its)));
      }
    }
    return failed;
  }

  /// A test's name that starts with its own file, then the rest of it.
  static final _named = RegExp(r'^(\S+_test\.dart): (.*)$', dotAll: true);

  /// Whether [failed]'s file passed whole in [steps], those of an earlier
  /// night that held it, as far as its log says: no test that failed is its,
  /// and one another file stands for did when that one passed whole, or when
  /// each test that failed of it names its own file.
  static bool _passedIn(LandStepsRan steps, _Failed failed) {
    if (steps.whole == null) return false;
    final listed = failed.listed;
    if (steps.unstarted.any((each) => each.file == listed)) return false;
    if (_failedIn(steps).any((each) => each.file == failed.file)) return false;
    final missed = steps.notWhole.where((each) => each.file == listed);
    if (missed.isEmpty) return true;
    final tests = _failedOf(steps, listed);
    return tests.isNotEmpty &&
        tests.every((test) => _named.hasMatch(test.name));
  }

  /// What came in at [run]'s project since each of [failed], the files of it
  /// that its line names, last passed in a night (S807), or, for one that a
  /// night didn't hold yet, since that night: a line for those told since the
  /// same one, the newest first ([_landsSince]). With no file to name, as
  /// when its files weren't listed, it's what came in since the last clean
  /// night.
  Future<List<String>> _sinces(NightlyRun run, List<_Failed> failed) async {
    final nights = await _before(run);
    if (failed.isEmpty) {
      final clean = nights.where((night) => night.clean ?? false).firstOrNull;
      return clean == null
          ? ['no night was clean before it']
          : _landsSince(
              run,
              {
                (tip: clean.tip, passed: true): const [],
              },
              files: const [],
              paths: const {},
            );
    }
    var left = failed.take(mostNamed).toList();
    final files = await _filesAt(run, run.tip) ?? const <String>[];
    // Each one's own paths; none for one that stands for others.
    final paths = {
      for (final each in left)
        each: [
          for (final path in files)
            if (path == each.file || path.endsWith('/${each.file}')) path,
        ],
    };
    final since = <_Since, List<_Failed>>{};
    for (final night in nights) {
      if (left.isEmpty) break;
      // A clean one passed every file it held; any other's log says which it
      // didn't, and one with no count of them says nothing.
      final steps = night.clean ?? false ? null : await _stepsOf(night);
      if (steps != null && steps.whole == null) continue;
      final held = await _filesAt(run, night.tip, [
        for (final each in left) ...paths[each]!,
      ]);
      final still = <_Failed>[];
      for (final each in left) {
        final there = held == null || paths[each]!.every(held.contains);
        if (there && steps != null && !_passedIn(steps, each)) {
          still.add(each);
        } else {
          (since[(tip: night.tip, passed: there)] ??= []).add(each);
        }
      }
      left = still;
    }
    return [
      ...await _landsSince(run, since, files: files, paths: paths),
      if (left.isNotEmpty)
        'no night before it saw '
            '${wordList([for (final each in left) each.file])} pass',
    ];
  }

  /// A line for each of [since], with the files told since it, none for all:
  /// the lands of [run]'s project after it, [mostNamed] at most over the
  /// lines, each by its units, if a land's ([Units.landedIn]), and its commit;
  /// then how many more, and git's command that lists them all.
  ///
  /// It names those that touch what a file reads, by its [paths] among
  /// [files], the repository's ([dartReadsFrom]), the nearest to it first,
  /// then the rest in the order they landed. The files take turns, so that
  /// one's many leave room for another's.
  Future<List<String>> _landsSince(
    NightlyRun run,
    Map<_Since, List<_Failed>> since, {
    required List<String> files,
    required Map<_Failed, List<String>> paths,
  }) async {
    final far = await _farFrom(run.worktree, files, [
      for (final its in paths.values) ...its,
    ]);
    final lands = <_Since, List<LandedCommit>>{};
    final unlisted = <_Since, LandException>{};
    final turns =
        <({bool read, int turn, int at, _Since since, String commit})>[];
    for (final MapEntry(key: each, value: its) in since.entries) {
      final commits = <LandedCommit>[];
      try {
        commits.addAll(
          await landing.commitsBetween(run.folder, each.tip, run.tip),
        );
      } on LandException catch (error) {
        unlisted[each] = error;
      }
      lands[each] = commits;
      for (final file in its.isEmpty ? const <_Failed?>[null] : its) {
        final reads = [
          for (final path in paths[file] ?? const <String>[]) ?far[path],
        ];
        final ranked = [
          for (final (at, commit) in commits.indexed)
            (far: _nearest(commit.files, reads), at: at, commit: commit.commit),
        ]..sort((a, b) => a.far != b.far ? a.far - b.far : a.at - b.at);
        for (final (turn, (:far, at: _, :commit)) in ranked.indexed) {
          turns.add((
            read: far < _unread,
            turn: turn,
            at: turns.length,
            since: each,
            commit: commit,
          ));
        }
      }
    }
    turns.sort(
      (a, b) => a.read != b.read
          ? (a.read ? -1 : 1)
          : a.turn != b.turn
          ? a.turn - b.turn
          : a.at - b.at,
    );
    final named = {for (final each in since.keys) each: <String>{}};
    var room = mostNamed;
    for (final (read: _, turn: _, at: _, since: each, :commit) in turns) {
      if (room == 0) break;
      if (named[each]!.add(commit)) room--;
    }
    final landed = await units.landedIn({
      for (final commits in named.values) ...commits,
    });
    return [
      for (final MapEntry(key: each, value: its) in since.entries)
        _sinceLine(
          run,
          each,
          its,
          lands: lands[each]!,
          named: [
            for (final commit in named[each]!)
              switch (landed[commit]) {
                null || [] =>
                  '${_short(commit)} '
                      '${lands[each]!.firstWhere((land) => land.commit == commit).subject}',
                final its =>
                  '${[for (final (:unit, patch: _) in its) unit.name].join(' and ')} '
                      'as ${_short(commit)}',
              },
          ],
          unlisted: unlisted[each],
        ),
    ];
  }

  /// The line of [since] ([_landsSince]) for its [files], with those of its
  /// [lands] it has [named], or why git listed none, [unlisted].
  static String _sinceLine(
    NightlyRun run,
    _Since since,
    List<_Failed> files, {
    required List<LandedCommit> lands,
    required List<String> named,
    LandException? unlisted,
  }) {
    final its = wordList([for (final each in files) each.file]);
    final at = _short(since.tip);
    final from = switch (since.passed) {
      _ when files.isEmpty => 'since the last clean night, at $at',
      true => 'since $its last passed, at $at',
      false => '$its came in after the night at $at',
    };
    if (unlisted != null) return '$from, git lists nothing: $unlisted';
    if (lands.isEmpty) return '$from, nothing came in';
    final more = lands.length - named.length;
    final all =
        'git -C ${shellWord(run.folder)} log --oneline $at..${_short(run.tip)}';
    return '$from: ${[
      ...named,
      if (more > 0) '${named.isEmpty ? '$more to list' : 'and $more more'}: $all',
    ].join('; ')}';
  }

  /// The files [tree] of [run]'s repository holds at or under [paths], all of
  /// them for none ([Landing.filesAt]); null where git can't read it.
  Future<List<String>?> _filesAt(
    NightlyRun run,
    String tree, [
    List<String> paths = const [],
  ]) async {
    try {
      return await landing.filesAt(run.folder, tree, paths);
    } on LandException {
      return null;
    }
  }

  /// How far each of [files] is from what each of [tests] reads in
  /// [worktree], a night's, there till it ended ([dartReadsFrom]).
  static Future<Map<String, Map<String, int>>> _farFrom(
    String worktree,
    List<String> files,
    List<String> tests,
  ) async => tests.isEmpty
      ? const {}
      : await Isolate.run(() => dartReadsFrom(worktree, {...files}, tests));

  /// The least of how far each of [files], a land's, is in [reads].
  static int _nearest(List<String> files, List<Map<String, int>> reads) => [
    for (final file in files)
      for (final far in reads) far[file] ?? _unread,
  ].fold(_unread, min);

  /// Further than any file a test reads.
  static const _unread = 1 << 30;

  /// [run]'s line, as it [ran], its [steps] as its [log] says them, with
  /// what came in [since] its files last passed when it failed ([_sinces]),
  /// and why those that couldn't start couldn't, unless a night [said] it
  /// before ([_saidWhy]).
  String _said(
    NightlyRun run,
    LandRun? ran,
    LandStepsRan steps,
    List<String> since,
    String log, {
    required bool said,
  }) {
    final took = _took(_now().toUtc().difference(run.startedAt));
    final at = 'the nightly of ${run.project} at ${_short(run.tip)}';
    if (ran == null) {
      return '$at was lost, its runner gone with no exit, after $took: '
          'the last clean tip stays · its log $log';
    }
    final alone = _alone(steps);
    final aloneLine = _aloneLine(steps);
    if (steps.passedWhole) {
      return [
        '$at is clean, in $took'
            '${alone.isEmpty ? '' : ': ${_flaked(alone.length)}'}'
            ' · its log $log',
        ?aloneLine,
        ..._changedLines(steps),
      ].join('\n');
    }
    final failed = _failedIn(steps);
    final listed = steps.whole?.listed ?? 0;
    final missing = steps.notWhole.length;
    final why = [
      if (missing > 0)
        '$missing of $listed ${listed == 1 ? 'file' : 'files'} didn\'t pass whole'
      else if (steps.noList case final noList?)
        'its files weren\'t listed: $noList'
      else
        'its tests ended with exit ${ran.exit}, and no report said its files passed whole',
      if (steps.unstarted.isNotEmpty)
        '${steps.unstarted.length} didn\'t run'
            '${said ? ', for the reason said' : ': ${_whyUnstarted(steps)}'}',
      if (steps.noRerun case final noRerun?) 'nothing ran again: $noRerun',
    ].join('; ');
    return [
      '$at failed, in $took: $why · its log $log',
      for (final (:file, :listed, :said) in failed.take(mostNamed))
        '- $file${file == listed ? '' : ', in $listed'}: $said',
      if (failed.length > mostNamed)
        '- and ${failed.length - mostNamed} more files, in its log',
      ?aloneLine,
      ...since,
      ..._changedLines(steps),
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

  /// The names of the first [_testsNamed] of [tests], a file's that failed
  /// to load as `loading`, and how many more.
  static String _tests(List<LandTest> tests) => tests.isEmpty
      ? 'a test its output doesn\'t name'
      : [
          for (final test in tests.take(_testsNamed))
            test.name.isEmpty ? 'loading' : test.name,
          if (tests.length > _testsNamed)
            'and ${tests.length - _testsNamed} more',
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
