/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../machine/account_watchers.dart' as _ixfiwous;
import '../machine/agent_sign_in.dart' as _iiiek3cw;
import '../machine/agent_sign_in_way.dart' as _i5758cut;
import '../machine/disk_trouble.dart' as _ildqwbkd;
import '../machine/machine_adding.dart' as _ifa2uqkt;
import '../machine/machine_awake.dart' as _iiy8rt1h;
import '../machine/machine_drive.dart' as _ieumx7tc;
import '../machine/machine_gap.dart' as _itqw3mvr;
import '../machine/machine_holder.dart' as _ifhearcp;
import '../machine/provider_reading.dart' as _i2o193py;
import '../machine/usage_window.dart' as _iig8yivk;

/// The machine's figures and each vendor's remaining (SPEC §23; shell.md,
/// The status bar, RAM as really used, Only the main disk), as
/// `machine.watch` sends them. A figure no source gave is null: Windows'
/// without the PowerShell loop, WSL's without /proc/meminfo, its disk's
/// without its image found or df.
abstract class Machine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Machine._({
    this.at,
    this.cpu,
    this.ramTotal,
    this.ramUsed,
    this.windowsRamUsed,
    this.wslHolds,
    this.wslUses,
    this.diskTotal,
    this.diskFree,
    this.diskName,
    this.diskUnread,
    this.windowsDrive,
    this.wslDiskHolds,
    this.wslDiskUses,
    this.remaining,
    this.providers,
    this.missing,
    this.adding,
    this.signedOut,
    this.signIns,
    this.signingIn,
    this.signInWays,
    this.host,
    this.name,
    this.os,
    this.vm,
    this.holders,
    this.coreAnswers,
    this.coreFailure,
    this.wslDistro,
    this.windowsStopped,
    this.proxyPort,
    this.diskTrouble,
    this.awake,
    this.fileWatchers,
  });

  factory Machine({
    DateTime? at,
    double? cpu,
    int? ramTotal,
    int? ramUsed,
    int? windowsRamUsed,
    int? wslHolds,
    int? wslUses,
    int? diskTotal,
    int? diskFree,
    String? diskName,
    String? diskUnread,
    _ieumx7tc.MachineDrive? windowsDrive,
    int? wslDiskHolds,
    int? wslDiskUses,
    List<_iig8yivk.UsageWindow>? remaining,
    List<_i2o193py.ProviderReading>? providers,
    List<_itqw3mvr.MachineGap>? missing,
    _ifa2uqkt.MachineAdding? adding,
    List<_i36msw6e.AgentKind>? signedOut,
    List<_iiiek3cw.AgentSignIn>? signIns,
    _i36msw6e.AgentKind? signingIn,
    List<_i5758cut.AgentSignInWay>? signInWays,
    String? host,
    String? name,
    String? os,
    String? vm,
    List<_ifhearcp.MachineHolder>? holders,
    bool? coreAnswers,
    String? coreFailure,
    String? wslDistro,
    String? windowsStopped,
    int? proxyPort,
    _ildqwbkd.DiskTrouble? diskTrouble,
    _iiy8rt1h.MachineAwake? awake,
    _ixfiwous.AccountWatchers? fileWatchers,
  }) = _MachineImpl;

  factory Machine.fromJson(Map<String, dynamic> jsonSerialization) {
    return Machine(
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      cpu: (jsonSerialization['cpu'] as num?)?.toDouble(),
      ramTotal: jsonSerialization['ramTotal'] as int?,
      ramUsed: jsonSerialization['ramUsed'] as int?,
      windowsRamUsed: jsonSerialization['windowsRamUsed'] as int?,
      wslHolds: jsonSerialization['wslHolds'] as int?,
      wslUses: jsonSerialization['wslUses'] as int?,
      diskTotal: jsonSerialization['diskTotal'] as int?,
      diskFree: jsonSerialization['diskFree'] as int?,
      diskName: jsonSerialization['diskName'] as String?,
      diskUnread: jsonSerialization['diskUnread'] as String?,
      windowsDrive: jsonSerialization['windowsDrive'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ieumx7tc.MachineDrive>(
              jsonSerialization['windowsDrive'],
            ),
      wslDiskHolds: jsonSerialization['wslDiskHolds'] as int?,
      wslDiskUses: jsonSerialization['wslDiskUses'] as int?,
      remaining: jsonSerialization['remaining'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iig8yivk.UsageWindow>>(
              jsonSerialization['remaining'],
            ),
      providers: jsonSerialization['providers'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i2o193py.ProviderReading>>(
              jsonSerialization['providers'],
            ),
      missing: jsonSerialization['missing'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_itqw3mvr.MachineGap>>(
              jsonSerialization['missing'],
            ),
      adding: jsonSerialization['adding'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ifa2uqkt.MachineAdding>(
              jsonSerialization['adding'],
            ),
      signedOut: jsonSerialization['signedOut'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i36msw6e.AgentKind>>(
              jsonSerialization['signedOut'],
            ),
      signIns: jsonSerialization['signIns'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iiiek3cw.AgentSignIn>>(
              jsonSerialization['signIns'],
            ),
      signingIn: jsonSerialization['signingIn'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['signingIn'] as String),
            ),
      signInWays: jsonSerialization['signInWays'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i5758cut.AgentSignInWay>>(
              jsonSerialization['signInWays'],
            ),
      host: jsonSerialization['host'] as String?,
      name: jsonSerialization['name'] as String?,
      os: jsonSerialization['os'] as String?,
      vm: jsonSerialization['vm'] as String?,
      holders: jsonSerialization['holders'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ifhearcp.MachineHolder>>(
              jsonSerialization['holders'],
            ),
      coreAnswers: jsonSerialization['coreAnswers'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['coreAnswers']),
      coreFailure: jsonSerialization['coreFailure'] as String?,
      wslDistro: jsonSerialization['wslDistro'] as String?,
      windowsStopped: jsonSerialization['windowsStopped'] as String?,
      proxyPort: jsonSerialization['proxyPort'] as int?,
      diskTrouble: jsonSerialization['diskTrouble'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ildqwbkd.DiskTrouble>(
              jsonSerialization['diskTrouble'],
            ),
      awake: jsonSerialization['awake'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iiy8rt1h.MachineAwake>(
              jsonSerialization['awake'],
            ),
      fileWatchers: jsonSerialization['fileWatchers'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ixfiwous.AccountWatchers>(
              jsonSerialization['fileWatchers'],
            ),
    );
  }

  /// When Windows' figures were last read.
  DateTime? at;

  /// Windows' CPU in use, in percent: busy time, as Process Explorer shows
  /// it.
  double? cpu;

  /// Windows' RAM, in bytes.
  int? ramTotal;

  /// RAM really used: Windows' figure less what WSL's VM holds beyond
  /// WSL's own use, in bytes.
  int? ramUsed;

  /// Windows' own figure, in use with all of WSL's VM, in bytes.
  int? windowsRamUsed;

  /// What WSL's VM holds of Windows' RAM, in bytes.
  int? wslHolds;

  /// What WSL itself uses, its cache aside, in bytes.
  int? wslUses;

  /// The main disk's size, in bytes: where WSL runs inside Windows, that of
  /// the drive your agents' work stands on, the one WSL's disk image is on
  /// (S920), C: while none is known, as the loop reads it; else the
  /// machine's own, the Mac's data volume or Linux's `/`, read at most once
  /// a minute (S271).
  int? diskTotal;

  /// The main disk's free space, in bytes, as [diskTotal] reads it.
  int? diskFree;

  /// The main disk's name, as its system names it (S271): "C:" where WSL
  /// runs inside Windows, or the drive WSL's disk image is on, "L:" (S920);
  /// the Mac's volume, such as "Macintosh HD"; "/" on Linux; null while
  /// its figures aren't read.
  String? diskName;

  /// The main disk's name while it can't be read, inside Windows (S920):
  /// [diskName], [diskTotal], [diskFree] and [wslDiskHolds] are all null
  /// then, as an app keeps its last reading of a figure that's null, and
  /// one from before S920 would say another drive's under this name. Null
  /// while it's read, or none is, and from a server before S920.
  String? diskUnread;

  /// Windows' own drive, C:, where the main disk is another (S920): all
  /// that's used on it is Windows' and its apps'. Null where the main disk
  /// is Windows' own, while Windows' figures aren't read, off Windows, and
  /// from a server before S920.
  _ieumx7tc.MachineDrive? windowsDrive;

  /// What WSL's disk image (its distro's `ext4.vhdx`) holds of the main
  /// disk: the blocks its file takes there, in bytes (S65), never its
  /// length (S332).
  /// Freeing space inside frees none of them until a trim does, on an
  /// image set sparse, or compacting it from Windows does.
  int? wslDiskHolds;

  /// What WSL's disk uses inside: df's Used for `/`, in bytes, read at
  /// most once a minute.
  int? wslDiskUses;

  /// Each vendor's windows, as last read.
  List<_iig8yivk.UsageWindow>? remaining;

  /// Each vendor's last reading, one for each vendor with windows (S145).
  List<_i2o193py.ProviderReading>? providers;

  /// What this machine lacks (S137), each with what that turns off, in
  /// words: what the server couldn't find at its start, and Cursor's SDK
  /// while it isn't here (S575); empty when it has all.
  /// What Ruddr adds while it runs leaves it at once (S580; startup.md,
  /// The first minutes), with no restart.
  List<_itqw3mvr.MachineGap>? missing;

  /// What Ruddr is adding now with its maker's own installer, hc or an
  /// agent, or couldn't add (S580; startup.md, The first minutes): null
  /// while it adds nothing, and from a server before S580.
  _ifa2uqkt.MachineAdding? adding;

  /// For an app from before S864 alone, whose place [signIns] takes: the
  /// agents found here not known to be in their own login (S580; startup.md,
  /// The first minutes), each leaving once it reads in. Null before the first
  /// read, and from a server before S580.
  List<_i36msw6e.AgentKind>? signedOut;

  /// Whether each agent found here is signed in to its own login (S864), in
  /// its three answers. An app goes by it alone, and by [signedOut] on a
  /// server from before it. Null before the first read, and from such a
  /// server.
  List<_iiiek3cw.AgentSignIn>? signIns;

  /// The agent whose sign-in waits in your browser (S580;
  /// `machine.signInAgent`): null while none does, and from a server
  /// before S580.
  _i36msw6e.AgentKind? signingIn;

  /// The kinds of account each agent in [signedOut] signs in with, for an
  /// agent that takes more than one, in its own login's order (S580;
  /// `machine.signInAgent`'s `way`): Grok Build's Cursor account and Grok
  /// account. An agent with one way isn't in it. Null from a server
  /// before S580.
  List<_i5758cut.AgentSignInWay>? signInWays;

  /// The machine's name, as the network knows it (S143; machine.md, Its
  /// head).
  String? host;

  /// What a phone calls this PC (S448; phone.md, On your own Wi-Fi): the
  /// name you gave it (`machine.rename`), else [host]. Null from a server
  /// before S448.
  String? name;

  /// Its system, by name and version: "Windows 11" where WSL runs inside
  /// Windows, read by the loop, "Ubuntu 24.04" or "macOS 27"; null for
  /// one not read.
  String? os;

  /// The VM the server runs in, "WSL" inside Windows; null on a machine of
  /// its own, which has no held group and no WSL figures.
  String? vm;

  /// Who holds the machine's memory and CPU, read with each of its lines
  /// (S143): each agent, Ruddr's parts, the rest, and WSL's cache; null
  /// where the system's processes can't be read.
  List<_ifhearcp.MachineHolder>? holders;

  /// Whether hc's core answers the server (S232; startup.md): its gateway
  /// connected to it and given its terminals, told as the core goes and
  /// comes. Before the gateway first connects, what the server's start
  /// found when it asked the core, and null before it asked: unknown,
  /// never false for a core no one asked yet (S301). Null from a server
  /// before S232.
  bool? coreAnswers;

  /// Why the server's last start of hc's core failed (L554; startup.md,
  /// The first minutes), in its words, while [coreAnswers] is false: its
  /// own at its start, one that follows hc's add, or one you asked
  /// (`machine.startCore`). Null once the core answers, with no start that
  /// failed, and from a server before L554.
  String? coreFailure;

  /// The WSL distro the server runs in, as WSL names it (S250; startup.md,
  /// The app, on Windows): the one the Windows app starts WSL in, kept by
  /// the app for while the server is down. The server's one reading of it
  /// (S141), which a review's and a file's views name too. Null off WSL, as
  /// on a Mac or Linux, and from a server before S250.
  String? wslDistro;

  /// Why the PowerShell loop that reads Windows' figures stopped (S270;
  /// platform.md, Windows with WSL): after three runs in a row that ended
  /// before a line or didn't start, its last error's words, PowerShell's
  /// own or its start's, until `machine.startLoop` starts it again. Null
  /// while it runs or starts again, off Windows, and from a server before
  /// S270.
  String? windowsStopped;

  /// The port of the server's proxy for a phone's localhost links (S375;
  /// SPEC §14), on 127.0.0.1, where Tailscale forwards it on the tailnet
  /// as raw TCP once you set it: the phone's web view sends its requests
  /// for localhost there, at the server's tailnet name, and the app sees
  /// that it answers before it loads one. Null with none: a development
  /// run's without the setting, one whose port was taken, and from a
  /// server before S375.
  int? proxyPort;

  /// What's wrong with your PC's disk (S749; loading.md, A disk that takes
  /// no writes): it takes no writes, full or not, or the drive your agents'
  /// work stands on has 10 GB left at most. Told as it begins and as it's
  /// over, from the server's memory. Null while nothing is, and from a
  /// server before S749.
  _ildqwbkd.DiskTrouble? diskTrouble;

  /// What keeps this computer awake, and why (S892; machine.md, Awake while
  /// your agents work), told as it changes. Null from a server before S892.
  _iiy8rt1h.MachineAwake? awake;

  /// The account's file watchers while they're nearly gone (S972; machine.md):
  /// from nine in ten of those Linux lets it have. Null while there's room, on
  /// a system that gives no number of them, as a Mac, and from a server before
  /// S972.
  _ixfiwous.AccountWatchers? fileWatchers;

  /// Returns a shallow copy of this [Machine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Machine copyWith({
    DateTime? at = const _isc.$UndefinedDateTime(),
    double? cpu,
    int? ramTotal,
    int? ramUsed,
    int? windowsRamUsed,
    int? wslHolds,
    int? wslUses,
    int? diskTotal,
    int? diskFree,
    String? diskName,
    String? diskUnread,
    _ieumx7tc.MachineDrive? windowsDrive =
        const _UndefinedMachine$windowsDrive(),
    int? wslDiskHolds,
    int? wslDiskUses,
    List<_iig8yivk.UsageWindow>? remaining =
        const _isc.$UndefinedList<_iig8yivk.UsageWindow>(),
    List<_i2o193py.ProviderReading>? providers =
        const _isc.$UndefinedList<_i2o193py.ProviderReading>(),
    List<_itqw3mvr.MachineGap>? missing =
        const _isc.$UndefinedList<_itqw3mvr.MachineGap>(),
    _ifa2uqkt.MachineAdding? adding = const _UndefinedMachine$adding(),
    List<_i36msw6e.AgentKind>? signedOut =
        const _isc.$UndefinedList<_i36msw6e.AgentKind>(),
    List<_iiiek3cw.AgentSignIn>? signIns =
        const _isc.$UndefinedList<_iiiek3cw.AgentSignIn>(),
    _i36msw6e.AgentKind? signingIn,
    List<_i5758cut.AgentSignInWay>? signInWays =
        const _isc.$UndefinedList<_i5758cut.AgentSignInWay>(),
    String? host,
    String? name,
    String? os,
    String? vm,
    List<_ifhearcp.MachineHolder>? holders =
        const _isc.$UndefinedList<_ifhearcp.MachineHolder>(),
    bool? coreAnswers,
    String? coreFailure,
    String? wslDistro,
    String? windowsStopped,
    int? proxyPort,
    _ildqwbkd.DiskTrouble? diskTrouble = const _UndefinedMachine$diskTrouble(),
    _iiy8rt1h.MachineAwake? awake = const _UndefinedMachine$awake(),
    _ixfiwous.AccountWatchers? fileWatchers =
        const _UndefinedMachine$fileWatchers(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Machine',
      if (at != null) 'at': at?.toJson(),
      if (cpu != null) 'cpu': cpu,
      if (ramTotal != null) 'ramTotal': ramTotal,
      if (ramUsed != null) 'ramUsed': ramUsed,
      if (windowsRamUsed != null) 'windowsRamUsed': windowsRamUsed,
      if (wslHolds != null) 'wslHolds': wslHolds,
      if (wslUses != null) 'wslUses': wslUses,
      if (diskTotal != null) 'diskTotal': diskTotal,
      if (diskFree != null) 'diskFree': diskFree,
      if (diskName != null) 'diskName': diskName,
      if (diskUnread != null) 'diskUnread': diskUnread,
      if (windowsDrive != null) 'windowsDrive': windowsDrive?.toJson(),
      if (wslDiskHolds != null) 'wslDiskHolds': wslDiskHolds,
      if (wslDiskUses != null) 'wslDiskUses': wslDiskUses,
      if (remaining != null)
        'remaining': remaining?.toJson(valueToJson: (v) => v.toJson()),
      if (providers != null)
        'providers': providers?.toJson(valueToJson: (v) => v.toJson()),
      if (missing != null)
        'missing': missing?.toJson(valueToJson: (v) => v.toJson()),
      if (adding != null) 'adding': adding?.toJson(),
      if (signedOut != null)
        'signedOut': signedOut?.toJson(valueToJson: (v) => v.toJson()),
      if (signIns != null)
        'signIns': signIns?.toJson(valueToJson: (v) => v.toJson()),
      if (signingIn != null) 'signingIn': signingIn?.toJson(),
      if (signInWays != null)
        'signInWays': signInWays?.toJson(valueToJson: (v) => v.toJson()),
      if (host != null) 'host': host,
      if (name != null) 'name': name,
      if (os != null) 'os': os,
      if (vm != null) 'vm': vm,
      if (holders != null)
        'holders': holders?.toJson(valueToJson: (v) => v.toJson()),
      if (coreAnswers != null) 'coreAnswers': coreAnswers,
      if (coreFailure != null) 'coreFailure': coreFailure,
      if (wslDistro != null) 'wslDistro': wslDistro,
      if (windowsStopped != null) 'windowsStopped': windowsStopped,
      if (proxyPort != null) 'proxyPort': proxyPort,
      if (diskTrouble != null) 'diskTrouble': diskTrouble?.toJson(),
      if (awake != null) 'awake': awake?.toJson(),
      if (fileWatchers != null) 'fileWatchers': fileWatchers?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Machine',
      if (at != null) 'at': at?.toJson(),
      if (cpu != null) 'cpu': cpu,
      if (ramTotal != null) 'ramTotal': ramTotal,
      if (ramUsed != null) 'ramUsed': ramUsed,
      if (windowsRamUsed != null) 'windowsRamUsed': windowsRamUsed,
      if (wslHolds != null) 'wslHolds': wslHolds,
      if (wslUses != null) 'wslUses': wslUses,
      if (diskTotal != null) 'diskTotal': diskTotal,
      if (diskFree != null) 'diskFree': diskFree,
      if (diskName != null) 'diskName': diskName,
      if (diskUnread != null) 'diskUnread': diskUnread,
      if (windowsDrive != null)
        'windowsDrive': windowsDrive?.toJsonForProtocol(),
      if (wslDiskHolds != null) 'wslDiskHolds': wslDiskHolds,
      if (wslDiskUses != null) 'wslDiskUses': wslDiskUses,
      if (remaining != null)
        'remaining': remaining?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (providers != null)
        'providers': providers?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (missing != null)
        'missing': missing?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (adding != null) 'adding': adding?.toJsonForProtocol(),
      if (signedOut != null)
        'signedOut': signedOut?.toJson(valueToJson: (v) => v.toJson()),
      if (signIns != null)
        'signIns': signIns?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (signingIn != null) 'signingIn': signingIn?.toJson(),
      if (signInWays != null)
        'signInWays': signInWays?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (host != null) 'host': host,
      if (name != null) 'name': name,
      if (os != null) 'os': os,
      if (vm != null) 'vm': vm,
      if (holders != null)
        'holders': holders?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (coreAnswers != null) 'coreAnswers': coreAnswers,
      if (coreFailure != null) 'coreFailure': coreFailure,
      if (wslDistro != null) 'wslDistro': wslDistro,
      if (windowsStopped != null) 'windowsStopped': windowsStopped,
      if (proxyPort != null) 'proxyPort': proxyPort,
      if (diskTrouble != null) 'diskTrouble': diskTrouble?.toJsonForProtocol(),
      if (awake != null) 'awake': awake?.toJsonForProtocol(),
      if (fileWatchers != null)
        'fileWatchers': fileWatchers?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedMachine$windowsDrive extends _isc.UndefinedSentinel
    implements _ieumx7tc.MachineDrive {
  const _UndefinedMachine$windowsDrive();
}

class _UndefinedMachine$adding extends _isc.UndefinedSentinel
    implements _ifa2uqkt.MachineAdding {
  const _UndefinedMachine$adding();
}

class _UndefinedMachine$diskTrouble extends _isc.UndefinedSentinel
    implements _ildqwbkd.DiskTrouble {
  const _UndefinedMachine$diskTrouble();
}

class _UndefinedMachine$awake extends _isc.UndefinedSentinel
    implements _iiy8rt1h.MachineAwake {
  const _UndefinedMachine$awake();
}

class _UndefinedMachine$fileWatchers extends _isc.UndefinedSentinel
    implements _ixfiwous.AccountWatchers {
  const _UndefinedMachine$fileWatchers();
}

class _MachineImpl extends Machine {
  _MachineImpl({
    DateTime? at,
    double? cpu,
    int? ramTotal,
    int? ramUsed,
    int? windowsRamUsed,
    int? wslHolds,
    int? wslUses,
    int? diskTotal,
    int? diskFree,
    String? diskName,
    String? diskUnread,
    _ieumx7tc.MachineDrive? windowsDrive,
    int? wslDiskHolds,
    int? wslDiskUses,
    List<_iig8yivk.UsageWindow>? remaining,
    List<_i2o193py.ProviderReading>? providers,
    List<_itqw3mvr.MachineGap>? missing,
    _ifa2uqkt.MachineAdding? adding,
    List<_i36msw6e.AgentKind>? signedOut,
    List<_iiiek3cw.AgentSignIn>? signIns,
    _i36msw6e.AgentKind? signingIn,
    List<_i5758cut.AgentSignInWay>? signInWays,
    String? host,
    String? name,
    String? os,
    String? vm,
    List<_ifhearcp.MachineHolder>? holders,
    bool? coreAnswers,
    String? coreFailure,
    String? wslDistro,
    String? windowsStopped,
    int? proxyPort,
    _ildqwbkd.DiskTrouble? diskTrouble,
    _iiy8rt1h.MachineAwake? awake,
    _ixfiwous.AccountWatchers? fileWatchers,
  }) : super._(
         at: at,
         cpu: cpu,
         ramTotal: ramTotal,
         ramUsed: ramUsed,
         windowsRamUsed: windowsRamUsed,
         wslHolds: wslHolds,
         wslUses: wslUses,
         diskTotal: diskTotal,
         diskFree: diskFree,
         diskName: diskName,
         diskUnread: diskUnread,
         windowsDrive: windowsDrive,
         wslDiskHolds: wslDiskHolds,
         wslDiskUses: wslDiskUses,
         remaining: remaining,
         providers: providers,
         missing: missing,
         adding: adding,
         signedOut: signedOut,
         signIns: signIns,
         signingIn: signingIn,
         signInWays: signInWays,
         host: host,
         name: name,
         os: os,
         vm: vm,
         holders: holders,
         coreAnswers: coreAnswers,
         coreFailure: coreFailure,
         wslDistro: wslDistro,
         windowsStopped: windowsStopped,
         proxyPort: proxyPort,
         diskTrouble: diskTrouble,
         awake: awake,
         fileWatchers: fileWatchers,
       );

  /// Returns a shallow copy of this [Machine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Machine copyWith({
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? cpu = _Undefined,
    Object? ramTotal = _Undefined,
    Object? ramUsed = _Undefined,
    Object? windowsRamUsed = _Undefined,
    Object? wslHolds = _Undefined,
    Object? wslUses = _Undefined,
    Object? diskTotal = _Undefined,
    Object? diskFree = _Undefined,
    Object? diskName = _Undefined,
    Object? diskUnread = _Undefined,
    _ieumx7tc.MachineDrive? windowsDrive =
        const _UndefinedMachine$windowsDrive(),
    Object? wslDiskHolds = _Undefined,
    Object? wslDiskUses = _Undefined,
    List<_iig8yivk.UsageWindow>? remaining =
        const _isc.$UndefinedList<_iig8yivk.UsageWindow>(),
    List<_i2o193py.ProviderReading>? providers =
        const _isc.$UndefinedList<_i2o193py.ProviderReading>(),
    List<_itqw3mvr.MachineGap>? missing =
        const _isc.$UndefinedList<_itqw3mvr.MachineGap>(),
    _ifa2uqkt.MachineAdding? adding = const _UndefinedMachine$adding(),
    List<_i36msw6e.AgentKind>? signedOut =
        const _isc.$UndefinedList<_i36msw6e.AgentKind>(),
    List<_iiiek3cw.AgentSignIn>? signIns =
        const _isc.$UndefinedList<_iiiek3cw.AgentSignIn>(),
    Object? signingIn = _Undefined,
    List<_i5758cut.AgentSignInWay>? signInWays =
        const _isc.$UndefinedList<_i5758cut.AgentSignInWay>(),
    Object? host = _Undefined,
    Object? name = _Undefined,
    Object? os = _Undefined,
    Object? vm = _Undefined,
    List<_ifhearcp.MachineHolder>? holders =
        const _isc.$UndefinedList<_ifhearcp.MachineHolder>(),
    Object? coreAnswers = _Undefined,
    Object? coreFailure = _Undefined,
    Object? wslDistro = _Undefined,
    Object? windowsStopped = _Undefined,
    Object? proxyPort = _Undefined,
    _ildqwbkd.DiskTrouble? diskTrouble = const _UndefinedMachine$diskTrouble(),
    _iiy8rt1h.MachineAwake? awake = const _UndefinedMachine$awake(),
    _ixfiwous.AccountWatchers? fileWatchers =
        const _UndefinedMachine$fileWatchers(),
  }) {
    return Machine(
      at: at is _isc.UndefinedSentinel ? this.at : at,
      cpu: cpu is double? ? cpu : this.cpu,
      ramTotal: ramTotal is int? ? ramTotal : this.ramTotal,
      ramUsed: ramUsed is int? ? ramUsed : this.ramUsed,
      windowsRamUsed: windowsRamUsed is int?
          ? windowsRamUsed
          : this.windowsRamUsed,
      wslHolds: wslHolds is int? ? wslHolds : this.wslHolds,
      wslUses: wslUses is int? ? wslUses : this.wslUses,
      diskTotal: diskTotal is int? ? diskTotal : this.diskTotal,
      diskFree: diskFree is int? ? diskFree : this.diskFree,
      diskName: diskName is String? ? diskName : this.diskName,
      diskUnread: diskUnread is String? ? diskUnread : this.diskUnread,
      windowsDrive: windowsDrive is _isc.UndefinedSentinel
          ? this.windowsDrive?.copyWith()
          : windowsDrive,
      wslDiskHolds: wslDiskHolds is int? ? wslDiskHolds : this.wslDiskHolds,
      wslDiskUses: wslDiskUses is int? ? wslDiskUses : this.wslDiskUses,
      remaining: remaining is _isc.UndefinedSentinel
          ? this.remaining?.map((e0) => e0.copyWith()).toList()
          : remaining,
      providers: providers is _isc.UndefinedSentinel
          ? this.providers?.map((e0) => e0.copyWith()).toList()
          : providers,
      missing: missing is _isc.UndefinedSentinel
          ? this.missing?.map((e0) => e0.copyWith()).toList()
          : missing,
      adding: adding is _isc.UndefinedSentinel
          ? this.adding?.copyWith()
          : adding,
      signedOut: signedOut is _isc.UndefinedSentinel
          ? this.signedOut?.map((e0) => e0).toList()
          : signedOut,
      signIns: signIns is _isc.UndefinedSentinel
          ? this.signIns?.map((e0) => e0.copyWith()).toList()
          : signIns,
      signingIn: signingIn is _i36msw6e.AgentKind? ? signingIn : this.signingIn,
      signInWays: signInWays is _isc.UndefinedSentinel
          ? this.signInWays?.map((e0) => e0.copyWith()).toList()
          : signInWays,
      host: host is String? ? host : this.host,
      name: name is String? ? name : this.name,
      os: os is String? ? os : this.os,
      vm: vm is String? ? vm : this.vm,
      holders: holders is _isc.UndefinedSentinel
          ? this.holders?.map((e0) => e0.copyWith()).toList()
          : holders,
      coreAnswers: coreAnswers is bool? ? coreAnswers : this.coreAnswers,
      coreFailure: coreFailure is String? ? coreFailure : this.coreFailure,
      wslDistro: wslDistro is String? ? wslDistro : this.wslDistro,
      windowsStopped: windowsStopped is String?
          ? windowsStopped
          : this.windowsStopped,
      proxyPort: proxyPort is int? ? proxyPort : this.proxyPort,
      diskTrouble: diskTrouble is _isc.UndefinedSentinel
          ? this.diskTrouble?.copyWith()
          : diskTrouble,
      awake: awake is _isc.UndefinedSentinel ? this.awake?.copyWith() : awake,
      fileWatchers: fileWatchers is _isc.UndefinedSentinel
          ? this.fileWatchers?.copyWith()
          : fileWatchers,
    );
  }
}
