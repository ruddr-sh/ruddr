import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/refusal_words.dart' show sentenceOf;

import '../agents/agent_programs.dart';
import '../agents/agent_versions.dart' show AgentVersions;
import '../generated/protocol.dart';
import 'installers.dart';
import 'programs.dart' show runnableOf;
import 'this_machine.dart';

/// What Ruddr adds to this machine while it runs (S580; startup.md, The
/// first minutes): hc, by itself as the server starts without it, and the
/// agent you pick, each with its maker's own installer ([installers]), and
/// the tools this machine has now: those its start found ([machine]), and
/// each it added since, found where its installer put it, with no restart.
/// And what you add or remove yourself (S864): [look] looks again for each
/// agent's own program, and one it finds, or finds gone, goes the way of one
/// Ruddr adds.
///
/// - **As you:** an installer runs in your login shell, as an interactive
///   login shell, with a clean environment, your home, your name and your
///   XDG folders, its profile giving the rest; with no input and no
///   terminal, so nothing it runs can ask for sudo or anything else.
/// - **One at a time:** another add while one runs is refused, whichever
///   it adds.
/// - **Its own process group:** all it starts ends with it once it runs
///   [limit], and as the server stops ([close]), so a server started
///   again finds nothing under way, and what's still missing is missing.
final class MachineAdds {
  MachineAdds({
    required this.machine,
    required this.installers,
    required this.environment,
    this.limit = const Duration(minutes: 10),
    this.shellWait = const Duration(seconds: 10),
    this.root = '',
    this.lookWait = const Duration(seconds: 5),
    this.lookAfter = const Duration(seconds: 10),
    List<String>? group,
    void Function(String message)? log,
  }) : group = group ?? AgentVersions.groupOn(macOS: Platform.isMacOS),
       _log = log ?? ((_) {});

  /// This machine as the server's start found it.
  final ThisMachine machine;

  /// The makers' installers, `config/installers`.
  final Installers installers;

  /// The server's environment, where your home, your name and your XDG
  /// folders are read, and where a tool added is looked for again as the
  /// start looked for it ([ThisMachine.findAgain]).
  final Map<String, String> environment;

  /// How long an installer may run before its group is stopped.
  final Duration limit;

  /// How long your login shell has to give its PATH as a tool added is
  /// looked for.
  final Duration shellWait;

  /// The system's own folders' root, '' but in a test's.
  final String root;

  /// How long your login shell has to give its PATH to a look, which goes on
  /// with the last it gave when it doesn't, as a profile may wait for a key.
  final Duration lookWait;

  /// How long after a look finds a program gone it looks once more, as an
  /// update may take its program away for a moment.
  final Duration lookAfter;

  /// What starts each installer as its own process group's leader
  /// (AgentVersions.groupOn).
  final List<String> group;

  final void Function(String message) _log;

  /// What follows each tool added, once it's found where its installer put
  /// it, or where you did ([look]): hc's core started, an agent's version and
  /// login read. [adding] says an add is under way until this is done. Set by
  /// the server.
  Future<void> Function(Tool tool, String path)? onAdded;

  /// What follows each agent's program that [look] finds gone: its version
  /// and login read no more. Set by the server.
  Future<void> Function(Tool tool)? onGone;

  /// Told each time [adding] or [missing] changes, so the machine's
  /// readings send it at once. Set by the server.
  void Function()? onChange;

  /// Each tool added since the start, or that a look found elsewhere than
  /// the start did, by its full path, or the gap it is once gone.
  final _since = <Tool, (String?, MachineGap?)>{};

  /// Your login shell's PATH as last read; null while it couldn't be.
  late List<String>? _shellPath = switch (machine.loginPath) {
    final path? => path.split(':'),
    null => null,
  };

  /// When your profile's files last changed as [_shellPath] was read; null
  /// while it wasn't, which the next look does.
  late Map<String, DateTime?>? _profile = machine.loginPath == null
      ? null
      : machine.profile;

  /// The look under way, which another asked meanwhile shares; and what
  /// follows what the looks found, one after another.
  Future<void>? _looking;
  Future<void> _followed = Future.value();
  Timer? _lookAgain;

  MachineAdding? _adding;

  /// The tries of each tool in the server's run, by its name, as
  /// [MachineAdding.attempt] counts them.
  final _attempts = <String, int>{};
  Process? _running;
  Future<void>? _following;
  var _closed = false;

  /// The installer starting now, done once it started or failed to: what
  /// [close] waits for before it stops it.
  Future<void>? _starting;

