import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/login_shell.dart';
import '../process_tree.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../starts/starts.dart';
import 'agent_machine.dart' show olderVersion;
import 'agent_programs.dart';

/// Runs [program] with [arguments], as a launch would find it.
typedef RunProgram =
    Future<ProcessResult> Function(String program, List<String> arguments);

/// Makes a timer that calls [callback] once [after] has passed: the
/// clock's own, or a test's.
typedef VersionTimer = Timer Function(Duration after, void Function() callback);

/// The version of Claude Code and of Codex installed on this machine
/// (S147; agents.md, Onto a new Claude Code or Codex): each program's
/// `--version`, run as the launch recipe runs it, through the login shell
/// (LoginShell.exec), as the server starts and every [every]. An
/// agent on an older one moves onto it at its next rest (Relaunches).
///
/// Each program whose contract names its update runs it too (S436;
/// [AgentProgram.updateArgs], Codex's `codex update`), outside any chat,
/// through the same shell, as the server starts and [updateEvery] after
/// each run, and the versions are read again at once: a new one installed
/// moves the agents as any other found does.
final class AgentVersions {
  /// Reads each program through [shell], the login shell's form, bash's by
  /// default ([LoginShell.bash]), as a launch runs it, each check killed
  /// once it has run [checkFor], each update with the process group it
  /// leads, which [group] gives it, once it has run [updateFor]; or
  /// through [run], a test's, instead. A program that [mayBeHere] says isn't
  /// on this machine is asked nothing (S952).
  AgentVersions({
    this.run,
    this.mayBeHere = _anyIsHere,
    this.every = const Duration(minutes: 30),
    this.updateEvery = const Duration(days: 1),
    List<String>? shell,
    this.checkFor = const Duration(minutes: 1),
    this.updateFor = const Duration(minutes: 5),
    List<String>? group,
    DateTime Function()? now,
    VersionTimer? timer,
    void Function(String message)? log,
  }) : shell = shell ?? LoginShell.bash.exec,
       group = group ?? groupOn(macOS: Platform.isMacOS),
       _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {});

  /// What starts a program as the leader of a process group of its own,
  /// the program and its arguments after it, so that killing the group
  /// ends what it started too (S436's probe: `codex update` killed alone
  /// left its `sh` and `curl` to finish the update): Linux's `setsid`, and
  /// on macOS, which has none, perl's `setpgrp`.
  static List<String> groupOn({required bool macOS}) => macOS
      ? const [
          '/usr/bin/perl',
          '-e',
          r'setpgrp(0, 0); exec @ARGV or die "could not run $ARGV[0]: $!\n"',
          '--',
        ]
      : const ['setsid'];

  /// How often the installed versions are read again.
  final Duration every;

  /// How long after each run of the programs' updates they run again.
  final Duration updateEvery;

  /// The command a program runs through, the program and its arguments
  /// after it.
  final List<String> shell;

  /// How long a check may run before it's killed, as one hung in the
  /// login shell would stay.
  final Duration checkFor;

  /// How long an update may run before its group is killed, as one waiting
  /// on another install's lock, or on a slow download, would stay.
  final Duration updateFor;

  /// What starts each update as its own process group's leader
  /// ([groupOn]).
  final List<String> group;

  /// What each program runs through instead of [shell], a test's.
  final RunProgram? run;

  /// Whether a program may be on this machine, as it's asked now
  /// (MachineAdds.mayHave): one that isn't has no version and no update.
  final bool Function(AgentProgram program) mayBeHere;

  static bool _anyIsHere(AgentProgram program) => true;

  /// The checks and updates running now, each with how to stop it, as the
  /// versions close.
  final _running = <Process, void Function()>{};
  final DateTime Function() _now;
  final VersionTimer _timer;
  final void Function(String message) _log;

  final _installed = <AgentKind, ({String version, DateTime foundAt})>{};

  /// How many checks have begun, each numbered as it begins.
  var _checks = 0;

  /// Each program's check whose answer last told its version, by its
  /// number: an answer from a check begun before it is older, and tells
  /// nothing.
  final _told = <AgentKind, int>{};
  final _looks = <Future<void> Function(AgentKind kind)>[];

  /// What runs before each of the reads that come [every] so often: a look
  /// for the programs themselves, one of yours added or gone since
  /// (MachineAdds.look; S864). Set by the server.
  Future<void> Function()? lookFirst;
  Timer? _again;
  Timer? _updateAgain;
  var _closed = false;

  /// What the program of [kind] is as installed, as last read; null before
  /// the first read, and when it couldn't be read.
  String? installed(AgentKind kind) => _installed[kind]?.version;

  /// When the server first read [kind]'s installed version as it is now:
  /// an agent on an older one moves at a rest after it. Null with none.
  DateTime? foundAt(AgentKind kind) => _installed[kind]?.foundAt;

  /// Has [look] told of each vendor whose installed version changed, as
  /// each read finds it, the read completing once [look] is done: what the
  /// version asks of the agents, as their moves (VersionMoves), holds once
  /// the read does. Returns how to stop.
  void Function() whenFound(Future<void> Function(AgentKind kind) look) {
    _looks.add(look);
    return () => _looks.remove(look);
  }

  /// Reads each program now, then again every [every]; and, that first
  /// read done, runs their updates ([update]), then again [updateEvery]
  /// after each run ends.
  Future<void> start() async {
    await read();
    _schedule();
    unawaited(update().whenComplete(_scheduleUpdate));
  }

  void _schedule() {
    if (_closed) return;
    _again = _timer(every, () {
      unawaited(_lookAndRead().whenComplete(_schedule));
    });
  }

  Future<void> _lookAndRead() async {
    try {
      await lookFirst?.call();
    } on Object catch (error) {
      _log('could not look for the programs: $error');
    }
    await read();
  }

  void _scheduleUpdate() {
    if (_closed) return;
    _updateAgain = _timer(updateEvery, () {
      unawaited(update().whenComplete(_scheduleUpdate));
    });
  }

  /// Stops the reads and updates to come, and kills each check and update
  /// running now, an update with the group it leads: it sends their kill,
  /// and each process ends as the system takes it down, after the close
  /// returns.
  Future<void> close() async {
    _closed = true;
    _again?.cancel();
    _updateAgain?.cancel();
    for (final stop in _running.values.toList()) {
      stop();
    }
  }

  /// Runs each program's own update, where its contract names one
  /// ([AgentProgram.updateArgs]), then reads the version of each that ran
  /// at once, and of those alone, so that no other program's check holds
  /// it up. One that fails, or runs over its time, is logged with the last
  /// line it wrote to stderr, and waits for the next run: only its exit
  /// tells.
  Future<void> update() async {
    final ran = <AgentProgram>[];
    for (final program in agentPrograms) {
      final AgentProgram(:command, :updateArgs) = program;
      if (updateArgs == null || !mayBeHere(program)) continue;
      if (_closed) return;
      ran.add(program);
      final what = [command, ...updateArgs].join(' ');
      try {
        final updated = await (run ?? _updateThroughShell)(
          command,
          updateArgs,
        );
        if (updated.exitCode != 0) {
          _log(
            '$what failed: exit ${updated.exitCode}, '
            '${_lastLine('${updated.stderr}')}',
          );
        }
      } on Object catch (error) {
        _log('could not run $what: $error');
      }
    }
    if (ran.isNotEmpty && !_closed) await _read(ran);
  }

  /// The last line of [text] that holds anything, trimmed.
  static String _lastLine(String text) => text
      .split('\n')
      .map((line) => line.trim())
      .lastWhere((line) => line.isNotEmpty, orElse: () => '');

  /// Reads each program's installed version now; one that can't be read
  /// keeps none, and is logged.
  Future<void> read() => _read(agentPrograms);

  /// Reads the installed version of each of [programs], in turn. A check
  /// answering after one begun later has told (S436), as a read that was
  /// under way as an update installed a new version, tells nothing: its
  /// version is the older.
  Future<void> _read(Iterable<AgentProgram> programs) async {
    for (final each in programs) {
      if (_closed) return;
      final AgentProgram(:kind, command: program) = each;
      final check = ++_checks;
      final version = mayBeHere(each) ? await _versionOf(program) : null;
      if (_closed) return;
      if (check < (_told[kind] ?? 0)) continue;
      _told[kind] = check;
      final before = _installed[kind]?.version;
      if (version == before) continue;
      if (version == null) {
        _installed.remove(kind);
      } else {
        _installed[kind] = (version: version, foundAt: _now().toUtc());
        _log('$program $version is installed');
      }
      for (final look in _looks.toList()) {
        try {
          await look(kind);
        } on Object catch (error) {
          _log('could not tell $program\'s version: $error');
        }
      }
    }
  }

  /// The version [program] prints, asked now; null for one that can't be
  /// read, which is logged.
  Future<String?> _versionOf(String program) async {
    try {
      final ran = await (run ?? _throughShell)(program, const ['--version']);
      final version = ran.exitCode == 0 ? versionIn('${ran.stdout}') : null;
      if (version == null) {
        _log(
          'no version from $program --version: exit ${ran.exitCode}, '
          '${'${ran.stderr}'.trim()}',
        );
      }
      return version;
    } on Object catch (error) {
      _log('could not run $program --version: $error');
      return null;
    }
  }

  /// The version a program's `--version` prints in [output], as Claude
  /// Code's `2.1.330 (Claude Code)` and Codex's `codex-cli 0.169.0` do:
  /// the first of its last line that names one, after what the login
  /// shell's own files print before it, such as `nvm 0.39.0`; null for
  /// none.
  static String? versionIn(String output) {
    final dotted = RegExp(r'\d+(?:\.\d+)+');
    for (final line in output.split('\n').reversed) {
      if (dotted.firstMatch(line) case final match?) return match.group(0);
    }
    return null;
  }

  /// Whether [installed] is newer than [running], the version an agent
  /// would move from, part by part, as the records order them
  /// ([olderVersion]).
  static bool newer(String installed, String running) =>
      olderVersion(running, installed);

  /// [program] run through [shell], as hc runs a launch's; killed, and a
  /// [TimeoutException], once it has run [checkFor] with its output still
  /// open.
  Future<ProcessResult> _throughShell(
    String program,
    List<String> arguments,
  ) => _runThroughShell(program, arguments, limit: checkFor);

  /// [program] run through [shell] as [_throughShell] runs it, started by
  /// [group] as its process group's leader, the whole group killed once it
  /// has run [updateFor]: what it started is killed with it, one that
  /// holds its output open after it ended too.
  Future<ProcessResult> _updateThroughShell(
    String program,
    List<String> arguments,
  ) => _runThroughShell(
    program,
    arguments,
    limit: updateFor,
    ownGroup: true,
  );

  Future<ProcessResult> _runThroughShell(
    String program,
    List<String> arguments, {
    required Duration limit,
    bool ownGroup = false,
  }) async {
    final command = [if (ownGroup) ...group, ...shell, program, ...arguments];
    // An update writes, in its own group: it's no run to lose with a spawner.
    final start = ownGroup ? Process.start : Starts.here.start;
    final process = await start(command.first, command.sublist(1));
    final itself = processNow(process.pid);
    // Its group's id is its own pid, as [group] started it.
    void stop() => ownGroup
        ? Process.killPid(-process.pid, ProcessSignal.sigkill)
        : process.kill(ProcessSignal.sigkill);
    // Closed as it started: it runs no longer than the versions.
    if (_closed) {
      stop();
      await process.exitCode;
      throw StateError('the versions closed as $program started');
    }
    _running[process] = stop;
    try {
      unawaited(process.stdin.close());
      // Any bytes, read as they come: a malformed one is no failure.
      const decoder = Utf8Decoder(allowMalformed: true);
      // It's done once it ended and its output closed, which what it
      // started may hold open after it.
      final (exitCode, out, err) =
          await (
            process.exitCode,
            process.stdout.transform(decoder).join(),
            process.stderr.transform(decoder).join(),
          ).wait.timeout(
            limit,
            onTimeout: () async {
              if (ownGroup) {
                stop();
              } else {
                await endWhole(
                  [
                    ?itself,
                    ...await startedBy(process.pid, starts: Starts.here),
                  ],
                  starts: Starts.here,
                  outright: true,
                );
              }
              throw TimeoutException('$program ran over its time', limit);
            },
          );
      return ProcessResult(process.pid, exitCode, out, err);
    } finally {
      _running.remove(process);
    }
  }
}
