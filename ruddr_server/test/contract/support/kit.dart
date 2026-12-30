import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_programs.dart' show programOf;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/programs.dart' show isRunnable;
import 'package:ruddr_server/src/machine/this_machine.dart'
    show MachineOs, ThisMachine;
import 'package:yaml/yaml.dart';

/// The words a live run's Allow? denies an agent's ask with (S189): the
/// reason its hook gives the agent, as yours goes with your deny, which the
/// agent's transcript of its Allow? session holds.
const deniedWith = 'Leave that file alone.';

/// Why a check is skipped whose recording a kit doesn't list yet.
const unrecordedYet =
    'its kit holds no recording of it yet: its live run makes one';

/// An agent's kit (S179; other-agents.md, Contract tests): what live runs
/// and probes recorded of it, and nothing written by hand. Its `kit.yaml`
/// names the agent, the CLI version of its last live run, how the CLI says
/// its version, the way it does what agents do in more than one way, the
/// checks it doesn't support with the reason, and each recording with the
/// version it came from and its SHA-256: a recording one byte off fails
/// the check that reads it, naming it.
final class Kit {
  Kit._(
    this.folder, {
    required this.agent,
    required this.cli,
    required this.versionCommand,
    this.updatesItself = false,
    required this.ways,
    required this.unsupported,
    required this.unrecorded,
    required this.recordings,
  });

  /// The kits' folder: the repository's, or for a run of the suite on
  /// copies of them, as kit_test.dart's, `RUDDR_CONTRACT_KITS`.
  static String get kits =>
      Platform.environment['RUDDR_CONTRACT_KITS'] ?? 'test/contract/kits';

  /// Whether [line] of a transcript is a message the sanitizer emptied, as the
  /// agent's reader skipped it (README.md): it holds none, which no agent
  /// writes.
  bool emptied(String line) => switch (jsonDecode(line)) {
    final Map<String, Object?> json =>
      json['type'] == 'user' && !json.containsKey('message'),
    _ => false,
  };

  static final _read = <String, Kit>{};

  /// The kit in [kits]' folder [name], read once.
  static Kit named(String name) =>
      _read[name] ??= Kit.read(Directory('$kits/$name'));

  /// The kit in [folder], as its `kit.yaml` says.
  ///
  /// Throws [KitException] when it says less than a kit does.
  static Kit read(Directory folder) {
    final file = File('${folder.path}/kit.yaml');
    final Object? yaml;
    try {
      yaml = loadYaml(file.readAsStringSync());
    } on Object catch (error) {
      throw KitException('${file.path} could not be read: $error');
    }
    if (yaml case {
      'agent': final String agent,
      'cli': final String cli,
      'version': final YamlList version,
      'recordings': final YamlMap recordings,
    }) {
      return Kit._(
        folder.path,
        agent: agent,
        cli: cli,
        versionCommand: [for (final word in version) '$word'],
        updatesItself: yaml['updatesItself'] == true,
        ways: {
          for (final MapEntry(:key, :value)
              in ((yaml['ways'] as YamlMap?) ?? YamlMap()).entries)
            '$key': '$value',
        },
        unsupported: {
          for (final MapEntry(:key, :value)
              in ((yaml['unsupported'] as YamlMap?) ?? YamlMap()).entries)
            '$key': '$value',
        },
        unrecorded: {
          for (final MapEntry(:key, :value)
              in ((yaml['unrecorded'] as YamlMap?) ?? YamlMap()).entries)
            '$key': '$value',
        },
        recordings: {
          for (final MapEntry(:key, :value) in recordings.entries)
            if (value case {
              'cli': final String cli,
              'sha256': final String sha256,
            })
              '$key': (cli: cli, sha256: sha256)
            else
              '$key': throw KitException(
                '${file.path}: $key names no cli and sha256',
              ),
        },
      );
    }
    throw KitException(
      '${file.path} names no agent, cli, version and recordings',
    );
  }

  /// The kit's folder.
  final String folder;

  /// The agent it records, by its name: one the server runs, or one it
  /// runs once its folder is behind the contract.
  final String agent;

  /// The agent it records, as the server runs it.
  ///
  /// Throws [KitException] for an agent the server doesn't run yet.
  AgentKind get kind =>
      AgentKind.values.where((kind) => kind.name == agent).firstOrNull ??
      (throw KitException('$folder/kit.yaml: no agent $agent'));

