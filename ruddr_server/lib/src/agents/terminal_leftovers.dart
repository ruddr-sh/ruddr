import 'dart:async';
import 'dart:io';

import '../machine/system_reader.dart';

/// What a terminal's programs leave running as it ends (S628): each
/// process that carries the terminal's address on its core, which hc
/// gives every program it runs as `HC_TERMINAL_ID` and `HC_TERMINAL_SOCKET`
/// and whatever they start inherits, even one in a session of its own, as
/// Claude runs each of its commands, or one under `nohup`; and the
/// processes that run under those, as macOS shows another's process none
/// of the environment of its own programs, as `/bin/bash`, but does show
/// that of the program that started them.
///
/// Up to 0.1.18, hc ended them all as the terminal ended; from 0.1.19 it
/// ends its program's process group and its foreground's alone. So the
/// server ends the rest of each terminal it ends ([end]), as 0.1.18 did,
/// whatever the core's version: a test run, a dev server or a watcher a
/// chat left running ends with it. Read as it ends, so nothing is read of
/// the terminal's program: what your login shell on a Mac, which shows
/// none of its own, left, out of its tree as `( … & )` leaves it, carries
/// the address all the same.
///
/// Never the server's own process, what it runs under or what it runs,
/// nor hc's own processes, which carry `HC_RUNTIME`, nor what runs under
/// them: a terminal's program may start a core of its own, as a test
/// does, which carries the terminal's address and isn't its. A terminal
/// another started, as `ruddr agent start` does, carries an address of
/// its own. A process that drops its environment escapes, as it escapes
/// hc.
final class TerminalLeftovers {
  TerminalLeftovers(
    this.system, {
    required this.socket,
    int? server,
    void Function(String message)? log,
  }) : server = server ?? pid,
       _log = log ?? ((_) {});

  /// The system's processes, as the server's one reader reads them.
  final SystemReader system;

  /// The socket of the core whose terminals these are, as the server
  /// reaches it.
  final String socket;

  /// The server's own process.
  final int server;

  final void Function(String message) _log;

  /// The variable hc's own processes carry, `1`.
  static const runtimeName = 'HC_RUNTIME';

  /// The variable hc gives each of a terminal's programs its address in.
  static const terminalName = 'HC_TERMINAL_ID';

  /// The variable hc gives each of a terminal's programs its core's socket
  /// in.
  static const socketName = 'HC_TERMINAL_SOCKET';

  /// How long it waits between its looks at what's left.
  static const _look = Duration(milliseconds: 100);

  /// The processes [terminal] left running now, and those that run under
  /// them, as [TerminalLeftovers] tells; none where the system can't be
  /// read.
  Future<Set<int>> leftBy(String terminal) async {
    final processes = (await system.read())?.processes;
    if (processes == null) return {};
    final parents = {
      for (final process in processes.values)
        if (!process.zombie) process.pid: process.parent,
    };
    final children = <int, List<int>>{};
    for (final MapEntry(key: pid, value: parent) in parents.entries) {
      (children[parent] ??= []).add(pid);
    }
    Set<int> under(Iterable<int> roots, {Set<int> past = const {}}) {
      final found = <int>{};
      final waiting = [...roots];
      while (waiting.isNotEmpty) {
        final pid = waiting.removeLast();
        if (past.contains(pid) || !found.add(pid)) continue;
        waiting.addAll(children[pid] ?? const []);
      }
      return found;
    }

    // The server, what runs under it, and what it runs under.
    final kept = under([server]);
    for (
      int? at = parents[server];
      at != null && at > 0 && kept.add(at);
      at = parents[at]
    ) {}
    final ours = _canonical(socket);
    final sockets = <String, bool>{};
    final hc = <int>{};
    final carriers = <int>[];
    for (final pid in parents.keys) {
      if (kept.contains(pid)) continue;
      if (system.variableOf(pid, runtimeName) == '1') {
        hc.add(pid);
        continue;
      }
      if (system.variableOf(pid, terminalName) != terminal) continue;
      final socket = system.variableOf(pid, socketName);
      if (socket == null) continue;
      if (sockets[socket] ??= _canonical(socket) == ours) carriers.add(pid);
    }
    return under(carriers, past: {...kept, ...hc});
  }

  /// [path] with its links resolved, as a Mac's `/var` names
  /// `/private/var`; as it's named, for one that's gone.
  static String _canonical(String path) {
    try {
      return File(path).resolveSymbolicLinksSync();
    } on FileSystemException {
      return path;
    }
  }

  /// Ends what [terminal] left running ([leftBy]): TERM to each, then
  /// [grace] for them to end; then KILL to each still there, one started
  /// meanwhile too, and as long again for them to go. As it waits, it
  /// looks only at those it signalled, by their parents, so that a program
  /// that ignores TERM costs the server two looks at the system, not one
  /// each time. Says in its log what it ended, and what it couldn't.
  Future<void> end(String terminal, {required Duration grace}) async {
    var left = await leftBy(terminal);
    if (left.isEmpty) return;
    final ended = <int>{};
    for (final signal in [ProcessSignal.sigterm, ProcessSignal.sigkill]) {
      if (signal == ProcessSignal.sigkill) left = await leftBy(terminal);
      if (left.isEmpty) break;
      ended.addAll(left);
      for (final pid in left) {
        Process.killPid(pid, signal);
      }
      final waited = Stopwatch()..start();
      while (left.isNotEmpty && waited.elapsed < grace) {
        await Future<void>.delayed(_look);
        left = {
          for (final pid in left)
            if (system.parentOf(pid) != null) pid,
        };
      }
    }
    final gone = ended.difference(left).length;
    _log(
      'ended ${gone == 1 ? 'a process' : '$gone processes'} $terminal left '
      'running${left.isEmpty ? '' : '; ${left.join(', ')} still run'}',
    );
  }
}
