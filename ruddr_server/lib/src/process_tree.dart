import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:io' as io show pid;

import 'machine/system_reader.dart';
import 'process_end.dart' show endProcessWithin;
import 'said_duration.dart' show limitWords;
import 'starts/starts.dart';

/// What a program that had its time ends with (S902), ended with all it
/// started: a [ProcessException], as one that couldn't run ends with, so what
/// waited on it goes on as it does then.
final class TookTooLong extends ProcessException {
  TookTooLong(String executable, List<String> arguments, this.limit)
    : super(
        executable,
        arguments,
        'it took more than ${limitWords(limit)}, and was ended',
      );

  /// The time it had.
  final Duration limit;
}

/// What [read] gives of [process], a run of [executable] with [arguments],
/// which may take [limit], or as long as it does for null: the one way the
/// server ends a program that never answers (S902), whoever started it. Past
/// it, the program is ended with all it started ([endWhole]), at once with
/// [outright], and alone when it [startsNothing]; [starts] says so in its log.
///
/// All that [read] waits for counts: a program that ended can leave another
/// that holds its output open. The time is [timer]'s, [Timer.new]'s unless
/// given.
///
/// Throws [TookTooLong] then, once they're gone.
Future<T> endedWithin<T>(
  Process process,
  Duration? limit,
  Future<T> Function() read, {
  required String executable,
  List<String> arguments = const [],
  Starts? starts,
  bool outright = false,
  bool startsNothing = false,
  Timer Function(Duration after, void Function() then) timer = Timer.new,
}) {
  final runs = starts ?? Starts.here;
  final given = Completer<T>();
  final itself = limit == null ? null : processNow(process.pid);
  // Ended by its limit: what's read of it from then on is no answer.
  var late = false;
  final waits = limit == null
      ? null
      : timer(limit, () async {
          late = true;
          final ranOut = TookTooLong(executable, arguments, limit);
          runs.say('$executable: ${ranOut.message}');
          await endWhole(
            [
              ?itself,
              if (!startsNothing) ...await startedBy(process.pid, starts: runs),
            ],
            starts: runs,
            outright: outright,
          );
          given.completeError(ranOut);
        });
  unawaited(
    read().then(
      (value) {
        waits?.cancel();
        if (!late) given.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        waits?.cancel();
        if (!late) given.completeError(error, stack);
      },
    ),
  );
  return given.future;
}

/// What [process], which this one started by dart:io itself, printed, and its
/// exit, as `Process.run` gives them, its stdin closed; ended once it took
/// [limit] ([endedWithin]).
Future<ProcessResult> ranWithin(
  Process process,
  Duration limit, {
  required String executable,
  List<String> arguments = const [],
}) {
  // It ended without reading it: its exit tells.
  unawaited(process.stdin.close().then<void>((_) {}, onError: (Object _) {}));
  return endedWithin(
    process,
    limit,
    () async {
      final (out, err, code) = await (
        process.stdout.transform(systemEncoding.decoder).join(),
        process.stderr.transform(systemEncoding.decoder).join(),
        process.exitCode,
      ).wait;
      return ProcessResult(process.pid, code, out, err);
    },
    executable: executable,
    arguments: arguments,
  );
}

/// A process another started, itself or through one of its own: its [pid],
/// that of the one [by] which it started, when it began, [at], as the system
/// counts it, so that one its pid comes back for reads as another, and its
/// [command], with its arguments.
typedef StartedProcess = ({int pid, int by, int at, String command});

/// Process [pid], which this one started just now, for [endWhole] later: null
/// when it has ended already.
StartedProcess? processNow(int pid) => switch (_system.startedAt(pid)) {
  final at? => (pid: pid, by: io.pid, at: at, command: ''),
  null => null,
};

/// What process [pid] started and is there still, with what those started,
/// each after the one that did, asked by a run of [starts]; none when it can't
/// be told.
Future<List<StartedProcess>> startedBy(int pid, {required Starts starts}) =>
    _startedBy({pid}, starts);

Future<List<StartedProcess>> _startedBy(Set<int> pids, Starts starts) async {
  final ProcessResult listed;
  try {
    listed = await starts.run('ps', [
      '-A',
      '-ww',
      '-o',
      'pid=,ppid=,args=',
    ], startsNothing: true);
  } on ProcessException {
    return const [];
  }
  final all = [
    for (final line in LineSplitter.split('${listed.stdout}'))
      if (_listed.firstMatch(line) case final row?)
        (pid: int.parse(row[1]!), by: int.parse(row[2]!), command: row[3]!),
  ];
  final under = <StartedProcess>[];
  var nearest = pids;
  while (nearest.isNotEmpty) {
    final next = [
      for (final (:pid, :by, :command) in all)
        if (nearest.contains(by))
          if (_system.startedAt(pid) case final at?)
            (pid: pid, by: by, at: at, command: command),
    ];
    under.addAll(next);
    nearest = {for (final each in next) each.pid};
  }
  return under;
}

final _listed = RegExp(r'^\s*(\d+)\s+(\d+)\s+(.*)$');

final _system = SystemReader.here();

/// Ends each of [all], a program and what it started ([processNow],
/// [startedBy]): SIGTERM, and [within] to end, then SIGKILL, to what those that
/// stayed started meanwhile too; or SIGKILL at once with [outright], as an
/// interactive shell ignores the other. Done once none is there, or [within]
/// passed again: a program ended alone leaves what it started, a window for a
/// password with it. That they're there is asked of the system, as a program
/// that ended isn't told so while another holds its output.
Future<void> endWhole(
  List<StartedProcess> all, {
  required Starts starts,
  Duration within = endProcessWithin,
  bool outright = false,
}) async {
  if (outright) {
    await _endedBy(ProcessSignal.sigkill, all, within);
    return;
  }
  final left = await _endedBy(ProcessSignal.sigterm, all, within);
  if (left.isEmpty) return;
  await _endedBy(ProcessSignal.sigkill, [
    ...left,
    ...await _startedBy({for (final each in left) each.pid}, starts),
  ], within);
}

/// Sends [signal] to each of [all] that's there, and gives those there still
/// once none is, or [within] passed.
Future<List<StartedProcess>> _endedBy(
  ProcessSignal signal,
  List<StartedProcess> all,
  Duration within,
) async {
  bool isThere(StartedProcess each) => _system.startedAt(each.pid) == each.at;
  var left = [...all.where(isThere)];
  for (final each in left) {
    Process.killPid(each.pid, signal);
  }
  final waited = Stopwatch()..start();
  while (left.isNotEmpty && waited.elapsed < within) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    left = [...left.where(isThere)];
  }
  return left;
}