  /// The CLI version of its last live run.
  final String cli;

  /// How the installed CLI says its version: a command and its arguments.
  final List<String> versionCommand;

  /// Whether its CLI may update itself as any command of it runs, replacing
  /// the one installed, as Antigravity's updater does (AGENTS.md, *hc*;
  /// S259): [installed] runs only a copy of it, in a home whose update it
  /// checked just now, as its live run makes them, never the installed CLI.
  final bool updatesItself;

  /// The way the agent does what agents do in more than one way, by the
  /// check's name: `hook` or `screen` for `allow`.
  final Map<String, String> ways;

  /// The checks the agent doesn't support, by name, with the reason.
  final Map<String, String> unsupported;

  /// The checks its kit holds no recording for, by name, with the reason:
  /// what a live run can't produce on demand, as a usage limit.
  final Map<String, String> unrecorded;

  /// Each recording, by its path in [folder], with the CLI version it came
  /// from and its SHA-256.
  final Map<String, ({String cli, String sha256})> recordings;

  /// Whether the kit holds [recording].
  bool holds(String recording) => recordings.containsKey(recording);

  /// The way the agent does [check]; null when its kit names none.
  String? way(String check) => ways[check];

  /// Why [check] is skipped for this agent: the kit's reason, or for a
  /// check that [needs] others, as a resume needs its launch, the reason
  /// one of them is skipped; null when it runs.
  String? skipOf(String check, {List<String> needs = const []}) =>
      switch ((unsupported[check], unrecorded[check])) {
        (final reason?, _) => 'the agent doesn\'t support it: $reason',
        (_, final reason?) => 'its kit holds no recording of it: $reason',
        _ => [
          for (final needed in needs)
            if (skipOf(needed) case final reason?)
              'it needs its $needed, which is skipped: $reason',
        ].firstOrNull,
      };

  /// [recording], a JSON object, as recorded.
  Map<String, Object?> json(String recording) =>
      (jsonDecode(utf8.decode(bytes(recording))) as Map).cast();

  /// The path of [recording], once its bytes are the ones recorded.
  ///
  /// Throws [KitException] naming it when the kit doesn't list it, or it's
  /// gone or one byte off.
  String path(String recording) {
    bytes(recording);
    return File('$folder/$recording').absolute.path;
  }

  /// [recording]'s bytes, as recorded.
  ///
  /// Throws [KitException] naming it when the kit doesn't list it, or it's
  /// gone or one byte off.
  List<int> bytes(String recording) {
    final listed = recordings[recording];
    final name = '$folder/$recording';
    if (listed == null) throw KitException('$name isn\'t in its kit');
    final file = File(name);
    if (!file.existsSync()) throw KitException('$name is gone');
    final bytes = file.readAsBytesSync();
    if ('${sha256.convert(bytes)}' != listed.sha256) {
      throw KitException(
        '$name isn\'t as recorded: its SHA-256 differs from its kit\'s',
      );
    }
    return bytes;
  }

  /// The lines of [recording], as recorded.
  List<String> lines(String recording) => [
    for (final line in utf8.decode(bytes(recording)).split('\n'))
      if (line.isNotEmpty) line,
  ];

  /// The program the agent's CLI is, as its program names it
  /// (AgentProgram.command): `claude`, `codex`, `agy`.
  String get program => programOf(kind)?.command ?? kind.name;

  /// The CLI [program] is, resolved once for a whole live run, which
  /// launches it, reads its version and stamps its kit by it: the first
  /// file of that name that runs (isRunnable, the server's own check) in [path]'s folders, the caller's PATH
  /// unless given, a relative folder taken against [from], the current
  /// folder unless given; then in the folders the server looks for a
  /// program in (ThisMachine.usualPlaces, [home]'s `.local/bin` first).
  /// Its path is absolute, as found; null when there's none.
  static String? resolve(
    String program, {
    String? path,
    String? from,
    String? home,
  }) {
    for (final folder in _folders(path: path, from: from, home: home)) {
      if (isRunnable('$folder/$program')) return '$folder/$program';
    }
    return null;
  }

  /// The PATH a live run runs its CLI with, which a script's interpreter
  /// is found on: [resolve]'s folders, each absolute, then hc's.
  static String livePath({String? path, String? from, String? home}) => {
    ..._folders(path: path, from: from, home: home),
    if (ScratchCore.binary case final hc?) File(hc).parent.path,
  }.join(':');

