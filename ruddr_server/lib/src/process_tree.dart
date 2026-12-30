import 'dart:convert';
import 'dart:io';

import 'machine/system_reader.dart';
import 'process_end.dart' show endProcess, endProcessWithin;
import 'starts/starts.dart';

/// A process another started, itself or through one of its own: its [pid],
/// that of the one [by] which it started, when it began, [at], as the system
/// counts it, so that one its pid comes back for reads as another, and its
/// [command], with its arguments.
typedef StartedProcess = ({int pid, int by, int at, String command});

/// What process [pid] started and is there still, with what those started,
/// each after the one that did, asked by a run of [starts]; none when it can't
/// be told.
Future<List<StartedProcess>> startedBy(int pid, {required Starts starts}) =>
    _startedBy({pid}, starts);

Future<List<StartedProcess>> _startedBy(Set<int> pids, Starts starts) async {
  final ProcessResult listed;
  try {
    listed = await starts.run('ps', ['-A', '-ww', '-o', 'pid=,ppid=,args=']);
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

/// Ends [process] as [endProcess] does, and each of [under], what it started
/// ([startedBy]), the same way: SIGTERM, and [within] to end, then SIGKILL, to
/// what those that stayed started meanwhile too. Done once none is there, or
/// [within] passed again: a program ended alone leaves what it started, a
/// window for a password with it.
Future<void> endWhole(
  Process process,
  List<StartedProcess> under, {
  required Starts starts,
  Duration within = endProcessWithin,
}) async {
  final ended = endProcess(process, within: within);
  var left = await _endedBy(ProcessSignal.sigterm, under, within);
  if (left.isNotEmpty) {
    left = await _endedBy(ProcessSignal.sigkill, [
      ...left,
      ...await _startedBy({for (final each in left) each.pid}, starts),
    ], within);
  }
  await ended;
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
