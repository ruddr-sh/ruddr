import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart' show tokenAgent;
import 'package:ruddr_server/src/agents/credential_files.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/machine/machine_holders.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscription_limits.dart';
import 'package:ruddr_server/src/machine/subscription_room.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:ruddr_server/src/machine/token_reads.dart';
import 'package:ruddr_server/src/machine/wsl_distro.dart';
import 'package:ruddr_server/src/starts/limits.dart';
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/timer_gate.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../support/executables.dart' show writeExecutable;
import '../../support/scratch_files.dart' show takeAway;
import 'processes.dart';

const gib = 1024 * 1024 * 1024;
const mib = 1024 * 1024;

/// The machine as the server watches it, on a fake hc core, in a scratch
/// folder of its own: Windows' loop is a script printing the lines it is
/// given, WSL's figures a meminfo file, its processes an empty /proc
/// folder unless told otherwise, Codex's sessions a folder. Stopped after
/// the test or group that started it.
final class MachineWorld {
  MachineWorld._(this.folder, this.core, this.terminals, this.gateway);

  /// Starts the machine. Windows' loop prints [windows], one JSON line
  /// each, then runs on, printing each line [windowsWrites] gives it after
  /// them; with [firstRunEnds], its first run ends at once,
  /// printing nothing, to start again [restartAfter] later. With no
  /// [windows] there is no loop, unless [loop] gives it, as the server's
  /// start makes it: its command line, which runs in place of one that
  /// prints them, or why it can't run. With [restartsDriven],
  /// the loop starts again only when [restartLoop] says (S270). [meminfo]
  /// is WSL's /proc/meminfo, and [df] what df prints of WSL's disk's use
  /// ([dfOf]); with no [df], there is none to run, but [dfProgram] when it's
  /// given, which has [diskWithin] to answer. Before it starts, an
  /// agent of each kind in [labelled] runs, in order, its terminal labelled
  /// `ruddr.limits` with its limits. The server's clock reads [now]. What
  /// the server's start couldn't find on the machine is [missing]. Each
  /// vendor's account is read through [accounts], each [accountsEvery]
  /// while an agent of its vendor runs; with none, no account is read.
  /// Claude's subscriptions besides Main are [subscriptions] (S203), none
  /// kept unless given, and Main's plan is read by [loginPlan] (S222), none
  /// unless given. With [readsWithNoMessage], each of them no chat runs on
  /// is read with no message (S223; TokenReads), at most once each
  /// [readsEvery], each read launched as [readPaths] say (S267) and
  /// waiting [readWait] for its label; with
  /// [readsShow] too, each read's status line labels `ruddr.limits` with
  /// what it gives that read's subscription ([limitsLabelOf]), as Claude's
  /// does once its start's request answered, nothing for null. With
  /// [hcDown], hc isn't up as it starts, and comes up at [hcComesBack]:
  /// then nothing in [labelled] or [agents] runs.
  ///
  /// The system is read by [system], else by Linux's reader of [proc], an
  /// empty /proc folder when not given, with [meminfo]; it's WSL's inside
  /// Windows, as [vm] says,
  /// unless [vm] is null, a Linux machine of its own named [os]; the
  /// machine is named [host], and [named] by you, kept in [settingsFile]
  /// (S448). Off a VM, its own main disk reads [mainDisk],
  /// none when not given, named [diskName], and the app's process runs by
  /// [appName], Linux's unless given. Before it starts, an agent
  /// runs in each chat of [agents], its terminal's process the pid given.
  /// The server's own process is [serverPid], and hc tells its core's and
  /// holders' as [hc]; without them, hc can't be asked. hc is asked at
  /// most each [hcEvery], the service's minute unless given. A turn comes
  /// each [every] while no loop gives lines; with [turnsDriven], only when
  /// [turn] gives it (S257), so no read lands amid what a test writes.
  /// What the server knows its processes and agents run for is [known],
  /// none when not given. With [watchedBeforeStart], the app watches the
  /// machine before it starts, as an app reconnecting to a starting server
  /// does: [startWatch] holds what that watch got (S301). An app is here
  /// all along, watching the machine, unless [appHere] is false: with none,
  /// no one reads the processes (S726). [beforeStart]
  /// does with the machine what the server's start does before it starts
  /// it, as taking its proxy's port (S375).
  static Future<MachineWorld> start({
    List<Map<String, Object?>>? windows,
    WindowsLoop? loop,
    List<(AgentKind, Map<String, Object?>)> labelled = const [],
    bool firstRunEnds = false,
    Duration restartAfter = const Duration(seconds: 30),
    bool restartsDriven = false,
    String? meminfo,
    String? df,
    String? dfProgram,
    Duration? diskWithin,
    DateTime Function()? now,
    List<MachineGap> missing = const [],
    SystemReader? system,
    String? proc,
    String? vm = 'WSL',
    String? os,
    String? host,
    String? named,
    String? settingsFile,
    String? diskName,
    MainDisk? mainDisk,
    String appName = 'ruddr',
    Map<int, int> agents = const {},
    int? serverPid,
    ({int core, List<int> holders})? hc,
    Duration every = const Duration(milliseconds: 50),
    Duration? hcEvery,
    bool turnsDriven = false,
    AccountReads? accounts,
    Duration accountsEvery = const Duration(hours: 1),
    MachineKnown Function()? known,
    Subscriptions? subscriptions,
    SubscriptionLimits? limits,
    Future<SubscriptionPlan?> Function()? loginPlan,
    bool readsWithNoMessage = false,
    Map<String, Object?>? Function(int subscription)? readsShow,
    Duration readsEvery = const Duration(minutes: 30),
    Duration readWait = const Duration(minutes: 1),
    LaunchPaths readPaths = const LaunchPaths(),
    bool hcDown = false,
    bool watchedBeforeStart = false,
    bool appHere = true,
    void Function(MachineService machine)? beforeStart,
  }) async {
    final folder = await Directory.systemTemp.createTemp('machine.');
    addTearDown(() => takeAway(folder));
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final terminals = FakeTerminals(core, now: now);
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    if (hcDown) await core.down();
    gateway.start();
    addTearDown(gateway.stop);
    if (!hcDown) await until(() => gateway.connected);
    final world = MachineWorld._(folder.path, core, terminals, gateway);
    for (final (index, (kind, limits)) in labelled.indexed) {
      final agent = await world.agent(kind, chatId: index + 1);
      world.limits(agent, limits);
      await hcHolds(
        gateway,
        address: agent,
        shows: (terminal) => terminal.labels['ruddr.limits'] != null,
      );
    }
    for (final MapEntry(key: chatId, value: pid) in agents.entries) {
      await world.agent(AgentKind.claude, chatId: chatId, pid: pid);
    }
    if (hc != null) {
      terminals.serverStatus = {
        'pid': hc.core,
        'holders': [
          for (final holder in hc.holders) {'pid': holder},
        ],
      };
    }
    if (meminfo != null) await File(world.meminfo).writeAsString(meminfo);
    await Directory('${folder.path}/proc').create();
    if (df != null) await world.dfPrints(df);
    final lines = '${folder.path}/windows.jsonl';
    await File(lines).writeAsString(
      [for (final line in windows ?? const []) '${jsonEncode(line)}\n'].join(),
    );
    await File('$lines.more').writeAsString('');
    final reads = gateway.changes.listen((change) {
      if (change case HcAdded(
        :final terminal,
      ) when terminal.labels[LaunchRecipe.readLabel] != null) {
        final id = int.tryParse(
          terminal.labels[LaunchRecipe.subscriptionLabel] ?? '',
        );
        if (id == null) return;
        world.readTerminals.add(terminal.address);
        if (readsShow?.call(id) case final limits?) {
          world.limits(terminal.address, limits);
        }
      }
    });
    addTearDown(reads.cancel);
    final processes = system == null
        ? IsolateReads(procReads(proc ?? '${folder.path}/proc', world.meminfo))
        : LoopReads(system);
    addTearDown(processes.close);
    world.machine = MachineService(
      gateway: gateway,
      loop:
          loop ??
          (windows == null
              ? null
              : WindowsLoop([
                  '/bin/sh',
                  '-c',
                  firstRunEnds
                      ? '[ -e "\$0.ran" ] || { : > "\$0.ran"; exit 0; }; '
                            'cat "\$0"; exec tail -n +1 -f "\$0.more"'
                      : 'cat "\$0"; exec tail -n +1 -f "\$0.more"',
                  lines,
                ])),
      df: dfProgram != null
          ? [dfProgram]
          : df == null
          ? ['${folder.path}/no-df']
          : ['/bin/sh', '-c', 'cat "\$0"', world._dfOutput],
      diskWithin: diskWithin ?? answersWithin,
      homes: {AgentKind.codex: world.codexHome},
      accounts: accounts,
      accountsEvery: accountsEvery,
      subscriptions: subscriptions,
      tokenReads:
          subscriptions != null && (readsWithNoMessage || readsShow != null)
          ? TokenReads(
              gateway: gateway,
              subscriptions: subscriptions,
              hooksDirectory: world.hooks,
              folder: world.reads,
              credentials: CredentialFiles(world.credentials),
              paths: readPaths,
              every: readsEvery,
              wait: readWait,
              now: now,
            )
          : null,
      limits: limits,
      loginPlan: loginPlan,
      missing: missing,
      processes: processes,
      vm: vm,
      os: os,
      host: host,
      named: named,
      settingsFile: settingsFile,
      diskName: diskName,
      mainDisk: () async => mainDisk,
      appName: appName,
      serverPid: serverPid ?? 0,
      restartAfter: restartAfter,
      every: every,
      hcEvery: hcEvery,
      known: known,
      now: now,
    );
    final turns = world._turns = turnsDriven
        ? TimerGate(every, periodic: true)
        : null;
    final restarts = world._restarts = restartsDriven
        ? TimerGate(restartAfter)
        : null;
    if (appHere) addTearDown(world.machine.watch().listen((_) {}).cancel);
    if (watchedBeforeStart) world.startWatch = world.watching();
    beforeStart?.call(world.machine);
    Future<void> start() =>
        turns?.run(world.machine.start) ?? world.machine.start();
    await (restarts?.run(start) ?? start());
    addTearDown(world.machine.close);
    return world;
  }