  /// The folders [resolve] looks in, in order, each absolute.
  static Iterable<String> _folders({
    String? path,
    String? from,
    String? home,
  }) {
    final here = from ?? Directory.current.path;
    return {
      for (final folder in (path ?? Platform.environment['PATH'] ?? '').split(
        ':',
      ))
        // An empty one is the current folder, as a shell takes it.
        if (folder.isEmpty)
          here
        else if (folder.startsWith('/'))
          folder
        else
          File('$here/$folder').absolute.uri.normalizePath().toFilePath(),
      ...ThisMachine.usualPlaces(
        Platform.isMacOS ? MachineOs.macOS : MachineOs.linux,
        home: home ?? Platform.environment['HOME'],
      ),
    }.map(
      (folder) => folder.endsWith('/') && folder.length > 1
          ? folder.substring(0, folder.length - 1)
          : folder,
    );
  }

  /// The installed CLI's version: what [versionCommand] says, run by
  /// [cli], the live run's resolved CLI, where it names [program]. Without
  /// [cli], the one the live run gave the suite it runs, else [resolve]'s,
  /// as the kit tier reads whether the live run is due. A command that
  /// names another program runs as it is. Null when it doesn't run or
  /// names no version.
  ///
  /// A CLI that updates itself ([updatesItself]) runs only as [cli], the
  /// copy its live run made, in [home], the home it made, whose update it
  /// checked just now, exporting [env] besides, as Grok's updater's off:
  /// never the installed one, so the kit tier tells no live run due for it.
  String? installed({
    String? cli,
    String? home,
    Map<String, String> env = const {},
  }) {
    final owner = home ?? Platform.environment['HOME']!;
    final String first;
    if (versionCommand.first != program) {
      // A command of its own, as a test's made-up CLI's.
      first = versionCommand.first;
    } else if (updatesItself) {
      if (cli == null || home == null) return null;
      first = cli;
    } else if (cli ??
            Platform.environment[cliVariable(program)] ??
            resolve(program, home: owner)
        case final path?) {
      first = path;
    } else {
      return null;
    }
    final command = [first, ...versionCommand.skip(1)];
    final ProcessResult ran;
    try {
      ran = Process.runSync('env', [
        '-i',
        'HOME=$owner',
        'PATH=${livePath(home: owner)}',
        'LANG=C.UTF-8',
        for (final MapEntry(:key, :value) in env.entries) '$key=$value',
        ...command,
      ]);
    } on ProcessException {
      return null;
    }
    return ran.exitCode == 0 ? versionIn('${ran.stdout}') : null;
  }

  /// The variable a live run gives the suite it runs [program]'s resolved
  /// CLI in, so the suite reads the version of the CLI the run ran: its
  /// name's letters and digits, each other character an underscore, as
  /// `RUDDR_CONTRACT_CLI_AGY` for `agy`.
  static String cliVariable(String program) =>
      'RUDDR_CONTRACT_CLI_'
      '${program.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '_')}';

  /// Whether the live run is due, and why: the installed CLI ([installed])
  /// is newer than [cli]; null when it isn't, or names no version.
  String? liveRunDue() {
    final installed = this.installed();
    if (installed == null) return null;
    return newer(installed, than: cli)
        ? 'live run due: its kit is from $cli, and $installed is installed'
        : null;
  }

  /// The first version [text] names, as `2.1.331` in
  /// `2.1.331 (Claude Code)`; null for none.
  static String? versionIn(String text) =>
      RegExp(r'\d+(?:\.\d+)+').firstMatch(text)?.group(0);

  /// Whether version [a] is newer than [than], part by part.
  static bool newer(String a, {required String than}) {
    final (left, right) = (a.split('.'), than.split('.'));
    for (var i = 0; i < left.length || i < right.length; i++) {
      final l = i < left.length ? int.parse(left[i]) : 0;
      final r = i < right.length ? int.parse(right[i]) : 0;
      if (l != r) return l > r;
    }
    return false;
  }
}

/// A kit that says less than a kit does, or a recording not as recorded.
final class KitException implements Exception {
  KitException(this.message);

  final String message;

  @override
  String toString() => message;
}
