import 'dart:async';
import 'dart:io';

import '../server_clock.dart';
import '../sleeps.dart';
import 'landing.dart';

/// How a team's run ended ([TeamRuns.ended]): what it [ran], null for one
/// whose end was lost, and whether its coordinator [stopped] it, whatever it
/// ran.
typedef TeamRunEnd = ({LandRun? ran, bool stopped});

/// How it's told that a run's log says nothing new: what it [says] of that,
/// given since when, and what [tells] those words to its coordinators, giving
/// the lines it owes them, for [TeamRuns.takesBack].
typedef QuietTold = ({
  FutureOr<String> Function(DateTime since) says,
  Future<List<int>> Function(String words) tells,
});

/// What a team runs through Ruddr and Ruddr ends by itself for nothing
/// (S905): a land's check, its after-land script, its parts' after-steps and
/// a project's nightly, each started by [Landing.start]. How long one takes
/// is its project's to say, so one that hangs is told, and its coordinator
/// may stop it.
///
/// It's told by its log, whose every line is a sign of it: once [quietAfter]
/// passed with nothing new there, the time the computer slept left out, it's
/// told, once. A new line takes that back, and it may be told again an hour
/// after the last; so does its end, whatever it came to. What was told, and
/// that a stop was asked, are kept beside the run's lock ([Landing.quietOf],
/// [Landing.stopAsked]), so a server started again tells nothing twice, takes
/// back what one before it told, and goes on with a stop.
final class TeamRuns {
  TeamRuns({
    required this.landing,
    required this.takesBack,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  final Landing landing;

  /// Takes back the lines [QuietTold.tells] gave, those owed still.
  final Future<void> Function(List<int> lines) takesBack;
  final DateTime Function() _now;
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  /// How long a run's log says nothing new before it's told.
  static const quietAfter = Duration(hours: 1);

  /// How often the log of one told is looked at for a new line.
  static const lookEvery = Duration(minutes: 1);

  /// The runs waited for now, by their locks.
  final _running = <String, _TeamRun>{};
  var _closed = false;

  /// Whether the run with [files] is waited for now ([ended]), so a stop
  /// reaches it.
  bool runs(LandFiles files) => _running.containsKey(files.lock);

  /// Since when the log of the run with [files] says nothing new, once that
  /// was told; null for one whose log moves, or that ended.
  DateTime? quietSince(LandFiles files) => _running[files.lock]?.quiet;

  /// Waits for the run with [files] to end ([Landing.outcome]), telling
  /// meanwhile, as [quiet] does, that its log says nothing new, and calling
  /// [moved] as what [quietSince] gives changes. With no [quiet], as for a
  /// check on another machine, whose log comes back as it ended, it's only
  /// waited for. One whose stop was asked as the server stopped is stopped
  /// first. Nothing of it is looked at, nor told, once this is done.
  Future<TeamRunEnd> ended(
    LandFiles files, {
    QuietTold? quiet,
    void Function()? moved,
  }) async {
    final run = _TeamRun(files, quiet, moved, _now());
    _running[files.lock] = run;
    try {
      if (await landing.stopAsked(files)) {
        unawaited(_stops(run, asked: false).then((_) {}, onError: _unstopped));
      }
      if (quiet != null) _looks(run);
      final ran = await landing.outcome(files);
      // From here on a stop finds nothing to end.
      _over(run);
      final stop = run.stop;
      if (stop != null) await stop.then((_) {}, onError: _unstopped);
      return (ran: ran, stopped: await landing.stopAsked(files));
    } finally {
      _over(run);
      await run.looking;
      try {
        if (!_closed) await _tookBack(run);
      } on Object catch (error) {
        _log('could not take back that ${files.output} said nothing: $error');
      }
    }
  }

  /// Ends the run with [files], waited for now, whole, with all it started
  /// ([Landing.stop]), as its coordinator asks: its end is then a stop's
  /// ([TeamRunEnd]), a restart in between too. Once, however often it's
  /// asked, but tried again when it couldn't. Returns once nothing of it
  /// runs; false for one that runs no more.
  ///
  /// Throws an [IOException] for one that couldn't be stopped, which may run
  /// on.
  Future<bool> stop(LandFiles files) async {
    final run = _running[files.lock];
    if (run == null) return false;
    await _stops(run, asked: true);
    return true;
  }

  Future<void> _stops(_TeamRun run, {required bool asked}) =>
      run.stop ??= landing.stop(run.files, asked: asked).onError((
        Object error,
        StackTrace stack,
      ) {
        run.stop = null;
        Error.throwWithStackTrace(error, stack);
      });

  void _unstopped(Object error) => _log('could not stop a run: $error');

  /// Looks at no log any more: what runs runs on, and the next start waits
  /// for it.
  void close() {
    _closed = true;
    for (final run in _running.values) {
      run.next?.cancel();
    }
  }

  /// [run] ended: it's neither stopped nor looked at from now on.
  void _over(_TeamRun run) {
    run.over = true;
    run.next?.cancel();
    if (identical(_running[run.files.lock], run)) {
      _running.remove(run.files.lock);
    }
  }

  void _looks(_TeamRun run) => run.looking = _look(run);

  /// Looks at [run]'s log, tells that it says nothing new, or takes that
  /// back, and looks again when that may change, while it runs. What fails is
  /// logged, and tried again in a minute.
  Future<void> _look(_TeamRun run) async {
    Duration? again = lookEvery;
    try {
      again = await _looked(run);
    } on Object catch (error) {
      _log('could not see whether ${run.files.output} goes on: $error');
    }
    if (again == null || run.over || _closed) return;
    run.next = _timer(again, () => _looks(run));
  }

  /// One look at [run]'s log ([_look]); returns how long till the next, null
  /// for one that ended, as while no server ran.
  Future<Duration?> _looked(_TeamRun run) async {
    if (!await _goesOn(run)) return null;
    final log = await File(run.files.output).stat();
    final last =
        (log.type == FileSystemEntityType.notFound ? run.began : log.modified)
            .toUtc();
    final told = (await landing.quietOf(run.files))?.since;
    if (told != null && !last.isAfter(told)) {
      _shows(run, told);
      return lookEvery;
    }
    if (told != null) await _tookBack(run);
    final now = _now();
    final left =
        quietAfter -
        (now.difference(last) - Sleeps.here.asleepBetween(last, now));
    if (left > Duration.zero) return left < quietAfter ? left : quietAfter;
    final words = await run.told!.says(last);
    // It may have ended as its log was read.
    if (!await _goesOn(run)) return null;
    final lines = await run.told!.tells(words);
    await landing.keepQuiet(run.files, (since: last, lines: lines));
    _shows(run, last);
    return lookEvery;
  }

  Future<bool> _goesOn(_TeamRun run) async =>
      !run.over && !_closed && await landing.runs(run.files) && !run.over;

  /// Takes back what was told of [run], by this server or one before it; none
  /// where nothing was.
  Future<void> _tookBack(_TeamRun run) async {
    if (run.quiet != null) {
      run.quiet = null;
      run.moved?.call();
    }
    if (await landing.quietOf(run.files) case final told?) {
      await takesBack(told.lines);
      await landing.keepQuiet(run.files, null);
    }
  }

  void _shows(_TeamRun run, DateTime since) {
    if (run.quiet == since || run.over) return;
    run.quiet = since;
    run.moved?.call();
  }
}

/// A run [TeamRuns.ended] waits for, since it [began] to.
final class _TeamRun {
  _TeamRun(this.files, this.told, this.moved, this.began);

  final LandFiles files;
  final QuietTold? told;
  final void Function()? moved;
  final DateTime began;

  /// Its coordinator's stop, while it goes on or once it's done.
  Future<void>? stop;

  /// Since when its log says nothing new, once told.
  DateTime? quiet;

  /// The look at its log under way, or the last.
  Future<void>? looking;
  Timer? next;
  var over = false;
}