  /// What's being added now, or couldn't be added; null while nothing is.
  MachineAdding? get adding => _adding;

  /// [tool]'s full path now: the start's, or where it was added since; null
  /// while it's on neither, and once it's gone.
  String? operator [](Tool tool) => switch (_since[tool]) {
    (final path, _) => path,
    null => machine[tool],
  };

  /// [program]'s own command's full path now ([AgentProgram.command]), as
  /// [operator []] finds it.
  String? commandOf(AgentProgram program) => this[Tool.of(program)];

  /// Whether [program]'s own command may be on this machine: it's found, or
  /// your login shell's PATH couldn't be read, which may hold it, as a launch
  /// finds it there.
  bool mayHave(AgentProgram program) =>
      commandOf(program) != null || _shellPath == null;

  /// What the start couldn't find on this machine, less what was added
  /// since, and what's gone since.
  List<MachineGap> get missing => [
    for (final gap in machine.missing)
      if (!_since.keys.any((tool) => tool.name == gap.what)) gap,
    for (final (_, gap) in _since.values) ?gap,
  ];

  /// Looks again for each agent's own program, as the start looked for it
  /// (S864), one you installed or removed while the server runs: one it finds
  /// is found by every part from here ([operator []]), [onAdded] follows, and
  /// an add of it that failed stands no more; one that's gone is [missing],
  /// and [onGone] follows. Done once both are told, before what follows them.
  /// One that Ruddr adds meanwhile is its add's to find.
  ///
  /// It asks for a few files, in the background, and starts no program, but
  /// your login shell, for its PATH, once a file of your profile changed, as
  /// an installer adds its folder there ([ThisMachine.profileTimes]), or
  /// [anew], as for a folder that a file your profile reads names.
  Future<void> look({bool anew = false}) =>
      _looking ??= _look(anew).whenComplete(() => _looking = null);

  Future<void> _look(bool anew) async {
    if (_closed) return;
    final profile = await machine.profileTimes(environment, root: root);
    if (anew || !_sameTimes(_profile, profile)) {
      final path = await machine.readShellPath(environment, wait: lookWait);
      _shellPath = path ?? _shellPath;
      _profile = profile;
    }
    final looked = await machine.lookAgain(
      [for (final program in agentPrograms) Tool.of(program)],
      shellPath: _shellPath ?? const [],
      environment: environment,
      root: root,
    );
    if (_closed) return;
    final moved = <Tool, String?>{};
    for (final MapEntry(key: tool, value: now) in looked.entries) {
      final (path, _) = now;
      if (path == this[tool] || (_adds(tool) && _adding?.failed == null)) {
        continue;
      }
      _since[tool] = now;
      moved[tool] = path;
      _log(path == null ? '${tool.name} is gone' : '${tool.name} is at $path');
      if (path != null && _adds(tool)) _adding = null;
    }
    if (moved.isEmpty) return;
    if (moved.values.contains(null)) {
      _lookAgain?.cancel();
      _lookAgain = Timer(lookAfter, () => unawaited(look()));
    }
    _changed();
    _followed = _followed.then((_) => _follows(moved));
  }

  /// What follows [moved], what a look found, or found gone.
  Future<void> _follows(Map<Tool, String?> moved) async {
    for (final MapEntry(key: tool, value: path) in moved.entries) {
      if (_closed) return;
      try {
        await (path == null ? onGone?.call(tool) : onAdded?.call(tool, path));
      } on Object catch (error) {
        _log('what follows ${tool.name} failed: $error');
      }
    }
  }

  /// Whether [program]'s own command is gone, looked for again now unless
  /// it's where it was: never said of one the machine [mayHave].
  Future<bool> gone(AgentProgram program) async {
    final path = commandOf(program);
    if (path != null && (await runnableOf([path])).isNotEmpty) return false;
    await look();
    return !mayHave(program);
  }

  /// Whether [adding] tells of [tool].
  bool _adds(Tool tool) => _adding?.what == tool.name;

  static bool _sameTimes(
    Map<String, DateTime?>? before,
    Map<String, DateTime?> now,
  ) =>
      before != null &&
      before.length == now.length &&
      now.entries.every(
        (each) =>
            before.containsKey(each.key) && before[each.key] == each.value,
      );

  /// What [of] makes of each agent's own command as this machine has it
  /// now, by its kind, for an agent whose command is here alone: a map
  /// read as it's asked, so a part given it at the start finds what was
  /// added since, as the agents' account and model reads do.
  Map<AgentKind, T> byAgent<T extends Object>(
    T? Function(AgentProgram program, String command) of,
  ) => _ByAgent(this, of);

