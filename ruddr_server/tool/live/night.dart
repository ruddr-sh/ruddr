// The night's live run of an agent (S849; docs/features/other-agents.md, *Two
// tiers*): once the installed CLI is newer than its kit's and than the last one
// a night met, `tool/contract_live.dart` runs it on a copy of the kits, never
// on the repository's. A version met, its recordings of its kit's shape and the
// suite holding on them, is kept outside the repository, so none runs twice,
// with its kit as the run made it, for the repository to take with no run of
// its own; one that differs is met again each night, until it's mended or its
// kit taken. The night's test of each agent, `test/contract/*_live_test.dart`,
// says how it ended.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show UsageWindowKind;
import 'package:ruddr_server/src/machine/provider_accounts.dart';

import '../../test/contract/support/kit.dart';
import 'accounts.dart' show clean;
import 'agents.dart';
import 'way_in.dart' show changedMark;

/// How a night's live run of an agent ended.
sealed class NightEnd {
  const NightEnd({this.changed = const []});

  /// What the run says another version did otherwise, that fails nothing
  /// (way_in.dart), a line each with the agent and its version: the night's mail
  /// carries them, green or red (S917).
  final List<String> changed;
}

/// Nothing to meet: [why], as that its kit is of the version installed.
final class NothingNew extends NightEnd {
  const NothingNew(this.why);

  final String why;
}

/// It met [version]: the run's recordings have their kit's shape, and the
/// suite holds on them.
final class Met extends NightEnd {
  const Met(this.version, {super.changed});

  final String version;
}

/// A newer version is installed, and it couldn't start: [why], in the same
/// words each night, as the night's mail says one once until it changes
/// (S807).
final class NotRun extends NightEnd {
  const NotRun(this.why);

  final String why;
}

/// The run failed: what [differs], a line each, as `shape.dart` says a
/// recording's, by its path, its line and its field.
final class Differs extends NightEnd {
  const Differs(this.differs, {super.changed});

  final List<String> differs;
}

/// The hour by which a night's live run starts, or waits for the next night:
/// from then on, its agents' limits are yours.
const startsBefore = 6;

/// The nights' live runs, on copies of the kits in [kits].
final class NightRuns {
  NightRuns({
    required this.folder,
    this.kits = 'test/contract/kits',
    this.runner = const ['run', 'tool/contract_live.dart'],
    this.arguments = const [],
    Map<String, String>? environment,
    DateTime Function()? now,
    void Function(String line)? say,
  }) : _environment = environment ?? Platform.environment,
       _now = now ?? DateTime.now,
       _say = say ?? stdout.writeln;

  /// This machine's, kept in Ruddr's own folder.
  factory NightRuns.here({void Function(String line)? say}) {
    final environment = Platform.environment;
    final data = switch (environment['XDG_DATA_HOME']) {
      final folder? when folder.isNotEmpty => folder,
      _ => '${environment['HOME']}/.local/share',
    };
    return NightRuns(folder: Directory('$data/ruddr/contract'), say: say);
  }

  /// What the nights keep, outside the repository: the last version of each
  /// agent that one met, `met.json`, and what its last run recorded, sanitized,
  /// in its own folder there: its kit as that made it, or, where it failed, the
  /// run's own folder, for a look.
  final Directory folder;

  final String kits;

  /// The live run's program, for this Dart, and what it's given after its
  /// agent and its kits.
  final List<String> runner;
  final List<String> arguments;

  final Map<String, String> _environment;
  final DateTime Function() _now;
  final void Function(String line) _say;

  Process? _running;

  /// Meets [agent]'s installed version, if it's new.
  Future<NightEnd> meet(String agent) async {
    final kit = Kit.read(Directory('$kits/$agent'));
    final program = programOf(kit.kind)!;
    final cli = Kit.resolve(kit.program, path: _environment['PATH']);
    final installed = cli == null ? null : kit.installed(cli: cli);
    if (cli == null || installed == null) {
      return NothingNew('no ${program.name} is installed here');
    }
    final last = _versionsMet()[agent];
    for (final (known, whose) in [
      (kit.cli, 'its kit\'s'),
      if (last != null) (last, 'the last a night met'),
    ]) {
      if (!Kit.newer(installed, than: known)) {
        return NothingNew('$installed is no newer than $whose, $known');
      }
    }
    if (_now().hour >= startsBefore) {
      return NotRun(
        '${program.name} $installed waits for a live run: the guard had no '
        'room before 0$startsBefore:00',
      );
    }
    if (await _without(agent, cli) case final why?) {
      return NotRun('${program.name} $installed waits for a live run: $why');
    }
    return _run(agent, installed, program.name);
  }

  /// Why [agent]'s account can't take a live run now, read by [cli] as the
  /// server reads it; null when it can.
  Future<String?> _without(String agent, String cli) async {
    final kind = LiveAgent.named(agent).kind;
    final account = programOf(kind)!.account!;
    final accounts = ProviderAccounts(
      reads: {
        kind: [...clean(), cli, ...account.flags],
      },
      logins: {
        if (account.loginFlags case final flags?)
          kind: [...clean(), cli, ...flags],
      },
    );
    try {
      if (await accounts.loggedIn(kind) == false) return 'it\'s signed out';
      final now = _now();
      final usedUp = (await accounts.read(kind))?.windows.any(
        (window) =>
            // A model's own week is another's than those the run is on.
            window.kind != UsageWindowKind.model &&
            (window.usedPercent ?? 0) >= 100 &&
            (window.resetsAt?.isAfter(now) ?? true),
      );
      return usedUp ?? false ? 'its limit is used up' : null;
    } on AccountException catch (error) {
      return 'its account gave no answer: ${error.message}';
    } finally {
      await accounts.close();
    }
  }

