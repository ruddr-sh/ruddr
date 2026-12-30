import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart';
import '../agents/agent_views.dart' show chatIdOf;
import '../agents/launch_recipe.dart';
import '../generated/protocol.dart';
import '../process_end.dart';
import '../refusals.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../starts/limits.dart';
import '../starts/starts.dart';
import '../tells_in_order.dart';
import '../transcripts/adapter.dart' show jsonObject;
import '../whole_file.dart';
import 'core_start.dart' show CoreStart;
import 'disk_service.dart';
import 'disk_troubles.dart';
import 'machine_adds.dart';
import 'machine_holders.dart';
import 'machine_reading.dart';
import 'process_reads.dart';
import 'provider_accounts.dart';
import 'sign_ins.dart';
import 'subscription_limits.dart';
import 'subscription_room.dart';
import 'subscriptions.dart';
import 'this_machine.dart' show MachineException, ThisMachine, Tool;
import 'token_reads.dart';
import 'usage_reading.dart';
import 'wsl_distro.dart';

typedef _WindowEnd = (UsageWindowKind?, String?, DateTime);

/// The machine and each vendor's remaining (SPEC §23; shell.md, The status
/// bar, RAM as really used, Only the main disk; machine.md, S47's answers).
///
/// - Windows' CPU, RAM, the VM's working set and its drives' fill come from
///   one long-lived `powershell.exe` loop, a JSON line every 5 s: a plain
///   script the server writes beside itself and runs by its path
///   ([defaultLoop]; S270, platform.md, Windows with WSL). It is started
///   again [restartAfter] after it ends, its figures null meanwhile; after
///   [stopAfter] runs in a row that end before a line, or don't start, it
///   stops, and [Machine.windowsStopped] says why, in its last error's
///   words, until [startLoop] starts it again; one run at a time, however
///   its starts are asked. One that can't run, as with no PowerShell where
///   WSL mounts Windows' drive, says why from the start, and is looked for
///   again as [startLoop] asks (S287). A machine without Windows beside it
///   has none.
/// - WSL's own use comes from [processes]' reading with each of Windows'
///   lines. RAM really used is Windows' in use less what the VM holds beyond
///   WSL's own use.
/// - Who holds the memory and the CPU (S143, [MachineHolders]) comes from
///   the same reading, each agent's processes found from its terminal's
///   down, and, inside Windows, from the loop's reading of the app's
///   processes and its pages' web views. hc's core and holders are asked of
///   hc once each [hcEvery].
/// - [processes] reads off the server's loop, and only while an app watches
///   ([watch]), as no one else asks what it tells (S726): a watch opened
///   after a while with none gives its first machine once it's read again.
/// - On a machine of its own, with no VM ([vm] null), the CPU and RAM are
///   the system's own, and there are no WSL figures; a Mac's reader comes
///   with the Mac step, its holders null until then. Its main disk is its
///   own ([mainDisk]), read at most once each [diskEvery] and named
///   [diskName], as C: is inside Windows (S271).
/// - Its head names it: [host], its system ([os], Windows' from the loop
///   where WSL runs inside it) and its [vm].
/// - Its [name] is what a phone calls this PC (S448; phone.md, On your own
///   Wi-Fi): the one you gave it ([rename]), kept in [settingsFile], else
///   its [host].
/// - Inside Windows, the main disk is the drive WSL's disk image is on, as
///   your agents' work stands there, and Windows' own, C:, is told beside it
///   where it's another (S920; [_Windows.mainName]).
/// - WSL's disk (S65): what its image holds of its drive comes with the
///   loop's lines, and what it uses inside from [df], read at most once each
///   [diskEvery], the last reading sent with each line.
/// - Each agent's windows come as its program reads them (S180, part 8):
///   from the `ruddr.limits` label its terminals set, as Claude's status
///   line does (`hooks/statusline.sh`), the newest among the app's
///   terminals of it of each of its subscriptions (S203; [subscriptions]),
///   each terminal's by its `ruddr.subscription` label, Main's with none,
///   as every one from before it; and from its sessions' files under its
///   home in [homes], as Codex's newest `token_count` of the newest
///   rollout, any session's, as the window is the account's, or one of the
///   app's Codex agents' transcripts.
/// - Each vendor's account (S145; machine.md, Providers), through
///   [accounts]: read each [accountsEvery] while one of the app's agents of
///   that vendor runs, or a usage limit holds one of its chats
///   ([holdsLimit]; S539), and on [readProviders], when Providers opens. A
///   subscription a limit holds out is read with no message on the same
///   timer, at most once each half hour ([tokenReads]): Ruddr's own reads
///   are the ones a limit's wait ends on before its forecast.
///   Claude's gives each model's own week, such as Fable's, which its
///   status line doesn't; Codex's how many resets it holds, one of which
///   [resetUsage] uses. A vendor's windows are its newest reading's, from
///   any of its sources, each model's own from the newest that has them; a
///   read that fails leaves the others' as they were.
/// - A window past its reset reads 0% used, with no reset, until a newer
///   reading. Each has its length, and each vendor when it was last read
///   ([ProviderReading]).
/// - Every agent's last reading (S381; other-agents.md, Kept across a
///   restart): each one's Main windows, with its account's resets, as
///   Codex's, and each of its subscriptions' windows, kept with its record
///   as they change ([Subscriptions.keepWindows]),
///   as S315 keeps Claude's, and read back as the server starts: one more
///   of its sources, which any newer reading passes, so a restart shows
///   what showed before it, with when it was read. An agent whose reads
///   wait for one of its chats to run shows its last one meanwhile.
/// - Claude's subscriptions (S203; subscriptions.md, Providers): Main's
///   windows are its account's with its chats' status lines', another's
///   status lines' alone, as its account's read answers none under a
///   token, each the newest change of them (S222: a status line dates its
///   windows when they last changed): its chats', or, while no chat runs
///   on it, the one of its read with no message ([tokenReads], S223), as
///   Providers opens, at most once each half hour, and as the server
///   starts or it's added, while none of its windows are known. Each one's
///   newest windows, Main's too, are kept with its record as they change
///   ([Subscriptions.keepWindows], S315), and read back as the server
///   starts: one more of its sources, which any newer reading passes, so
///   a restart shows what showed before it. Each says
///   how many chats run on it, when its token ends, until when it's out,
///   and its plan: Main's as its login names it ([loginPlan]), another's
///   as kept. New chats start on the one with room whose week resets
///   first, Providers' order on a tie ([startsOn]; limits/p2 A), a new
///   chat's model's own week counting too (S500), and the status bar's
///   Claude windows ([Machine.remaining]) are that one's.
/// - Room (S204, S219): none of a subscription's week and five hours all
///   used before its reset, and no usage limit a chat of its met holding
///   that window out ([ranOut]), kept in [limits] so a restart reads it
///   back. A model's own week, as Fable's, counts for that model's chats
///   alone, as its reading and its limits hold it out (S500;
///   subscriptions.md, *A model's own week counts for that model's
///   chats*). Each subscription's room, window by window, is [rooms]'s,
///   which a chat a limit stops is decided by (LimitRules); [changes]
///   tells it changed.
/// - Whether hc's core answers (S232; startup.md): the [gateway]'s
///   connection, told as it goes and comes; until the gateway first
///   connects, what the server's start found when it asked the core
///   ([coreAsked]), and unknown before it asked (S301; startup.md, *A
///   server restart is invisible unless it fails*): never false for a core
///   no one asked yet. While none answers, why the last start of it failed
///   goes with it ([core]).
///
/// [watch] gives the whole [Machine] once its first reading is taken, then
/// at each change; and as the server stops, that it's restarting
/// ([restarting]).
final class MachineService implements SubscriptionRooms {
  MachineService({
    required this.gateway,
    required WindowsLoop? loop,
    this.df = defaultDf,
    this.homes = const {},
    this.accounts,
    this.subscriptions,
    this.tokenReads,
    this.limits,
    this.loginPlan,
    this.missing = const [],
    this.grokGap,
    this.host,
    this._named,
    this.settingsFile,
    this.os,
    this.vm,
    this.wslDistro,
    this.diskName,
    this.appName = 'ruddr',
    Future<MainDisk?> Function()? mainDisk,
    required this.processes,
    int? serverPid,
    Duration? restartAfter,
    this.stopAfter = 3,
    Duration? every,
    Duration? diskEvery,
    this.diskWithin = answersWithin,
    Duration? hcEvery,
    Duration? accountsEvery,
    MachineKnown Function()? known,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : known = known ?? (() => const MachineKnown()),
       serverPid = serverPid ?? pid,
       restartAfter = restartAfter ?? const Duration(seconds: 30),
       every = every ?? const Duration(seconds: 5),
       diskEvery = diskEvery ?? const Duration(minutes: 1),
       mainDisk = mainDisk ?? DiskService.mainDisk,
       hcEvery = hcEvery ?? const Duration(minutes: 1),
       accountsEvery = accountsEvery ?? const Duration(minutes: 5),
       _now = now ?? serverNow,
       _log = log ?? ((_) {}),
       _loop = loop,
       _stopped = loop?.unavailable,
       _machine = Machine(
         remaining: [],
         missing: [...missing, ?grokGap?.call()],
         wslDistro: wslDistro,
       );

  final HcGateway gateway;

  /// Windows' loop, as [defaultLoop] makes it: its command line, or why
  /// it can't run; null on a machine without Windows beside it. One that
  /// can't run is replaced by the one [startLoop] finds again (S287).
  WindowsLoop? _loop;

  /// What runs on the system the server runs on, and its figures (S143),
  /// read off the server's loop (S726).
  final ProcessReads processes;

  /// The server's own process, whose tree is Ruddr's with hc's.
  final int serverPid;

  /// What the server's processes and its agents run for now (S163), as
  /// each reading takes it: set once the units, the reviews and Files are
  /// made.
  MachineKnown Function() known;

  /// Whether the terminal at `address`, one of chat `chatId`'s, is its
  /// agent's (S753; AgentService.isAgentOf): what one before it runs on for,
  /// its end under way, counts for no chat. Every one's without it.
  bool Function(int chatId, String address) isAgentOf = (_, _) => true;

  /// The machine's name, as the network knows it.
  final String? host;

  /// The settings file the name you give it is kept in ([rename]); none
  /// where it's kept nowhere, as in a test.
  final String? settingsFile;

  /// The name you gave it; null for none.
  String? _named;

  final _renames = Serial('machine name');

  /// What a phone calls this PC (S448): the name you gave it, else its
  /// [host]'s.
  String? get name => _named ?? host;

  /// Names this PC [name] as a phone calls it (S448; phone.md, On your
  /// own Wi-Fi), kept as the settings file's `name`; an empty one, or
  /// spaces alone, goes back to its [host]'s. Each watch is told. Returns
  /// its [name] now.
  ///
  /// Throws [AgentException] `unavailable` when the settings file can't
  /// keep it, and nothing changes.
  Future<String?> rename(String name) => _renames.run(() async {
    final named = name.trim().isEmpty ? null : name.trim();
    if (settingsFile case final file?) {
      try {
        await ThisMachine.writeSetting(file, 'name', named);
      } on MachineException catch (error) {
        throw refusal(
          AgentErrorKind.unavailable,
          'the name isn\'t kept: $error',
          says: 'The name couldn\'t be saved. Try again.',
        );
      }
    }
    _named = named;
    await _tick();
    return this.name;
  });

  /// Its system, such as "Ubuntu 24.04", as this machine's start found it;
  /// inside Windows, the loop names Windows' instead.
  final String? os;

  /// The VM the server runs in, "WSL" inside Windows; null on a machine of
  /// its own.
  final String? vm;

  /// The WSL distro the server runs in, as the server's start found it
  /// once (S141, WslDistro.find), which every [Machine] names (S250); null
  /// off WSL.
  final String? wslDistro;

  /// How often hc is asked for its core's and holders' processes.
  final Duration hcEvery;

  /// The command line that prints what WSL's disk uses inside, as
  /// [defaultDf]: its last line, in bytes.
  final List<String> df;

  /// df's Used for WSL's `/`, in bytes, on its last line.
  static const defaultDf = ['df', '-B1', '--output=used', '/'];

  /// How long a reading of [df], or of [mainDisk], stands: a disk fills
  /// slowly.
  final Duration diskEvery;

  /// How long each program that reads the disk may take: the machine's other
  /// readings wait for it.
  final Duration diskWithin;

  /// The machine's own main disk's name, off a VM, as this machine's start
  /// found it (S271; ThisMachine.diskName); null for none known.
  final String? diskName;

  /// The name the app's process runs by on a machine of its own
  /// (ThisMachine.appName): its row holds that process and those under it.
  final String appName;

  /// Reads the machine's own main disk off a VM (S271), as
  /// [DiskService.mainDisk]: inside Windows, the loop reads it.
  final Future<MainDisk?> Function() mainDisk;

  /// Each agent's home, whose sessions' files its program reads windows
  /// from (AgentProgram.usageFilesIn), as Codex's rollouts under
  /// `sessions/`; an agent with none, or whose files hold none, reads
  /// none there.
  final Map<AgentKind, String> homes;

  /// Each vendor's account, read through its own program; null reads none.
  final AccountReads? accounts;

  /// Claude's subscriptions besides Main (S203); null for none kept, as on
  /// a machine whose Providers lists none.
  final Subscriptions? subscriptions;

  /// Reads each of [subscriptions] no chat runs on with no message (S223);
  /// null reads none so.
  final TokenReads? tokenReads;

  /// Where what ran out of each subscription is kept (S219); null keeps it
  /// in memory alone.
  final SubscriptionLimits? limits;

  /// Reads the plan of the stored login, Main's (S222; AgentProgram.
  /// loginPlanIn): at the start and as Providers opens. Null reads none,
  /// and Main's plan is unknown.
  final Future<SubscriptionPlan?> Function()? loginPlan;

  /// How often a vendor's account is read while one of the app's agents of
  /// that vendor runs, or a usage limit holds one of its chats
  /// ([holdsLimit]).
  final Duration accountsEvery;

  /// Whether a usage limit holds one of [vendor]'s chats (S539;
  /// AutoResume.holdsLimit): its account is read every [accountsEvery]
  /// while one does, as while one of its agents runs, its chat's process
  /// gone or not, so its window read back with room ends the wait before
  /// the reset its limit named. None without it.
  bool Function(AgentKind vendor)? holdsLimit;

  /// What the server couldn't find on this machine at its start, as
  /// ThisMachine named it (S137): in every [Machine] sent, less what Ruddr
  /// added since ([adds]).
  final List<MachineGap> missing;

  /// What Grok's chats lack now, while what reads them isn't here
  /// (GrokSdkHere.gap; S575): after [missing] in every [Machine] sent.
  final MachineGap? Function()? grokGap;

  /// What Ruddr adds to this machine while it runs (S580): [missing] as it
  /// stands now, and what's being added, in every [Machine] sent. Set by
  /// the server; with none, [missing] is the start's.
  MachineAdds? adds;

  /// The server's start of hc's core (L554): why its last one failed, in
  /// every [Machine] sent while no core answers. Set by the server; with
  /// none, no reason is told.
  CoreStart? core;

  /// The agents' own sign-ins (S580): which agents found here are signed
  /// out, which signs in, and the ways each signs in with, in every
  /// [Machine] sent. Set by the server; with none, none is told.
  SignIns? signIns;

  /// Sends a reading now, as what [adds] or [signIns] tell changed.
  Future<void> tellNow() => _tick();

  /// What's wrong with your PC's disk (S749), in every [Machine] sent, which
  /// takes what each reading finds left on the drive your agents' work
  /// stands on. Set by the server; with none, none is told.
  DiskTroubles? troubles;

  /// Tells what [troubles] says now, from memory, at once: a reading may wait
  /// on that very disk.
  void tellDisk() {
    if (!_firstRead.isCompleted || _closed) return;
    _send(_machine.copyWith(diskTrouble: troubles?.now));
  }

  /// Whether your computer is kept awake, and why (S892; Awake.now), in every
  /// [Machine] sent. Set by the server; with none, none is told.
  MachineAwake Function()? awake;

  /// Tells what [awake] says now, from memory, at once.
  void tellAwake() {
    if (!_firstRead.isCompleted || _closed) return;
    _send(_machine.copyWith(awake: awake?.call()));
  }

  /// Since when the computer goes to sleep, as told; null while it's awake.
  DateTime? _sleepsAt;

  /// Tells each watch that the computer goes to sleep, since [at] (S892;
  /// loading.md, *Your computer asleep*). No reading follows until [woke], so
  /// one that comes says that it's back; a watch opened meanwhile hears this
  /// first.
  void sleeps(DateTime at) {
    _sleepsAt = at;
    if (!_changes.isClosed) _changes.add(_sleeping(at));
  }

  static MachineEvent _sleeping(DateTime at) =>
      MachineEvent(kind: MachineEventKind.sleeping, sleepsAt: at);

  /// Tells each watch that the computer is awake again after [sleeps], by the
  /// whole [Machine] as it is now.
  void woke() {
    if (_sleepsAt == null) return;
    _sleepsAt = null;
    _sent = null;
    _send(_machine.copyWith(awake: awake?.call()));
  }

  /// Gives [troubles] what the main disk has left, which your agents' work
  /// stands on: inside Windows, by the loop's line [windows], null where it
  /// can't be read, as another drive's says nothing of it (S920).
  void _readLeft(_Windows? windows) {
    if (windows != null) {
      troubles?.left(
        windows.mainDrive?.free,
        drive: windows.mainName,
        growsHere: true,
      );
    } else if (_mainDisk case final disk?) {
      troubles?.left(disk.free, drive: diskName);
    }
  }

  /// How long after the loop ends it starts again.
  final Duration restartAfter;

  /// How often the server beats on its loop's stdin, a line each, which
  /// keeps it running (L485; [script]): each of the loop's turns.
  static const loopBeat = Duration(milliseconds: _turnMs);

  /// The loop's turn, in milliseconds, as its script waits it.
  static const _turnMs = 5000;

  /// How many of its turns in a row the loop runs with no beat on its
  /// stdin before it ends (L485; [script]), as a check on another machine
  /// ends once it heard no beat for four of its runner's (remoteCheck).
  static const loopBeatsMissed = 4;

  /// How many of the loop's runs in a row may end before a line, or not
  /// start, before it stops (S270).
  final int stopAfter;

  /// How often the server reads WSL and Codex while no loop gives lines.
  final Duration every;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Windows' own PowerShell, by its path where WSL mounts Windows' drive
  /// C: by default ([WslDistro.powershell]).
  static const powershell = WslDistro.powershell;

  /// The label Claude's status line records its windows to.
  static const limitsLabel = 'ruddr.limits';

  /// The loop, after the line [scriptFor] puts before it: Windows' CPU as
  /// busy time, as Process Explorer shows it (% Processor Time, at most
  /// 100, L107; Task Manager's % Processor Utility weights it by the
  /// cores' clock over their base), its RAM and what is available of it,
  /// WSL's VM's working set, C:'s size and free space, WSL's disk image as
  /// Windows names it, and its drive's, every 5 s, as one JSON line
  /// ([lineWriter]), with Windows' CPUs and name, and the app's processes
  /// and its pages' web views ([processReader]). Its counters are made
  /// once, and the image found once ([imageLookup]), so a line costs
  /// little; the server reads what the image holds (S332). It runs on
  /// while its server beats on its stdin, a line each [loopBeat], and ends
  /// with 0 at its stdin's end, or once it heard no beat for
  /// [loopBeatsMissed] of its turns (L485; [_loopHead]), as a check on
  /// another machine ends once its runner's beats stop: so it ends with its
  /// server however it ends, stopped, killed or ended by the OOM killer,
  /// with no one stopping it, even when something else holds its stdin
  /// open, as the copy of a server killed as it started a process does,
  /// forked and never started, which holds all of the server's files
  /// (S547's premise, that the server holds its stdin alone, doesn't hold
  /// under Dart's start of a process). WSL's stub for it, which an ended
  /// server leaves behind, lives for as long as the loop does, and a write
  /// to it still goes through, so no write that fails ends it. An error
  /// ends it ([counters]' `Stop`), and [errorTrap] writes its words.
  static const script =
      '$errorTrap$counters$processState$imageLookup$_loopHead$imageDriveReader$processReader$lineWriter}\n';

  /// What an error that ends the loop writes (S270): its words alone, one
  /// line to its errors, in UTF-8 with no mark, whatever Windows' code
  /// page, as the
  /// machine bar says them once the loop stops ([Machine.windowsStopped]);
  /// then it ends with 1, as it did.
  static const errorTrap = r'''
trap {
  [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
  [Console]::Error.WriteLine($_.Exception.Message)
  exit 1
}
''';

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
  /// Each turn waits its 5 s ([loopBeat]) on reads of its stdin, `$beat`,
  /// rather than sleeping, the rest of them after each beat: a read that
  /// ends at the stdin's end ends the loop with 0 at once (S547); one that
  /// reads a beat begins the next, and a turn that heard none counts
  /// toward the [loopBeatsMissed] in a row that end it with 0 (L485).
  static const _loopHead =
      r'''
$null = $cpu.NextValue()
$out = [Console]::Out
$in = [Console]::OpenStandardInput()
$buffer = [byte[]]::new(1)
$beat = $in.ReadAsync($buffer, 0, 1)
$missed = 0
while ($true) {
$turn = [System.Diagnostics.Stopwatch]::StartNew()
$heard = $false
while (($left = '''
      '$_turnMs'
      r''' - $turn.ElapsedMilliseconds) -gt 0) {
  if ($beat.Wait([int]$left)) {
    if ($beat.Result -eq 0) { exit 0 }
    $heard = $true
    $beat = $in.ReadAsync($buffer, 0, 1)
  }
}
if ($heard) { $missed = 0 } else {
  $missed++
  if ($missed -ge '''
      '$loopBeatsMissed'
      r''') { exit 0 }
}
$c = [System.IO.DriveInfo]::new('C')
$vm = Get-Process -Name vmmemWSL -ErrorAction SilentlyContinue | Select-Object -First 1
$held = if ($vm) { $vm.WorkingSet64 } else { 0 }
''';

  /// What the drive [imageLookup]'s `$image` is on has free, `$imageDrive`,
  /// and its size, `$imageDriveTotal`, in bytes, read each turn (S749, S920);
  /// `null` for no image, and for what couldn't be read.
  static const imageDriveReader = r'''
$imageDrive = 'null'
$imageDriveTotal = 'null'
if ($image) {
  try {
    $drive = [System.IO.DriveInfo]::new([System.IO.Path]::GetPathRoot($image))
    $room = $drive.AvailableFreeSpace
    if ($null -ne $room) { $imageDrive = [string]$room }
    $size = $drive.TotalSize
    if ($null -ne $size) { $imageDriveTotal = [string]$size }
  } catch { }
}
''';

  /// The loop's lookup of WSL's disk image, once, for the distro named
  /// `$distro`: `$image`, `ext4.vhdx` in the `BasePath` of its entry under
  /// Lxss, its `\\?\` dropped, whether its drive is there or not, which
  /// `Join-Path` asks (S920); `$null` for no `$distro`, no such entry, or a
  /// registry that fails. With it `$imageName`, the image's path as JSON,
  /// `null` for none, as each line names it (S332).
  static const imageLookup = r'''
$image = $null
if ($distro) {
  try {
    $entry = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' |
      ForEach-Object { Get-ItemProperty -LiteralPath $_.PSPath } |
      Where-Object { $_.DistributionName -eq $distro } | Select-Object -First 1
    if ($entry -and $entry.BasePath) {
      $image = [System.IO.Path]::Combine(($entry.BasePath -replace '^\\\\\?\\', ''), 'ext4.vhdx')
    }
  } catch { $image = $null }
}
$imageName = 'null'
if ($image) { $imageName = ConvertTo-Json -Compress -InputObject ([string]$image) }
''';

  /// The loop's one line, to `$out`, from its counters `$cpu` and
  /// `$available`, `$total`, the VM's `$held`, C:'s `$c`, and the image
  /// [imageLookup] found, named as Windows names it as `image`, `null` for
  /// none, with [imageDriveReader]'s `$imageDrive` and `$imageDriveTotal`:
  /// where WSL's disk grows, which needn't be C: (S749, S920). Then Windows'
  /// `$cpus` and `$caption`, and [processReader]'s `$ms` and `$procs`. What the
  /// image holds of its drive is the server's to
  /// read, by its blocks (S332): a trimmed image is a sparse file that
  /// keeps its length, and Windows' PowerShell reads a file's length alone
  /// with nothing compiled for it.
  static const lineWriter = r'''
$out.WriteLine('{"cpu":' + [math]::Round([math]::Min(100, $cpu.NextValue()), 1) +
  ',"memTotal":' + $total +
  ',"memAvailable":' + [uint64]$available.NextValue() +
  ',"vm":' + $held +
  ',"diskTotal":' + $c.TotalSize +
  ',"diskFree":' + $c.AvailableFreeSpace +
  ',"image":' + $imageName +
  ',"imageDriveFree":' + $imageDrive +
  ',"imageDriveTotal":' + $imageDriveTotal +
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

  /// Windows' PowerShell loop, made for WSL's distro [distro], as the
  /// server's start found it once (S141, `WslDistro`), by a server running
  /// in WSL: [scriptFor] the distro, written to `machine.ps1` in [folder],
  /// the server's own, whole before it's run, in UTF-8 with its mark, as
  /// Windows' PowerShell reads a script without one in Windows' code page,
  /// and run by its path as Windows names it ([windowsPath], `wslpath
  /// -w`'s), never encoded ([commandFor]; S270, platform.md, Windows with
  /// WSL: an encoded command is what security tools on work machines often
  /// flag). It runs from Windows' drive C: wherever WSL mounts it
  /// ([windowsDrive], `/mnt/c` by default), with Windows' own PowerShell
  /// there ([WslDistro.powershellOn]).
  ///
  /// Where it can't run, it says so ([WindowsLoop.unavailable]), and why is
  /// logged: with no folder for drive C:, no PowerShell in it, or its script
  /// not written or named; and it's looked for again the same way as the
  /// machine bar's start asks ([WindowsLoop.findAgain]; S287).
  static Future<WindowsLoop> defaultLoop({
    String? distro,
    required String folder,
    Future<String?> Function() windowsDrive = WslDistro.drive,
    Future<String?> Function(String path) windowsPath = _windowsPathOf,
    void Function(String message)? log,
  }) async {
    WindowsLoop unavailable(String why, {String? cause}) {
      log?.call('the PowerShell loop can\'t run: ${cause ?? why}');
      return WindowsLoop.unavailable(
        why,
        findAgain: () => defaultLoop(
          distro: distro,
          folder: folder,
          windowsDrive: windowsDrive,
          windowsPath: windowsPath,
          log: log,
        ),
      );
    }

    final drive = await windowsDrive();
    if (drive == null) {
      return unavailable(
        'Windows\' figures aren\'t available: WSL can\'t reach drive C:.',
        cause:
            'WSL names no folder for Windows\' drive C:, so Windows\' figures '
            'can\'t be read.',
      );
    }
    final powershell = WslDistro.powershellOn(drive);
    if (!File(powershell).existsSync()) {
      return unavailable(
        'Windows\' figures aren\'t available: WSL can\'t reach Windows\' '
        'PowerShell.',
        cause:
            'Windows\' PowerShell isn\'t at $powershell, where WSL puts '
            'Windows\' drive C:, so Windows\' figures can\'t be read.',
      );
    }
    final file = File('$folder/$scriptName');
    final String? named;
    try {
      await writeBytesWhole(file.path, [
        ...utf8.encoder.convert('﻿'),
        ...utf8.encoder.convert(scriptFor(distro)),
      ], makesFolder: false);
      named = await windowsPath(file.path);
    } on FileSystemException catch (error) {
      return unavailable(
        'Windows\' figures aren\'t available: Ruddr couldn\'t start what reads '
        'them.',
        cause:
            'its script, ${file.path}, can\'t be written: '
            '${error.osError?.message ?? error.message}',
      );
    }
    if (named == null) {
      return unavailable(
        'Windows\' figures aren\'t available: Ruddr couldn\'t start what reads '
        'them.',
        cause: 'its script, ${file.path}, has no name in Windows',
      );
    }
    return WindowsLoop(commandFor(powershell, named), folder: drive);
  }

  /// The command line that runs the loop's [script], as Windows names it,
  /// in Windows' [powershell] (S270): by its path, its policy bypassed for
  /// its run alone, as Windows runs no script by default, and never
  /// encoded. Its output is set to UTF-8 first, so an error that stops the
  /// script before it runs, such as Windows refusing it, is read in UTF-8
  /// too, whatever Windows' code page: its words alone, one line, as
  /// [errorTrap] writes the script's own, then it ends with 1.
  static List<String> commandFor(String powershell, String script) => [
    powershell,
    '-NoProfile',
    '-NonInteractive',
    '-ExecutionPolicy',
    'Bypass',
    '-Command',
    '[Console]::OutputEncoding = [Text.UTF8Encoding]::new(\$false); '
        'try { & \'${script.replaceAll("'", "''")}\' } '
        r'catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }',
  ];

  /// The file [defaultLoop] writes the loop to, in the server's folder.
  static const scriptName = 'machine.ps1';

  /// [path] as Windows names it, `wslpath -w`'s; null where it can't.
  static Future<String?> _windowsPathOf(String path) async {
    try {
      final named = await Starts.here.run('wslpath', ['-w', path]);
      final windows = '${named.stdout}'.trim();
      return named.exitCode == 0 && windows.isNotEmpty ? windows : null;
    } on ProcessException {
      return null;
    }
  }

  final _changes = StreamController<MachineEvent>.broadcast();
  var _closed = false;

  /// Completes once hc gave its terminals, or the machine closed first.
  final _synced = Completer<void>();
  Process? _process;
  Timer? _restart;

  /// The loop's runs in a row that ended before a line, or didn't start;
  /// a run that gave one starts the count again.
  var _failures = 0;

  /// Why the loop stopped, once it has ([stopAfter]), or why it can't run
  /// ([WindowsLoop.unavailable]); null while it runs or starts again.
  String? _stopped;

  /// Whether a run of the loop is under way, from before it starts to
  /// once it ended, or the loop is being looked for again ([startLoop]):
  /// one runs at a time, however its starts are asked.
  var _looping = false;
  Timer? _timer;
  Timer? _accountsTimer;
  StreamSubscription<HcChange>? _labels;
  StreamSubscription<void>? _subscriptionChanges;

  /// Each read with no message's start and end, which Providers says
  /// (S663; [tokenReads]).
  StreamSubscription<void>? _looks;

  /// The gateway's connection to hc's core as it goes and comes (S232).
  StreamSubscription<bool>? _connected;

  /// Windows' figures from the loop's last line, with when it came; null
  /// while no loop runs.
  _Windows? _windows;

  /// The newest of each agent's readings from the app's terminals of it,
  /// by the subscription they run on: Main's under null (S203). It tells
  /// a newer line from one hc gives again ([_takeLimits]); the windows
  /// shown are the kept ones ([_keptWindows]).
  final _labelled = <AgentKind, Map<int?, UsageReading>>{};

  /// Each agent's subscriptions' windows as kept (S315, S381, S403), by
  /// its agent and its id, Main's under null: what the server kept before
  /// this start ([Subscriptions.windowsOf]), then each reading of them
  /// since, by the one rule their record keeps ([_windowsRead]). The one
  /// record Providers' rows, the status bar and their room read, and what
  /// their record keeps ([_keep]), so what shows before a restart shows
  /// after it.
  final _keptWindows = <(AgentKind, int?), UsageReading>{};

  /// When each of [_keptWindows]' models' own weeks were last named, by
  /// the newest reading that named some, or an account's that named none
  /// ([_windowsRead]): before this start, the newest of those kept, else
  /// when the kept windows were read, as a reading older than them names
  /// none they don't.
  final _modelsAt = <(AgentKind, int?), DateTime>{};

  /// Each subscription's windows as Ruddr's own read of its account last
  /// gave them, by its agent and its id, Main's under null (S539, answer 1
  /// B): Claude's `get_usage`, a token subscription's read with no message
  /// (S223), Codex's account, agy's `usage`, at the read's own time, never
  /// a figure a chat's status line or a session file carried. The one
  /// share a usage limit's wait ends on before its forecast ([_roomAgain]);
  /// none before this start's first read.
  final _ownReads = <(AgentKind, int?), UsageReading>{};

  /// The account's last figures for each window, even when a chat reads
  /// newer figures or omits that window. Each keeps its early restart
  /// until it ends, and survives a server restart.
  final _accountWindows = <(AgentKind, int?), Map<_WindowEnd, UsageWindow>>{};

  /// Each agent whose Main had a window read since this start, by any of
  /// its sources ([_knowRooms]).
  final _mainRead = <AgentKind>{};

  /// Each subscription's windows as last given to be kept, by its agent
  /// and its id, encoded, so unchanged ones aren't written again.
  final _keptSent = <(AgentKind, int?), String>{};

  /// What each agent's account last told of its resets, as Codex's does
  /// (S363, S381): a reading of it that tells a count, unless one told
  /// later is kept, by its own time ([UsageReading.resetsReadAt]), apart
  /// from its windows'. A reading with no count tells no resets, and
  /// leaves these as they are. What was kept before this start begins it
  /// ([Subscriptions.windowsOf]), as the record a restart reads; its
  /// Providers row reads it, and its Main's record keeps it ([_keep]), so
  /// the row shows before a restart what it shows after.
  final _keptResets = <AgentKind, UsageReading>{};

  /// Every agent's subscriptions whose windows are kept (S381;
  /// other-agents.md, Kept across a restart), each by its agent and its
  /// id: its Main, under null, then each other one; none without
  /// [subscriptions], which keeps them.
  List<(AgentKind, int?)> get _keptOnes => [
    if (subscriptions case final kept?)
      for (final AgentProgram(:kind) in agentPrograms) ...[
        (kind, null),
        for (final row in kept.of(kind)) (kind, row.id),
      ],
  ];

  /// What reads each agent's windows from its sessions' files, by its
  /// home (AgentProgram.usageFilesIn).
  late final _files = {
    for (final program in agentPrograms)
      if (homes[program.kind] case final home?)
        program.kind: ?program.usageFilesIn(
          home,
          now: _now,
          log: _log,
        ),
  };

  /// Each vendor's account's read under way, by vendor.
  final _accountReads = <AgentKind, Future<void>>{};

  /// Each subscription whose account was read under its login file (S319;
  /// [_readLogin]), by its id, and the read under way.
  final _loginsRead = <int>{};
  final _loginReads = <int, Future<void>>{};

  /// Why each vendor's account's last read failed, in its reader's words
  /// (S285; ProviderReading.failure), and when (S286; failedAt), until a
  /// read of it works again.
  final _readFailures = <AgentKind, ({String why, DateTime at})>{};

  /// The usage limits the chats of the agent that has subscriptions
  /// reported ([ranOut]), each by its own row, as the database keeps them:
  /// which subscription, which window, until when (S219, L239; team/p21
  /// A). A subscription's window is out until the latest of its reports
  /// still ahead.
  final _reports = <LimitReport, SubscriptionLimit>{};

  /// The last report no store kept was given, counting down from 0: its
  /// own, this run's alone.
  var _unkept = 0;

  /// Tells that room may have changed ([changes]).
  final _roomChanges = StreamController<void>.broadcast();

  /// Each status line's reading kept for a subscription other than Main
  /// ([subscriptionReads]).
  final _subscriptionReads = TellsInOrder<SubscriptionRead>();

  /// Main's plan as its login last named it ([loginPlan]); null for none.
  SubscriptionPlan? _mainPlan;

  /// Each subscription's room as last told, so an unchanged one tells
  /// nothing.
  String? _roomSent;

  /// The machine as last sent, encoded, so an unchanged one isn't sent
  /// again.
  String? _sent;
  Machine _machine;

  /// Done once the first whole reading is taken ([_whole]), which [watch]
  /// waits for: a machine not read yet is never sent as if its figures
  /// were none (S301).
  final _firstRead = Completer<void>();

  /// What the server's start found when it asked hc's core whether it
  /// answers ([coreAsked]); null before it asked, or where it couldn't.
  bool? _coreAsked;

  /// The port the proxy for a phone's localhost links bound ([proxyAt]);
  /// null before it bound one, or with none.
  int? _proxyPort;

  /// Whether the gateway has connected since the server started: from
  /// then on, its connection alone says whether the core answers.
  var _connectedOnce = false;

  /// The machine as it is now.
  Machine get machine => _machine;

  /// Starts the loop, the labels' watch and the reads, once what ran out
  /// is read back.
  Future<void> start() async {
    // What was kept begins the kept windows and resets, before any read.
    for (final (kind, id) in _keptOnes) {
      final key = (kind, id);
      final account = subscriptions?.accountWindowsOf(kind, id);
      if (account != null) {
        _accountWindows[key] = {
          for (final window in account)
            if (window.resetsAt case final end? when end.isAfter(_now()))
              _windowEnd(window, end): window,
        };
      }
      if (subscriptions?.windowsOf(kind, id) case final kept?) {
        if (kept.windows.isNotEmpty) {
          _keptWindows[key] = UsageReading(kept.at, kept.windows);
          final named = [
            for (final window in kept.windows)
              if (window.kind == UsageWindowKind.model)
                window.readAt ?? kept.at,
          ];
          _modelsAt[key] = named.isEmpty
              ? kept.at
              : named.reduce((newest, at) => at.isAfter(newest) ? at : newest);
        }
        _keptSent[key] = _encoded(kept, accountWindows: account);
        if (id == null) _resetsRead(kind, kept);
      }
    }
    try {
      for (final kept in await limits?.load(_now()) ?? <SubscriptionLimit>[]) {
        if (!_hasRoom(kept.vendor)) continue;
        _keepOut(kept.id!, kept);
      }
    } on Object catch (error) {
      _log('could not read back what ran out: $error');
    }
    await _readLoginPlan();
    for (final terminal in gateway.terminals.values) {
      _takeLimits(terminal);
    }
    if (gateway.synced && !_synced.isCompleted) _synced.complete();
    // A terminal that goes leaves its reading: it was the newest then.
    _labels = gateway.changes.listen((change) {
      if (change is HcResync && !_synced.isCompleted) _synced.complete();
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
    // Whether hc's core answers, as the foot says it (S232).
    _connected = gateway.connectedChanges.listen((_) => unawaited(_tick()));
    // The reads with no message a server before left, stopped as hc shows
    // them; those of this one alone run (S223).
    tokenReads?.start();
    _looks = tokenReads?.changes.listen((_) => unawaited(_tick()));
    // A subscription added or removed changes Providers' rows, and one
    // added is read with no message (S223), or under its login file, its
    // week and its tier (S411).
    _subscriptionChanges = subscriptions?.changes.listen((_) {
      unawaited(_tick());
      unawaited(Future.wait(_readIdle(unread: true)));
      unawaited(Future.wait(_readLoginsUnread()));
    });
    if (accounts != null || tokenReads != null) {
      _accountsTimer = Timer.periodic(accountsEvery, (_) {
        for (final AgentProgram(kind: vendor) in agentPrograms) {
          if (_runs(vendor) || (holdsLimit?.call(vendor) ?? false)) {
            unawaited(_readAccount(vendor));
          }
        }
        // A subscription a usage limit holds out is read with no message
        // too, at most once each half hour (TokenReads.every): its chats'
        // status lines end no wait (S539, answer 1 B).
        unawaited(Future.wait(_readHeldOut()));
        unawaited(_askAgain());
      });
    }
    _started = true;
    unawaited(_askAgain());
    await _tick(turn: true);
    await _startLoop();
  }

  /// Stops the loop, the watch and the reads, and ends the streams.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (!_synced.isCompleted) _synced.complete();
    if (!_firstRead.isCompleted) _firstRead.complete();
    _restart?.cancel();
    _timer?.cancel();
    _accountsTimer?.cancel();
    _process?.kill();
    await _labels?.cancel();
    await _connected?.cancel();
    await _subscriptionChanges?.cancel();
    await _looks?.cancel();
    await tokenReads?.close();
    await accounts?.close();
    await _changes.close();
    await _roomChanges.close();
    await _subscriptionReads.close();
  }

  /// Each reading a chat's status line gave of one of the subscriptions
  /// other than Main (S222; PlanQuestions), as it's kept, the newest of
  /// that subscription's: those the start reads first, then each newer
  /// one.
  Stream<SubscriptionRead> get subscriptionReads => _subscriptionReads.stream;

  /// Reads Main's plan from its login ([loginPlan]), keeping the last one
  /// read when a read fails.
  Future<void> _readLoginPlan() async {
    final read = loginPlan;
    if (read == null) return;
    try {
      _mainPlan = await read() ?? _mainPlan;
    } on Object catch (error) {
      // Its type alone: the file holds the owner's own details.
      _log('could not read the login\'s plan (${error.runtimeType})');
    }
  }

  /// Reads each vendor's account now, as Providers opens, and sends the
  /// machine once each is read or failed: a read already under way is
  /// waited for rather than run again. Each subscription no chat runs on,
  /// or that's out, is read with no message too ([tokenReads], S223,
  /// S663), unless its read is under way, which it waits for, or ended
  /// within the minute ([TokenReads.again]), its windows taken as its
  /// terminal labels them: returns once each of those reads ended too, the
  /// machine sent with their ends (S663).
  Future<void> readProviders() => Future.wait([
    _askAgain(),
    for (final AgentProgram(:kind) in agentPrograms) _readAccount(kind),
    _readLoginPlan().then((_) => _tick()),
    Future.wait(_readIdle(unread: false, asked: true)).then((_) => _tick()),
  ]);

  /// Asks again of each token its login hasn't confirmed yet (S779;
  /// Subscriptions.askAgain), as the server starts, on the accounts' timer
  /// and as Providers opens, until it answers.
  Future<void> _askAgain() async => subscriptions?.askAgain();

  /// As the server starts (S223, in place of L226's turn): once hc gave
  /// its terminals, however long that takes, reads with no message each
  /// subscription no chat runs on whose windows none of the app's
  /// terminals labelled, nor a server before kept (S315). Completes once
  /// each read ended, or the machine closed before hc answered.
  Future<void> readUnread() async {
    if (tokenReads == null) return;
    await _synced.future;
    await Future.wait(_readIdle(unread: true));
  }

  /// Reads with no message each subscription no chat runs on ([tokenReads];
  /// S223), and each a usage limit holds out ([_heldOut]; S539), with
  /// [unread], only one whose windows none are known of; with [asked], as
  /// Providers opens, each that has no room too (S663), as
  /// [TokenReads.read]'s `asked` holds it back: each read under way.
  ///
  /// None before hc gave its terminals: a read asked then can only fail,
  /// and one still ending as hc came up had the start's own read dropped
  /// for it, its subscription unread until Providers opened (L576). What
  /// the start finds unread then, one added meanwhile too, it reads itself
  /// ([readUnread]).
  List<Future<void>> _readIdle({required bool unread, bool asked = false}) {
    final reads = tokenReads;
    if (reads == null || _closed || !_synced.isCompleted) return const [];
    final chats = _chatsOn(tokenAgent);
    final now = _now().toUtc();
    return [
      for (final row
          in subscriptions?.of(tokenAgent) ?? const <AgentSubscription>[])
        if (((chats[row.id] ?? 0) == 0 ||
                _heldOut(row.id!) ||
                (asked && _roomAt(tokenAgent, row.id, now).until != null)) &&
            !(unread && _subscribedOf(tokenAgent, row.id) != null))
          reads.read(row.id!, asked: asked),
    ];
  }

  /// Reads with no message each subscription a usage limit holds out now
  /// ([_heldOut]; S539, answer 1 B), its chats running on it or not: the
  /// read its wait ends on before its forecast, Ruddr's own of its
  /// account. Each read under way.
  List<Future<void>> _readHeldOut() {
    final reads = tokenReads;
    if (reads == null || _closed) return const [];
    return [
      for (final row
          in subscriptions?.of(tokenAgent) ?? const <AgentSubscription>[])
        if (_heldOut(row.id!)) reads.read(row.id!),
    ];
  }

  /// Whether a usage limit a chat met on [tokenAgent]'s subscription [id]
  /// still holds it out before the reset it named, as its report keeps it
  /// ([_reports]).
  bool _heldOut(int id) {
    final now = _now().toUtc();
    return _reports.values.any(
      (report) =>
          report.vendor == tokenAgent &&
          report.subscriptionId == id &&
          now.isBefore(report.until),
    );
  }

  /// Reset now (machine.md, Providers): has [vendor] use one of its
  /// account's resets (AgentCan.resets), as Codex does, then sends the
  /// machine with the account read again, its windows started over and
  /// one reset fewer: a reading of its windows started over, which ends
  /// the wait of each chat its usage limit holds (S394, S539; [changes]).
  ///
  /// Throws [AgentException] `invalid` when the account holds no reset, or
  /// has no window to reset, so none was used, and for an agent with no
  /// resets; `unavailable` when there is no such agent here or its program
  /// fails.
  Future<void> resetUsage(AgentKind vendor) async {
    final program = programOf(vendor);
    final name = program?.name ?? 'its agent';
    final reader = accounts;
    if (reader == null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: '$name isn\'t on $yourPc',
      );
    }
    if (!agentCan(vendor, AgentCan.resets)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$name\'s account holds no resets',
      );
    }
    final UsageReset outcome;
    try {
      final (reset, reading) = await reader.reset(vendor);
      outcome = reset;
      // None when its read again failed, which the reset logged.
      if (reading != null) _accountRead(vendor, reading);
    } on AccountException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        '$name\'s account couldn\'t be reset: ${error.message}',
        says: '$name didn\'t answer. Try again.',
      );
    }
    await _tick();
    switch (outcome) {
      case UsageReset.reset:
        return;
      case UsageReset.noneLeft:
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '$name\'s account has no resets left',
        );
      case UsageReset.nothingToReset:
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '$name has no window to reset now: no reset was used',
        );
    }
  }

  /// Whether one of the app's chats' agents of [vendor] runs.
  bool _runs(AgentKind vendor) => gateway.terminals.values.any(
    (terminal) => _chatRuns(terminal, vendor),
  );

  /// Reads [vendor]'s account, unless a read of it is under way, and each
  /// of its subscriptions' under its login file (S319; [_readLogin]), and
  /// sends the machine if it changed.
  Future<void> _readAccount(AgentKind vendor) {
    final reader = accounts;
    if (reader == null || _closed) return Future.value();
    return _accountReads[vendor] ??= () async {
      try {
        await Future.wait([
          () async {
            try {
              _accountRead(vendor, await reader.read(vendor));
            } on AccountException catch (error) {
              // Its other sources' windows stand, and its row says why
              // (S285) and when (S286).
              _readFailures[vendor] = (why: error.message, at: _now().toUtc());
            }
          }(),
          for (final row
              in subscriptions?.of(vendor) ?? const <AgentSubscription>[])
            if (row.loginFile != null) _readLogin(vendor, row, tick: false),
        ]);
      } finally {
        unawaited(_accountReads.remove(vendor));
      }
      await _tick();
    }();
  }

  /// Reads each subscription's account under its login file that wasn't
  /// read yet ([_readLogin]), as one just added (S411; grok-subs/p2 A: its
  /// week is read as it's added).
  List<Future<void>> _readLoginsUnread() => [
    for (final AgentProgram(:kind, :credentialIsFile) in agentPrograms)
      if (credentialIsFile)
        for (final row
            in subscriptions?.of(kind) ?? const <AgentSubscription>[])
          if (row.loginFile != null && !_loginsRead.contains(row.id))
            _readLogin(kind, row),
  ];

  /// Reads [vendor]'s subscription [row]'s account under its login file
  /// (S319; AccountReads.readLogin), as Grok's `usage` reads its month
  /// under `GROK_AUTH_PATH`, unless a read of it is under way, and, with
  /// [tick], sends the machine if it changed. One that fails is logged,
  /// and its windows read before stand.
  Future<void> _readLogin(
    AgentKind vendor,
    AgentSubscription row, {
    bool tick = true,
  }) {
    final reader = accounts;
    final file = row.loginFile;
    final id = row.id!;
    if (reader == null || file == null || _closed) return Future.value();
    return _loginReads[id] ??= () async {
      try {
        final reading = await reader.readLogin(vendor, file);
        if (reading != null) {
          _loginsRead.add(id);
          _windowsRead(vendor, id, reading, account: true);
        }
      } on AccountException catch (error) {
        _log('${row.name}\'s account couldn\'t be read: ${error.message}');
      } finally {
        unawaited(_loginReads.remove(id));
      }
      if (tick) await _tick();
    }();
  }

  /// Takes a read of [vendor]'s account that worked, its own or Reset
  /// now's: it clears the account's failure, why and when (S285, S286),
  /// and takes [reading], when it holds one, into Main's kept windows
  /// ([_windowsRead]) and its kept resets ([_resetsRead]).
  void _accountRead(AgentKind vendor, UsageReading? reading) {
    _readFailures.remove(vendor);
    if (reading == null) return;
    _windowsRead(vendor, null, reading, account: true);
    _resetsRead(vendor, reading);
  }

  /// Takes [reading] into [vendor]'s subscription [id]'s kept windows,
  /// Main's for null (S403; [_keptWindows]), in two parts, each by its own
  /// time, as a Main's resets are (S381): its windows, and its models' own
  /// weeks, which only an account names now ([_modelsAt]). One with no
  /// window leaves both as they are (S381 round 5's ruling). Its windows
  /// pass when newer than the kept ones. Its models' own weeks pass when
  /// it names some, or is an [account]'s, which names them all, none
  /// included, and is newer than when they were last named: so a line hc
  /// gives again after a restart never brings back a week a newer read
  /// left out. On a tie, a status line's or a file's leaves the kept, as
  /// what showed, over a line hc gives again with the same time (S315),
  /// and an account's, read just now, passes, as its read again after
  /// Reset now does. Windows that name no plan, as a Codex rollout's
  /// from its answers' headers, keep the plan the kept ones named: a turn
  /// never changes its login's plan, which Codex's own status keeps as
  /// well (A449's round 1; 0.180's `usage_notice.rs`).
  void _windowsRead(
    AgentKind vendor,
    int? id,
    UsageReading reading, {
    bool account = false,
  }) {
    if (reading.windows.isEmpty) return;
    if (id == null) _mainRead.add(vendor);
    final key = (vendor, id);
    if (account) _ownReadOf(key, reading);
    final kept = _keptWindows[key];
    bool newer(DateTime? at) =>
        at == null ||
        (account ? !at.isAfter(reading.at) : reading.at.isAfter(at));
    bool ofModel(UsageWindow window) => window.kind == UsageWindowKind.model;
    final models = reading.windows.where(ofModel).toList();
    final windows = kept == null || newer(kept.at);
    final named = (account || models.isNotEmpty) && newer(_modelsAt[key]);
    if (!windows && !named) return;
    if (named) _modelsAt[key] = reading.at;
    final plan = kept?.windows.map((each) => each.plan).nonNulls.firstOrNull;
    UsageWindow planned(UsageWindow window) => _withRestart(
      key,
      window.plan == null && plan != null
          ? window.copyWith(plan: plan)
          : window,
    );

    _keptWindows[key] = UsageReading(windows ? reading.at : kept.at, [
      for (final each in (windows ? reading : kept).windows)
        if (!ofModel(each)) planned(each),
      for (final each
          in named
              ? models
              : kept?.windows.where(ofModel) ?? const <UsageWindow>[])
        planned(each),
    ]);
  }

  static _WindowEnd _windowEnd(UsageWindow window, DateTime end) =>
      (window.kind, window.name, end.toUtc());

  UsageWindow _withRestart((AgentKind, int?) key, UsageWindow window) {
    final end = window.resetsAt;
    final restart = end == null
        ? null
        : _accountWindows[key]?[_windowEnd(window, end)]?.restartedAt;
    return restart == window.restartedAt
        ? window
        : window.copyWith(restartedAt: restart);
  }

  /// Takes [reading], Ruddr's own read of [key]'s account, as the newest
  /// such read ([_ownReads]) unless a later one is kept. Returns whether
  /// it's a later one than that kept.
  bool _ownReadOf((AgentKind, int?) key, UsageReading reading) {
    final kept = _ownReads[key];
    if (kept == null || !kept.at.isAfter(reading.at)) {
      _ownReads[key] = reading;
      _paceReadOf(key, reading);
    }
    return kept == null || reading.at.isAfter(kept.at);
  }

  /// An early reset is a drop between two account readings of the same
  /// window. Keep that time on later readings, including when a chat shows
  /// the first post-reset figure or leaves the window out altogether.
  void _paceReadOf((AgentKind, int?) key, UsageReading reading) {
    final now = _now();
    final history = _accountWindows.putIfAbsent(key, () => {});
    history.removeWhere((id, _) => !id.$3.isAfter(now));
    var restarted = false;
    for (final window in reading.windows) {
      final at = window.readAt ?? reading.at;
      final end = window.resetsAt;
      final used = window.usedPercent;
      if (end == null ||
          !end.isAfter(now) ||
          !end.isAfter(at) ||
          used == null) {
        continue;
      }
      final id = _windowEnd(window, end);
      final previous = history[id];
      final previousAt = previous?.readAt;
      if (previousAt != null && !at.isAfter(previousAt)) continue;
      final before = previous?.usedPercent;
      final reset = before != null && used < before;
      if (reset) restarted = true;
      history[id] = window.copyWith(
        readAt: at,
        restartedAt: reset ? at : previous?.restartedAt,
      );
    }
    // The account response can have started before the chat's displayed
    // reading. Keep the displayed figures and apply the account's reset.
    if (_keptWindows[key] case final shown? when restarted) {
      _keptWindows[key] = UsageReading(shown.at, [
        for (final window in shown.windows) _withRestart(key, window),
      ]);
    }
  }

  /// Takes [reading]'s resets as [vendor]'s ([_keptResets]) when it tells a
  /// count, unless a count told later is kept.
  void _resetsRead(AgentKind vendor, UsageReading reading) {
    if (reading.resetsLeft == null) return;
    final kept = _keptResets[vendor];
    if (kept == null || !kept.resetsReadAt.isAfter(reading.resetsReadAt)) {
      _keptResets[vendor] = reading;
    }
  }

  /// The whole [Machine] now, then at each change.
  Stream<MachineEvent> watch() {
    StreamSubscription<MachineEvent>? changes;
    var cancelled = false;
    late final StreamController<MachineEvent> controller;
    void follow() {
      controller.add(switch (_sleepsAt) {
        final at? => _sleeping(at),
        null => MachineEvent(
          kind: MachineEventKind.reading,
          machine: _machine,
        ),
      });
      changes = _changes.stream.listen(
        controller.add,
        onDone: controller.close,
      );
    }

    controller = StreamController<MachineEvent>(
      onListen: () async {
        _watches++;
        // Its first reading, which the server's start takes as the
        // machine starts: a watch opened before waits for it (S301).
        if (!_firstRead.isCompleted) await _firstRead.future;
        // Who holds what, as it stands now, never as a watch that ended
        // left it (S726).
        await _figuresNow();
        if (cancelled) return;
        if (_closed) {
          await controller.close();
          return;
        }
        follow();
      },
      onCancel: () {
        cancelled = true;
        _watches--;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Takes what the server's start found when it asked hc's core whether
  /// it answers (S301; startup.md): [answered], or null where it couldn't
  /// ask, as with a socket `HC_SOCKET` names. Until the gateway first
  /// connects, the readings say so, never that no core answers before
  /// it's known.
  void coreAsked(bool? answered) {
    _coreAsked = answered;
    unawaited(_tick());
  }

  /// Takes the port the proxy for a phone's localhost links bound (S375;
  /// LocalProxy), or null when it bound none, which the readings name from
  /// then on ([Machine.proxyPort]): the first, the start's, when it's taken
  /// before the machine starts, as the server's start gives it.
  void proxyAt(int? port) {
    _proxyPort = port;
    unawaited(_tick());
  }

  /// Tells each watch that the server is restarting, as it stops (S301;
  /// startup.md, *A planned stop says so*): its streams end next, and the
  /// app keeps what it shows until the server is back. Returns once each
  /// watch's listener was handed it, all its hops being microtasks, so a
  /// stop that follows closes no stream before.
  Future<void> restarting() async {
    if (_closed || _changes.isClosed) return;
    _changes.add(MachineEvent(kind: MachineEventKind.restarting));
    await Future<void>.delayed(Duration.zero);
  }

  /// Starts the loop again once it stopped (S270), as the machine bar's
  /// start asks: at once, its count of failures in a row from none. One
  /// that couldn't run as the server started, or as it was last looked
  /// for, is looked for again first (S287; [WindowsLoop.findAgain]), then
  /// started; while it still can't run, the machine says why as that look
  /// found it, told before this returns. A loop that runs, is starting or
  /// is being looked for is left as it is, and so is one with no way to be
  /// looked for again.
  Future<void> startLoop() async {
    final loop = _loop;
    if (loop == null || _closed || _looping) return;
    if (loop.command == null) {
      final findAgain = loop.findAgain;
      if (findAgain == null) return;
      _looping = true;
      final WindowsLoop found;
      try {
        found = await findAgain();
      } finally {
        _looping = false;
      }
      if (_closed) return;
      _loop = found;
      if (found.command == null) {
        _stopped = found.unavailable;
        await _tick();
        return;
      }
    }
    _restart?.cancel();
    _failures = 0;
    _stopped = null;
    unawaited(_tick());
    await _startLoop();
  }

  Future<void> _startLoop() async {
    final command = _loop?.command;
    if (command == null || _closed || _looping) return;
    _looping = true;
    final Process process;
    try {
      // Its stdin is the server's, beaten on each of its turns while the
      // server runs: the loop ends at its end, or once its beats stop,
      // however the server ends (S547; L485; [script]).
      process = await Process.start(
        command.first,
        command.sublist(1),
        workingDirectory: _loop?.folder,
      );
    } on ProcessException catch (error) {
      _log('the PowerShell loop did not start: ${error.message}');
      _looping = false;
      _failed(error.message);
      return;
    }
    if (_closed) {
      process.kill();
      return;
    }
    _process = process;
    // Its beats till it ends, which is read below.
    final beats = beatOn(process, every: loopBeat);
    var read = false;
    final errors = _Errors();
    final errorsRead = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(errors.add)
        .asFuture<void>()
        .catchError((Object _) {});
    final lines = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((line) {
          final windows = _Windows.read(line, _now().toUtc());
          if (windows == null || _process != process) return;
          _windows = windows;
          read = true;
          unawaited(_tick(line: windows));
        });
    // Its end once its last line and its errors were read, so none comes
    // after it.
    unawaited(
      lines
          .asFuture<void>()
          .catchError((Object _) {})
          .then((_) => errorsRead)
          .then((_) => process.exitCode)
          .then((code) {
            beats.cancel();
            if (_closed) return;
            _log('the PowerShell loop ended with $code');
            _process = null;
            _looping = false;
            _windows = null;
            if (read) {
              // It ran: it starts again, its count of failures from none.
              _failures = 0;
              _again();
              unawaited(_tick());
            } else {
              _failed(errors.words ?? 'PowerShell ended with $code');
            }
          }),
    );
  }

  /// One more of the loop's runs failed, by [why]: it starts again
  /// [restartAfter] later, or, the [stopAfter]th in a row, it stops, and
  /// the machine says why.
  void _failed(String why) {
    if (_closed) return;
    _failures++;
    if (_failures >= stopAfter) {
      _stopped = why;
      _log(
        'the PowerShell loop stopped after $_failures failures in a row: '
        '$why',
      );
    } else {
      _again();
    }
    unawaited(_tick());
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
  /// keeps that turn's. None before [start] reads: its read is the first,
  /// once what it reads back is read, which takes what was asked before
  /// (S301, S375; startup.md, *A server restart is invisible unless it
  /// fails*).
  Future<void> _tick({bool turn = false, _Windows? line}) => !_started
      ? _ticking
      : _ticking = _ticking.then(
          (_) => _read(turn: turn || line != null, line: line),
        );

  /// Whether [start] has read back what ran out and your plan, and reads
  /// the machine from then on ([_tick]).
  var _started = false;

  Future<void> _ticking = Future.value();

  /// How many watch the machine ([watch]).
  var _watches = 0;

  /// The system's figures and who holds what, as last read; none before the
  /// first, nor once a reading went by with no one watching: they'd be old.
  MachineFigures? _figures;

  /// The reading that brings [_figures] back for a watch, while it's under
  /// way.
  Future<void>? _bringingBack;

  /// Reads [_figures] where there are none.
  Future<void> _figuresNow() async {
    if (_figures != null || _closed) return;
    await (_bringingBack ??= _tick().whenComplete(() => _bringingBack = null));
  }

  /// Reads [_figures] again, with [windows]' line where the system is
  /// inside Windows, while someone watches; the last stand when what reads
  /// them gave none.
  Future<void> _readFigures(_Windows? windows, {required bool turn}) async {
    if (_watches == 0) {
      _figures = null;
      return;
    }
    // The first after a while with none is a turn, which the next counts the
    // CPU from.
    final startsOver = _figures == null;
    final agents = {
      for (final terminal in gateway.terminals.values)
        if ((terminal.live, terminal.pid, chatIdOf(terminal)) case (
          true,
          final pid?,
          final chatId?,
        ) when isAgentOf(chatId, terminal.address))
          pid: chatId,
    };
    final MachineKnown(:unitOf, :lands, :languageServers, :reviews) = known();
    // As the disk is, at most once a minute: it looks at every open file.
    final now = _now();
    final countedAt = _watchersCountedAt;
    final counts = countedAt == null || now.difference(countedAt) >= diskEvery;
    if (counts) _watchersCountedAt = now;
    final figures = await processes.read(
      MachineAsk(
        turn: turn || startsOver,
        startsOver: startsOver,
        agents: agents,
        units: {for (final chatId in agents.values) chatId: ?unitOf(chatId)},
        lands: lands,
        languageServers: languageServers,
        reviews: reviews,
        server: serverPid,
        hc: _hc,
        inVm: vm != null,
        appName: appName,
        windows: windows == null
            ? null
            : WindowsFigures(
                cpus: windows.cpus,
                cpu: windows.cpu,
                inUse: windows.inUse,
                vm: windows.vm,
                holders: windows.holders,
              ),
        countsWatchers: counts,
      ),
    );
    _figures = figures ?? _figures;
    if (counts && figures != null) _fileWatchers = figures.fileWatchers;
  }

  Future<void> _read({required bool turn, _Windows? line}) async {
    final inVm = vm != null;
    if (inVm) {
      await _readDisk();
    } else {
      await _readMainDisk();
    }
    await _readHc();
    await _readFiles();
    final windows = inVm ? (line ?? _windows) : null;
    // What the image holds, for the very line whose figures this reading
    // takes, so its drive's free space and the image's never come from two
    // lines (S332).
    await _readImage(windows);
    await _readFigures(windows, turn: turn);
    if (_closed) return;
    _readLeft(windows);
    final figures = _figures;
    final now = _now().toUtc();
    // Each agent's subscriptions, for one that has them (S383), Claude's
    // and Grok's.
    final subscribed = {
      for (final program in agentPrograms)
        if (_subscribes(program))
          program.kind: _subscriptionsAt(program.kind, now),
    };
    _keep();
    // Each agent's windows: the subscription's its new chats start on, for
    // one that has them; else its own. Each carries that subscription, so
    // the app never takes one's for another's (S411; S383 round 3).
    final startsNew = {
      for (final AgentProgram(:kind) in agentPrograms)
        kind: subscribed[kind]
            ?.firstWhere((each) => each.startsNew ?? false)
            .id,
    };
    final readings = {
      for (final AgentProgram(:kind) in agentPrograms)
        kind: _windowsOf(kind, startsNew[kind]),
    };
    final coreAnswers = _coreAnswers();
    final drive = windows?.mainDrive;
    final machine = Machine(
      at: inVm ? windows?.at : (figures?.read ?? false ? now : null),
      cpu: inVm ? windows?.cpu : figures?.systemCpu,
      ramTotal: inVm ? windows?.total : figures?.memoryTotal,
      ramUsed: figures?.used,
      windowsRamUsed: windows?.inUse,
      wslHolds: windows?.vm,
      wslUses: inVm ? figures?.uses : null,
      diskTotal: inVm ? drive?.total : _mainDisk?.total,
      diskFree: inVm ? drive?.free : _mainDisk?.free,
      diskName: inVm ? drive?.name : (_mainDisk == null ? null : diskName),
      diskUnread: drive == null ? windows?.mainName : null,
      windowsDrive: windows?.besideMain,
      wslDiskHolds: drive == null ? null : _imageHolds,
      wslDiskUses: inVm ? _diskUsed : null,
      fileWatchers: switch (_fileWatchers) {
        (:final held, :final most) when held * 10 >= most * 9 =>
          AccountWatchers(
            held: held,
            most: most,
          ),
        _ => null,
      },
      remaining: [
        for (final AgentProgram(:kind) in agentPrograms)
          for (final window in readings[kind]?.windows ?? <UsageWindow>[])
            _asOf(window, now).copyWith(subscriptionId: startsNew[kind]),
      ],
      providers: [
        for (final program in agentPrograms)
          ?_providerOf(
            program,
            readings[program.kind],
            subscribed[program.kind],
          ),
      ],
      missing: [..._missing, ?grokGap?.call()],
      adding: adds?.adding,
      signedOut: signIns?.signedOut,
      signIns: signIns?.answers,
      signingIn: signIns?.signingIn,
      signInWays: signIns?.signInWays,
      host: host,
      name: name,
      os: inVm ? windows?.os : os,
      vm: vm,
      holders: figures?.holders,
      coreAnswers: coreAnswers,
      coreFailure: coreAnswers == false ? core?.failure : null,
      wslDistro: wslDistro,
      windowsStopped: _stopped,
      proxyPort: _proxyPort,
      diskTrouble: troubles?.now,
      awake: awake?.call(),
    );
    _tellRoom();
    _send(machine);
    if (!_firstRead.isCompleted && _whole(windows)) _firstRead.complete();
  }

  /// Sends [machine] to each watch, unless it's as the last sent.
  void _send(Machine machine) {
    final encoded = jsonEncode(machine.toJson());
    if (encoded == _sent) return;
    _sent = encoded;
    _machine = machine;
    if (_changes.isClosed || _sleepsAt != null) return;
    _changes.add(
      MachineEvent(kind: MachineEventKind.reading, machine: machine),
    );
  }

  /// What the server can't find on this machine now: [adds]' [missing],
  /// else the start's.
  List<MachineGap> get _missing => adds?.missing ?? missing;

  /// Whether a reading with Windows' figures [windows] is whole, as the
  /// first one sent must be (S301; startup.md, *A figure not read yet
  /// keeps the app's last one*): off a VM, any; in one, once Windows' loop
  /// gave a line, or once there's no loop to give one, as it can't run or
  /// stopped trying. Either way, once [signIns] read which agents are
  /// signed out (S580): null there is an older server's alone
  /// (first-minutes-wire.md), on which the app leaves its first minutes.
  bool _whole(_Windows? windows) =>
      (vm == null ||
          windows != null ||
          _loop?.command == null ||
          _stopped != null) &&
      (signIns?.readOnce ?? true);

  /// Whether hc's core answers, as the readings say it (S301): the
  /// gateway's connection once it has connected; before, what the start's
  /// ask found, unknown before it asked.
  bool? _coreAnswers() {
    if (gateway.connected) {
      _connectedOnce = true;
      core?.answered();
    }
    return _connectedOnce ? gateway.connected : _coreAsked;
  }

  /// The subscription a new chat of [vendor]'s on [model] starts on now
  /// (S203, S319; p1 A, limits/p2 A): the first with room, its week, its
  /// five hours and [model]'s own week where its account gives one, by
  /// the name that week goes by, as Fable (S500), in the order chats take
  /// them ([resetFirst]), the one whose week resets first; Main when none
  /// has, and Main for an agent that takes none. Its id; null for Main. With another kept and no window of
  /// Main's known, as when the server just started with no chat of its, or
  /// a read before answered none, its account is read first, a read under
  /// way waited for, and so is each login file's of its not read yet
  /// ([_knowRooms]): its room decides. One that answers none, or fails,
  /// leaves it as having room.
  Future<int?> startsOn(AgentKind vendor, {String? model}) async {
    if (!LaunchRecipe.takesCredential(vendor)) return null;
    await _knowRooms(vendor);
    return _startsAt(vendor, _now().toUtc(), model: model);
  }

  /// The subscription a new chat of [vendor]'s on [model] starts on at
  /// [now] ([startsOn]): the first with room in the order chats take them,
  /// the one whose week resets first (limits/p2 A), one whose token isn't
  /// confirmed yet left out (S779; [Room.confirmed]); Main, of id null, when
  /// none has.
  int? _startsAt(AgentKind vendor, DateTime now, {String? model}) => _roomsAt(
    vendor,
    now,
    model: model,
  ).where((room) => room.confirmed && room.hasRoom).firstOrNull?.id;

  /// Reads [vendor]'s account, or waits for the read under way, while
  /// another of its subscriptions is kept and no window of Main's was read
  /// since the server started: its room decides where a chat goes, never
  /// what a server before kept of it (S315), which may have run out since;
  /// and each of its subscriptions' login files not read yet (S319).
  Future<void> _knowRooms(AgentKind vendor) async {
    final rows = subscriptions?.of(vendor) ?? const <AgentSubscription>[];
    if (rows.isEmpty) return;
    await Future.wait([
      if (!_mainRead.contains(vendor)) _readAccount(vendor),
      for (final row in rows)
        if (row.loginFile != null && !_loginsRead.contains(row.id))
          _readLogin(vendor, row),
    ]);
  }

  /// [vendor]'s subscriptions' room, one [SubscriptionRoom] for each agent
  /// whose windows it reads ([_hasRoom]), Main's alone for one that takes
  /// no subscription, as Antigravity (S640); null for one it reads none of.
  @override
  SubscriptionRoom? of(AgentKind vendor) =>
      _hasRoom(vendor) ? _rooms[vendor] ??= _AgentRoom(this, vendor) : null;
  final _rooms = <AgentKind, _AgentRoom>{};

  /// Whether [vendor]'s limits go through its subscriptions' room: an
  /// agent whose windows the machine reads, by its account
  /// (AgentProgram.account), whatever subscriptions it takes, one with
  /// Main alone as one with several (S640; other-agents.md, *The
  /// contract*).
  static bool _hasRoom(AgentKind vendor) => programOf(vendor)?.account != null;

  /// [vendor]'s subscription a chat on [id] launches on: the one that
  /// stands for it (Subscriptions.standingFor; S391).
  int? _keptOf(AgentKind vendor, int? id) =>
      subscriptions?.standingFor(vendor, id)?.id;

  /// The name of [vendor]'s subscription [id], as the one that stands for
  /// it names it (S391): Main's for null, and for one removed that none
  /// took up.
  String _nameOf(AgentKind vendor, int? id) =>
      subscriptions?.standingFor(vendor, id)?.name ?? Subscriptions.main;

  Future<LimitReport> _ranOut(
    AgentKind vendor,
    int? id,
    UsageWindowKind? window,
    DateTime until, {
    required int? chatId,
    required DateTime at,
    LimitReport? report,
    String? model,
  }) async {
    final limit = SubscriptionLimit(
      id: report != null && report > 0 ? report : null,
      vendor: vendor,
      subscriptionId: id,
      chatId: chatId,
      window: window,
      model: window == UsageWindowKind.model ? model : null,
      until: until.toUtc(),
      at: at.toUtc(),
    );
    final kept = await _kept(limit, report);
    final key = kept?.id ?? report ?? --_unkept;
    _keepOut(key, kept ?? limit);
    _tellRoom();
    unawaited(_tick());
    return key;
  }

  /// [limit] as [limits] kept it, its row's id given; null when there's
  /// no store, when it couldn't keep it, or for [report], one it never
  /// kept.
  Future<SubscriptionLimit?> _kept(
    SubscriptionLimit limit,
    LimitReport? report,
  ) async {
    final store = limits;
    if (store == null || (report != null && report < 0)) return null;
    try {
      return await store.keep(limit);
    } on Object catch (error) {
      _log(
        'could not keep what ran out of '
        '${_nameOf(limit.vendor, limit.subscriptionId)}: $error',
      );
      return null;
    }
  }

  /// Keeps [limit] as report [report], in place of what it kept before;
  /// those past go.
  void _keepOut(LimitReport report, SubscriptionLimit limit) {
    final now = _now().toUtc();
    _reports
      ..removeWhere((_, kept) => !now.isBefore(kept.until))
      ..[report] = limit;
  }

  /// Until when [vendor]'s subscription [id] holds a chat of [model] out
  /// now, all of it, its week, its five hours and [model]'s own week
  /// ([_outOf]): as its windows read it alone, or, with [kept], as the
  /// limits its chats met keep it too, but those of [except], each by its
  /// report (S640); null while none does.
  DateTime? _resetOf(
    AgentKind vendor,
    int? id, {
    String? model,
    bool kept = false,
    Set<LimitReport> except = const {},
  }) {
    final now = _now().toUtc();
    return [
      for (final kind in [
        UsageWindowKind.week,
        UsageWindowKind.fiveHours,
        null,
        if (model != null) UsageWindowKind.model,
      ])
        _outOf(vendor, id, kind, now, kept: kept, model: model, except: except),
    ].nonNulls.fold<DateTime?>(
      null,
      (latest, at) => latest == null || at.isAfter(latest) ? at : latest,
    );
  }

  DateTime? _windowResetOf(AgentKind vendor, int? id, UsageWindowKind window) =>
      [
        for (final each
            in _subscribedOf(vendor, id)?.windows ?? const <UsageWindow>[])
          if (each.kind == window) ?each.resetsAt,
      ].firstOrNull;

  /// Which of [vendor]'s subscription [id]'s windows resets at
  /// [resetsAt], as its windows read them: its week, else its five hours,
  /// else [model]'s own week (S500; the coordinator's answer to S500's
  /// question, by S219's ruling 3); null for none.
  UsageWindowKind? _windowOf(
    AgentKind vendor,
    int? id,
    DateTime? resetsAt, {
    String? model,
  }) {
    if (resetsAt == null) return null;
    final matching = {
      for (final window
          in _subscribedOf(vendor, id)?.windows ?? const <UsageWindow>[])
        if ((_counts(window) || _ownWeekOf(window, model)) &&
            (window.resetsAt?.difference(resetsAt).abs() ?? _limitReset) <
                _limitReset)
          window.kind,
    };
    for (final kind in const [
      UsageWindowKind.week,
      UsageWindowKind.fiveHours,
      UsageWindowKind.model,
    ]) {
      if (matching.contains(kind)) return kind;
    }
    return null;
  }

  /// Whether [window] is [model]'s own week, by the name it goes by
  /// (S500): never without a [model].
  static bool _ownWeekOf(UsageWindow window, String? model) =>
      model != null &&
      window.kind == UsageWindowKind.model &&
      window.name == model;

  /// How far a window's reset may be from the one a limit named and be its
  /// own: they're told in whole seconds, by different lines.
  static const _limitReset = Duration(minutes: 1);

  Future<List<Room>> _roomsOf(AgentKind vendor, {String? model}) async {
    await _knowRooms(vendor);
    return _roomsAt(vendor, _now().toUtc(), model: model);
  }

  /// [vendor]'s subscriptions' room at [now] for a chat of [model] (S500),
  /// in the order chats take them ([resetFirst]; limits/p2 A): what new
  /// chats and a limit's move both read.
  List<Room> _roomsAt(AgentKind vendor, DateTime now, {String? model}) =>
      resetFirst([
        _roomAt(vendor, null, now, model: model),
        for (final row
            in subscriptions?.of(vendor) ?? const <AgentSubscription>[])
          _roomAt(vendor, row.id, now, model: model),
      ]);

  /// [vendor]'s subscription [id]'s room at [now], for a chat of [model],
  /// its own week's name, when given (S500).
  Room _roomAt(AgentKind vendor, int? id, DateTime now, {String? model}) {
    final reading = _subscribedOf(vendor, id);
    final windows = reading?.windows ?? const <UsageWindow>[];
    return Room(
      id: id,
      name: _nameOf(vendor, id),
      model: model,
      modelOutUntil: model == null
          ? null
          : _outOf(vendor, id, UsageWindowKind.model, now, model: model),
      weekOutUntil: _outOf(vendor, id, UsageWindowKind.week, now),
      // A reset passed is a new week's, its reset not known ([_asOf]).
      weekResetsAt: switch (_windowResetOf(vendor, id, UsageWindowKind.week)) {
        final at? when now.isBefore(at) => at,
        _ => null,
      },
      fiveHoursOutUntil: _outOf(vendor, id, UsageWindowKind.fiveHours, now),
      outUntil: _outOf(vendor, id, null, now),
      allOutWindow: programOf(vendor)?.account?.roomWindow ?? RoomWindow.week,
      // Each source leaves the five hours out for an account with none:
      // its status line's label, its account's `rate_limits` and a turn's
      // `unifiedWindows` alike.
      fiveHourWindow: reading == null
          ? null
          : windows.any((window) => window.kind == UsageWindowKind.fiveHours),
      confirmed: subscriptions?.byId(id)?.unconfirmedSince == null,
    );
  }

  /// Until when [vendor]'s subscription [id]'s [kind] window is out at
  /// [now] (S204, S219; the one rule for room, which the switch, new chats
  /// and Providers read alike): the later of what a limit its chat met
  /// keeps of it, with [kept], until its window reads back since that
  /// limit ([_roomAgain]; S539), and its reading's reset while it's
  /// all used; null while it has room. A [kind] of null is all of it: a limit
  /// of no known window, and a window its account says holds all of it out
  /// once used up, as Grok's one window (S319; AccountPart.holdsAllOut). A
  /// [kind] of `model` is [model]'s own week alone, by the name it goes
  /// by, as Fable (S500): another model's own week stands apart. The
  /// limits of [except], by their reports, hold nothing (S640).
  DateTime? _outOf(
    AgentKind vendor,
    int? id,
    UsageWindowKind? kind,
    DateTime now, {
    bool kept = true,
    String? model,
    Set<LimitReport> except = const {},
  }) {
    DateTime? until;
    for (final MapEntry(key: key, value: report)
        in kept
            ? _reports.entries
            : const <MapEntry<int, SubscriptionLimit>>[]) {
      final at = report.until;
      if (!except.contains(key) &&
          report.vendor == vendor &&
          report.subscriptionId == id &&
          report.window == kind &&
          (kind != UsageWindowKind.model || report.model == model) &&
          now.isBefore(at) &&
          // The reset it named is the forecast: its window read back
          // since its limit ends it before then (S539).
          !_roomAgain(
            vendor,
            id,
            kind,
            since: report.at,
            model: report.model,
          ) &&
          (until == null || at.isAfter(until))) {
        until = at;
      }
    }
    final account = programOf(vendor)?.account;
    for (final window
        in _subscribedOf(vendor, id)?.windows ?? const <UsageWindow>[]) {
      final resetsAt = window.resetsAt;
      final holds = switch (kind) {
        null => account?.holdsAllOut(window) ?? false,
        UsageWindowKind.model => _ownWeekOf(window, model),
        _ => window.kind == kind,
      };
      if (holds &&
          (window.usedPercent ?? 0) >= 100 &&
          resetsAt != null &&
          now.isBefore(resetsAt) &&
          (until == null || resetsAt.isAfter(until))) {
        until = resetsAt;
      }
    }
    return until;
  }

  /// Whether [vendor]'s subscription [id]'s [window], Main's for null,
  /// reads back since a usage limit at [since] (S539, round 6's rule;
  /// agents.md, Auto resume): the one test of a limit's window coming back
  /// before its forecast, whatever brought it back, an early reset,
  /// credits, a change of plan or Reset now, on the one reading that can't
  /// be stale: Ruddr's own read of its account after the limit
  /// ([_ownReads]), at the read's own time, each of its windows that hold
  /// it out below 100%. A share a chat's status line or a session file
  /// carries never ends a wait, a new window's included. A [window] of
  /// null is all of it: each of its windows that counts, its week and its
  /// five hours, or holds all of it out, as Grok's
  /// (AccountPart.holdsAllOut); `model` is [model]'s own week alone
  /// (S500). False while no such read holds one of them.
  bool _roomAgain(
    AgentKind vendor,
    int? id,
    UsageWindowKind? window, {
    required DateTime since,
    String? model,
  }) {
    final read = _ownReads[(vendor, id)];
    if (read == null || !read.at.isAfter(since)) return false;
    final account = programOf(vendor)?.account;
    final holding = [
      for (final each in read.windows)
        if (switch (window) {
          null => _counts(each) || (account?.holdsAllOut(each) ?? false),
          UsageWindowKind.model => _ownWeekOf(each, model),
          final kind => each.kind == kind,
        })
          each,
    ];
    return holding.isNotEmpty &&
        holding.every((each) => (each.usedPercent ?? 0) < 100);
  }

  /// [SubscriptionRoom.roomAgain] for [vendor]'s subscription [id] (S640):
  /// all of it read back since [since] ([_roomAgain]), and [model]'s own
  /// week too where Ruddr's own read gives one (S500). A limit on
  /// [model]'s own week, its [window], ends only on a read that gives that
  /// week: one without it says nothing of it, as Claude's status line
  /// gives no model's week.
  bool _hasRoomAgain(
    AgentKind vendor,
    int? id, {
    required UsageWindowKind? window,
    required DateTime since,
    String? model,
  }) {
    if (!_roomAgain(vendor, id, null, since: since)) return false;
    final read = _ownReads[(vendor, id)];
    final ownWeek =
        model != null &&
        (read?.windows.any((each) => _ownWeekOf(each, model)) ?? false);
    if (!ownWeek) return window != UsageWindowKind.model;
    return _roomAgain(
      vendor,
      id,
      UsageWindowKind.model,
      since: since,
      model: model,
    );
  }

  @override
  Stream<void> get changes => _roomChanges.stream;

  /// The names of [vendor]'s models whose own weeks its subscriptions'
  /// readings or the limits kept name (S500), in their order.
  Set<String> _ownWeeksOf(AgentKind vendor) => {
    for (final MapEntry(key: (kind, _), value: reading) in _keptWindows.entries)
      if (kind == vendor)
        for (final window in reading.windows)
          if (window.kind == UsageWindowKind.model) ?window.name,
    for (final report in _reports.values)
      if (report.vendor == vendor && report.window == UsageWindowKind.model)
        ?report.model,
  };

  /// Tells [changes] when any agent's subscription's room differs from the
  /// last told, or the order chats take them in does ([_roomsAt];
  /// limits/p2 A): a wait for one of them is decided by that order too, so
  /// a week's reset read that puts another first decides it again. Each
  /// model's room counts too, for each model whose own week its readings
  /// or its limits name (S500). Each of Ruddr's own reads of an account
  /// tells itself, whatever reading its windows are kept from
  /// ([_ownReads]): a limit's wait reads it (SubscriptionRoom.roomAgain;
  /// S539), so a read of Codex's account begun before a session file's
  /// newer line still ends its wait at once.
  void _tellRoom() {
    if (_roomChanges.isClosed) return;
    final now = _now().toUtc();
    final sign = [
      for (final AgentProgram(:kind) in agentPrograms)
        if (_hasRoom(kind))
          for (final model in [null, ..._ownWeeksOf(kind)])
            ..._roomsAt(kind, now, model: model),
      for (final MapEntry(key: (kind, id), value: read) in _ownReads.entries)
        '${kind.name} ${id ?? 'main'} read ${_encoded(read)}',
    ].join(';');
    if (sign == _roomSent) return;
    _roomSent = sign;
    _roomChanges.add(null);
  }

  /// [vendor]'s windows on subscription [id], Main's for null, as kept
  /// (S403; [_keptWindows]): what was kept before this start (S315, S381),
  /// with each reading since taken in as it came ([_windowsRead]), its
  /// status lines', its chats' or its reads' with no message (S223), its
  /// sessions' files' and its account's for Main, and its login file's
  /// account's for another (S319). Null for none.
  UsageReading? _windowsOf(AgentKind vendor, int? id) =>
      _keptWindows[(vendor, id)];

  /// Keeps each agent's subscriptions' windows that changed since they
  /// were last kept (S315, S381), each Main's among them, with its record
  /// ([Subscriptions.keepWindows]): what a restart reads back. Main's
  /// carries its account's resets with when they were read, apart from
  /// its windows', which may come from an older source, as a resumed
  /// chat's rollout; and is kept for them alone too, as Codex's account
  /// can tell its resets with no window.
  void _keep() {
    final kept = subscriptions;
    if (kept == null) return;
    for (final (kind, id) in _keptOnes) {
      final windows = _subscribedOf(kind, id);
      final resets = id == null ? _keptResets[kind] : null;
      final at = windows?.at ?? resets?.resetsReadAt;
      if (at == null) continue;
      final reading = UsageReading(
        at,
        windows?.windows ?? const [],
        resetsLeft: resets?.resetsLeft,
        firstResetExpiresAt: resets?.firstResetExpiresAt,
        resetsReadAt: resets?.resetsReadAt,
      );
      final key = (kind, id);
      final account = _accountWindows[key]?.values.toList();
      final encoded = _encoded(reading, accountWindows: account);
      if (_keptSent[key] == encoded) continue;
      _keptSent[key] = encoded;
      unawaited(
        kept.keepWindows(kind, id, reading, accountWindows: account).catchError(
          (Object error) {
            _log('could not keep ${_nameOf(kind, id)}\'s windows: $error');
          },
        ),
      );
    }
  }

  /// [reading] as one text: when it was read, its windows, and its
  /// account's resets with when they were read.
  static String _encoded(
    UsageReading reading, {
    List<UsageWindow>? accountWindows,
  }) => jsonEncode([
    reading.at.toIso8601String(),
    reading.windows,
    reading.resetsLeft,
    reading.firstResetExpiresAt?.toUtc().toIso8601String(),
    if (reading.resetsLeft != null)
      reading.resetsReadAt.toUtc().toIso8601String(),
    ?accountWindows,
  ]);

  /// The windows of [vendor]'s subscription [id], Main's for null.
  UsageReading? _subscribedOf(AgentKind vendor, int? id) =>
      _windowsOf(vendor, id);

  /// Whether [program]'s subscriptions show (S383): every agent's that
  /// takes them ([takesSubscriptions]), as Claude's and Grok's, while the
  /// store is kept.
  bool _subscribes(AgentProgram program) =>
      takesSubscriptions(program.kind) && subscriptions != null;

  /// [program]'s row in Providers, with its [reading]: its subscriptions'
  /// [rows] for an agent that has them ([_subscribes]), tokens' as
  /// Claude's, login files' apart as Grok's (S383;
  /// ProviderReading.loginSubscriptions), and its account's resets for one
  /// that has them, as Codex's, with when the first expires (S363), as
  /// kept, before this start too (S381; [_keptResets]); and how its usage
  /// stands (S285): not on this machine when its start didn't find its
  /// command, else failed, with why and when (S286), while its account's
  /// last read failed, else read once it has windows or resets. None while
  /// it has neither windows, subscriptions, resets nor a state: not read
  /// yet.
  ProviderReading? _providerOf(
    AgentProgram program,
    UsageReading? reading,
    List<ProviderSubscription>? rows,
  ) {
    final subscribes = rows != null;
    final account = program.can.contains(AgentCan.resets)
        ? _keptResets[program.kind]
        : null;
    final resets = account?.resetsLeft;
    final readAt =
        reading?.at ?? (resets == null ? null : account?.resetsReadAt);
    final command = Tool.of(program).name;
    final failure = _readFailures[program.kind];
    final state = _missing.any((gap) => gap.what == command)
        ? ProviderReadState.notHere
        : failure != null
        ? ProviderReadState.failed
        : readAt != null
        ? ProviderReadState.read
        : null;
    if (state == null && !subscribes) return null;
    return ProviderReading(
      vendor: program.kind,
      readAt: readAt,
      subscriptions: program.can.contains(AgentCan.subscriptions) ? rows : null,
      loginSubscriptions: program.can.contains(AgentCan.loginSubscriptions)
          ? rows
          : null,
      resetsLeft: resets,
      firstResetExpiresAt: account?.firstResetExpiresAt,
      state: state,
      failure: state == ProviderReadState.failed ? failure?.why : null,
      failedAt: state == ProviderReadState.failed ? failure?.at : null,
      // Those Claude refused after they were added (S779), which nothing
      // runs on.
      refusedSubscriptions: switch (subscriptions?.refusedOf(program.kind)) {
        final refused? when refused.isNotEmpty => [
          for (final row in refused)
            ProviderSubscription(
              id: row.id,
              name: row.name,
              plan: row.plan,
              refusedWith: row.refusedWith,
            ),
        ],
        _ => null,
      },
    );
  }

  /// [vendor]'s subscriptions as of [now], Main first, then the others in
  /// the order they were added: each one's windows, its chats, its
  /// token's end, until when it's out of its week and of each model's own
  /// (S500, A378), and whether new chats start on it ([startsOn]). Main
  /// alone without [subscriptions].
  List<ProviderSubscription> _subscriptionsAt(AgentKind vendor, DateTime now) {
    final chats = _chatsOn(vendor);
    ProviderSubscription rowOf(
      int? id,
      String name,
      DateTime? tokenEndsAt,
      SubscriptionPlan? plan, {
      DateTime? unconfirmedSince,
    }) {
      final reading = _subscribedOf(vendor, id);
      final room = _roomAt(vendor, id, now);
      return ProviderSubscription(
        id: id,
        name: name,
        // Each carrying the subscription it was read of (S383 round 3).
        windows: [
          for (final window in reading?.windows ?? const <UsageWindow>[])
            _asOf(window, now).copyWith(subscriptionId: id),
        ],
        readAt: reading?.at,
        chats: chats[id] ?? 0,
        tokenEndsAt: tokenEndsAt,
        outUntil: room.until,
        weekOutUntil: room.weekBack,
        weekOutWindow: room.weekOutWindow,
        // Each model's own week as its new chats' room reads it (S500,
        // A378), a token's that no reading reports included.
        modelsOutUntil: {
          for (final model in _ownWeeksOf(vendor))
            model: ?_roomAt(vendor, id, now, model: model).modelOutUntil,
        },
        startsNew: false,
        plan: plan,
        // Ruddr's look at it with no message (S663): one under way, and
        // the last one's end, while it brought no windows newer than these,
        // or while it brought some (L660).
        lookingSince: id == null ? null : tokenReads?.lookingSince(id),
        lookedAt: switch (id == null ? null : tokenReads?.lookedBare(id)) {
          final at? when reading == null || at.isAfter(reading.at) => at,
          _ => null,
        },
        unconfirmedSince: unconfirmedSince,
        broughtAt: id == null ? null : tokenReads?.lookedWell(id),
      );
    }

    final made = [
      rowOf(
        null,
        Subscriptions.main,
        null,
        vendor == tokenAgent ? _mainPlan : null,
      ),
      for (final row
          in subscriptions?.of(vendor) ?? const <AgentSubscription>[])
        rowOf(
          row.id,
          row.name,
          row.tokenEndsAt,
          row.plan,
          unconfirmedSince: row.unconfirmedSince,
        ),
    ];
    // The first with room in the order chats take them, the one whose week
    // resets first (limits/p2 A); Main, of id null, when none has.
    final first = _startsAt(vendor, now);
    final starts = max(0, made.indexWhere((each) => each.id == first));
    made[starts] = made[starts].copyWith(startsNew: true);
    return made;
  }

  /// How many of the app's chats of [vendor]'s run on each of its
  /// subscriptions now, by its id, Main's under null: each live terminal of
  /// a chat, never a read's with no message (S223).
  Map<int?, int> _chatsOn(AgentKind vendor) {
    final chats = <int?, int>{};
    for (final terminal in gateway.terminals.values) {
      if (!_chatRuns(terminal, vendor)) continue;
      final on = int.tryParse(
        terminal.labels[LaunchRecipe.subscriptionLabel] ?? '',
      );
      chats[on] = (chats[on] ?? 0) + 1;
    }
    return chats;
  }

  /// Whether [terminal] is a live chat's agent of [vendor]: a read with no
  /// message is no chat's (S223).
  bool _chatRuns(HcTerminal terminal, AgentKind vendor) =>
      terminal.live &&
      terminal.labels['ruddr.agent'] == vendor.name &&
      switch (chatIdOf(terminal)) {
        final chatId? => isAgentOf(chatId, terminal.address),
        null => false,
      };

  /// Whether [window] counts toward every chat's room: a week or five
  /// hours; a model's own week counts for its model's chats alone
  /// ([_ownWeekOf]; S500).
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
      plan: window.plan,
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

  /// The account's file watchers as last counted (S972), and when; none before
  /// the first, and where the system gives no number of them.
  ({int held, int most})? _fileWatchers;
  DateTime? _watchersCountedAt;

  /// The machine's own main disk off a VM, from [mainDisk]'s last reading,
  /// taken when [_diskReadAt] says; null before the first, or for a
  /// reading that failed.
  MainDisk? _mainDisk;

  /// What WSL's disk image holds of the drive it's on, as the loop's line
  /// [_imageLine] named it; null for none named, or one that couldn't be
  /// read.
  int? _imageHolds;

  /// The loop's line [_imageHolds] was read for.
  _Windows? _imageLine;

  /// Reads what WSL's disk image holds once for each of the loop's lines,
  /// [windows], by the first reading of the machine that takes that line's
  /// figures, after the rest it reads, so each reading with a line's
  /// figures holds that line's image too.
  Future<void> _readImage(_Windows? windows) async {
    if (windows == null || identical(windows, _imageLine)) return;
    _imageLine = windows;
    _imageHolds = await _heldBy(windows.image);
  }

  /// The image last read, its path as Windows names it and as WSL reaches
  /// it, so a name is turned once.
  ({String windows, String path})? _image;

  /// What the file Windows names [image] holds on its drive (S332): the
  /// blocks it takes, as [Du] measures a file, through WSL's mount of that
  /// drive ([WslDistro.pathOf]). A trimmed image is a sparse file, whose
  /// length stays what it grew to while the trim frees its blocks, so its
  /// blocks are what it holds. Null for no [image], one WSL can't reach,
  /// or one `du` can't read.
  Future<int?> _heldBy(String? image) async {
    if (image == null) return null;
    final known = _image;
    final path = known != null && known.windows == image
        ? known.path
        : await WslDistro.pathOf(image);
    if (path == null) return null;
    _image = (windows: image, path: path);
    try {
      return await _du.sizeOf(path);
    } on ProcessException {
      return null;
    }
  }

  late final _du = Du(within: diskWithin);

  /// Reads [mainDisk] again once [diskEvery] passed since its last
  /// reading.
  Future<void> _readMainDisk() async {
    final now = _now();
    final last = _diskReadAt;
    if (last != null && now.difference(last) < diskEvery) return;
    _diskReadAt = now;
    _mainDisk = await mainDisk();
  }

  /// Reads [df] again once [diskEvery] passed since its last reading.
  Future<void> _readDisk() async {
    final now = _now();
    final last = _diskReadAt;
    if (last != null && now.difference(last) < diskEvery) return;
    _diskReadAt = now;
    try {
      final result = await Starts.here.run(
        df.first,
        df.sublist(1),
        within: diskWithin,
      );
      final lines = '${result.stdout}'.trim().split('\n');
      _diskUsed = result.exitCode == 0 ? int.tryParse(lines.last.trim()) : null;
    } on ProcessException {
      _diskUsed = null;
    }
  }

  /// Takes [terminal]'s windows, as its agent reads its limits label
  /// (AgentProgram.usageOfLimits), into its subscription's kept ones
  /// ([_windowsRead]) when they are newer than its terminals' last
  /// (S203), a chat's or a read's with no message (S223), and tells
  /// [subscriptionReads] of one other than Main's (S222). Returns whether
  /// they were, or were a newer read of Ruddr's own ([_ownReads]).
  bool _takeLimits(HcTerminal terminal) {
    final program = programLabelled(terminal.labels);
    final reading = program?.usageOfLimits(terminal.labels[limitsLabel]);
    if (program == null || reading == null) return false;
    final on = int.tryParse(
      terminal.labels[LaunchRecipe.subscriptionLabel] ?? '',
    );
    // A subscription's read with no message is Ruddr's own read of its
    // account (S223, S539): its terminal runs for that read alone. It's
    // kept as that though a chat's status line drew later figures since
    // it began, as an account's read is (S640): a limit's wait reads it.
    final own =
        terminal.labels[LaunchRecipe.readLabel] != null &&
        _ownReadOf((program.kind, on), reading);
    final kept = _labelled[program.kind]?[on];
    if (kept != null && !reading.at.isAfter(kept.at)) return own;
    (_labelled[program.kind] ??= {})[on] = reading;
    _windowsRead(program.kind, on, reading);
    if (on != null &&
        program.kind == tokenAgent &&
        !_subscriptionReads.isClosed) {
      _subscriptionReads.add((
        subscriptionId: on,
        chatId: int.tryParse(terminal.labels[LaunchRecipe.chatLabel] ?? ''),
        reading: reading,
      ));
    }
    return true;
  }

  /// Reads each agent's windows from its sessions' files
  /// (AgentProgram.usageFilesIn), the app's own agents' of it among them,
  /// and takes what each gave into its Main's kept ones ([_windowsRead]),
  /// while Main is its only subscription, and has been
  /// ([Subscriptions.hadBesidesMain]; S572 and its round 1): a session's
  /// file names no account, as Codex's rollout doesn't, and every
  /// subscription's sessions are one folder's, so its newest is whichever
  /// ran last, a removed one's included. Each subscription's windows come
  /// from its own account then, Main's too.
  Future<void> _readFiles() async {
    for (final MapEntry(key: vendor, value: files) in _files.entries) {
      if (subscriptions?.hadBesidesMain(vendor) ?? false) continue;
      final reading = await files.read([
        // A resumed session writes to its first day's folder, however old.
        for (final terminal in gateway.terminals.values)
          if (terminal.labels['ruddr.agent'] == vendor.name)
            ?terminal.labels['ruddr.transcript'],
      ]);
      if (reading != null) _windowsRead(vendor, null, reading);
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
    required this.image,
    required this.imageDriveFree,
    required this.imageDriveTotal,
    required this.cpus,
    required this.os,
    required this.holders,
  });

  final DateTime at;
  final double cpu;
  final int total;
  final int available;

  /// Its RAM in use.
  int get inUse => total - available;
  final int vm;

  /// C:'s size and free space, in bytes.
  final int diskTotal;
  final int diskFree;

  /// WSL's disk image, its path as Windows names it, such as
  /// `C:\WSL\Ubuntu\ext4.vhdx`; null for none found.
  final String? image;

  /// What the drive [image] is on has free, and its size, in bytes; null for
  /// no image, or a drive that couldn't be read.
  final int? imageDriveFree;
  final int? imageDriveTotal;

  /// Windows' own drive.
  MachineDrive get _own =>
      MachineDrive(name: _ownName, total: diskTotal, free: diskFree);
  static const _ownName = 'C:';

  static final _drive = RegExp('^[A-Za-z]:');

  /// The main disk's name (S920): that of the drive your agents' work stands
  /// on, the one [image] is on, as "L:"; Windows' own for an [image] there,
  /// or one that names no drive.
  String get mainName =>
      _drive.stringMatch(image ?? '')?.toUpperCase() ?? _ownName;

  /// The main disk (S920), as [mainName] says which; null for one that
  /// couldn't be read.
  MachineDrive? get mainDrive =>
      switch ((mainName, imageDriveTotal, imageDriveFree)) {
        (_ownName, _, _) => _own,
        (final name, final total?, final free?) => MachineDrive(
          name: name,
          total: total,
          free: free,
        ),
        _ => null,
      };

  /// Windows' own drive, where the main disk is another; null where it's
  /// that one (S920).
  MachineDrive? get besideMain => mainName == _ownName ? null : _own;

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
      image: switch (json['image']) {
        final String path when path.isNotEmpty => path,
        _ => null,
      },
      imageDriveFree: whole('imageDriveFree'),
      imageDriveTotal: whole('imageDriveTotal'),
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

/// What a run of the loop wrote to its errors, its last lines kept (S270):
/// an error that ends the loop writes its words alone ([MachineService.
/// errorTrap]); one before the loop runs, as Windows' refusal of the
/// script, comes in PowerShell's own form, its words then its details,
/// each `+ ` a line.
/// Windows' PowerShell loop, as the server's start made it (S270;
/// [MachineService.defaultLoop]): the command line it runs and the folder
/// it runs in, Windows' drive C:, where a WSL folder would be a UNC path
/// PowerShell warns of; or, with no command, why it can't run, which the
/// machine says from its start ([Machine.windowsStopped]), and how to look
/// for it again.
final class WindowsLoop {
  const WindowsLoop(List<String> this.command, {this.folder})
    : unavailable = null,
      findAgain = null;

  const WindowsLoop.unavailable(String this.unavailable, {this.findAgain})
    : command = null,
      folder = null;

  final List<String>? command;
  final String? folder;
  final String? unavailable;

  /// Looks for the loop again, as the machine bar's start asks once the
  /// cause is gone, such as Windows' drive back (S287): [MachineService.
  /// defaultLoop] as it was asked; null for no way to.
  final Future<WindowsLoop> Function()? findAgain;
}

final class _Errors {
  final _lines = <String>[];

  void add(String line) {
    _lines.add(line);
    if (_lines.length > 40) _lines.removeAt(0);
  }

  /// Its words: its lines but their details and blanks, trimmed, joined
  /// by a space; null for none.
  String? get words {
    final words = [
      for (final line in _lines)
        if (line.trim() case final kept
            when kept.isNotEmpty && !kept.startsWith('+'))
          kept,
    ].join(' ');
    return words.isEmpty ? null : words;
  }
}

/// One agent's subscriptions' room (S319; SubscriptionRooms), as its
/// [machine] reads it, its windows, limits and names its [vendor]'s alone.
final class _AgentRoom implements SubscriptionRoom {
  _AgentRoom(this.machine, this.vendor);

  final MachineService machine;
  final AgentKind vendor;

  @override
  int? keptOf(int? id) => machine._keptOf(vendor, id);

  @override
  String nameOf(int? id) => machine._nameOf(vendor, id);

  @override
  Future<LimitReport> ranOut(
    int? id,
    UsageWindowKind? window,
    DateTime until, {
    required int? chatId,
    required DateTime at,
    LimitReport? report,
    String? model,
  }) => machine._ranOut(
    vendor,
    id,
    window,
    until,
    chatId: chatId,
    at: at,
    report: report,
    model: model,
  );

  @override
  DateTime? resetOf(int? id, {String? model}) =>
      machine._resetOf(vendor, id, model: model);

  @override
  DateTime? windowResetOf(int? id, UsageWindowKind window) =>
      machine._windowResetOf(vendor, id, window);

  @override
  UsageWindowKind? windowOf(int? id, DateTime? resetsAt, {String? model}) =>
      machine._windowOf(vendor, id, resetsAt, model: model);

  @override
  Future<List<Room>> rooms({String? model}) =>
      machine._roomsOf(vendor, model: model);

  @override
  Room roomOf(int? id, {String? model}) =>
      machine._roomAt(vendor, id, machine._now().toUtc(), model: model);

  @override
  DateTime? heldUntil(
    int? id, {
    String? model,
    Set<LimitReport> guesses = const {},
  }) => machine._resetOf(
    vendor,
    id,
    model: model,
    kept: true,
    except: guesses,
  );

  @override
  bool roomAgain(
    int? id, {
    required UsageWindowKind? window,
    required DateTime since,
    String? model,
  }) => machine._hasRoomAgain(
    vendor,
    id,
    window: window,
    since: since,
    model: model,
  );
}
