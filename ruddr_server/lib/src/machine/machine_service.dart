import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hc_client/hc_client.dart';

import '../agents/launch_recipe.dart';
import '../generated/protocol.dart';
import '../transcripts/adapter.dart' show jsonObject;
import '../transcripts/file_tail.dart';
import '../transcripts/pager.dart' show ReadBudget, linesBefore, linesIn;
import 'machine_holders.dart';
import 'provider_accounts.dart';
import 'subscription_room.dart';
import 'subscriptions.dart';
import 'system_reader.dart';
import 'usage_reading.dart';
import 'wsl_distro.dart';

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
/// - Who holds the memory and the CPU (S143, [MachineHolders]) comes from
///   [system]'s reading with each line, each agent's processes found from
///   its terminal's down, and, inside Windows, from the loop's reading of
///   the app's processes and its pages' web views. hc's core and holders
///   are asked of hc once each [hcEvery].
/// - On a machine of its own, with no VM ([vm] null), the CPU and RAM are
///   [system]'s own, and there are no WSL figures; a Mac's reader comes
///   with the Mac step, its holders null until then.
/// - Its head names it: [host], its system ([os], Windows' from the loop
///   where WSL runs inside it) and its [vm].
/// - WSL's disk (S65): what its image holds of C: comes with the loop's
///   lines, and what it uses inside from [df], read at most once each
///   [diskEvery], the last reading sent with each line.
/// - Claude's windows come from the `ruddr.limits` label its status line
///   sets (`hooks/statusline.sh`), the newest among the app's Claude
///   terminals of each of its subscriptions (S203; [subscriptions]), each
///   terminal's by its `ruddr.subscription` label, Main's with none, as
///   every one from before it; Codex's from the newest `token_count` of the newest rollout,
///   any session's under [codexSessions], as the window is the account's,
///   or one of the app's Codex agents' transcripts.
/// - Each vendor's account (S145; machine.md, Providers), through
///   [accounts]: read each [accountsEvery] while one of the app's agents of
///   that vendor runs, and on [readProviders], when Providers opens.
///   Claude's gives each model's own week, such as Fable's, which its
///   status line doesn't; Codex's how many resets it holds, one of which
///   [resetCodex] uses. A vendor's windows are its newest reading's, from
///   any of its sources, each model's own from the newest that has them; a
///   read that fails leaves the others' as they were.
/// - A window past its reset reads 0% used, with no reset, until a newer
///   reading. Each has its length, and each vendor when it was last read
///   ([ProviderReading]).
/// - Claude's subscriptions (S203; subscriptions.md, Providers): Main's
///   windows are its account's with its chats' status lines', another's
///   its chats' status lines' alone, as its account's read answers none
///   under a token. Each says how many chats run on it, when its token
///   ends, and until when it's out. New chats start on Main while it has
///   room, then on the next one with room ([startsOn]), and the status
///   bar's Claude windows ([Machine.remaining]) are that one's.
/// - Room (S204): none of a subscription's week and five hours all used
///   before its reset, and no usage limit a chat of its met holding it out
///   ([ranOut]). A chat a limit stops goes on with the first other one that
///   has room ([roomBesides], SubscriptionRoom).
///
/// [watch] gives the whole [Machine] now, then at each change.
final class MachineService implements SubscriptionRoom {
  MachineService({
    required this.gateway,
    required this.loop,
    this.meminfo = '/proc/meminfo',
    this.df = defaultDf,
    this.codexSessions,
    this.accounts,
    this.subscriptions,
    this.missing = const [],
    this.host,
    this.os,
    this.vm,
    SystemReader? system,
    int? serverPid,
    Duration? restartAfter,
    Duration? every,
    Duration? diskEvery,
    Duration? hcEvery,
    Duration? accountsEvery,
    MachineKnown Function()? known,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : system = system ?? SystemReader.here(meminfo: meminfo),
       known = known ?? (() => const MachineKnown()),
       serverPid = serverPid ?? pid,
       restartAfter = restartAfter ?? const Duration(seconds: 30),
       every = every ?? const Duration(seconds: 5),
       diskEvery = diskEvery ?? const Duration(minutes: 1),
       hcEvery = hcEvery ?? const Duration(minutes: 1),
       accountsEvery = accountsEvery ?? const Duration(minutes: 5),
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {}),
       _machine = Machine(remaining: [], missing: missing);

  final HcGateway gateway;

  /// The loop's command line, as [defaultLoop] gives it; null where there
  /// is none.
  final List<String>? loop;

  /// WSL's memory figures, or a Linux machine's, as `/proc/meminfo` gives
  /// them, to the default [system].
  final String meminfo;

  /// The reader of what runs on the system the server runs on (S143).
  final SystemReader system;

  /// The server's own process, whose tree is Ruddr's with hc's.
  final int serverPid;

  /// What the server's processes and its agents run for now (S163), as
  /// each reading takes it: set once the units, the reviews and Files are
  /// made.
  MachineKnown Function() known;

  /// The machine's name, as the network knows it.
  final String? host;

  /// Its system, such as "Ubuntu 24.04", as this machine's start found it;
  /// inside Windows, the loop names Windows' instead.
  final String? os;

  /// The VM the server runs in, "WSL" inside Windows; null on a machine of
  /// its own.
  final String? vm;

  /// How often hc is asked for its core's and holders' processes.
  final Duration hcEvery;

  /// The command line that prints what WSL's disk uses inside, as
  /// [defaultDf]: its last line, in bytes.
  final List<String> df;

  /// df's Used for WSL's `/`, in bytes, on its last line.
  static const defaultDf = ['df', '-B1', '--output=used', '/'];

  /// How long a reading of [df] stands: the use inside changes slowly.
  final Duration diskEvery;

  /// Codex's sessions, `$CODEX_HOME/sessions`; null reads no Codex window.
  final String? codexSessions;

  /// Each vendor's account, read through its own program; null reads none.
  final AccountReads? accounts;

  /// Claude's subscriptions besides Main (S203); null for none kept, as on
  /// a machine whose Providers lists none.
  final Subscriptions? subscriptions;

  /// How often a vendor's account is read while one of the app's agents of
  /// that vendor runs.
  final Duration accountsEvery;

  /// What the server couldn't find on this machine at its start, as
  /// ThisMachine named it (S137): in every [Machine] sent.
  final List<MachineGap> missing;

  /// How long after the loop ends it starts again.
  final Duration restartAfter;

  /// How often the server reads WSL and Codex while no loop gives lines.
  final Duration every;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Windows' own PowerShell, by its path ([WslDistro.powershell]).
  static const powershell = WslDistro.powershell;

  /// The label Claude's status line records its windows to.
  static const limitsLabel = 'ruddr.limits';

  /// The loop, after the line [scriptFor] puts before it: Windows' CPU as
  /// busy time, as Process Explorer shows it (% Processor Time, at most
  /// 100, L107; Task Manager's % Processor Utility weights it by the
  /// cores' clock over their base), its RAM and what is available of it,
  /// WSL's VM's working set, C:'s size and free space, and the size of
  /// WSL's disk image, every 5 s, as one JSON line
  /// ([lineWriter]), with Windows' CPUs and name, and the app's processes
  /// and its pages' web views ([processReader]). Its counters are made
  /// once, and the image found once ([imageLookup]), so a line costs
  /// little. A write that fails, as once the server is gone, ends it.
  static const script =
      '$counters$processState$imageLookup$_loopHead$processReader$lineWriter}\n';

  /// The loop's counters, RAM's total, Windows' name and CPUs, and its
  /// processes' counters (`Process V2`, null on a Windows without them),
  /// made once.
  static const counters = r'''
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$cpu = New-Object System.Diagnostics.PerformanceCounter('Processor Information', '% Processor Time', '_Total')
$available = New-Object System.Diagnostics.PerformanceCounter('Memory', 'Available Bytes')
$os = Get-CimInstance Win32_OperatingSystem
$total = [uint64]$os.TotalVisibleMemorySize * 1024
$caption = ConvertTo-Json -Compress -InputObject ([string]$os.Caption)
$cpus = [Environment]::ProcessorCount
$v2 = $null
if ([System.Diagnostics.PerformanceCounterCategory]::Exists('Process V2')) {
  $v2 = [System.Diagnostics.PerformanceCounterCategory]::new('Process V2')
}
''';

  /// What [processReader] keeps between its turns: the web views that are
  /// the app's, by pid, every web view known when they were found, and
  /// when.
  static const processState = r'''
$owned = @{}
$known = @{}
$ownedAt = [DateTime]::MinValue
''';

  /// The app's processes and its pages' web views, read each turn from
  /// `$v2` as `$procs`, `[[pid, private working set, busy time in 100 ns,
  /// "app" or "pages"], …]`, with `$ms`, Windows' steady clock, in ms;
  /// `$procs` is `null` without `$v2` or for a reading that fails (S143).
  ///
  /// A web view is the app's when its command line names `ruddr.exe` as
  /// its `--webview-exe-name`, or its parent's does, as the crash handler's
  /// parent does: after a Reopen the browser process outlives the app
  /// that started it, and serves the new one, so no chain of parents
  /// reaches it. The command lines are read once a new web view shows, and
  /// at most once a minute (`Win32_Process`, some 400 ms); the counters
  /// each turn (some 20 ms).
  static const processReader = r'''
$procs = 'null'
$ms = [long][math]::Floor([System.Diagnostics.Stopwatch]::GetTimestamp() * 1000.0 / [System.Diagnostics.Stopwatch]::Frequency)
if ($v2) {
  try {
    $read = $v2.ReadCategory()
    $private = $read['Working Set - Private']
    $times = $read['% Processor Time']
    $apps = @()
    $views = @()
    foreach ($name in @($private.Keys)) {
      $at = $name.LastIndexOf(':')
      if ($at -lt 1) { continue }
      $exe = $name.Substring(0, $at)
      if ($exe -eq 'ruddr') { $apps += $name } elseif ($exe -eq 'msedgewebview2') { $views += $name }
    }
    $new = @($views | Where-Object { -not $known.ContainsKey($_.Substring($_.LastIndexOf(':') + 1)) })
    if ($new.Count -gt 0 -and ([DateTime]::UtcNow - $ownedAt).TotalSeconds -ge 60) {
      $ownedAt = [DateTime]::UtcNow
      try {
        $web = @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" -Property ProcessId, ParentProcessId, CommandLine)
        $found = @{}
        $seen = @{}
        foreach ($w in $web) {
          $seen[[string]$w.ProcessId] = $true
          if ([string]$w.CommandLine -match '--webview-exe-name=ruddr\.exe(?=[\s"]|$)') { $found[[string]$w.ProcessId] = $true }
        }
        foreach ($w in $web) {
          if ($found.ContainsKey([string]$w.ParentProcessId)) { $found[[string]$w.ProcessId] = $true }
        }
        $owned = $found
        $known = $seen
      } catch { }
    }
    $rows = @(
      foreach ($name in $apps) {
        '[' + $name.Substring($name.LastIndexOf(':') + 1) + ',' + $private[$name].RawValue + ',' + $times[$name].RawValue + ',"app"]'
      }
      foreach ($name in $views) {
        $id = $name.Substring($name.LastIndexOf(':') + 1)
        if ($owned.ContainsKey($id)) { '[' + $id + ',' + $private[$name].RawValue + ',' + $times[$name].RawValue + ',"pages"]' }
      }
    )
    $procs = '[' + ($rows -join ',') + ']'
  } catch { $procs = 'null' }
}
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
  /// property that throws. Then Windows' `$cpus` and `$caption`, and
  /// [processReader]'s `$ms` and `$procs`.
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
  ',"wslDisk":' + $disk +
  ',"cpus":' + $cpus +
  ',"os":' + $caption +
  ',"ms":' + $ms +
  ',"procs":' + $procs + '}')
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

  /// The PowerShell loop's command line, for WSL's distro [distro], as the
  /// server's start found it once (S141, `WslDistro`), or null on a
  /// machine without Windows' PowerShell.
  static List<String>? defaultLoop({String? distro}) {
    if (!File(powershell).existsSync()) return null;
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

  final _changes = StreamController<MachineEvent>.broadcast();
  var _closed = false;
  Process? _process;
  Timer? _restart;
  Timer? _timer;
  Timer? _accountsTimer;
  StreamSubscription<HcChange>? _labels;
  StreamSubscription<void>? _subscriptionChanges;

  /// Windows' figures from the loop's last line, with when it came; null
  /// while no loop runs.
  _Windows? _windows;

  /// The newest of Claude's readings from the app's Claude terminals, by
  /// the subscription they run on: Main's under null (S203).
  final _claude = <int?, UsageReading>{};

  /// The newest of Codex's readings, and the rollout last read for it, up
  /// to where its whole lines ended then, in which of its writings; and
  /// the newest rollout last looked at, as long and as written as it was.
  UsageReading? _codex;
  ({String path, int to, int writing})? _codexRead;
  ({String path, int size, DateTime written})? _codexSeen;

  /// The most of a rollout read for a reading, each time it changed: where
  /// its whole lines end, and back from there, or on from where it was
  /// read.
  static const _codexScan = 4 * 1024 * 1024;

  /// Each vendor's account as last read, and the read under way, by vendor.
  final _accounts = <AgentKind, UsageReading>{};
  final _accountReads = <AgentKind, Future<void>>{};

  /// Until when each of Claude's subscriptions is out, by id, as a usage
  /// limit its chat met told it ([ranOut]): Main's under null.
  final _ranOut = <int?, DateTime>{};

  /// The machine as last sent, encoded, so an unchanged one isn't sent
  /// again.
  String? _sent;
  Machine _machine;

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
      if (_windows == null) unawaited(_tick(turn: true));
    });
    // A subscription added or removed changes Providers' rows.
    _subscriptionChanges = subscriptions?.changes.listen(
      (_) => unawaited(_tick()),
    );
    if (accounts != null) {
      _accountsTimer = Timer.periodic(accountsEvery, (_) {
        for (final vendor in [AgentKind.claude, AgentKind.codex]) {
          if (_runs(vendor)) unawaited(_readAccount(vendor));
        }
      });
    }
    await _tick(turn: true);
    await _startLoop();
  }

  /// Stops the loop, the watch and the reads, and ends the streams.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _restart?.cancel();
    _timer?.cancel();
    _accountsTimer?.cancel();
    _process?.kill();
    await _labels?.cancel();
    await _subscriptionChanges?.cancel();
    await accounts?.close();
    await _changes.close();
  }

  /// Reads each vendor's account now, as Providers opens, and sends the
  /// machine once both are read or failed: a read already under way is
  /// waited for rather than run again.
  Future<void> readProviders() => Future.wait([
    _readAccount(AgentKind.claude),
    _readAccount(AgentKind.codex),
  ]);

  /// Reset now (machine.md, Providers): has Codex use one of its account's
  /// resets, then sends the machine with the account read again, its
  /// windows started over and one reset fewer.
  ///
  /// Throws [AgentException] `invalid` when the account holds no reset, or
  /// has no window to reset, so none was used; `unavailable` when there is
  /// no Codex here or its app server fails.
  Future<void> resetCodex() async {
    final reader = accounts;
    if (reader == null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'there\'s no Codex on this machine',
      );
    }
    final CodexReset outcome;
    try {
      final (reset, reading) = await reader.resetCodex();
      outcome = reset;
      if (reading != null) _keepAccount(AgentKind.codex, reading);
    } on AccountException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'Codex\'s account couldn\'t be reset: ${error.message}',
      );
    }
    await _tick();
    switch (outcome) {
      case CodexReset.reset:
        return;
      case CodexReset.noneLeft:
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'Codex\'s account has no resets left',
        );
      case CodexReset.nothingToReset:
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'Codex has no window to reset now: no reset was used',
        );
    }
  }

  /// Whether one of the app's agents of [vendor] runs.
  bool _runs(AgentKind vendor) => gateway.terminals.values.any(
    (terminal) =>
        terminal.live && terminal.labels['ruddr.agent'] == vendor.name,
  );

  /// Reads [vendor]'s account, unless a read of it is under way, and sends
  /// the machine if it changed.
  Future<void> _readAccount(AgentKind vendor) {
    final reader = accounts;
    if (reader == null || _closed) return Future.value();
    return _accountReads[vendor] ??= () async {
      try {
        final reading = await reader.read(vendor);
        if (reading != null) _keepAccount(vendor, reading);
      } on AccountException {
        // Its other sources' windows stand: the reader logged why.
      } finally {
        unawaited(_accountReads.remove(vendor));
      }
      await _tick();
    }();
  }

  /// Keeps [reading] of [vendor]'s account unless a newer one is kept.
  void _keepAccount(AgentKind vendor, UsageReading reading) {
    final kept = _accounts[vendor];
    if (kept == null || !kept.at.isAfter(reading.at)) {
      _accounts[vendor] = reading;
    }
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
          unawaited(_tick(line: windows));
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

  /// Reads the system, WSL's disk, hc and Codex again, and sends the
  /// machine if it changed, one read at a time. A [turn], each [every]
  /// without the loop, or each of its lines, the [line] read with it even
  /// once a later one came, counts the CPU since the last; any other read
  /// keeps that turn's.
  Future<void> _tick({bool turn = false, _Windows? line}) => _ticking = _ticking
      .then((_) => _read(turn: turn || line != null, line: line));

  Future<void> _ticking = Future.value();

  /// Who holds what, from one reading to the next.
  final _holders = MachineHolders();

  Future<void> _read({required bool turn, _Windows? line}) async {
    final reading = await system.read();
    final inVm = vm != null;
    if (inVm) await _readDisk();
    await _readHc();
    await _readCodex();
    if (_closed) return;
    final windows = inVm ? (line ?? _windows) : null;
    final now = _now().toUtc();
    final (memoryTotal, memoryAvailable) = (
      reading?.memoryTotal,
      reading?.memoryAvailable,
    );
    final systemUses = memoryTotal == null || memoryAvailable == null
        ? null
        : memoryTotal - memoryAvailable;
    final wslUses = inVm ? systemUses : null;
    final inUse = windows == null ? null : windows.total - windows.available;
    final held = windows == null || wslUses == null
        ? null
        : max(0, windows.vm - wslUses);
    final ramUsed = inVm
        ? (inUse == null || held == null ? null : max(0, inUse - held))
        : systemUses;
    final (:holders, :systemCpu) = _holders.next(
      system: reading,
      turn: turn,
      agents: {
        for (final terminal in gateway.terminals.values)
          if ((terminal.live, terminal.pid, terminal.labels['ruddr.chat'])
              case (true, final pid?, final chat?))
            pid: ?int.tryParse(chat),
      },
      server: serverPid,
      hc: _hc,
      inVm: inVm,
      known: known(),
      windows: windows?.holders,
      machineCpus: windows?.cpus,
      machineCpu: windows?.cpu,
      used: ramUsed,
      held: held,
    );
    final claudes = _subscriptionsAt(now);
    final starts = claudes.firstWhere((each) => each.startsNew ?? false);
    final claude = _claudeOf(starts.id);
    final codexAccount = _accounts[AgentKind.codex];
    final codex = UsageReading.merged([_codex, codexAccount]);
    final machine = Machine(
      at: inVm ? windows?.at : (reading == null ? null : now),
      cpu: inVm ? windows?.cpu : systemCpu,
      ramTotal: inVm ? windows?.total : memoryTotal,
      ramUsed: ramUsed,
      windowsRamUsed: inUse,
      wslHolds: windows?.vm,
      wslUses: wslUses,
      diskTotal: windows?.diskTotal,
      diskFree: windows?.diskFree,
      wslDiskHolds: windows?.wslDisk,
      wslDiskUses: inVm ? _diskUsed : null,
      remaining: [
        for (final window in [...?claude?.windows, ...?codex?.windows])
          _asOf(window, now),
      ],
      providers: [
        if (claude != null || subscriptions != null)
          ProviderReading(
            vendor: AgentKind.claude,
            readAt: claude?.at,
            subscriptions: subscriptions == null ? null : claudes,
          ),
        if (codex != null || codexAccount?.resetsLeft != null)
          ProviderReading(
            vendor: AgentKind.codex,
            readAt: codex?.at ?? codexAccount?.at,
            resetsLeft: codexAccount?.resetsLeft,
          ),
      ],
      missing: missing,
      host: host,
      os: inVm ? windows?.os : os,
      vm: vm,
      holders: holders,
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

  /// The subscription a new Claude chat starts on now (S203; p1 A): Main
  /// while it has room, its week not out, then the next one added with
  /// room, Main when none has. Its id; null for Main. With another kept
  /// and no window of Main's known, as when the server just started with no
  /// Claude chat, or a read before answered none, its account is read
  /// first, a read under way waited for: its room decides. One that
  /// answers none, or fails, leaves Main as having room.
  Future<int?> startsOn() async {
    await _knowMain();
    return _subscriptionsAt(
      _now().toUtc(),
    ).firstWhere((each) => each.startsNew ?? false).id;
  }

  /// Reads Main's account, or waits for the read under way, while another
  /// subscription is kept and no window of Main's is known: its room
  /// decides where a chat goes.
  Future<void> _knowMain() async {
    if ((subscriptions?.all.isNotEmpty ?? false) && _claudeOf(null) == null) {
      await _readAccount(AgentKind.claude);
    }
  }

  @override
  int? keptOf(int? id) => subscriptions?.byId(id) == null ? null : id;

  @override
  String nameOf(int? id) => subscriptions?.byId(id)?.name ?? Subscriptions.main;

  @override
  void ranOut(int? id, DateTime until) {
    final kept = _ranOut[id];
    if (kept == null || until.isAfter(kept)) _ranOut[id] = until.toUtc();
    unawaited(_tick());
  }

  @override
  DateTime? resetOf(int? id) => _outUntil(_claudeOf(id), null, _now().toUtc());

  @override
  UsageWindowKind? windowOf(int? id, DateTime? resetsAt) {
    final out = [
      for (final window in _claudeOf(id)?.windows ?? const <UsageWindow>[])
        if (_counts(window) &&
            (window.usedPercent ?? 0) >= 100 &&
            (resetsAt == null ||
                (window.resetsAt?.difference(resetsAt).abs() ?? _limitReset) <
                    _limitReset))
          window.kind,
    ];
    return out.contains(UsageWindowKind.week)
        ? UsageWindowKind.week
        : out.firstOrNull;
  }

  /// How far a window's reset may be from the one a limit named and be its
  /// own: they're told in whole seconds, by different lines.
  static const _limitReset = Duration(minutes: 1);

  @override
  Future<({int? id, String name})?> roomBesides(int? id) async {
    await _knowMain();
    for (final each in _subscriptionsAt(_now().toUtc())) {
      if (each.id != id && each.outUntil == null) {
        return (id: each.id, name: each.name!);
      }
    }
    return null;
  }

  /// Claude's windows on subscription [id], Main's for null: its chats'
  /// newest, with its account's for Main's, and for another, the ones its
  /// check read as it was added until a chat on it reports newer (L222).
  UsageReading? _claudeOf(int? id) => UsageReading.merged([
    _claude[id],
    id == null ? _accounts[AgentKind.claude] : subscriptions?.addedReading(id),
  ]);

  /// Claude's subscriptions as of [now], Main first, then the others in
  /// the order they were added: each one's windows, its chats, its
  /// token's end, until when it's out of its week, and whether new chats
  /// start on it. Main alone without [subscriptions].
  List<ProviderSubscription> _subscriptionsAt(DateTime now) {
    final chats = <int?, int>{};
    for (final terminal in gateway.terminals.values) {
      if (!terminal.live ||
          terminal.labels['ruddr.agent'] != AgentKind.claude.name) {
        continue;
      }
      final on = int.tryParse(
        terminal.labels[LaunchRecipe.subscriptionLabel] ?? '',
      );
      chats[on] = (chats[on] ?? 0) + 1;
    }
    ProviderSubscription rowOf(int? id, String name, DateTime? tokenEndsAt) {
      final reading = _claudeOf(id);
      return ProviderSubscription(
        id: id,
        name: name,
        windows: [
          for (final window in reading?.windows ?? const <UsageWindow>[])
            _asOf(window, now),
        ],
        readAt: reading?.at,
        chats: chats[id] ?? 0,
        tokenEndsAt: tokenEndsAt,
        outUntil: _outUntil(reading, _ranOut[id], now),
        startsNew: false,
      );
    }

    final made = [
      rowOf(null, Subscriptions.main, null),
      for (final row in subscriptions?.all ?? const <ClaudeSubscription>[])
        rowOf(row.id, row.name, row.tokenEndsAt),
    ];
    // Main while it has room, then the next with room; Main when none has.
    final starts = max(0, made.indexWhere((each) => each.outUntil == null));
    made[starts] = made[starts].copyWith(startsNew: true);
    return made;
  }

  /// Until when a subscription whose windows [reading] holds is out
  /// (S204, one rule for room): the latest reset of its week and five
  /// hours while all used, and [ranOut], a limit its chat met, while it
  /// holds; null while it has room.
  static DateTime? _outUntil(
    UsageReading? reading,
    DateTime? ranOut,
    DateTime now,
  ) {
    DateTime? until = ranOut != null && now.isBefore(ranOut) ? ranOut : null;
    for (final window in reading?.windows ?? const <UsageWindow>[]) {
      final resetsAt = window.resetsAt;
      if (_counts(window) &&
          (window.usedPercent ?? 0) >= 100 &&
          resetsAt != null &&
          now.isBefore(resetsAt) &&
          (until == null || resetsAt.isAfter(until))) {
        until = resetsAt;
      }
    }
    return until;
  }

  /// Whether [window] counts toward room: a week or five hours; a model's
  /// own week stands apart.
  static bool _counts(UsageWindow window) =>
      window.kind == UsageWindowKind.week ||
      window.kind == UsageWindowKind.fiveHours;

  /// [window], or, past its reset, a new one: 0% used, no reset known.
  static UsageWindow _asOf(UsageWindow window, DateTime now) {
    final resetsAt = window.resetsAt;
    if (resetsAt == null || now.isBefore(resetsAt)) return window;
    return UsageWindow(
      vendor: window.vendor,
      kind: window.kind,
      name: window.name,
      usedPercent: 0,
      minutes: window.minutes,
      readAt: window.readAt,
    );
  }

  /// hc's core and holders, by pid, as hc last told them; empty before it
  /// did. Asked again once each [hcEvery], by the clock of [_since].
  Set<int> _hc = const {};
  Duration? _hcAskedAt;
  final _since = Stopwatch()..start();

  Future<void> _readHc() async {
    final asked = _hcAskedAt;
    if (asked != null && _since.elapsed - asked < hcEvery) return;
    if (!gateway.connected) return;
    _hcAskedAt = _since.elapsed;
    try {
      final status = await gateway.call(
        'server.status',
        const {},
        timeout: const Duration(seconds: 2),
      );
      if (status is! Map) return;
      _hc = {
        if (status['pid'] case final int core) core,
        for (final holder in switch (status['holders']) {
          final List<Object?> holders => holders,
          _ => const <Object?>[],
        })
          if (holder case {'pid': final int pid}) pid,
      };
    } on Exception catch (error) {
      _log('could not ask hc for its processes: $error');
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

  /// Takes [terminal]'s Claude windows as its subscription's when they
  /// are newer than the ones kept (S203). Returns whether they were.
  bool _takeLimits(HcTerminal terminal) {
    if (terminal.labels['ruddr.agent'] != AgentKind.claude.name) return false;
    final reading = UsageReading.ofClaudeLabel(terminal.labels[limitsLabel]);
    if (reading == null) return false;
    final on = int.tryParse(
      terminal.labels[LaunchRecipe.subscriptionLabel] ?? '',
    );
    final kept = _claude[on];
    if (kept != null && !reading.at.isAfter(kept.at)) return false;
    _claude[on] = reading;
    return true;
  }

  /// Reads the newest `token_count` of the newest rollout once its whole
  /// lines end past where it was read ([FileTail.linesOf]), and keeps it
  /// when it is newer: on from there, only what was added (S194); back
  /// from its end for another rollout, one written anew, or one that
  /// gained more than the read has left. At most [_codexScan] of it each
  /// time it changed, where its lines end found too: none read when they
  /// end further back.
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
      final (path, stat) = newest;
      // Looked at already, as it is: nothing to read again, though what
      // its lines told was more than its read could hold.
      final seen = (path: path, size: stat.size, written: stat.modified);
      if (seen == _codexSeen) return;
      _codexSeen = seen;
      final budget = ReadBudget(_codexScan);
      final lines = await FileTail.linesOf(path, budget: budget);
      if (lines == null) return;
      final was = _codexRead;
      final goesOn =
          was != null && was.path == path && was.writing == lines.writing;
      if (goesOn && was.to == lines.to) return;
      final file = File(path);
      final reading = goesOn && lines.to - was.to <= budget.left
          ? await _newestCodexReading(file, was.to, lines.to)
          : await _lastCodexReading(file, lines.to, budget);
      _codexRead = (path: path, to: lines.to, writing: lines.writing);
      final kept = _codex;
      if (reading != null && (kept == null || reading.at.isAfter(kept.at))) {
        _codex = reading;
      }
    } on FileSystemException catch (error) {
      _log('could not read Codex\'s rollouts: ${error.message}');
    }
  }

  /// The most recently written rollout's path, with its stat, of the newest week
  /// of day folders (`sessions/YYYY/MM/DD/`) and the app's Codex agents'
  /// [transcripts]: a session keeps writing to the folder of the day it
  /// started.
  static Future<(String, FileStat)?> _newestRollout(
    Directory root,
    List<String> transcripts,
  ) async {
    (String, FileStat)? newest;
    void take(String path, FileStat stat) {
      if (stat.type != FileSystemEntityType.file) return;
      if (newest == null || stat.modified.isAfter(newest!.$2.modified)) {
        newest = (path, stat);
      }
    }

    for (final path in transcripts) {
      take(path, await File(path).stat());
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
        take(entry.path, await entry.stat());
      }
    }
    return newest;
  }

  /// The windows of [file]'s newest `token_count` that carries them among
  /// its whole lines from [from] to [to], each byte read once, as the
  /// caller's bound holds them; null for none.
  static Future<UsageReading?> _newestCodexReading(
    File file,
    int from,
    int to,
  ) async {
    final raf = await file.open();
    try {
      await raf.setPosition(from);
      final bytes = await raf.read(to - from);
      UsageReading? newest;
      for (final text in linesIn(bytes, 0, bytes.length)) {
        if (!text.contains('"rate_limits"')) continue;
        newest = UsageReading.ofCodexRollout(jsonObject(text)) ?? newest;
      }
      return newest;
    } finally {
      await raf.close();
    }
  }

  /// The windows of [file]'s last `token_count` that carries them, read
  /// back from [end], where its whole lines end, as much of it as [budget]
  /// leaves.
  static Future<UsageReading?> _lastCodexReading(
    File file,
    int end,
    ReadBudget budget,
  ) async {
    final raf = await file.open();
    try {
      await for (final (offset: _, :text) in linesBefore(
        raf,
        end,
        budget: budget,
      )) {
        if (text == null || !text.contains('"rate_limits"')) continue;
        final reading = UsageReading.ofCodexRollout(jsonObject(text));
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
    required this.cpus,
    required this.os,
    required this.holders,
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

  /// Windows' logical CPUs.
  final int? cpus;

  /// Windows' name and version, such as "Windows 11", from its caption.
  final String? os;

  /// The app's processes and its pages' web views; null where the loop
  /// read none.
  final WindowsHolders? holders;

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
      cpus: whole('cpus'),
      os: windowsName(json['os']),
      holders: _holdersOf(json['procs'], whole('ms')),
    );
  }

  /// Windows' name and version from its [caption], such as "Windows 11"
  /// from "Microsoft Windows 11 Pro"; the caption, "Microsoft " dropped,
  /// for one that names no version so; null for none.
  static String? windowsName(Object? caption) {
    if (caption is! String || caption.trim().isEmpty) return null;
    final version = RegExp(r'Windows\s+(\d+)').firstMatch(caption);
    return version == null
        ? caption.trim().replaceFirst(RegExp(r'^Microsoft\s+'), '')
        : 'Windows ${version.group(1)}';
  }

  /// The loop's `procs`, `[[pid, private working set, busy time in 100 ns,
  /// "app" or "pages"], …]`, read at [ms]; null for none, or no clock.
  static WindowsHolders? _holdersOf(Object? procs, int? ms) {
    if (procs is! List || ms == null) return null;
    final app = <WindowsProcess>[];
    final views = <WindowsProcess>[];
    for (final row in procs) {
      if (row case [
        final int pid,
        final int memory,
        final int ticks,
        final String kind,
      ]) {
        final process = WindowsProcess(pid: pid, memory: memory, ticks: ticks);
        if (kind == 'app') app.add(process);
        if (kind == 'pages') views.add(process);
      }
    }
    return WindowsHolders(at: ms, app: app, views: views);
  }
}
