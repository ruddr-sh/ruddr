import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The programs the app's tests run, as cmake, git and the scripts of this
// package: each is its test's own, and goes with it.

/// Runs [program] with [arguments] as [Process.run] does, and gives what it
/// gave. One that still runs as its test ends, as past the test's limit, is
/// stopped with whatever it started, before the folders the test made
/// earlier go (L579): the wait for it never ends then, as nothing waits for
/// a test that's over.
Future<ProcessResult> runProgram(
  String program,
  List<String> arguments, {
  Map<String, String>? environment,
  bool includeParentEnvironment = true,
}) async {
  final process = await Process.start(
    program,
    arguments,
    environment: environment,
    includeParentEnvironment: includeParentEnvironment,
  );
  // Nobody answers it: one that asks reads its input's end at once.
  unawaited(process.stdin.close());
  var ended = false;
  var stopped = false;
  addTearDown(() async {
    if (ended) return;
    stopped = true;
    await stopTree(process.pid);
  });
  final said = [
    process.stdout.transform(systemEncoding.decoder).join(),
    process.stderr.transform(systemEncoding.decoder).join(),
  ];
  final exit = await process.exitCode;
  final [out, err] = await Future.wait(said);
  ended = true;
  if (stopped) await Completer<void>().future;
  return ProcessResult(process.pid, exit, out, err);
}

/// Stops the process [root] and every process under it, by their pids: each
/// is held first, so none starts another as the rest go, then killed.
/// Completes once none of them runs. One already gone is passed over.
Future<void> stopTree(int root) async {
  final held = <int>{};
  for (var round = 0; round < 3; round++) {
    final more = _treeOf(root, _processes()).difference(held);
    if (more.isEmpty) break;
    for (final pid in more) {
      Process.killPid(pid, ProcessSignal.sigstop);
    }
    held.addAll(more);
  }
  for (final pid in held) {
    Process.killPid(pid, ProcessSignal.sigkill);
  }
  while (held.any(_runningIn(_processes()))) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Whether the process [pid] runs: it's there, and not a zombie whose
/// parent hasn't read its end yet.
bool isRunning(int pid) => _runningIn(_processes())(pid);

/// Whether a pid runs among [processes]: there, and no zombie.
bool Function(int pid) _runningIn(Map<int, _Listed> processes) =>
    (pid) => switch (processes[pid]) {
      final listed? => !listed.zombie,
      null => false,
    };

/// A process as `ps` lists it: its parent's pid, and whether it's a zombie.
typedef _Listed = ({int parent, bool zombie});

/// Every process this machine runs, by its pid, as `ps` lists them, on
/// Linux and macOS alike, which has no `/proc` (A377).
Map<int, _Listed> _processes() {
  final listed = Process.runSync('ps', ['-A', '-o', 'pid=,ppid=,stat=']);
  if (listed.exitCode != 0) {
    throw StateError('ps listed no processes: ${listed.stderr}');
  }
  return {
    for (final line in (listed.stdout as String).split('\n'))
      if (line.trim().split(RegExp(r'\s+')) case [
        final pid,
        final parent,
        final state,
        ...,
      ])
        int.parse(pid): (
          parent: int.parse(parent),
          zombie: state.startsWith('Z'),
        ),
  };
}

/// [root] and the pids of the processes under it among [processes]: none
/// when [root] doesn't run.
Set<int> _treeOf(int root, Map<int, _Listed> processes) {
  if (!_runningIn(processes)(root)) return {};
  final children = <int, List<int>>{};
  for (final MapEntry(key: pid, value: listed) in processes.entries) {
    (children[listed.parent] ??= []).add(pid);
  }
  final tree = <int>{root};
  final queue = [root];
  while (queue.isNotEmpty) {
    for (final child in children[queue.removeLast()] ?? const <int>[]) {
      if (tree.add(child)) queue.add(child);
    }
  }
  return tree;
}