  final String folder;
  final FakeHcCore core;
  final FakeTerminals terminals;
  final HcGateway gateway;
  late final MachineService machine;

  /// What a watch opened before the machine started got ([start]'s
  /// `watchedBeforeStart`); none without it.
  List<MachineEvent> startWatch = const [];
  TimerGate? _turns;
  TimerGate? _restarts;

  /// Whether the loop waits to start again ([start]'s `restartsDriven`).
  bool get restartWaits => _restarts?.pending ?? false;

  /// Starts the loop again now, as its wait after it ended would: the
  /// world's restarts must be driven ([start]'s `restartsDriven`).
  void restartLoop() {
    final restarts = _restarts;
    if (restarts == null) {
      throw StateError('the loop\'s restarts aren\'t driven');
    }
    restarts.fire();
  }

  /// Has the loop, whose every run fails, run until it stops: started
  /// again after each of its first two runs ends, then its stop told
  /// (mechanics only; [start]'s `restartsDriven`).
  Future<void> failUntilStopped() async {
    for (var run = 1; run < 3; run++) {
      await until(() => restartWaits, what: 'run $run to end');
      restartLoop();
    }
    await until(
      () => machine.machine.windowsStopped != null,
      what: 'the loop to stop',
    );
  }

  /// Gives the machine its turn now, which reads it as its timer would
  /// each [MachineService.every]: the world's turns must be driven
  /// ([start]'s `turnsDriven`). What the read finds comes as its event.
  void turn() {
    final turns = _turns;
    if (turns == null) throw StateError('the machine\'s turns aren\'t driven');
    turns.fire();
  }

