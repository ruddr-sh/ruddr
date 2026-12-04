// A live run's scratch hc core (S183; AGENTS.md, hc): a core of the run's
// own, with its own HC_SESSION and XDG folders, started with a clean
// environment and stopped when the run is done, never the owner's. Its
// login shell's profile gives the agent the owner's HOME and XDG_DATA_HOME,
// where Claude keeps itself and its login, the PATH the run's CLI runs
// with (Kit.livePath), and a BROWSER that opens nothing, so no window
// opens on the owner's desktop. Each launch runs the CLI the run resolved
// once (Kit.resolve), by its path: none looks it up again.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/claude/claude_dialog.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';

import '../../test/contract/support/kit.dart';

/// A scratch core, its connection, and a folder beside it for the agent
/// to work in.
final class ProbeCore {
  ProbeCore._(this.core, this.hc, this.work, this.cli, this.flags);

  /// Starts a scratch core whose launches run [cli], the run's resolved
  /// CLI, with [flags] after the server's, and whose login shells export
  /// [exports] besides; their home [home] when given, else the owner's.
  static Future<ProbeCore> start({
    required String cli,
    Map<String, String> exports = const {},
    List<String> flags = const [],
    String? home,
  }) => startIn(
    owner: home ?? Platform.environment['HOME']!,
    cli: cli,
    exports: exports,
    flags: flags,
  );

  static Future<ProbeCore> startIn({
    required String owner,
    required String cli,
    Map<String, String> exports = const {},
    List<String> flags = const [],
  }) async {
    final core = await ScratchCore.start();
    try {
      await File('${core.home}/.profile').writeAsString(
        [
          'export HOME="$owner"',
          'export XDG_DATA_HOME="$owner/.local/share"',
          'export BROWSER=/bin/true',
          for (final MapEntry(:key, :value) in exports.entries)
            "export $key='${value.replaceAll("'", "'\\''")}'",
          'PATH="${Kit.livePath(home: owner)}"',
          '',
        ].join('\n'),
      );
      // Its login shell prints no motd or sudo hint, which name its home
      // before its profile sets the owner's: a screen holds what the agent
      // drew alone (S226).
      await File('${core.home}/.hushlogin').create();
      final work = await Directory(
        '${Directory(core.home).parent.path}/work',
      ).create();
      final hc = await HcConnection.open(core.socketPath);
      return ProbeCore._(core, hc, work.path, cli, flags);
    } catch (_) {
      await core.stop();
      rethrow;
    }
  }

  final ScratchCore core;
  final HcConnection hc;

  /// The CLI each launch runs, by its absolute path.
  final String cli;

  /// What each launch adds after the server's command line: the run's
  /// own, which no recording holds ([launchedArgv]).
  final List<String> flags;

  /// The folder the agent works in: a scratch folder of the core's.
  final String work;

  /// The core's own folder, beside its home.
  String get root => Directory(core.home).parent.path;

  /// Runs [recipe] in a new terminal, in [cwd] or [work], its program
  /// behind [wrap] when given, as `script` logs it; its address.
  Future<String> run(
    LaunchRecipe recipe, {
    String? cwd,
    List<String> Function(String program)? wrap,
  }) async {
    final program = [
      ..._run(
        recipe.argv.skip(LoginShell.bash.exec.length).toList(),
        hooks: recipe.env['RUDDR_HOOKS'],
      ),
      ...flags,
    ];
    final argv = [
      ...LoginShell.bash.exec,
      ...wrap == null ? program : wrap(_quoted(program)),
    ];
    final result = await hc.call('terminal.run', {
      'argv': argv,
      'cwd': cwd ?? work,
      'env': recipe.env,
      'labels': recipe.labels,
    }, timeout: const Duration(seconds: 60));
    return (result as Map)['address'] as String;
  }

  /// [program], a launch's, running [cli] in place of the CLI it names; a
  /// launch through a script of its [hooks], as Cursor's, as it is, its
  /// CLI the one its environment names (LiveAgent.launchEnv).
  List<String> _run(List<String> program, {String? hooks}) {
    final named = program.first;
    if (hooks != null && named.startsWith('$hooks/')) return program;
    if (named != File(cli).uri.pathSegments.last) {
      throw StateError('the launch runs $named, where the run\'s CLI is $cli');
    }
    return [cli, ...program.skip(1)];
  }

