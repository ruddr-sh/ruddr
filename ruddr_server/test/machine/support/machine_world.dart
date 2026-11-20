import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';

const gib = 1024 * 1024 * 1024;

/// The machine as the server watches it, on a fake hc core, in a scratch
/// folder of its own: Windows' loop is a script printing the lines it is
/// given, WSL's figures a meminfo file, Codex's sessions a folder. Stopped
/// after the test or group that started it.
final class MachineWorld {
  MachineWorld._(this.folder, this.core, this.terminals, this.gateway);

  /// Starts the machine. Windows' loop prints [windows], one JSON line
  /// each, then runs on; with [firstRunEnds], its first run ends at once,
  /// printing nothing, to start again [restartAfter] later. With no
  /// [windows] there is no loop. [meminfo]
  /// is WSL's /proc/meminfo, and [df] what df prints of WSL's disk's use
  /// ([dfOf]); with no [df], there is none to run. Before it starts, an
  /// agent of each kind in [labelled] runs, in order, its terminal labelled
  /// `ruddr.limits` with its limits. The server's clock reads [now]. What
  /// the server's start couldn't find on the machine is [missing].
  static Future<MachineWorld> start({
    List<Map<String, Object?>>? windows,
    List<(AgentKind, Map<String, Object?>)> labelled = const [],
    bool firstRunEnds = false,
    Duration restartAfter = const Duration(seconds: 30),
    String? meminfo,
    String? df,
    DateTime Function()? now,
    List<MachineGap> missing = const [],
  }) async {
    final folder = await Directory.systemTemp.createTemp('machine.');
    addTearDown(() => folder.delete(recursive: true));
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final terminals = FakeTerminals(core);
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    gateway.start();
    addTearDown(gateway.stop);
    await until(() => gateway.connected);
    final world = MachineWorld._(folder.path, core, terminals, gateway);
    for (final (index, (kind, limits)) in labelled.indexed) {
      final agent = await world.agent(kind, chatId: index + 1);
      world.limits(agent, limits);
      await until(
        () => gateway.terminals[agent]?.labels['ruddr.limits'] != null,
      );
    }
    if (meminfo != null) await File(world.meminfo).writeAsString(meminfo);
    if (df != null) await world.dfPrints(df);
    final lines = '${folder.path}/windows.jsonl';
    await File(lines).writeAsString(
      [for (final line in windows ?? const []) '${jsonEncode(line)}\n'].join(),
    );
    world.machine = MachineService(
      gateway: gateway,
      loop: windows == null
          ? null
          : [
              '/bin/sh',
              '-c',
              firstRunEnds
                  ? '[ -e "\$0.ran" ] || { : > "\$0.ran"; exit 0; }; '
                        'cat "\$0"; exec sleep 3600'
                  : 'cat "\$0"; exec sleep 3600',
              lines,
            ],
      meminfo: world.meminfo,
      df: df == null
          ? ['${folder.path}/no-df']
          : ['/bin/sh', '-c', 'cat "\$0"', world._dfOutput],
      codexSessions: world.codexSessions,
      missing: missing,
      restartAfter: restartAfter,
      every: const Duration(milliseconds: 50),
      now: now,
    );
    await world.machine.start();
    addTearDown(world.machine.close);
    return world;
  }

  final String folder;
  final FakeHcCore core;
  final FakeTerminals terminals;
  final HcGateway gateway;
  late final MachineService machine;

  /// WSL's /proc/meminfo, as the world reads it.
  String get meminfo => '$folder/meminfo';

  /// What the world's df prints.
  String get _dfOutput => '$folder/df';

  /// Makes the world's df print [output] from its next run ([dfOf]).
  Future<void> dfPrints(String output) => File(_dfOutput).writeAsString(output);

  /// Codex's sessions, `$CODEX_HOME/sessions`.
  String get codexSessions => '$folder/codex/sessions';

  /// What the app watching the machine gets, as it comes: the machine now
  /// first, then each change. Followed until the test or group ends.
  List<MachineEvent> watching() {
    final events = <MachineEvent>[];
    final subscription = machine.watch().listen(events.add);
    addTearDown(subscription.cancel);
    return events;
  }

  /// Launches a terminal for an agent of [kind] in chat [chatId], as the
  /// server labels it, and returns its address.
  Future<String> agent(AgentKind kind, {required int chatId}) async {
    final terminal = await gateway.run(
      argv: [kind.name],
      labels: {
        'app': 'ruddr',
        'ruddr.agent': kind.name,
        'ruddr.chat': '$chatId',
      },
    );
    await until(() => gateway.terminals.containsKey(terminal.address));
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
/// WSL's disk image holding [wslDisk] GiB of it, null for none found.
Map<String, Object?> windowsLine({
  required double cpu,
  required double ramTotal,
  required double available,
  required double vm,
  required double diskTotal,
  required double diskFree,
  double? wslDisk,
}) => {
  'cpu': cpu,
  'memTotal': (ramTotal * gib).round(),
  'memAvailable': (available * gib).round(),
  'vm': (vm * gib).round(),
  'diskTotal': (diskTotal * gib).round(),
  'diskFree': (diskFree * gib).round(),
  'wslDisk': wslDisk == null ? null : (wslDisk * gib).round(),
};

/// A Codex rollout's `token_count` line at [at], its primary window
/// [used]% of [minutes] minutes, resetting at [resetsAt].
Map<String, Object?> tokenCount(
  DateTime at, {
  required double used,
  int minutes = 10080,
  required DateTime resetsAt,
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

/// Whether Windows' PowerShell is here, to run the loop's pieces in.
bool get windowsPowerShell => File(MachineService.powershell).existsSync();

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
/// and C:'s [diskTotal] with [diskFree], under the loop's own settings of
/// errors and progress.
String readingsOf({
  required int cpu,
  required int total,
  required int available,
  required int held,
  required int diskTotal,
  required int diskFree,
}) =>
    '\$ErrorActionPreference = \'Stop\'\n'
    '\$ProgressPreference = \'SilentlyContinue\'\n'
    '\$cpu = [pscustomobject]@{}\n'
    '\$cpu | Add-Member -MemberType ScriptMethod -Name NextValue -Value { $cpu }\n'
    '\$available = [pscustomobject]@{}\n'
    '\$available | Add-Member -MemberType ScriptMethod -Name NextValue -Value { $available }\n'
    '\$total = $total\n'
    '\$held = $held\n'
    '\$c = [pscustomobject]@{ TotalSize = $diskTotal; AvailableFreeSpace = $diskFree }\n';

/// PowerShell's stand-in for the registry: Lxss holding one entry, the
/// distro [name] at [basePath].
String registryHolding({required String name, required String basePath}) =>
    'function Get-ChildItem { [pscustomobject]@{ PSPath = \'entry\' } }\n'
    'function Get-ItemProperty { param(\$LiteralPath) '
    '[pscustomobject]@{ DistributionName = ${_quoted(name)}; '
    'BasePath = ${_quoted(basePath)} } }\n';

/// PowerShell's stand-in for a registry that can't be read.
const failingRegistry = 'function Get-ChildItem { throw \'no registry\' }\n';

/// PowerShell's `$distro`, as the loop's first line sets it.
String distroIs(String name) => '\$distro = ${_quoted(name)}\n';

String _quoted(String text) => "'${text.replaceAll("'", "''")}'";