  /// WSL's /proc/meminfo, as the world reads it.
  String get meminfo => '$folder/meminfo';

  /// The hooks' folder its reads with no message name (S223).
  String get hooks => '$folder/hooks';

  /// The folder its reads with no message run in.
  String get reads => '$folder/reads';

  /// Where its reads with no message leave their tokens' files.
  String get credentials => '$folder/credentials';

  /// Each terminal of a read with no message (S223), by its address, in
  /// the order hc made them.
  final readTerminals = <String>[];

  /// Each `terminal.run` hc was asked for a read with no message (S223),
  /// in order.
  List<Map<String, Object?>> get readsRun => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?[LaunchRecipe.readLabel] != null)
        params,
  ];

  /// Puts in hc a read's terminal with no message (S223) a server before
  /// left running on [subscription], which hc tells the server of at its
  /// next connect ([hcComesBack]), and returns its address.
  String readLeftOn(int subscription) {
    final address = 'left-$subscription';
    terminals.records[address] = terminalRecord(
      address,
      labels: {
        'app': 'ruddr',
        'ruddr.agent': AgentKind.claude.name,
        LaunchRecipe.subscriptionLabel: '$subscription',
        LaunchRecipe.readLabel: '$subscription.before',
      },
    );
    core.terminals = terminals.records.values.toList();
    return address;
  }

  /// Brings hc back, as its core starting again, holding each terminal it
  /// held, and waits for the server's gateway to have them.
  Future<void> hcComesBack() async {
    final resynced = gateway.changes.firstWhere(
      (change) => change is HcResync,
    );
    await core.restart(seq: 0, terminals: terminals.records.values.toList());
    await untilDone(resynced, 'hc\'s terminals again');
  }

  /// Has Windows' loop print [line] after those it printed, as its next
  /// turn writes it ([windowsLine]).
  Future<void> windowsWrites(Map<String, Object?> line) => File(
    '$folder/windows.jsonl.more',
  ).writeAsString('${jsonEncode(line)}\n', mode: FileMode.append);

  /// What the world's df prints.
  String get _dfOutput => '$folder/df';

  /// Makes the world's df print [output] from its next run ([dfOf]).
  Future<void> dfPrints(String output) => File(_dfOutput).writeAsString(output);

  /// Codex's home, `$CODEX_HOME`.
  String get codexHome => '$folder/codex';

  /// Codex's sessions, `$CODEX_HOME/sessions`.
  String get codexSessions => '$codexHome/sessions';

  /// What the app watching the machine gets, as it comes: the machine now
  /// first, then each change. Followed until the test or group ends.
  List<MachineEvent> watching() {
    final events = <MachineEvent>[];
    final subscription = machine.watch().listen(events.add);
    addTearDown(subscription.cancel);
    return events;
  }

  /// Launches a terminal for an agent of [kind] in chat [chatId], as the
  /// server labels it, its process [pid] when given, on the subscription
  /// [subscription] names (S203), Main's unless given, and returns its
  /// address.
  Future<String> agent(
    AgentKind kind, {
    required int chatId,
    int? pid,
    int? subscription,
  }) async {
    terminals.nextPid = pid;
    final terminal = await gateway.run(
      argv: [kind.name],
      labels: {
        'app': 'ruddr',
        'ruddr.agent': kind.name,
        'ruddr.chat': '$chatId',
        if (subscription != null)
          LaunchRecipe.subscriptionLabel: '$subscription',
      },
    );
    await hcHolds(gateway, address: terminal.address);
    return terminal.address;
  }

  /// Labels [terminal] `ruddr.limits` with [limits], as Claude's status line
  /// does.
  void limits(String terminal, Map<String, Object?> limits) =>
      terminals.label(terminal, {'ruddr.limits': jsonEncode(limits)});

  /// Writes a rollout at `sessions/[day]/[name]` holding [lines], last
  /// written at [modified].
  Future<void> rollout(
    String day,
    String name,
    List<Map<String, Object?>> lines, {
    required DateTime modified,
  }) async {
    final file = File('$codexSessions/$day/$name');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      [for (final line in lines) '${jsonEncode(line)}\n'].join(),
    );
    await file.setLastModified(modified);
  }

  /// Writes [text] on at the end of the rollout at `sessions/[day]/[name]`,
  /// as Codex goes on with it, last written at [modified].
  Future<void> rolloutGoesOn(
    String day,
    String name,
    String text, {
    required DateTime modified,
  }) async {
    final file = File('$codexSessions/$day/$name');
    await file.writeAsString(text, mode: FileMode.append);
    await file.setLastModified(modified);
  }

  /// Puts another rollout holding [lines] in the place of the one at
  /// `sessions/[day]/[name]`, written beside it and moved there, last
  /// written at [modified].
  Future<void> rolloutReplaced(
    String day,
    String name,
    List<Map<String, Object?>> lines, {
    required DateTime modified,
  }) async {
    final file = File('$codexSessions/$day/$name.new');
    await file.writeAsString(
      [for (final line in lines) '${jsonEncode(line)}\n'].join(),
    );
    await file.setLastModified(modified);
    await file.rename('$codexSessions/$day/$name');
  }
}