  /// The argv hc ran [terminal]'s launch with, its CLI named as the
  /// server's recipe names it, as a kit records it: the run's resolved
  /// path is only where the run found it, and the run's own [flags] none
  /// of the server's.
  Future<List<Object?>> launchedArgv(String terminal) async {
    final name = File(cli).uri.pathSegments.last;
    final argv = [
      for (final word in (await get(terminal))['argv']! as List)
        word == cli ? name : word,
    ];
    final own = argv.length - flags.length;
    final endsWithFlags =
        own >= 0 &&
        Iterable<int>.generate(
          flags.length,
        ).every((i) => argv[own + i] == flags[i]);
    return endsWithFlags ? argv.sublist(0, own) : argv;
  }

  Future<Map<String, Object?>> get(String terminal) async =>
      ((await hc.call('terminal.get', {'terminal': terminal})) as Map).cast();

  Future<Map<String, Object?>> labels(String terminal) async =>
      ((await get(terminal))['labels'] as Map? ?? {}).cast();

  Future<String?> labelOf(String terminal, String key) async =>
      (await labels(terminal))[key] as String?;

  /// The transcript [terminal]'s agent writes, as its labels name it: its
  /// `ruddr.transcript`, which Cursor's launch labels itself; else the one
  /// its session-start hook tells of, `ruddr.s.<session>` for the session
  /// `ruddr.started` names, whose input's `transcript_path` names it, as
  /// Claude's, Codex's and Antigravity's hooks label it for the server to
  /// read since S268, and no server reads in a live run. Null for none yet.
  Future<String?> transcriptOf(String terminal) async {
    final labelled = await labels(terminal);
    if (labelled['ruddr.transcript'] case final String path) return path;
    if (labelled['ruddr.started'] case final String session) {
      if (labelled['ruddr.s.$session'] case final String told) {
        if (jsonDecode(told) case {'transcript_path': final String path}) {
          return path;
        }
      }
    }
    return null;
  }

  /// The session [terminal]'s agent runs, as its labels name it: its
  /// `ruddr.session`, which Cursor's launch labels itself; else the one its
  /// session-start hook tells started last, `ruddr.started` (S268), which
  /// no server reads into `ruddr.session` in a live run. Null for none yet.
  Future<String?> sessionOf(String terminal) async {
    final labelled = await labels(terminal);
    return (labelled['ruddr.session'] ?? labelled['ruddr.started']) as String?;
  }

  /// The turns hc counted of [terminal]'s agent.
  Future<int> turnOf(String terminal) async =>
      ((await get(terminal))['turn'] as int?) ?? 0;

  Future<String?> stateOf(String terminal) async =>
      ((await get(terminal))['status'] as Map?)?['state'] as String?;

  /// hc's `terminal.read` of [terminal], as it answered.
  Future<Map<String, Object?>> read(String terminal) async =>
      ((await hc.call('terminal.read', {'terminal': terminal})) as Map).cast();

  Future<String> screenText(String terminal) async =>
      HcScreen.fromJson(await read(terminal)).text;

  Future<void> send(String terminal, String text) => hc.call(
    'terminal.send',
    {'terminal': terminal, 'text': text},
    timeout: const Duration(seconds: 60),
  );

  Future<void> keys(String terminal, List<String> keys) =>
      hc.call('terminal.keys', {'terminal': terminal, 'keys': keys});

  Future<void> label(String terminal, Map<String, String> labels) =>
      hc.call('terminal.label', {'terminal': terminal, 'labels': labels});

  /// Ends [terminal], as a pause ends one, and waits for its end.
  Future<void> kill(String terminal) async {
    await hc.call('terminal.kill', {'terminal': terminal});
    await until(
      () async => (await get(terminal))['state'] == 'live' ? null : true,
      'its end',
    );
  }

  /// Ends the core and its programs.
  Future<void> stop() async {
    hc.close();
    await core.stop();
  }

  /// The ask of a hook that waits for its answer in [labels]: its id.
  static String? askIn(Map<String, Object?> labels) {
    for (final key in labels.keys) {
      if (key.startsWith('ruddr.ask.')) {
        return key.substring('ruddr.ask.'.length);
      }
    }
    return null;
  }

