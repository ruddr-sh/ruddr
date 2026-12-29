import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../machine/process_reads.dart';
import '../machine/system_reader.dart';
import 'restart_words.dart' show hcStopReason;

/// What a terminal's programs leave running as they end (S628, S637):
/// each process that carries the terminal's address on its core, which hc
/// gives every program it runs as `HC_TERMINAL_ID` and `HC_TERMINAL_SOCKET`
/// and whatever they start inherits, even one in a session of its own, as
/// Claude runs each of its commands, or one under `nohup`; and the
/// processes that run under those, as macOS shows another's process none
/// of the environment of its own programs, as `/bin/bash`, but does show
/// that of the program that started them.
///
/// Up to 0.1.18, hc ended them all as the terminal's program ended; from
/// 0.1.19 it ends its program's process group and its foreground's alone.
/// So the server ends the rest, as 0.1.18 did, whatever the core's
/// version: as it ends a terminal ([end]), as a program of its own
/// terminals ends by itself, and as it finds one that ended while it was
/// away ([follow]). A test run, a dev server or a watcher a chat left
/// running ends with it. Read as the program ended, so nothing is read of
/// it first: what a program that ended at once, or your login shell on a
/// Mac, which shows none of its own, left, carries its address all the
/// same.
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
    required this.processes,
    required this.socket,
    int? server,
    void Function(String message)? log,
  }) : server = server ?? pid,
       _log = log ?? ((_) {});

  /// The system, asked of one process by its pid.
  final SystemReader system;

  /// The system's processes, all of them read off the server's loop, once
  /// for all the terminals that end meanwhile (S726).
  final ProcessReads processes;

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

  /// Each end under way, by its terminal's address.
  final _ending = <String, Future<void>>{};

  /// The processes [terminal] left running now, and those that run under
  /// them, as [TerminalLeftovers] tells, each with when it started; none
  /// where the system can't be read.
  Future<Map<int, int>> leftBy(String terminal) async =>
      (await _leftByEach({terminal}))[terminal] ?? {};

  /// What each of [terminals] left running now, by its address, read of
  /// one look at the system; those that left nothing left out.
  Future<Map<String, Map<int, int>>> _leftByEach(Set<String> terminals) async =>
      await processes.read(
        _LeftAsk(terminals, socket: socket, server: server),
      ) ??
      {};

  /// Those of [left] that run still: one whose pid another took since, which
  /// started at another time, has ended.
  Map<int, int> _still(Map<int, int> left) => {
    for (final MapEntry(key: pid, value: start) in left.entries)
      if (system.startedAt(pid) == start) pid: start,
  };

  /// Ends what [terminal] left running ([leftBy]): TERM to each, then
  /// [grace] for them to end; then KILL to each still there, one started
  /// meanwhile too, and as long again for them to go. As it waits, it
  /// looks only at those it signalled, each by its pid, so that a program
  /// that ignores TERM costs the server two looks at the system, not one
  /// each time. It signals none whose pid another process took since the
  /// look ([_still]). Says in its log what it ended, and what it couldn't.
  /// One end at a time for a terminal: while one is under way, it's the one
  /// this waits for.
  Future<void> end(String terminal, {required Duration grace}) =>
      _ending[terminal] ??= _end(terminal, grace).whenComplete(() {
        _ending.remove(terminal);
      });

  Future<void> _end(String terminal, Duration grace) async {
    var left = await leftBy(terminal);
    if (left.isEmpty) return;
    final ended = <int>{};
    for (final signal in [ProcessSignal.sigterm, ProcessSignal.sigkill]) {
      if (signal == ProcessSignal.sigkill) left = await leftBy(terminal);
      left = _still(left);
      if (left.isEmpty) break;
      ended.addAll(left.keys);
      for (final pid in left.keys) {
        Process.killPid(pid, signal);
      }
      final waited = Stopwatch()..start();
      while (left.isNotEmpty && waited.elapsed < grace) {
        await Future<void>.delayed(_look);
        left = _still(left);
      }
    }
    if (ended.isEmpty) return;
    final gone = ended.where((pid) => !left.containsKey(pid)).length;
    _log(
      'ended ${gone == 1 ? 'a process' : '$gone processes'} $terminal left '
      'running${left.isEmpty ? '' : '; ${left.keys.join(', ')} still run'}',
    );
  }

  /// Follows [changes], of the core's terminals the server's own (S637):
  /// as one's program ends, by itself or as the server ended it, what it
  /// left ends ([end]), given [grace]; and as hc gives them again whole, as
  /// the server starts or comes back to hc, what each that ended meanwhile
  /// left ends too. On 0.1.18, hc ended it all before it said the program
  /// ended, so nothing's left to end. One hc lost isn't followed: hc ends
  /// what a lost terminal left itself. Nor one that leaves the server's
  /// terminals live, as one labelled out of them does: its program runs
  /// on, and what it left with it.
  StreamSubscription<HcChange> follow(
    Stream<HcChange> changes, {
    required Duration grace,
  }) => changes.listen((change) {
    switch (change) {
      case HcChanged(:final before, :final terminal)
          when before.live && _endedHere(terminal):
        _follows(end(terminal.address, grace: grace));
      case HcResync(:final terminals):
        _follows(
          _endEach({
            for (final terminal in terminals.values)
              if (_endedHere(terminal)) terminal.address,
          }, grace: grace),
        );
      case _:
    }
  });

  /// What [follow] set going and hasn't ended.
  final _following = <Future<void>>{};

  /// Keeps [work] among [_following] until it ends, its failure logged.
  void _follows(Future<void> work) {
    final followed = work.catchError(
      (Object error) => _log('could not end what a terminal left: $error'),
    );
    _following.add(followed);
    unawaited(followed.whenComplete(() => _following.remove(followed)));
  }

  /// Whether [terminal]'s program ended, and not as hc lost it. One hc's own
  /// stop ended, ended here too (S772): hc ended that program itself, with
  /// nothing lost to it.
  static bool _endedHere(HcTerminal terminal) =>
      !terminal.live && (!terminal.lost || terminal.reason == hcStopReason);

  /// Ends what each of [terminals] left ([end]), read first of one look at
  /// the system, so that the many that left nothing cost one look.
  Future<void> _endEach(
    Set<String> terminals, {
    required Duration grace,
  }) async {
    if (terminals.isEmpty) return;
    final left = await _leftByEach(terminals);
    await Future.wait([
      for (final terminal in left.keys) end(terminal, grace: grace),
    ]);
  }

  /// Once each end under way, and what [follow] set going, has ended.
  Future<void> get settled => Future.wait([..._ending.values, ..._following]);
}