/// WSL's /proc/meminfo with [total] and [available] GiB, and [free].
String meminfoOf({
  required double total,
  required double available,
  double free = 1,
}) {
  String kib(double gibs) => '${(gibs * 1024 * 1024).round()} kB';
  return 'MemTotal:       ${kib(total)}\n'
      'MemFree:        ${kib(free)}\n'
      'MemAvailable:   ${kib(available)}\n'
      'Buffers:        ${kib(0.5)}\n';
}

/// What `df -B1 --output=used /` prints for WSL's disk using [used] GiB.
String dfOf({required double used}) =>
    '            Used\n${(used * gib).round()}\n';

/// One of the loop's lines: Windows' [cpu], [ramTotal] GiB with [available]
/// of it, the VM holding [vm] GiB, C:'s [diskTotal] GiB with [diskFree], and
/// WSL's disk image, its path as Windows names it ([windowsNameOf]), null
/// for none found, on a drive of [imageDriveTotal] GiB with [imageDriveFree],
/// null for what couldn't be read. With
/// them, Windows' [cpus] and its [caption], and the app's processes and its
/// pages' web views, [procs] ([processRow]), read at [ms] of Windows'
/// steady clock.
Map<String, Object?> windowsLine({
  required double cpu,
  required double ramTotal,
  required double available,
  required double vm,
  required double diskTotal,
  required double diskFree,
  String? image,
  double? imageDriveFree,
  double? imageDriveTotal,
  int? cpus,
  String? caption,
  int? ms,
  List<List<Object>>? procs,
}) => {
  'cpu': cpu,
  'memTotal': (ramTotal * gib).round(),
  'memAvailable': (available * gib).round(),
  'vm': (vm * gib).round(),
  'diskTotal': (diskTotal * gib).round(),
  'diskFree': (diskFree * gib).round(),
  'image': image,
  'imageDriveFree': ?switch (imageDriveFree) {
    final free? => (free * gib).round(),
    null => null,
  },
  'imageDriveTotal': ?switch (imageDriveTotal) {
    final total? => (total * gib).round(),
    null => null,
  },
  'cpus': ?cpus,
  'os': ?caption,
  'ms': ?ms,
  'procs': ?procs,
};