  /// Until [terminal]'s agent is idle, and still idle on the same turn 5 s
  /// on: past what its start does by itself, as Codex's first start in a
  /// home of its own works a turn of its own, through which hc takes
  /// nothing typed (S189). A folder's trust it asks on the way is allowed
  /// as Ruddr allows Claude's own dialog, by the option its screen shows
  /// (ClaudeDialog), never by where its cursor rests: 2.1.332's rests on
  /// "No, exit" (S234); Antigravity's, whose options aren't numbered, by
  /// its "Yes" line ([trustKeysOn]). A screen that shows no option to
  /// allow takes no key.
  Future<void> settle(String terminal) async {
    try {
      await _settle(terminal);
    } on StateError catch (error) {
      // What its screen showed instead, for a run that failed on it.
      throw StateError(
        '${error.message}; its screen:\n${await screenText(terminal)}',
      );
    }
  }

  Future<void> _settle(String terminal) => until<bool>(() async {
    final state = await stateOf(terminal);
    if (state == 'idle' || state == 'done') {
      final turn = await turnOf(terminal);
      await Future<void>.delayed(const Duration(seconds: 5));
      final still = await stateOf(terminal);
      return (still == 'idle' || still == 'done') &&
              await turnOf(terminal) == turn
          ? true
          : null;
    }
    final screen = await screenText(terminal);
    if (screen.contains('trust')) {
      if (const ClaudeDialog().keysOn(screen, allow: true) ??
              trustKeysOn(screen)
          case final allow?) {
        await keys(terminal, allow);
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return null;
  }, 'its rest');

  /// The keys that choose "Yes" in a trust dialog whose options aren't
  /// numbered, as Antigravity 1.5.22's, which asks of a folder it trusts
  /// no parent of (L274's probe): its options a line each, the one the
  /// cursor rests on marked `>`, chosen by moving to it from there and
  /// Enter; null where it shows none.
  static List<String>? trustKeysOn(String screen) {
    final option = RegExp(r'^\s*(>)?\s*(Yes|No)\b');
    final options = [
      for (final line in screen.split('\n'))
        if (option.firstMatch(line) case final match?)
          (focused: match[1] != null, yes: match[2] == 'Yes'),
    ];
    final at = options.indexWhere((each) => each.focused);
    final yes = options.indexWhere((each) => each.yes);
    if (at < 0 || yes < 0) return null;
    return [
      for (var i = at; i < yes; i++) 'down',
      for (var i = yes; i < at; i++) 'up',
      'enter',
    ];
  }

  /// Until [terminal]'s agent worked and rests again: past turn [since]
  /// when given; allowing what it asks meanwhile when [allow], as you
  /// allow its card: what a hook asks by its reply, and, given its
  /// [dialog]'s keys for a screen, what its own dialog asks by them, once
  /// a turn (AgentProgram.dialogAnswer), as the server presses them: an
  /// agent whose allowlist holds the command it was told to run may still
  /// run another, as Antigravity's `ls -1 | wc -l` for an `ls` (S259).
  Future<void> rested(
    String terminal, {
    int? since,
    bool allow = false,
    List<String>? Function(String screen)? dialog,
    Duration within = const Duration(minutes: 3),
  }) async {
    await Future<void>.delayed(const Duration(seconds: 1));
    int? pressedOn;
    await until(within: within, () async {
      if (allow) {
        final labels = await this.labels(terminal);
        if (askIn(labels) case final ask?
            when !labels.containsKey('ruddr.reply.$ask')) {
          await label(terminal, {'ruddr.reply.$ask': 'allow'});
        }
        if (dialog != null) {
          final turn = await turnOf(terminal);
          if ((await get(terminal))['status'] case {
            'state': 'blocked',
            'kind': 'permission',
          } when turn != pressedOn) {
            if (dialog(await screenText(terminal)) case final keys?) {
              await this.keys(terminal, keys);
              pressedOn = turn;
            }
          }
        }
      }
      if (since != null && await turnOf(terminal) <= since) return null;
      final state = await stateOf(terminal);
      return state == 'idle' || state == 'done' ? true : null;
    }, 'its rest');
  }
}

/// [found]'s value once it has one, asked every quarter second for up to
/// [within].
///
/// Throws [StateError] naming [what] when it has none by then.
Future<T> until<T>(
  Future<T?> Function() found,
  String what, {
  Duration within = const Duration(minutes: 3),
}) async {
  final deadline = DateTime.now().add(within);
  while (true) {
    final value = await found();
    if (value != null) return value;
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('never came: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

/// [words] as one command line of a POSIX shell.
String _quoted(List<String> words) => [
  for (final word in words) "'${word.replaceAll("'", "'\\''")}'",
].join(' ');

/// [lines] as JSON lines.
String jsonLines(Iterable<Object?> lines) =>
    [for (final line in lines) '${jsonEncode(line)}\n'].join();
