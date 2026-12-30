// The contract suite's live tier (S183; docs/features/other-agents.md,
// Contract tests; test/contract/kits/README.md, The live tier): records
// agents' kits afresh from the real CLIs on your PATH, logged in, and
// holds each to the kit it replaces.
//
//   dart run tool/contract_live.dart <agent>… [--accept] [--keep-raw]
//       [--hide <text>=<stand-in>]… [--scratch <folder>] [--only <step>]…
//
// Run it from ruddr_server, on demand or when the suite's first check says
// an agent's live run is due. For each agent it:
//
// 1. resolves each agent's CLI once, before any recording, to its absolute
//    path (Kit.resolve: your PATH's first, a relative folder taken against
//    the runner's own); that CLI is what the run launches, what it reads
//    the version of, as the kit says the CLI tells it, and what it stamps
//    the kit by, and nothing looks it up again;
// 2. records what the suite's checks read (tool/live/): a session, its
//    terminals, its account and models, a refused login and a lost
//    connection, each where its kit supports the check, and its work session,
//    what Claude and Codex write as they work beside a plain turn (S850;
//    tool/live/work.dart), at whose end it looks at whether its Claude can be
//    handed a message without typing it yet, which it says and never fails by
//    (S914; tool/live/way_in.dart), on the agent's
//    cheapest model and neutral prompts, in scratch folders, each on a
//    scratch hc core of its own, never the owner's; what each of the run's
//    picks wrote into `~/.claude/settings.json` is put back once its
//    session ends, and whatever ends the run, a signal too, where it still
//    holds what the pick wrote;
// 3. sanitizes each into its kit's path, with stand-ins of their length for
//    the owner's home, git name and email, the account's email,
//    organisation and plan, and each `--hide`, none of it written in the
//    repository;
// 4. compares each recording's shape with its kit's (tool/live/shape.dart):
//    a difference fails the run, naming the recording, the line and the
//    field, and keeps the run's recordings for a look, unless `--accept`
//    takes them as the kit's new shape.
//
// Then it runs the suite, and every test that plays the kits, once, on the
// kits with every agent's recordings in place, each stamped with its
// installed version: a failure fails the run. Last, it writes each agent's
// kit: the run's recordings, and its `kit.yaml` stamped with the installed
// version, each recording the run made by it. Agents whose recordings a
// test reads together, as the launch's does, are best run together.
//
// The run's scratch folder is made in the system's temporary folder, or in
// `--scratch <folder>`. The raw recordings hold the account's own details:
// they stay there, and go at the run's end, unless `--keep-raw`; the
// sanitized ones stay when the run fails, for a look.
//
// With `--only <step>`, the run records that step alone, and holds and
// writes only its recordings, the kit's others as they are, its CLI
// version too: `models`, the agent's models list (L274), with what its
// read reads in its home (S318), `shortcuts`, the agent's lists' talk
// (S230), `trust`, its own trust dialog's screen and keys (S226, S246),
// `usage`, its account's usage read, logged in and out (L317), with its
// login's own read where its program has one (S318),
// `login`, its refused login (S318), and `work`, its work session (S850).
//
// With `--recorded <folder>`, or `--recorded <agent>=<folder>` for each of
// several, the run takes the recordings in <folder>, sanitized at their
// kit's paths, as a live run's, and goes on from 4; `--kits <folder>`
// holds the kits it compares with and writes, as the runner's own tests
// run it on copies (test/contract/live_test.dart, live_suite_test.dart).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:ruddr_server/src/projects/repositories.dart';
import 'package:ruddr_server/src/starts/starts.dart';

import '../test/contract/support/kit.dart';
import 'live/accounts.dart';
import 'live/agents.dart';
import 'live/hooks.dart' show statusLineInput;
import 'live/into_kit.dart';
import 'live/models.dart';
import 'live/owner_settings.dart';
import 'live/probe_core.dart' show ProbeCore;
import 'live/session.dart';
import 'live/shape.dart';
import 'live/shortcuts.dart';
import 'live/stops.dart';
import 'live/terminal.dart';
import 'live/trust.dart';
import 'live/way_in.dart';
import 'live/work.dart';

export 'live/shape.dart' show groupOf;