/// What each of [terminals], of the core at [socket], left running
/// ([TerminalLeftovers]), found where the processes are read.
final class _LeftAsk implements ProcessAsk<Map<String, Map<int, int>>> {
  const _LeftAsk(this.terminals, {required this.socket, required this.server});

  final Set<String> terminals;
  final String socket;
  final int server;

  @override
  Map<String, Map<int, int>> answer(ProcessLook look) {
    final processes = look.reading?.processes;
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
    final carriers = <String, List<int>>{};
    for (final pid in parents.keys) {
      if (kept.contains(pid)) continue;
      if (look.variableOf(pid, TerminalLeftovers.runtimeName) == '1') {
        hc.add(pid);
        continue;
      }
      final terminal = look.variableOf(pid, TerminalLeftovers.terminalName);
      if (terminal == null || !terminals.contains(terminal)) continue;
      final socket = look.variableOf(pid, TerminalLeftovers.socketName);
      if (socket == null) continue;
      if (sockets[socket] ??= _canonical(socket) == ours) {
        (carriers[terminal] ??= []).add(pid);
      }
    }
    return {
      for (final MapEntry(key: terminal, value: roots) in carriers.entries)
        terminal: {
          for (final pid in under(roots, past: {...kept, ...hc}))
            pid: processes[pid]!.start,
        },
    };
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
}