  /// Runs [agent] live on a copy of the kits. It leaves what it recorded,
  /// sanitized, in [folder], in place of the run's before it. Its mail calls the
  /// agent [name].
  Future<NightEnd> _run(String agent, String installed, String name) async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-night.');
    final copy = '${scratch.path}/kits';
    final copied = await Process.run('cp', ['-r', kits, copy]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    final running = _running = await Process.start(
      Platform.resolvedExecutable,
      [
        ...runner,
        agent,
        ...['--kits', copy, '--scratch', '${scratch.path}/run'],
        ...arguments,
      ],
      environment: {
        for (final MapEntry(:key, :value) in _environment.entries)
          if (!_anAgents(key)) key: value,
      },
      includeParentEnvironment: false,
    );
    final said = <String>[];
    // Each as it comes: the night's guard ends a run that says nothing.
    Future<void> passesOn(Stream<List<int>> output) => output
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach((line) {
          said.add(line);
          // Indented, so none of its suite's reads as a test's of the night's.
          _say('  $line');
        });
    final (_, _, code) = await (
      passesOn(running.stdout),
      passesOn(running.stderr),
      running.exitCode,
    ).wait;
    _running = null;
    final kept = Directory('${folder.path}/$agent');
    if (await kept.exists()) await kept.delete(recursive: true);
    await folder.create(recursive: true);
    // One that a stop cut short leaves its raw recordings too, which hold your
    // account's own details.
    final run = Directory('${scratch.path}/run');
    if (await run.exists()) {
      await for (final live in run.list()) {
        final raw = Directory('${live.path}/$agent/raw');
        if (await raw.exists()) await raw.delete(recursive: true);
      }
    }
    final left = await Process.run('cp', [
      '-r',
      if (code == 0) '$copy/$agent' else run.path,
      kept.path,
    ]);
    if (left.exitCode != 0) _say('  cp: ${left.stderr}');
    await scratch.delete(recursive: true);
    final changed = [
      for (final line in said)
        if (_changeIn(line, agent) case final what?) '$name $installed: $what',
    ];
    if (code == 0) {
      await _keep(agent, installed);
      return Met(installed, changed: changed);
    }
    final differs = [for (final line in said) ?_differenceIn(line, agent)];
    return Differs([
      if (differs.isEmpty)
        '$agent: the live run ended with $code'
      else
        ...differs,
    ], changed: changed);
  }

  /// What [line], one of the live run's, says changed in [agent] since the
  /// version it's known on, after the time it starts with; null for any other.
  static String? _changeIn(String line, String agent) {
    final said = line.substring(line.indexOf(' ') + 1);
    return said.startsWith('$agent: ') && said.contains(changedMark)
        ? said.substring('$agent: '.length)
        : null;
  }

  /// Whether [name], a variable, is an agent's session's, or hc's own of its
  /// terminal: a run that has one is taken for that agent's (AGENTS.md, hc).
  /// The night's test jobs are its suite's too.
  static bool _anAgents(String name) =>
      name.startsWith('RUDDR_') && name != 'RUDDR_TEST_JOBS' ||
      name.startsWith('HC_') && name != 'HC_BIN';

  /// What [line], one of the live run's, says failed: a difference of
  /// [agent]'s from its kit, its run's failure, or a test of the suite's; null
  /// for any other.
  static String? _differenceIn(String line, String agent) {
    if (_suiteFailure.firstMatch(line) case final failure?) {
      return 'the suite: ${failure[1]}';
    }
    final own =
        line.startsWith('$agent: ') &&
        // Its CLI and version, what's new, and what's only noted.
        !line.startsWith('$agent: /') &&
        !line.endsWith(': new') &&
        !line.endsWith(': noted, as what the model said') &&
        // Where the recordings are, which moved.
        !line.contains(' differ from its kit\'s in shape: ');
    return own ? line : null;
  }

  /// A failing test's line, as dart test's reporters write it.
  static final _suiteFailure = RegExp(
    r'^(?:\d+:\d+ )?\+\d+(?: ~\d+)?(?: -\d+)?: (.*) \[E\]$',
  );

  /// Ends the live run under way, if any, as a stop does: it ends its agents
  /// and puts your settings back first (OwnerSettings.around).
  Future<void> close() async {
    final running = _running;
    if (running == null) return;
    running.kill();
    await running.exitCode;
  }

  File get _met => File('${folder.path}/met.json');

  Map<String, String> _versionsMet() => _met.existsSync()
      ? (jsonDecode(_met.readAsStringSync()) as Map).cast()
      : const {};

  Future<void> _keep(String agent, String version) async {
    await folder.create(recursive: true);
    final fresh = File('${_met.path}.$pid');
    await fresh.writeAsString(
      '${jsonEncode({..._versionsMet(), agent: version})}\n',
    );
    await fresh.rename(_met.path);
  }
}