/// What a live run records, by its path in a kit: what the suite's
/// checks read. The kit's other transcripts, screens and stores are
/// earlier probes', which other tests pin, and stay as they are: Grok's
/// dialogs' screens of S430 and S499, and its notices' stores of S429.
final liveRecording = RegExp(
  r'^(launch|resume|pick)\.json$|^(models|shortcuts|rests)\.jsonl$'
  r'|^(events|hooks|keys|usage|login|terminal|models|work)/'
  r'|^screens/(permission|deny|question|switch_model|trust)\.json$'
  r'|^history/(turn|image|permission)/'
  r'|^transcripts/(launch|role|turn|image|pick-\d+|resume|login|connection'
  r'|permission)\.jsonl$',
);

Future<void> main(List<String> args) async {
  final List<String> agents;
  final Options options;
  try {
    (agents, options) = _options(args);
  } on FormatException catch (error) {
    stderr.writeln('${error.message}\n$usage');
    exitCode = 64;
    return;
  }
  try {
    exitCode = await liveRun(agents, options);
  } finally {
    // It asks git through the server's spawner, which stays up for the next
    // run, and would keep this process open once it's done (S546).
    await Starts.here.close();
  }
}

const usage =
    'usage: dart run tool/contract_live.dart <agent>… [--accept] [--keep-raw] '
    '[--hide <text>=<stand-in>]… [--scratch <folder>] '
    '[--recorded [<agent>=]<folder>]… [--kits <folder>] [--only <step>]…';

/// The steps `--only` records alone, each by the recordings it makes.
final onlySteps = {
  'models': RegExp(r'^models(\.jsonl$|/)'),
  'shortcuts': RegExp(r'^shortcuts\.jsonl$'),
  'trust': RegExp(r'^(screens/trust|keys/trust_(allow|deny))\.json$'),
  'usage': RegExp(r'^(usage|login)/logged_(in|out)\.jsonl$'),
  'login': RegExp(r'^transcripts/login\.jsonl$'),
  'work': RegExp('^work/'),
};

typedef Options = ({
  bool accept,
  bool keepRaw,
  Map<String, String> hides,
  Map<String, String> recorded,
  String kits,
  String? scratch,
  Set<String> only,
});

(List<String>, Options) _options(List<String> args) {
  final agents = <String>[];
  var accept = false;
  var keepRaw = false;
  final recorded = <String?, String>{};
  String? scratch;
  var kits = 'test/contract/kits';
  final hides = <String, String>{};
  final only = <String>{};
  for (var i = 0; i < args.length; i++) {
    String value() => i + 1 < args.length
        ? args[++i]
        : throw FormatException('${args[i]} needs a value');
    switch (args[i]) {
      case '--accept':
        accept = true;
      case '--keep-raw':
        keepRaw = true;
      case '--recorded':
        final given = value();
        final named = RegExp(r'^(\w+)=(.+)$').firstMatch(given);
        recorded[named?[1]] = named?[2] ?? given;
      case '--kits':
        kits = value();
      case '--scratch':
        scratch = value();
      case '--only':
        final step = value();
        if (!onlySteps.containsKey(step)) {
          throw FormatException('no step $step: ${onlySteps.keys.join(', ')}');
        }
        only.add(step);
      case '--hide':
        final pair = value();
        final at = pair.indexOf('=');
        if (at <= 0) throw FormatException('--hide $pair names no stand-in');
        hides[pair.substring(0, at)] = pair.substring(at + 1);
      case final arg when arg.startsWith('-'):
        throw FormatException('no option $arg');
      case final arg:
        agents.add(arg);
    }
  }
  if (agents.isEmpty) throw const FormatException('which agent?');
  if (recorded.containsKey(null)) {
    if (agents.length != 1) {
      throw const FormatException('--recorded <folder> is for one agent');
    }
    recorded[agents.single] = recorded.remove(null)!;
  }
  return (
    agents,
    (
      accept: accept,
      keepRaw: keepRaw,
      hides: hides,
      recorded: {
        for (final MapEntry(:key, :value) in recorded.entries) key!: value,
      },
      kits: kits,
      scratch: scratch,
      only: only,
    ),
  );
}

/// Whether [path], a kit's recording, is one [options] has the run make:
/// any live one, or with `--only`, one of its steps'.
bool _runMakes(String path, Options options) =>
    liveRecording.hasMatch(path) &&
    (options.only.isEmpty ||
        options.only.any((step) => onlySteps[step]!.hasMatch(path)));