  /// Adds hc as the server starts without it (startup.md, The first
  /// minutes: "What Ruddr can add by itself, it adds"), as [add] does;
  /// nothing when it's here. Its failure stands in [adding], for [add] to
  /// try again.
  Future<void> addHc() async {
    if (this[Tool.hc] != null) return;
    try {
      await add(Tool.hc.name);
    } on AgentException catch (error) {
      _fail(Tool.hc.name, error.message, says: sentenceOf(error.message));
    }
  }

  /// Adds [what], hc or an agent's own program, by its name as [missing]
  /// names it, with its maker's own installer, or tries again after one
  /// failed. Returns as its installer starts; [adding] tells the rest:
  /// under way until [what] is found where its installer put it and
  /// [onAdded] is done, then gone; or [MachineAdding.failed], what to do
  /// then, its installer's own last words, or why it isn't there after it,
  /// in the log (S839).
  ///
  /// Throws [AgentException]: `invalid`, in words, for anything but hc or
  /// an agent's own program, one here already, one whose maker gives no
  /// installer for this system, and while another add runs; `unavailable`
  /// as the server stops.
  Future<void> add(String what) async {
    final tool = Tool.values
        .where(
          (tool) =>
              tool.name == what && (tool == Tool.hc || tool.agent != null),
        )
        .firstOrNull;
    if (tool == null) {
      throw _invalid(
        'Ruddr adds hc and the agents\' own programs alone, and $what is '
        'neither',
      );
    }
    if (_closed) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'the server is stopping',
      );
    }
    if (_adding case MachineAdding(failed: null, what: final under)) {
      throw _invalid(
        under == what
            ? '$what is being added already'
            : '$under is being added: one goes in at a time',
      );
    }
    if (this[tool] != null) throw _invalid('$what is here already');
    final command = installers.of(what, machine.os);
    if (command == null) {
      throw _invalid(
        '${_nameOf(tool)}\'s maker gives no installer Ruddr runs on '
        '${machine.os == MachineOs.macOS ? 'macOS' : 'Linux'}: install it in '
        'a terminal of yours',
      );
    }
    final attempt = _attempts[what] = (_attempts[what] ?? 0) + 1;
    _adding = MachineAdding(what: what, attempt: attempt);
    _changed();
    // A maker's line pipes its download into a shell: with pipefail, a
    // download that fails fails the line, in the downloader's own words,
    // where the shell it feeds would end well on nothing.
    final argv = [
      ...group,
      ...machine.loginShell.exec,
      '/bin/bash',
      '-o',
      'pipefail',
      '-c',
      command,
    ];
    final Process process;
    final started = Completer<void>();
    _starting = started.future;
    try {
      process = await Process.start(
        argv.first,
        argv.sublist(1),
        environment: _yours,
        includeParentEnvironment: false,
        workingDirectory: machine.home,
      );
    } on ProcessException catch (error) {
      started.complete();
      _fail(what, 'its installer didn\'t start: ${error.message}');
      return;
    }
    _log('adding $what: $command');
    _running = process;
    _following = _follow(process, tool);
    started.complete();
  }

  /// Stops the installer under way with all it started, one starting as
  /// it's asked too, and adds nothing from now: done once it ended.
  Future<void> close() async {
    _closed = true;
    _lookAgain?.cancel();
    // One that starts as the server stops is stopped as it starts.
    await _starting;
    final process = _running;
    if (process != null) {
      _log('stopping ${_adding?.what}\'s installer as the server stops');
      _stopGroup(process, ProcessSignal.sigterm);
      final ended = await process.exitCode
          .then((_) => true)
          .timeout(const Duration(seconds: 5), onTimeout: () => false);
      if (!ended) _stopGroup(process, ProcessSignal.sigkill);
    }
    await _following?.catchError((Object _) {});
  }

  /// Follows [process], [tool]'s installer, to its end, and what came of
  /// it.
  Future<void> _follow(Process process, Tool tool) async {
    final what = tool.name;
    unawaited(process.stdin.close().catchError((Object _) {}));
    final out = _LastWords(process.stdout);
    final err = _LastWords(process.stderr);
    final code = await process.exitCode.timeout(
      limit,
      onTimeout: () {
        _stopGroup(process, ProcessSignal.sigkill);
        return -1;
      },
    );
    await Future.wait([out.done, err.done]).timeout(
      const Duration(seconds: 5),
      onTimeout: () => const [],
    );
    _running = null;
    // The server stops: nothing claims to be under way after it.
    if (_closed) return;
    if (code == -1) {
      return _fail(
        what,
        'its installer ran over ${limit.inMinutes} minutes, so it was stopped',
        says:
            'Its installer took over ${limit.inMinutes} minutes, so Ruddr '
            'stopped it. Try again.',
      );
    }
    if (code != 0) {
      return _fail(
        what,
        err.last ?? out.last ?? 'its installer ended with $code',
      );
    }
    final path = await machine.findAgain(
      tool,
      environment: environment,
      shellWait: shellWait,
      root: root,
    );
    if (_closed) return;
    if (path == null) {
      return _fail(
        what,
        'its installer ended, but there\'s no ${tool.label} on your login '
        'shell\'s PATH or in the usual places',
      );
    }
    _since[tool] = (path, null);
    _log('$what was added: $path');
    try {
      await onAdded?.call(tool, path);
    } on Object catch (error) {
      _log('what follows $what\'s add failed: $error');
    }
    if (_adding?.what == what) _adding = null;
    _changed();
  }

  /// [what]'s add failed for [why], as [adding] says until it's tried
  /// again, in the try it failed in: the last one, or the first for an
  /// add that ran no installer, as hc's as the server starts on a system
  /// its maker gives none for.
  /// What it's told by is [says], and [why] goes to the log (S839).
  void _fail(
    String what,
    String why, {
    String says =
        'Its installer failed. Install it in a terminal, and Ruddr finds it.',
  }) {
    _log('$what wasn\'t added: $why');
    _adding = MachineAdding(
      what: what,
      failed: says,
      attempt: _attempts[what] ??= 1,
    );
    _changed();
  }

  void _changed() {
    try {
      onChange?.call();
    } on Object catch (error) {
      _log('the machine wasn\'t told of an add: $error');
    }
  }

  /// Sends [signal] to [process]'s group, its pid's, as [group] started
  /// it: what it started goes too.
  static void _stopGroup(Process process, ProcessSignal signal) {
    try {
      Process.killPid(-process.pid, signal);
    } on Object {
      process.kill(signal);
    }
  }

  /// An installer's environment: your home, your name, your language and
  /// your XDG folders as the server has them, which install.sh gave its
  /// service from your shell, and a bare PATH, which your profile fills.
  Map<String, String> get _yours => {
    for (final name in const [
      'HOME',
      'USER',
      'LOGNAME',
      'LANG',
      'LC_ALL',
      'TMPDIR',
      'XDG_RUNTIME_DIR',
      'XDG_CONFIG_HOME',
      'XDG_DATA_HOME',
      'XDG_STATE_HOME',
      'XDG_CACHE_HOME',
    ])
      if (environment[name] case final value? when value.isNotEmpty)
        name: value,
    'PATH': '/usr/bin:/bin',
  };

  static String _nameOf(Tool tool) => switch (tool.agent) {
    final kind? => programOf(kind)?.name ?? tool.name,
    null => tool.label,
  };

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}

