import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../generated/protocol.dart';
import '../hc/gateway.dart';
import '../hc/mirror.dart';
import '../hc/terminal.dart';
import '../transcripts/adapter.dart' show jsonObject;
import '../transcripts/pager.dart' show ReadBudget, lastLineEnd, linesBefore;

/// The machine and each vendor's remaining (SPEC §23; shell.md, The status
/// bar, RAM as really used, Only the main disk; machine.md, S47's answers).
///
/// - Windows' CPU, RAM, the VM's working set and C:'s fill come from one
///   long-lived `powershell.exe` loop, a JSON line every 5 s. It is
///   started again [restartAfter] after it ends, its figures null
///   meanwhile; a machine without it has none.
/// - WSL's own use comes from [meminfo], read with each of Windows' lines.
///   RAM really used is Windows' in use less what the VM holds beyond
///   WSL's own use.
/// - WSL's disk (S65): what its image holds of C: comes with the loop's
///   lines, and what it uses inside from [df], read at most once each
///   [diskEvery], the last reading sent with each line.
/// - Claude's windows come from the `ruddr.limits` label its status line
///   sets (`hooks/statusline.sh`), the newest among the app's Claude
///   terminals; Codex's from the newest `token_count` of the newest rollout,
///   any session's under [codexSessions], as the window is the account's,
///   or one of the app's Codex agents' transcripts.
///   A window past its reset reads 0% used, with no reset, until a newer
///   reading.
///
/// [watch] gives the whole [Machine] now, then at each change.
final class MachineService {
  MachineService({
    required this.gateway,
    required this.loop,
    this.meminfo = '/proc/meminfo',
    this.df = defaultDf,
    this.codexSessions,
    Duration? restartAfter,
    Duration? every,
    Duration? diskEvery,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : restartAfter = restartAfter ?? const Duration(seconds: 30),
       every = every ?? const Duration(seconds: 5),
       diskEvery = diskEvery ?? const Duration(minutes: 1),
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  final HcGateway gateway;

  /// The loop's command line, as [defaultLoop] gives it; null where there
  /// is none.
  final List<String>? loop;

  /// WSL's memory figures, as `/proc/meminfo` gives them.
  final String meminfo;

  /// The command line that prints what WSL's disk uses inside, as
  /// [defaultDf]: its last line, in bytes.
  final List<String> df;

  /// df's Used for WSL's `/`, in bytes, on its last line.
  static const defaultDf = ['df', '-B1', '--output=used', '/'];

  /// How long a reading of [df] stands: the use inside changes slowly.
  final Duration diskEvery;

  /// Codex's sessions, `$CODEX_HOME/sessions`; null reads no Codex window.
  final String? codexSessions;

  /// How long after the loop ends it starts again.
  final Duration restartAfter;

  /// How often the server reads WSL and Codex while no loop gives lines.
  final Duration every;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Windows' own PowerShell, by its path: the service's PATH holds none of
  /// Windows' folders.
  static const powershell =
      '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe';

  /// The label Claude's status line records its windows to.
  static const limitsLabel = 'ruddr.limits';

  /// The loop, after the line [scriptFor] puts before it: Windows' CPU as
  /// busy time, as Process Explorer shows it (% Processor Time, at most
  /// 100, L107; Task Manager's % Processor Utility weights it by the
  /// cores' clock over their base), its RAM and what is available of it,
  /// WSL's VM's working set, C:'s size and free space, and the size of
  /// WSL's disk image, every 5 s, as one JSON line
  /// ([lineWriter]). Its counters are made once, and the image found once
  /// ([imageLookup]), so a line costs little. A write that fails, as once
  /// the server is gone, ends it.
  static const script = '$counters$imageLookup$_loopHead$lineWriter}\n';

  /// The loop's counters and RAM's total, made once.
  static const counters = r'''
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$cpu = New-Object System.Diagnostics.PerformanceCounter('Processor Information', '% Processor Time', '_Total')
$available = New-Object System.Diagnostics.PerformanceCounter('Memory', 'Available Bytes')
$total = [uint64](Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize * 1024
''';

  /// The loop's start, then what each of its turns reads before its line.
  static const _loopHead = r'''
$null = $cpu.NextValue()
$out = [Console]::Out
while ($true) {
Start-Sleep -Seconds 5
$c = [System.IO.DriveInfo]::new('C')
$vm = Get-Process -Name vmmemWSL -ErrorAction SilentlyContinue | Select-Object -First 1
$held = if ($vm) { $vm.WorkingSet64 } else { 0 }
''';

  /// The loop's lookup of WSL's disk image, once, for the distro named
  /// `$distro`: `$image`, `ext4.vhdx` in the `BasePath` of its entry under
  /// Lxss, its `\\?\` dropped; `$null` for no `$distro`, no such entry, or
  /// a registry that fails.
  static const imageLookup = r'''
$image = $null
if ($distro) {
  try {
    $entry = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' |
      ForEach-Object { Get-ItemProperty -LiteralPath $_.PSPath } |
      Where-Object { $_.DistributionName -eq $distro } | Select-Object -First 1
    if ($entry -and $entry.BasePath) {
      $image = Join-Path ($entry.BasePath -replace '^\\\\\?\\', '') 'ext4.vhdx'
    }
  } catch { $image = $null }
}
''';

  /// The loop's one line, to `$out`, from its counters `$cpu` and
  /// `$available`, `$total`, the VM's `$held`, C:'s `$c` and the image
  /// [imageLookup] found: WSL's disk image's length as `wslDisk`, `null`
  /// for none, or one whose length isn't read, the rest whole. A file that
  /// isn't there reads no length, as PowerShell gives `$null` for a
  /// property that throws.
  static const lineWriter = r'''
$disk = 'null'
if ($image) {
  try {
    $length = [System.IO.FileInfo]::new($image).Length
    if ($length -is [long]) { $disk = [string]$length }
  } catch { $disk = 'null' }
}
$out.WriteLine('{"cpu":' + [math]::Round([math]::Min(100, $cpu.NextValue()), 1) +
  ',"memTotal":' + $total +
  ',"memAvailable":' + [uint64]$available.NextValue() +
  ',"vm":' + $held +
  ',"diskTotal":' + $c.TotalSize +
  ',"diskFree":' + $c.AvailableFreeSpace +
  ',"wslDisk":' + $disk + '}')
$out.Flush()
''';

  /// [script] for WSL's distro [distro], null for none known: a line
  /// setting `$distro` before it.
  static String scriptFor(String? distro) {
    final name = distro == null
        ? r'$null'
        : "'${distro.replaceAll("'", "''")}'";
    return '\$distro = $name\n$script';
  }

  /// The PowerShell loop's command line, or null on a machine without
  /// Windows' PowerShell. Its distro's name is read once, here
  /// ([distroName]).
  static List<String>? defaultLoop() {
    if (!File(powershell).existsSync()) return null;
    final distro = distroName(Platform.environment, _windowsRoot);
    return [
      powershell,
      '-NoProfile',
      '-NonInteractive',
      '-EncodedCommand',
      base64.encode([
        for (final unit in scriptFor(distro).codeUnits) ...[
          unit & 0xff,
          unit >> 8,
        ],
      ]),
    ];
  }

  /// WSL's distro's name: `WSL_DISTRO_NAME` in [environment] when set;
  /// else the one [windowsRoot] gives, `wslpath -w /`'s
  /// `\\wsl.localhost\<name>\`, or older WSL's `\\wsl$\<name>\`; null
  /// for neither. A service's environment has no `WSL_DISTRO_NAME`.
  static String? distroName(
    Map<String, String> environment,
    String? Function() windowsRoot,
  ) {
    final named = environment['WSL_DISTRO_NAME'];
    if (named != null && named.isNotEmpty) return named;
    final root = windowsRoot();
    if (root == null) return null;
    return _distroRoot.firstMatch(root.trim())?.group(1);
  }

  /// A distro's root as Windows names it, `\\wsl.localhost\<name>\` or
  /// `\\wsl$\<name>\`.
  static final _distroRoot = RegExp(
    r'^\\\\wsl(?:\.localhost|\$)\\([^\\]+)\\?$',
    caseSensitive: false,
  );

  /// `wslpath -w /`: WSL's root as Windows names it; null without it.
  static String? _windowsRoot() {
    try {
      final result = Process.runSync('wslpath', ['-w', '/']);
      return result.exitCode == 0 ? '${result.stdout}' : null;
    } on ProcessException {
      return null;
    }
  }

  final _changes = StreamController<MachineEvent>.broadcast();
  var _closed = false;
  Process? _process;
  Timer? _restart;
  Timer? _timer;
  StreamSubscription<HcChange>? _labels;

  /// Windows' figures from the loop's last line, with when it came; null
  /// while no loop runs.
  _Windows? _windows;

  /// The newest of Claude's readings, from any of the app's Claude
  /// terminals.
  _Reading? _claude;

  /// The newest of Codex's readings, and the rollout last read for it.
  _Reading? _codex;
  String? _codexRead;

  /// The machine as last sent, encoded, so an unchanged one isn't sent
  /// again.
  String? _sent;
  Machine _machine = Machine(remaining: []);

  /// The machine as it is now.
  Machine get machine => _machine;

  /// Starts the loop, the labels' watch and the reads.
  Future<void> start() async {
    for (final terminal in gateway.terminals.values) {
      _takeLimits(terminal);
    }
    // A terminal that goes leaves its reading: it was the newest then.
    _labels = gateway.changes.listen((change) {
      final terminals = switch (change) {
        HcAdded(:final terminal) || HcChanged(:final terminal) => [terminal],
        HcResync(:final terminals) => terminals.values,
        HcRemoved() => const <HcTerminal>[],
      };
      var newer = false;
      for (final terminal in terminals) {
        newer = _takeLimits(terminal) || newer;
      }
      if (newer) unawaited(_tick());
    });
    _timer = Timer.periodic(every, (_) {
      // The loop's lines read the rest with Windows'; without them, this.
      if (_windows == null) unawaited(_tick());
    });
    await _tick();
    await _startLoop();
  }

  /// Stops the loop, the watch and the reads, and ends the streams.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _restart?.cancel();
    _timer?.cancel();
    _process?.kill();
    await _labels?.cancel();
    await _changes.close();
  }

  /// The whole [Machine] now, then at each change.
  Stream<MachineEvent> watch() {
    StreamSubscription<MachineEvent>? changes;
    late final StreamController<MachineEvent> controller;
    controller = StreamController<MachineEvent>(
      onListen: () {
        controller.add(
          MachineEvent(kind: MachineEventKind.reading, machine: _machine),
        );
        changes = _changes.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  Future<void> _startLoop() async {
    final command = loop;
    if (command == null || _closed) return;
    final Process process;
    try {
      process = await Process.start(
        command.first,
        command.sublist(1),
        // Windows' own folder: a WSL one is a UNC path PowerShell warns of.
        workingDirectory: Directory('/mnt/c').existsSync() ? '/mnt/c' : null,
      );
    } on ProcessException catch (error) {
      _log('the PowerShell loop did not start: ${error.message}');
      _again();
      return;
    }
    if (_closed) {
      process.kill();
      return;
    }
    _process = process;
    unawaited(process.stderr.drain<void>());
    final lines = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((line) {
          final windows = _Windows.read(line, _now().toUtc());
          if (windows == null || _process != process) return;
          _windows = windows;
          unawaited(_tick());
        });
    // Its end once its last line was read, so none comes after it.
    unawaited(
      lines
          .asFuture<void>()
          .catchError((Object _) {})
          .then((_) => process.exitCode)
          .then((code) {
            if (_closed) return;
            _log('the PowerShell loop ended with $code');
            _process = null;
            _windows = null;
            unawaited(_tick());
            _again();
          }),
    );
  }

  void _again() {
    if (_closed) return;
    _restart?.cancel();
    _restart = Timer(restartAfter, () => unawaited(_startLoop()));
  }

  /// Reads WSL and Codex again, and sends the machine if it changed, one
  /// read at a time.
  Future<void> _tick() => _ticking = _ticking.then((_) => _read());

  Future<void> _ticking = Future.value();

  Future<void> _read() async {
    final wsl = await _readMeminfo();
    await _readDisk();
    await _readCodex();
    if (_closed) return;
    final windows = _windows;
    final now = _now().toUtc();
    final wslUses = wsl == null ? null : wsl.total - wsl.available;
    final inUse = windows == null ? null : windows.total - windows.available;
    final machine = Machine(
      at: windows?.at,
      cpu: windows?.cpu,
      ramTotal: windows?.total,
      ramUsed: inUse == null || wslUses == null
          ? null
          : max(0, inUse - max(0, windows!.vm - wslUses)),
      windowsRamUsed: inUse,
      wslHolds: windows?.vm,
      wslUses: wslUses,
      diskTotal: windows?.diskTotal,
      diskFree: windows?.diskFree,
      wslDiskHolds: windows?.wslDisk,
      wslDiskUses: _diskUsed,
      remaining: [
        for (final window in [...?_claude?.windows, ...?_codex?.windows])
          _asOf(window, now),
      ],
    );
    final encoded = jsonEncode(machine.toJson());
    if (encoded == _sent) return;
    _sent = encoded;
    _machine = machine;
    if (!_changes.isClosed) {
      _changes.add(
        MachineEvent(kind: MachineEventKind.reading, machine: machine),
      );
    }
  }

  /// [window], or, past its reset, a new one: 0% used, no reset known.
  static UsageWindow _asOf(UsageWindow window, DateTime now) {
    final resetsAt = window.resetsAt;
    if (resetsAt == null || now.isBefore(resetsAt)) return window;
    return UsageWindow(
      vendor: window.vendor,
      kind: window.kind,
      name: window.name,
      usedPercent: 0,
      readAt: window.readAt,
    );
  }

  Future<({int total, int available})?> _readMeminfo() async {
    try {
      final figures = <String, int>{};
      for (final line in await File(meminfo).readAsLines()) {
        final [name, value, ...] = line.split(':') + [''];
        final kib = int.tryParse(value.trim().split(' ').first);
        if (kib != null) figures[name] = kib * 1024;
      }
      final total = figures['MemTotal'];
      final available = figures['MemAvailable'];
      if (total == null || available == null) return null;
      return (total: total, available: available);
    } on FileSystemException {
      return null;
    }
  }

  /// What WSL's disk uses inside, from [df]'s last reading, and when that
  /// was taken; null before the first, or for a reading that failed.
  int? _diskUsed;
  DateTime? _diskReadAt;

  /// Reads [df] again once [diskEvery] passed since its last reading.
  Future<void> _readDisk() async {
    final now = _now();
    final last = _diskReadAt;
    if (last != null && now.difference(last) < diskEvery) return;
    _diskReadAt = now;
    try {
      final result = await Process.run(df.first, df.sublist(1));
      final lines = '${result.stdout}'.trim().split('\n');
      _diskUsed = result.exitCode == 0 ? int.tryParse(lines.last.trim()) : null;
    } on ProcessException {
      _diskUsed = null;
    }
  }

  /// Takes [terminal]'s Claude windows when they are newer than the ones
  /// kept. Returns whether they were.
  bool _takeLimits(HcTerminal terminal) {
    if (terminal.labels['ruddr.agent'] != AgentKind.claude.name) return false;
    final reading = _Reading.ofClaude(terminal.labels[limitsLabel]);
    if (reading == null) return false;
    final kept = _claude;
    if (kept != null && !reading.at.isAfter(kept.at)) return false;
    _claude = reading;
    return true;
  }

  /// Reads the newest `token_count` of the newest rollout when it changed
  /// since it was last read, and keeps it when it is newer.
  Future<void> _readCodex() async {
    final folder = codexSessions;
    if (folder == null) return;
    try {
      final newest = await _newestRollout(Directory(folder), [
        // A resumed session writes to its first day's folder, however old.
        for (final terminal in gateway.terminals.values)
          if (terminal.labels['ruddr.agent'] == AgentKind.codex.name)
            ?terminal.labels['ruddr.transcript'],
      ]);
      if (newest == null) return;
      final (file, stat) = newest;
      final mark = '${file.path} ${stat.size} ${stat.modified}';
      if (mark == _codexRead) return;
      _codexRead = mark;
      final reading = await _lastCodexReading(file);
      final kept = _codex;
      if (reading != null && (kept == null || reading.at.isAfter(kept.at))) {
        _codex = reading;
      }
    } on FileSystemException catch (error) {
      _log('could not read Codex\'s rollouts: ${error.message}');
    }
  }

  /// The most recently written rollout, with its stat, of the newest week
  /// of day folders (`sessions/YYYY/MM/DD/`) and the app's Codex agents'
  /// [transcripts]: a session keeps writing to the folder of the day it
  /// started.
  static Future<(File, FileStat)?> _newestRollout(
    Directory root,
    List<String> transcripts,
  ) async {
    (File, FileStat)? newest;
    void take(File file, FileStat stat) {
      if (stat.type != FileSystemEntityType.file) return;
      if (newest == null || stat.modified.isAfter(newest!.$2.modified)) {
        newest = (file, stat);
      }
    }

    for (final path in transcripts) {
      take(File(path), await File(path).stat());
    }
    if (!await root.exists()) return newest;
    Future<List<Directory>> folders(Directory parent) async =>
        (await parent.list().where((entry) => entry is Directory).toList())
            .cast<Directory>()
          ..sort((a, b) => b.path.compareTo(a.path));
    final days = <Directory>[];
    years:
    for (final year in await folders(root)) {
      for (final month in await folders(year)) {
        for (final day in await folders(month)) {
          days.add(day);
          if (days.length == 7) break years;
        }
      }
    }
    for (final day in days) {
      await for (final entry in day.list()) {
        if (entry is! File || !entry.path.endsWith('.jsonl')) continue;
        take(entry, await entry.stat());
      }
    }
    return newest;
  }

  /// The windows of [file]'s last `token_count` that carries them, read
  /// from its end, at most 4 MB of it.
  static Future<_Reading?> _lastCodexReading(File file) async {
    final raf = await file.open();
    try {
      final budget = ReadBudget(4 * 1024 * 1024);
      final end = await lastLineEnd(raf, await raf.length(), budget: budget);
      await for (final (offset: _, :text) in linesBefore(
        raf,
        end,
        budget: budget,
      )) {
        if (text == null || !text.contains('"rate_limits"')) continue;
        final reading = _Reading.ofCodex(jsonObject(text));
        if (reading != null) return reading;
      }
      return null;
    } finally {
      await raf.close();
    }
  }
}

/// Windows' figures, from one of the loop's lines.
final class _Windows {
  const _Windows({
    required this.at,
    required this.cpu,
    required this.total,
    required this.available,
    required this.vm,
    required this.diskTotal,
    required this.diskFree,
    required this.wslDisk,
  });

  final DateTime at;
  final double cpu;
  final int total;
  final int available;
  final int vm;
  final int diskTotal;
  final int diskFree;

  /// WSL's disk image's size; null for an image not found or not read.
  final int? wslDisk;

  /// [line]'s figures, read at [at]; null for a line that isn't one.
  static _Windows? read(String line, DateTime at) {
    final json = jsonObject(line);
    if (json == null) return null;
    final cpu = json['cpu'];
    int? whole(String key) => switch (json[key]) {
      final int value => value,
      final double value => value.round(),
      _ => null,
    };
    final total = whole('memTotal');
    final available = whole('memAvailable');
    final diskTotal = whole('diskTotal');
    final diskFree = whole('diskFree');
    if (cpu is! num ||
        total == null ||
        available == null ||
        diskTotal == null ||
        diskFree == null) {
      return null;
    }
    return _Windows(
      at: at,
      cpu: cpu.toDouble(),
      total: total,
      available: available,
      vm: whole('vm') ?? 0,
      diskTotal: diskTotal,
      diskFree: diskFree,
      wslDisk: whole('wslDisk'),
    );
  }
}

/// A vendor's windows, as read at [at].
final class _Reading {
  const _Reading(this.at, this.windows);

  final DateTime at;
  final List<UsageWindow> windows;

  /// Claude's windows from its status line's label: `{at, five_hour,
  /// seven_day, model_scoped}`, `at` and the resets in epoch seconds, a
  /// model's reset as a date. Null for none.
  static _Reading? ofClaude(String? label) {
    if (label == null) return null;
    final json = jsonObject(label);
    final at = _epoch(json?['at']);
    if (json == null || at == null) return null;
    UsageWindow? window(Object? value, UsageWindowKind kind) {
      if (value is! Map) return null;
      final used = value['used_percentage'];
      if (used is! num) return null;
      return UsageWindow(
        vendor: AgentKind.claude,
        kind: kind,
        usedPercent: used.toDouble(),
        resetsAt: _epoch(value['resets_at']),
        readAt: at,
      );
    }

    final windows = [
      ?window(json['five_hour'], UsageWindowKind.fiveHours),
      ?window(json['seven_day'], UsageWindowKind.week),
      for (final model in switch (json['model_scoped']) {
        final List<Object?> models => models,
        _ => const <Object?>[],
      })
        if (model case {
          'display_name': final String name,
          'utilization': final num used,
        })
          UsageWindow(
            vendor: AgentKind.claude,
            kind: UsageWindowKind.model,
            name: name,
            usedPercent: used.toDouble(),
            resetsAt: _date(model['resets_at']),
            readAt: at,
          ),
    ];
    return windows.isEmpty ? null : _Reading(at, windows);
  }

  /// Codex's windows from a rollout's `event_msg/token_count` line:
  /// `rate_limits.primary`, and `secondary` when there is one, each with
  /// `used_percent`, `window_minutes` and `resets_at` in epoch seconds.
  /// Null for any other line, or one without them.
  static _Reading? ofCodex(Map<String, Object?>? line) {
    final payload = line?['payload'];
    if (line?['type'] != 'event_msg' ||
        payload is! Map ||
        payload['type'] != 'token_count') {
      return null;
    }
    final limits = payload['rate_limits'];
    final at = _date(line?['timestamp']);
    if (limits is! Map || at == null) return null;
    UsageWindow? window(Object? value) {
      if (value is! Map) return null;
      final used = value['used_percent'];
      if (used is! num) return null;
      return UsageWindow(
        vendor: AgentKind.codex,
        kind: switch (value['window_minutes']) {
          300 => UsageWindowKind.fiveHours,
          10080 => UsageWindowKind.week,
          _ => UsageWindowKind.unknown,
        },
        usedPercent: used.toDouble(),
        resetsAt: _epoch(value['resets_at']),
        readAt: at,
      );
    }

    final windows = [
      ?window(limits['primary']),
      ?window(limits['secondary']),
    ];
    return windows.isEmpty ? null : _Reading(at, windows);
  }

  static DateTime? _epoch(Object? seconds) => seconds is num
      ? DateTime.fromMillisecondsSinceEpoch(
          (seconds * 1000).round(),
          isUtc: true,
        )
      : null;

  static DateTime? _date(Object? value) => switch (value) {
    final String text => DateTime.tryParse(text)?.toUtc(),
    final num seconds => _epoch(seconds),
    _ => null,
  };
}