/// Whether [path], a recording the run makes, has a shape its kit's holds
/// it to (differences): a store its `history/` keeps, a session's own by
/// its id and no lines, has none, and its reader's tests read it.
bool _shaped(String path) => !path.startsWith('history/');

/// One agent's live run: its kit and where it is, its CLI's version, and
/// the recordings the run made, at their paths in [run], and those of its
/// kit's it made none of.
typedef _Run = ({
  Kit kit,
  String folder,
  String cli,
  String installed,
  String run,
  Set<String> recorded,
  List<String> lost,
});

/// The live run of [agents]' kits, as [options] say; its exit code.
Future<int> liveRun(List<String> agents, Options options) async {
  final scratch = await (switch (options.scratch) {
    final folder? => Directory(folder)..createSync(recursive: true),
    null => Directory.systemTemp,
  }).createTemp('ruddr-live.');
  var keep = false;
  try {
    // Each agent's CLI, once, before any recording: what the run launches,
    // reads the version of and stamps its kit by. For one whose CLI updates
    // itself (Kit.updatesItself), a copy of it, made before anything runs
    // it, and run in a home whose update it checked just now
    // (LiveAgent.ownCli, LiveAgent.talkHome): the installed one never runs.
    final clis = <String, ({Kit kit, String cli, String installed})>{};
    for (final agent in agents) {
      if (options.only.contains('trust') &&
          !LiveAgent.named(agent).recordsTrust) {
        stderr.writeln(
          '$agent: --only trust: it has no trust dialog of its own to record',
        );
        return 64;
      }
      final kit = Kit.read(Directory('${options.kits}/$agent'));
      final resolved = Kit.resolve(kit.program);
      if (resolved == null) {
        stderr.writeln(
          '$agent: no ${kit.program} on your PATH, nor in '
          '~/.local/bin: is it installed?',
        );
        return 69;
      }
      final live = LiveAgent.named(agent);
      final own = '${scratch.path}/$agent';
      final cli = await live.ownCli?.call(own, resolved) ?? resolved;
      String? versionHome;
      if (live.talkHome case final talkHome? when kit.updatesItself) {
        versionHome = '$own/version-home';
        await talkHome(versionHome, Platform.environment['HOME']!);
      }
      final installed = kit.installed(
        cli: cli,
        home: versionHome,
        env: live.updaterOff,
      );
      if (installed == null) {
        stderr.writeln(
          '$agent: $cli: ${kit.versionCommand.join(' ')} names no version',
        );
        return 69;
      }
      stdout.writeln('$agent: $resolved, $installed');
      clis[agent] = (kit: kit, cli: cli, installed: installed);
    }
    final runs = <String, _Run>{};
    for (final agent in agents) {
      final folder = '${options.kits}/$agent';
      final (:kit, :cli, :installed) = clis[agent]!;
      final run = options.recorded[agent] ?? '${scratch.path}/$agent/run';
      var unmade = const <String>[];
      if (!options.recorded.containsKey(agent)) {
        final failed = await _record(
          agent,
          kit,
          cli,
          '${scratch.path}/$agent',
          run,
          options,
        );
        if (failed == null) {
          keep = options.keepRaw;
          return 1;
        }
        unmade = failed;
      }
      final recorded = {
        for (final file in Directory(run).listSync(recursive: true))
          if (file is File)
            if (file.path.substring(run.length + 1) case final path
                when _runMakes(path, options))
              path,
      };

      // Its shape, against its kit's.
      final lost = [
        for (final path in kit.recordings.keys)
          if (_runMakes(path, options) &&
              _shaped(path) &&
              !recorded.contains(path))
            path,
      ];
      // The stores of its last run's sessions, each under its own id,
      // which this run's own replace.
      final replaced = [
        for (final path in kit.recordings.keys)
          if (_runMakes(path, options) &&
              !_shaped(path) &&
              !recorded.contains(path))
            path,
      ];
      final groups = <String, List<String>>{};
      for (final path in {
        ...recorded,
        ...kit.recordings.keys,
      }.toList()..sort()) {
        if (_runMakes(path, options) && _shaped(path)) {
          (groups[groupOf(path)] ??= []).add(path);
        }
      }
      final compared = [
        for (final paths in groups.values)
          if (paths.any(kit.holds))
            differences(
              {
                for (final path in paths)
                  if (kit.holds(path))
                    path: File('$folder/$path').readAsBytesSync(),
              },
              {
                for (final path in paths)
                  if (recorded.contains(path))
                    path: File('$run/$path').readAsBytesSync(),
              },
            ),
      ];
      for (final noted in [for (final one in compared) ...one.noted]) {
        stdout.writeln('$agent: $noted: noted, as what the model said');
      }
      final differs = [
        ...unmade,
        for (final path in lost)
          if (!unmade.any((each) => each.startsWith('$path: ')))
            '$path: the run recorded none of it',
        for (final one in compared) ...one.differs,
      ];
      for (final path in recorded.toList()..sort()) {
        if (!kit.holds(path)) stdout.writeln('$agent: $path: new');
      }
      if (differs.isNotEmpty) {
        for (final difference in differs) {
          stdout.writeln('$agent: $difference');
        }
        if (!options.accept) {
          stdout.writeln(
            '$agent: the run\'s recordings differ from its kit\'s in shape: '
            'they are in $run',
          );
          keep = true;
          return 1;
        }
        stdout.writeln('$agent: taken as its kit\'s new shape (--accept)');
      }
      runs[agent] = (
        kit: kit,
        folder: folder,
        cli: cli,
        installed: installed,
        run: run,
        recorded: recorded,
        lost: [...lost, ...replaced],
      );
    }

    // The suite, once, on the kits with each run's in place.
    final kits = '${scratch.path}/kits';
    await Directory(kits).create();
    final copied = await Process.run('cp', [
      '-r',
      for (final entry in Directory(options.kits).listSync())
        if (entry is Directory && File('${entry.path}/kit.yaml').existsSync())
          entry.path,
      kits,
    ]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    for (final MapEntry(key: agent, value: run) in runs.entries) {
      final fresh = '$kits/$agent';
      for (final path in run.lost) {
        File('$fresh/$path').deleteSync();
      }
      for (final path in run.recorded) {
        final to = File('$fresh/$path');
        to.parent.createSync(recursive: true);
        File('${run.run}/$path').copySync(to.path);
      }
      _stamp(
        fresh,
        run.kit,
        run.installed,
        run.recorded,
        run.lost,
        whole: options.only.isEmpty,
      );
    }
    if (!await _suite(agents, kits, {
      for (final run in runs.values) run.kit.program: run.cli,
    })) {
      stdout.writeln('the suite failed on the run\'s kits: they are in $kits');
      keep = true;
      return 1;
    }

    // Each kit, as the run recorded it.
    for (final MapEntry(key: agent, value: run) in runs.entries) {
      final fresh = '$kits/$agent';
      for (final path in run.lost) {
        File('${run.folder}/$path').deleteSync();
      }
      for (final path in run.recorded) {
        final to = File('${run.folder}/$path');
        to.parent.createSync(recursive: true);
        File('$fresh/$path').copySync(to.path);
      }
      File('$fresh/kit.yaml').copySync('${run.folder}/kit.yaml');
      stdout.writeln(
        '$agent: ${run.recorded.length} recordings from ${run.installed}, its '
        'kit stamped ${run.installed}',
      );
    }
    return 0;
  } finally {
    for (final agent in agents) {
      final raw = Directory('${scratch.path}/$agent/raw');
      if (!options.keepRaw && raw.existsSync()) raw.deleteSync(recursive: true);
    }
    if (!keep && !options.keepRaw) scratch.deleteSync(recursive: true);
  }
}

/// Records [agent]'s live run, of [cli], into [run], its raw recordings
/// in [scratch]'s `raw`: the steps of its work session that failed, each by
/// its recording and why; null when the run did. [cli] is the copy of an
/// agent whose launches may replace the CLI they run from
/// (LiveAgent.ownCli), made before its version was read.
Future<List<String>?> _record(
  String agent,
  Kit kit,
  String cli,
  String scratch,
  String run,
  Options options,
) async {
  final live = LiveAgent.named(agent);
  final home = Platform.environment['HOME']!;
  final raw = '$scratch/raw';
  final hooks = '${Directory.current.path}/hooks';
  void note(String line) =>
      stdout.writeln('${DateTime.now().toIso8601String()} $line');
  final settings = OwnerSettings.keep(home);
  // Every error of the recording's, a stray one of a stream's too, fails
  // it; it ends once each probe has stopped its core, and the owner's
  // settings are put back whatever ends it (OwnerSettings.around).
  var failed = false;
  void failure(Object error, StackTrace stack) {
    failed = true;
    stderr.writeln('$agent: the live run failed: $error\n$stack');
  }

  var unmade = const <String>[];
  Future<void> work(Map<String, String> exports) async {
    unmade = await recordWork(
      live,
      '$raw/work',
      hooks,
      cli: cli,
      exports: exports,
      note: note,
      then: live.kind == AgentKind.claude
          ? (session) => lookForWayIn(session, note: note)
          : null,
    );
  }

  // The folders of the cores its trust dialog ran on, hidden as the run's.
  final trustCores = <String>[];
  final ended = Completer<void>();
  Future<void> recordAll() async {
    try {
      if (options.only.isNotEmpty) {
        // Its home of the run's own, made once for the steps that read
        // its account (LiveAgent.ownHome).
        final exports = options.only.any({'models', 'usage', 'work'}.contains)
            ? await live.ownHome?.call(raw, home, cli) ?? const {}
            : const <String, String>{};
        if (options.only.contains('models')) {
          await recordModels(
            live,
            '$raw/accounts',
            cli: cli,
            exports: exports,
            note: note,
          );
        }
        if (options.only.contains('usage')) {
          await recordUsage(
            live,
            '$raw/accounts',
            cli: cli,
            exports: exports,
            note: note,
          );
        }
        if (options.only.contains('shortcuts')) {
          await recordShortcuts(live, '$raw/accounts', cli: cli, note: note);
        }
        if (options.only.contains('login')) {
          await recordLogin(live, '$raw/stops', cli: cli, note: note);
        }
        if (options.only.contains('trust') && live.recordsTrust) {
          trustCores.addAll(
            await recordTrust(live, '$raw/trust', cli: cli, note: note),
          );
        }
        if (options.only.contains('work')) await work(exports);
        return;
      }
      // Its home of the run's own, where it has one: in its raw
      // recordings, gone with them (LiveAgent.ownHome).
      final exports = await live.ownHome?.call(raw, home, cli) ?? const {};
      // What a pick wrote as your default goes back once its session
      // ends, so a session you start meanwhile starts on yours.
      await recordSession(
        live,
        kit,
        '$raw/session',
        hooks,
        cli: cli,
        exports: exports,
        note: note,
        settings: settings,
      );
      if (live.recordsTerminals) {
        await recordTerminals(
          live,
          kit,
          '$raw/terminal',
          hooks,
          cli: cli,
          exports: exports,
          note: note,
        );
      }
      if (live.recordsTrust) {
        trustCores.addAll(
          await recordTrust(live, '$raw/trust', cli: cli, note: note),
        );
      }
      if (kit.unsupported['usage'] == null) {
        await recordAccounts(
          live,
          '$raw/accounts',
          cli: cli,
          exports: exports,
          note: note,
        );
      }
      if (kit.unsupported['shortcuts'] == null) {
        await recordShortcuts(live, '$raw/accounts', cli: cli, note: note);
      }
      if (kit.unsupported['login'] == null) {
        await recordLogin(live, '$raw/stops', cli: cli, note: note);
      }
      if (kit.unsupported['connection'] == null) {
        await recordConnection(
          live,
          '$raw/stops',
          hooks,
          cli: cli,
          note: note,
        );
      }
      await work(exports);
    } on Object catch (error, stack) {
      failure(error, stack);
    } finally {
      ended.complete();
    }
  }

  await settings.around(
    () async {
      runZonedGuarded<void>(() => unawaited(recordAll()), failure);
      await ended.future;
    },
    stop: ProbeCore.stopAll,
    note: note,
  );
  if (failed) return null;
  final written = await intoKit(
    live.kind,
    raw,
    run,
    await hidesOf(
      home,
      raw,
      {
        ...options.hides,
        for (final core in trustCores) ...{
          '$core/home': homeStandIn,
          core: coreStandIn,
        },
      },
      checkout: Directory.current.path,
    ),
  );
  note('$agent: ${written.length} recordings sanitized');
  if (options.only.isEmpty) {
    if (lookFor(live.kind) case final what?) {
      note('$agent: a way in without typing: in its release notes, $what');
    }
  }
  return unmade;
}

/// The home folder a recording names in place of who ran it.
const homeStandIn = '/home/someone';

/// The folder a recording names in place of those under the home that
/// hold the project it ran in (S441): `/home/someone/code/<project>`.
const codeStandIn = '$homeStandIn/code';

/// The folder a recording names in place of a scratch core's own, which
/// holds its home and the folder its agent ran in, wherever the run's
/// temporary folder is: under your home, its path would name you.
const coreStandIn = '/tmp/hc.core';

/// The time zone a recording names in place of the machine's, which says
/// where who ran it lives (L467); a recording whose bytes keep their places
/// takes it at the zone's length (`sanitize_recording.dart`'s sameLength).
const zoneStandIn = 'Europe/Luxembourg';

/// This machine's time zone, by its name in the zone database, as a
/// program it runs takes it: `TZ`'s when that names one, else
/// `/etc/timezone`'s, else that of the file `/etc/localtime` links to, as
/// macOS keeps it too; null when none names one.
String? machineZone() {
  String? zoneIn(String name) {
    final at = name.lastIndexOf('zoneinfo/');
    final zone = (at < 0 ? name : name.substring(at + 'zoneinfo/'.length))
        .trim()
        .replaceFirst(RegExp('^:'), '');
    return RegExp(r'^[A-Za-z]+/[\w/+-]+$').hasMatch(zone) ? zone : null;
  }

  final timezone = File('/etc/timezone');
  final localtime = Link('/etc/localtime');
  return [
    ?Platform.environment['TZ'],
    if (timezone.existsSync()) timezone.readAsStringSync(),
    if (localtime.existsSync()) localtime.targetSync(),
  ].map(zoneIn).nonNulls.firstOrNull;
}

/// What a run's recordings hide, each by a stand-in: [given]'s, the
/// owner's home, as a path and as Claude's name of a project folder in it,
/// the folders under it that hold the project of [checkout], the folder
/// the run records in, as [codeStandIn] (S441; go-to-market/p1 A: the open
/// paths name none of the owner's), as a path, from `~` and as Claude's
/// name, git name and email, the machine's time zone ([machineZone]), as
/// [zoneStandIn], and what the account answered of its own in [raw]: its
/// email, organisation and plan, its machine's name and installation. The
/// longest first, so none hides part of another.
///
/// The project is the top of [checkout]'s repository as the server reads
/// it ([Repositories.of]): its main checkout's for a worktree's, as one may
/// sit inside it, wherever its git directory is kept.
Future<Map<String, String>> hidesOf(
  String home,
  String raw,
  Map<String, String> given, {
  String? checkout,
}) async {
  final project = checkout == null
      ? null
      : (await Repositories().of(checkout))?.top;
  final hides = <String, String>{
    home: homeStandIn,
    // As Claude names a project folder under it: `-home-<name>-…`.
    ClaudeSessions.projectOf(home): ClaudeSessions.projectOf(homeStandIn),
    if (_foldersOf(home, project) case final folders?) ...{
      folders: codeStandIn,
      ClaudeSessions.projectOf(folders): ClaudeSessions.projectOf(codeStandIn),
      '~${folders.substring(home.length)}':
          '~${codeStandIn.substring(homeStandIn.length)}',
    },
    ?machineZone(): zoneStandIn,
    ...given,
  };
  for (final (key, standIn) in const [
    ('user.name', 'Some One'),
    ('user.email', 'someone@example.com'),
  ]) {
    final read = Process.runSync('git', ['config', key]);
    final value = '${read.stdout}'.trim();
    if (read.exitCode == 0 && value.length >= 4) hides[value] = standIn;
  }
  const own = {
    'email': 'someone@example.com',
    'organization': 'Some Organisation',
    'subscriptionType': 'Claude Plan',
    'planType': 'plan',
    'serverName': 'SOME-PC',
    'installationId': '00000000-0000-0000-0000-000000000000',
  };
  // Antigravity's account, as its status line's input names it (S259),
  // which its banner shows on every screen: by a stand-in no reader takes
  // for an email.
  const banner = {'email': 'someone', 'plan_tier': 'Some Plan'};
  void walk(Object? value, [Map<String, String> named = own]) {
    switch (value) {
      case final Map map:
        for (final MapEntry(:key, :value) in map.entries) {
          if (named[key] case final standIn? when value is String) {
            if (value.length >= 4) hides[value] = standIn;
          } else {
            walk(value, named);
          }
        }
      case final List list:
        for (final each in list) {
          walk(each, named);
        }
      case final String text when text.startsWith('{'):
        try {
          walk(jsonDecode(text), named);
        } on FormatException {
          // Not JSON.
        }
    }
  }

  final accounts = Directory('$raw/accounts');
  // And Antigravity's status line's input, which names its account.
  final statusLine = File('$raw/session/hooks/$statusLineInput');
  if (statusLine.existsSync()) walk(statusLine.readAsStringSync(), banner);
  if (accounts.existsSync()) {
    for (final file in accounts.listSync().whereType<File>()) {
      for (final line in file.readAsLinesSync()) {
        try {
          walk(jsonDecode(line));
        } on FormatException {
          // Not JSON.
        }
      }
    }
  }
  return {
    for (final key
        in hides.keys.toList()..sort((a, b) => b.length.compareTo(a.length)))
      key: hides[key]!,
  };
}

/// The folder under [home] that holds [project], below the home itself:
/// null for a project right in the home, outside it, or none.
String? _foldersOf(String home, String? project) {
  if (project == null || !project.startsWith('$home/')) return null;
  final folders = project.substring(0, project.lastIndexOf('/'));
  return folders == home ? null : folders;
}

/// Writes [fresh]'s `kit.yaml`: [kit]'s, for a [whole] run its CLI version
/// [installed], each of [recorded] by it and its SHA-256, the rest as [kit]
/// had them, but [lost]. A run of some steps alone (`--only`) leaves the
/// kit's CLI version as its last whole run stamped it.
void _stamp(
  String fresh,
  Kit kit,
  String installed,
  Set<String> recorded,
  List<String> lost, {
  bool whole = true,
}) {
  final yaml = File('$fresh/kit.yaml');
  final text = yaml.readAsStringSync();
  final kept = text.substring(
    0,
    text.indexOf(RegExp(r'^recordings:', multiLine: true)),
  );
  final head = whole
      ? kept.replaceFirst(
          RegExp(r'^cli: .*$', multiLine: true),
          'cli: $installed',
        )
      : kept;
  final stamps = {
    for (final MapEntry(:key, :value) in kit.recordings.entries)
      if (!lost.contains(key)) key: value,
    for (final path in recorded)
      path: (
        cli: installed,
        sha256: '${sha256.convert(File('$fresh/$path').readAsBytesSync())}',
      ),
  };
  yaml.writeAsStringSync(
    '${head}recordings:\n'
    '${[for (final path in stamps.keys.toList()..sort()) '  $path: {cli: ${stamps[path]!.cli}, sha256: ${stamps[path]!.sha256}}\n'].join()}',
  );
}

/// Whether the suite, and every test that plays the kits, passes on the
/// kits in [kits]: each of [agents]' suite, and each test file but the
/// kits' own that reads them through the player or the kit.
Future<bool> _suite(
  List<String> agents,
  String kits,
  Map<String, String> clis,
) async {
  final tests = [
    for (final agent in agents) 'test/contract/${agent}_test.dart',
    for (final file in Directory('test').listSync(recursive: true))
      if (file is File &&
          file.path.endsWith('_test.dart') &&
          !file.path.startsWith('test/contract/') &&
          RegExp(
            r'contract/support/(player|kit)\.dart',
          ).hasMatch(file.readAsStringSync()))
        file.path,
  ]..sort();
  stdout.writeln('the suite on the run\'s kits: ${tests.join(' ')}');
  final ran = await Process.start(
    Platform.resolvedExecutable,
    [
      ...['test', '-P', 'hc'],
      // Dart's own count is half the machine's cores, whatever the guard over
      // this run gives it.
      if (Platform.environment['RUDDR_TEST_JOBS'] case final jobs?) ...[
        '-j',
        jobs,
      ],
      ...tests,
    ],
    environment: {
      'RUDDR_CONTRACT_KITS': kits,
      for (final MapEntry(key: program, value: cli) in clis.entries)
        Kit.cliVariable(program): cli,
    },
    mode: ProcessStartMode.inheritStdio,
  );
  return await ran.exitCode == 0;
}