/// One of the loop's `procs`: Windows' process [pid], holding [memory] GiB
/// of private working set, busy [seconds] since it started, the app's or
/// one of its pages' web views as [kind] says, `app` or `pages`.
List<Object> processRow(
  int pid, {
  required double memory,
  required double seconds,
  required String kind,
}) => [pid, (memory * gib).round(), (seconds * 10000000).round(), kind];

/// A Codex rollout's `token_count` line at [at], its primary window
/// [used]% of [minutes] minutes, resetting at [resetsAt], on [plan], its
/// `plan_type`, none when not given, as the snapshots Codex reads from its
/// answers' headers (0.180's `RateLimitSnapshot`).
Map<String, Object?> tokenCount(
  DateTime at, {
  required double used,
  int minutes = 10080,
  required DateTime resetsAt,
  String? plan,
}) => {
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'token_count',
    'info': null,
    'rate_limits': {
      'limit_id': 'codex',
      'primary': {
        'used_percent': used,
        'window_minutes': minutes,
        'resets_at': resetsAt.millisecondsSinceEpoch ~/ 1000,
      },
      'secondary': null,
      'plan_type': plan,
    },
  },
};

/// [window] as its vendor, kind, name, used share, reset and reading.
List<Object?> windowOf(UsageWindow window) => [
  window.vendor,
  window.kind,
  window.name,
  window.usedPercent,
  window.resetsAt,
  window.readAt,
];