/// The last line of an installer's output that holds words, as it comes:
/// what follows a carriage return in it, its terminal's colours left out.
final class _LastWords {
  _LastWords(Stream<List<int>> output) {
    done = output
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach((line) {
          final words = line.split('\r').last.replaceAll(_escapes, '').trim();
          if (words.isNotEmpty) last = words;
        })
        .catchError((Object _) {});
  }

  /// Its last line that held words; null for none.
  String? last;

  /// Its end.
  late final Future<void> done;

  /// A terminal's escape sequences: its colours and its links.
  static final _escapes = RegExp(
    r'\x1B\[[0-9;?]*[ -/]*[@-~]|\x1B\][^\x07\x1B]*(?:\x07|\x1B\\)',
  );
}

/// [MachineAdds.byAgent]'s map: each agent's entry made as it's read.
final class _ByAgent<T extends Object>
    extends UnmodifiableMapBase<AgentKind, T> {
  _ByAgent(this._adds, this._of);

  final MachineAdds _adds;
  final T? Function(AgentProgram program, String command) _of;

  @override
  T? operator [](Object? key) {
    if (key is! AgentKind) return null;
    final program = programOf(key);
    final command = program == null ? null : _adds.commandOf(program);
    if (program == null || command == null) return null;
    return _of(program, command);
  }

  @override
  Iterable<AgentKind> get keys => [
    for (final program in agentPrograms)
      if (this[program.kind] != null) program.kind,
  ];
}