/// Epoch seconds of [at].
int secondsOf(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;

/// What Claude's status line labels `ruddr.limits` with for [windows],
/// drawn at [at] (hooks/statusline.sh): its five hours and its week, each
/// its used share and its reset in epoch seconds, and each model's own
/// week.
Map<String, Object?> limitsLabelOf(
  List<UsageWindow> windows, {
  required DateTime at,
}) {
  Map<String, Object?> windowOf(UsageWindow window) => {
    'used_percentage': window.usedPercent,
    'resets_at': ?switch (window.resetsAt) {
      final resetsAt? => secondsOf(resetsAt),
      null => null,
    },
  };
  return {
    'at': secondsOf(at),
    for (final window in windows)
      if (window.kind == UsageWindowKind.fiveHours)
        'five_hour': windowOf(window)
      else if (window.kind == UsageWindowKind.week)
        'seven_day': windowOf(window),
    'model_scoped': [
      for (final window in windows)
        if (window.kind == UsageWindowKind.model)
          {
            'display_name': window.name,
            'utilization': window.usedPercent,
            'resets_at': window.resetsAt?.toIso8601String(),
          },
    ],
  };
}

/// How long a loop may take to end once its stdin ended (S547): a few
/// seconds, as it ends at once, with room for a loaded machine. One that
/// ends later fails its test.
const loopEndsWithin = Duration(seconds: 15);

/// Whether Windows' PowerShell is here, to run the loop's pieces in.
bool get windowsPowerShell => File(MachineService.powershell).existsSync();

/// Whether WSL's `wslpath` is here, to name a file as Windows does.
bool get wslPaths {
  try {
    return Process.runSync('wslpath', ['-w', '/']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

/// [path] as Windows names it, `wslpath -w`'s, such as
/// `\\wsl.localhost\<distro>\tmp\ext4.vhdx` for one in `/tmp`.
Future<String> windowsNameOf(String path) async {
  final named = await Process.run('wslpath', ['-w', path]);
  if (named.exitCode != 0) throw StateError('${named.stderr}');
  return '${named.stdout}'.trim();
}

/// A block of the disk the tests' files are on, as a file's are held.
const block = 4 * 1024;

/// Makes [path] a sparse file [length] bytes long holding [blocks]
/// [block]s, written at its start, as a trimmed disk image is: what it
/// held before is let go.
Future<void> sparseFile(
  String path, {
  required int length,
  required int blocks,
}) async {
  final file = await File(path).open(mode: FileMode.write);
  try {
    await file.writeFrom(List.filled(blocks * block, 1));
    await file.truncate(length);
  } finally {
    await file.close();
  }
}

/// Puts a stand-in for Windows' PowerShell where WSL puts Windows' drive C:
/// at [drive] ([WslDistro.powershellOn]): a shell script running [script]
/// whatever it is given, as the loop's command runs it.
Future<void> powershellStandIn(String drive, String script) async {
  writeExecutable(WslDistro.powershellOn(drive), '#!/bin/sh\n$script\n');
}

/// What Windows' PowerShell writes to `$out`, a string of its own, running
/// [source] from Windows' own folder: one of the loop's pieces with
/// stand-ins for what it reads, never the loop itself.
Future<String> powershellWrites(String source) async {
  final script =
      '\$out = [System.IO.StringWriter]::new()\n'
      '$source\n'
      '[Console]::Out.Write(\$out.ToString())\n';
  final result = await Process.run(
    MachineService.powershell,
    [
      '-NoProfile',
      '-NonInteractive',
      '-EncodedCommand',
      base64.encode([
        for (final unit in script.codeUnits) ...[unit & 0xff, unit >> 8],
      ]),
    ],
    workingDirectory: '/mnt/c',
    // Its errors in Windows' own language and code page.
    stderrEncoding: const Utf8Codec(allowMalformed: true),
  );
  if (result.exitCode != 0) {
    throw StateError(
      'PowerShell ended with ${result.exitCode}: '
      '${result.stderr}',
    );
  }
  return '${result.stdout}'.trim();
}

/// PowerShell's stand-ins for what the loop reads before its line: its
/// counters reading [cpu] and [available], RAM's [total], the VM's [held],
/// C:'s [diskTotal] with [diskFree], what the drive WSL's image is on has
/// free, [imageDriveFree], and its size, [imageDriveTotal], Windows' [cpus]
/// and its caption [captionJson], as JSON, and the processes read at [ms] as [procsJson], under the loop's own
/// settings of errors and progress.
String readingsOf({
  required int cpu,
  required int total,
  required int available,
  required int held,
  required int diskTotal,
  required int diskFree,
  int? imageDriveFree,
  int? imageDriveTotal,
  int cpus = 8,
  String captionJson = '"Microsoft Windows 11 Pro"',
  int ms = 1000,
  String procsJson = 'null',
}) =>
    '\$ErrorActionPreference = \'Stop\'\n'
    '\$ProgressPreference = \'SilentlyContinue\'\n'
    '\$cpu = [pscustomobject]@{}\n'
    '\$cpu | Add-Member -MemberType ScriptMethod -Name NextValue -Value { $cpu }\n'
    '\$available = [pscustomobject]@{}\n'
    '\$available | Add-Member -MemberType ScriptMethod -Name NextValue -Value { $available }\n'
    '\$total = $total\n'
    '\$held = $held\n'
    '\$c = [pscustomobject]@{ TotalSize = $diskTotal; AvailableFreeSpace = $diskFree }\n'
    '\$imageDrive = \'${imageDriveFree ?? 'null'}\'\n'
    '\$imageDriveTotal = \'${imageDriveTotal ?? 'null'}\'\n'
    '\$cpus = $cpus\n'
    '\$caption = ${_quoted(captionJson)}\n'
    '\$ms = $ms\n'
    '\$procs = ${_quoted(procsJson)}\n';

/// PowerShell's stand-ins for what the loop reads of Windows' processes
/// (S143): `Process V2`'s counters, each instance (`name:pid`) holding its
/// `memory` MiB of private working set, busy its `seconds`, and
/// `Win32_Process`'s web views, each pid with its parent and its command
/// line.
String processesReading({
  required Map<String, ({int memory, num seconds})> counters,
  required Map<int, ({int parent, String line})> commandLines,
}) {
  String counter(String Function(({int memory, num seconds}) figures) raw) =>
      '@{ ${[for (final MapEntry(:key, value: figures) in counters.entries) '${_quoted(key)} = [pscustomobject]@{ RawValue = ${raw(figures)} }'].join('; ')} }';
  final memory = counter((figures) => '${figures.memory * mib}');
  final busy = counter((figures) => '${(figures.seconds * 10000000).round()}');
  final processes = [
    for (final MapEntry(key: pid, value: (:parent, :line))
        in commandLines.entries)
      '[pscustomobject]@{ ProcessId = $pid; ParentProcessId = $parent; '
          'CommandLine = ${_quoted(line)} }',
  ].join(', ');
  return '\$v2 = [pscustomobject]@{}\n'
      '\$v2 | Add-Member -MemberType ScriptMethod -Name ReadCategory -Value '
      '{ @{ \'Working Set - Private\' = $memory; \'% Processor Time\' = $busy } }\n'
      'function Get-CimInstance { @($processes) }\n';
}

/// PowerShell's stand-in for the registry: Lxss holding one entry, the
/// distro [name] at [basePath].
String registryHolding({required String name, required String basePath}) =>
    'function Get-ChildItem { [pscustomobject]@{ PSPath = \'entry\' } }\n'
    'function Get-ItemProperty { param(\$LiteralPath) '
    '[pscustomobject]@{ DistributionName = ${_quoted(name)}; '
    'BasePath = ${_quoted(basePath)} } }\n';

/// PowerShell's stand-in for a registry that can't be read.
const failingRegistry = 'function Get-ChildItem { throw \'no registry\' }\n';

/// PowerShell's `$image`, WSL's disk image at [path], as the loop's lookup
/// sets it.
String imageAt(String path) => '\$image = ${_quoted(path)}\n';

/// PowerShell's `$image` on the first letter Windows has no drive for.
const imageOnNoDrive =
    '\$letter = [char[]](68..90) | Where-Object { '
    '[System.IO.DriveInfo]::GetDrives().Name -notcontains "\${_}:\\" '
    '} | Select-Object -First 1\n'
    '\$image = "\${letter}:\\WSL\\ext4.vhdx"\n';

/// PowerShell's `$distro`, as the loop's first line sets it.
String distroIs(String name) => '\$distro = ${_quoted(name)}\n';

String _quoted(String text) => "'${text.replaceAll("'", "''")}'";

/// The machine's room of Claude's subscriptions, the tokens'
/// ([tokenAgent]), as each agent's room is the machine's per agent
/// since S319 (mechanics only).
extension SubscribedRoom on MachineService {
  SubscriptionRoom get room => of(tokenAgent)!;
}
