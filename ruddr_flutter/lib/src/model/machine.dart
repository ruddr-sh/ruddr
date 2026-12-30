import 'package:flutter/foundation.dart';
import 'package:ruddr_client/disk_words.dart' show DiskTroubleKind;

import 'awake.dart';
import 'chat.dart';
import 'project.dart' show ProjectId;

// How the disk fails, which the server's words of it are by (S749).
export 'package:ruddr_client/disk_words.dart' show DiskTroubleKind;

/// The machine as the server last read it (SPEC §23; shell.md, *RAM as
/// really used*, *Only the main disk*): Windows' CPU, RAM and C:, WSL's use
/// of RAM and of its disk, each vendor's remaining, and what the server
/// last heard of each vendor (S145). A figure no source gave is null.
@immutable
class Machine {
  const Machine({
    this.cpu,
    this.ramTotal,
    this.ramUsed,
    this.wslHolds,
    this.diskTotal,
    this.diskFree,
    this.diskName,
    this.wslDiskHolds,
    this.diskUnread,
    this.windowsDrive,
    this.diskTrouble,
    this.fileWatchers,
    this.awake,
    this.remaining = const [],
    this.providers = const [],
    this.subscriptions = const [],
    this.host,
    this.name,
    this.os,
    this.vm,
    this.holders,
    this.wslDistro,
    this.coreAnswers,
    this.coreFailure,
    this.windowsStopped,
    this.proxyPort,
    this.missing = const [],
    this.adding,
    this.signedOut,
    this.signInUnread = const [],
    this.signingIn,
    this.signInWays = const [],
  });

  /// Its CPU in use, in percent, Windows' where WSL runs inside it: busy
  /// time, as Process Explorer shows it.
  final double? cpu;

  /// Its RAM, in bytes, Windows' where WSL runs inside it.
  final int? ramTotal;

  /// RAM really used: Windows' figure less the cache WSL's VM holds and
  /// doesn't use, in bytes.
  final int? ramUsed;

  /// What WSL's VM holds of Windows' RAM, in bytes.
  final int? wslHolds;

  /// The main disk's size, in bytes, the one your work is on: where WSL runs
  /// inside Windows, the drive its disk stands on (S920), else the machine's
  /// own.
  final int? diskTotal;

  /// The main disk's free space, in bytes.
  final int? diskFree;

  /// The main disk's name, as its system names it (S271; platform.md,
  /// *macOS*): "C:" where WSL runs inside Windows, or "L:" for a drive of its
  /// own, the Mac's volume, such as "Macintosh HD", or "/" on Linux; null
  /// while its figures aren't read.
  final String? diskName;

  /// What WSL's disk image holds of the main disk, the file's size, in bytes
  /// (S65). Freeing space inside never shrinks it; only compacting it from
  /// Windows does.
  final int? wslDiskHolds;

  /// The main disk's name while it can't be read (S920), as "L:", its name and
  /// figures above null; null while it's read, and from a server before S920.
  final String? diskUnread;

  /// Windows' own drive, where WSL's disk stands on another (S920): "C:"
  /// beside "L:". Null where one drive holds both, on a Mac and on Linux, and
  /// from a server before S920.
  final MachineDrive? windowsDrive;

  /// What's wrong with the disk its agents' work stands on (S749;
  /// loading.md, *A disk that takes no writes*); null while all is well.
  final DiskTrouble? diskTrouble;

  /// The file watchers its Linux lets your account have, while they're nearly
  /// gone (S972); null while there's room, on a Mac, and from a server before
  /// it.
  final AccountWatchers? fileWatchers;

  /// How it stays awake while the agents work (S892); null from a server
  /// before it.
  final MachineAwake? awake;

  /// Each vendor's windows, as last read: none for a vendor not read yet.
  final List<UsageWindow> remaining;

  /// When the server last heard each vendor, and what Codex's account
  /// holds (S145; machine.md, *Providers*): none for a vendor not read yet.
  final List<ProviderReading> providers;

  /// Each agent's subscriptions that takes them (subscriptions.md, S383),
  /// Claude's and Grok's, each agent's Main first ([subscriptionsOf]).
  final List<Subscription> subscriptions;

  /// [vendor]'s subscriptions, Main first; none for an agent that takes
  /// none.
  List<Subscription> subscriptionsOf(AgentKind vendor) => [
    for (final subscription in subscriptions)
      if (subscription.vendor == vendor) subscription,
  ];

  /// The id of [vendor]'s subscription its new chats start on, whose
  /// windows are its own in [remaining] (S383, S411): null for Main, as for
  /// an agent that takes none.
  int? startsNewOf(AgentKind vendor) => newChatsOn(vendor)?.id;

  /// [vendor]'s subscription its new chats start on; null for an agent that
  /// takes none, and while it isn't read.
  Subscription? newChatsOn(AgentKind vendor) => subscriptions
      .where((each) => each.vendor == vendor && each.startsNew)
      .firstOrNull;

  /// The machine's name, as the network knows it (S143; machine.md, *Its
  /// head*).
  final String? host;

  /// The name a phone calls it (S448; phone.md, *On your own Wi-Fi*):
  /// [host]'s until a paired desktop renames it, and [host]'s again once
  /// renamed to nothing. Null from a server before S448.
  final String? name;

  /// Its system, by name and version: "Windows 11" where WSL runs inside
  /// Windows, "Ubuntu 24.04" or "macOS 27"; null for one not read.
  final String? os;

  /// The VM the server runs in, "WSL" inside Windows; null on a machine of
  /// its own, which has no bracket and no held group.
  final String? vm;

  /// Who holds the machine's memory and CPU (S143): each agent, Ruddr's
  /// parts, the rest, and the VM's cache; null where the system's processes
  /// can't be read.
  final List<MachineHolder>? holders;

  /// The WSL distro the server runs in, as WSL names it (S250; startup.md,
  /// *The app, on Windows*): the one the Windows app starts WSL in. Null off
  /// WSL, as on a Mac or Linux, and from a server before S250.
  final String? wslDistro;

  /// Whether hc's core answers the server (S232; startup.md): told as the
  /// core goes and comes; null from a server before S232.
  final bool? coreAnswers;

  /// Why the server's last start of hc's core failed (L554; startup.md,
  /// *The first minutes*), in its words, while the core doesn't answer; null
  /// once it does, and from a server before L554.
  final String? coreFailure;

  /// Why the PowerShell loop that reads Windows' figures stopped (S270;
  /// platform.md, *Windows with WSL*), in its last error's words, until it
  /// starts again ([Backend.startLoop]): Windows' figures null meanwhile.
  /// Null while it runs, off Windows, and from a server before S270.
  final String? windowsStopped;

  /// The port of the server's proxy for the phone's localhost links (S375;
  /// SPEC §14), at the server's own address, which the phone's web views
  /// send localhost to: a desktop's localhost link then opens the
  /// desktop's page. Null with none, as a development server's without the
  /// setting, and from a server before S375.
  final int? proxyPort;

  /// What the server couldn't find on this machine (S137; platform.md,
  /// *What every machine needs*), hc or an agent's command among them,
  /// each gap leaving once Ruddr added it (startup.md, *The first
  /// minutes*); none when it found all.
  final List<MachineGap> missing;

  /// What Ruddr adds to this machine now, or couldn't add, with its
  /// installer's words (A401; startup.md, *The first minutes*); null while
  /// it adds nothing, and from a server before S580.
  final MachineAdding? adding;

  /// The agents found here that say you're signed out of their own login
  /// (A401), each leaving once it reads in; null from a server before S580,
  /// which can't tell, and whose first start goes on as before it.
  final List<AgentKind>? signedOut;

  /// The agents found here that aren't known to be in or out (S864), as the
  /// server couldn't ask each, or has no answer of it yet: none of them is
  /// asked for a sign-in. None from a server before S864.
  final List<AgentSignInUnread> signInUnread;

  /// [kind]'s in [signInUnread]; none once it said whether it's in.
  AgentSignInUnread? unreadOf(AgentKind kind) =>
      signInUnread.where((each) => each.agent == kind).firstOrNull;

  /// Whether [kind] is found here, and in its own login.
  bool signedInTo(AgentKind kind) =>
      gapOf(kind) == null &&
      unreadOf(kind) == null &&
      !(signedOut?.contains(kind) ?? false);

  /// The agent whose sign-in waits in your browser (A401); null while none
  /// does.
  final AgentKind? signingIn;

  /// The kinds of account each agent in [signedOut] signs in with, for one
  /// that takes more than one, in its own order (A401): today Grok Build's
  /// Cursor account and Grok account. None for an agent with one way.
  final List<AgentSignInWay> signInWays;

  /// The kinds of account [kind] signs in with, in its order; none when it
  /// takes one alone.
  List<AgentSignInWay> waysOf(AgentKind kind) => [
    for (final way in signInWays)
      if (way.agent == kind) way,
  ];

  /// [kind]'s gap, its command not found here; none for an agent this
  /// machine has.
  MachineGap? gapOf(AgentKind kind) =>
      missing.where((gap) => gap.agent == kind).firstOrNull;

  /// The gap of hc, which runs the agents; none while this machine has it.
  MachineGap? get hcGap =>
      missing.where((gap) => gap.what == MachineGap.hc).firstOrNull;

  /// It as the app shows it after [last], the reading before it (S301;
  /// startup.md, *What the server doesn't know yet is unknown, never
  /// false*): each figure it hasn't read, null, keeps [last]'s, but those
  /// Windows' loop reads, its system and who holds the machine too, while
  /// [windowsStopped] says why they're none, and the main disk's once it's
  /// another, or can't be read (S920). A reading that names that disk, read or
  /// not, says whether Windows has a drive of its own beside it too. The windows
  /// and the reading of
  /// each vendor it has none of keep [last]'s, and so do a vendor's when it
  /// read, how its usage stands while it hasn't read that, and a
  /// subscription's windows it hasn't read yet. What it says of its own
  /// state, how it stays awake, its VM, whether hc's core answers and why it
  /// didn't start, why Windows' figures stopped, which subscriptions there are
  /// and until when each is out ([Subscription.readAs]), its proxy's port, what
  /// it lacks and what it adds, and its agents' logins, stand as given.
  Machine over(Machine? last) {
    if (last == null) return this;
    final windows = windowsStopped == null;
    T? kept<T>(T? now, T? was, {bool windowsOwn = false}) =>
        now ?? (windowsOwn && !windows ? null : was);
    // What it hasn't read of the main disk stands as [last] had it only while
    // it names no other, nor says that it can't be read.
    final stands =
        diskUnread == null && (diskName ?? last.diskName) == last.diskName;
    T? ofDisk<T>(T? now, T? was) =>
        kept(now, stands ? was : null, windowsOwn: true);
    // Which drives there are, once it names that disk.
    T? ofDrives<T>(T? now, T? was) => diskName == null && diskUnread == null
        ? kept(now, was, windowsOwn: true)
        : now;
    return Machine(
      cpu: kept(cpu, last.cpu, windowsOwn: true),
      ramTotal: kept(ramTotal, last.ramTotal, windowsOwn: true),
      ramUsed: kept(ramUsed, last.ramUsed, windowsOwn: true),
      wslHolds: kept(wslHolds, last.wslHolds, windowsOwn: true),
      diskTotal: ofDisk(diskTotal, last.diskTotal),
      diskFree: ofDisk(diskFree, last.diskFree),
      diskName: ofDisk(diskName, last.diskName),
      wslDiskHolds: ofDisk(wslDiskHolds, last.wslDiskHolds),
      diskUnread: ofDrives(diskUnread, last.diskUnread),
      windowsDrive: ofDrives(windowsDrive, last.windowsDrive),
      diskTrouble: diskTrouble,
      fileWatchers: fileWatchers,
      awake: awake,
      // An agent's windows not read now stand as last read while they're
      // of the subscription its new chats start on now: one new chats
      // left takes none of another's (S411; S383 round 3).
      remaining: [
        ...remaining,
        for (final window in last.remaining)
          if (!remaining.any((each) => each.vendor == window.vendor) &&
              window.subscription == startsNewOf(window.vendor))
            window,
      ],
      providers: [
        for (final reading in providers)
          switch (last.providers
              .where((each) => each.vendor == reading.vendor)
              .firstOrNull) {
            final was? => ProviderReading(
              vendor: reading.vendor,
              readAt: reading.readAt ?? was.readAt,
              resetsLeft: reading.resetsLeft ?? was.resetsLeft,
              // When the first expires goes with the count it was read
              // with: none read with a count is none.
              firstResetExpires: reading.resetsLeft == null
                  ? was.firstResetExpires
                  : reading.firstResetExpires,
              state: reading.state ?? was.state,
              failure: reading.state == null ? was.failure : reading.failure,
              failedAt: reading.state == null ? was.failedAt : reading.failedAt,
              // Those it refused are the server's own records, told whole.
              refused: reading.refused,
            ),
            null => reading,
          },
        for (final reading in last.providers)
          if (!providers.any((each) => each.vendor == reading.vendor)) reading,
      ],
      subscriptions: [
        for (final subscription in subscriptions)
          switch (last.subscriptions
              .where(
                (each) =>
                    each.vendor == subscription.vendor &&
                    each.id == subscription.id,
              )
              .firstOrNull) {
            final was? when subscription.readAt == null => subscription.readAs(
              was,
            ),
            _ => subscription,
          },
      ],
      host: kept(host, last.host),
      name: kept(name, last.name),
      os: kept(os, last.os, windowsOwn: true),
      vm: vm,
      holders: kept(holders, last.holders, windowsOwn: true),
      wslDistro: kept(wslDistro, last.wslDistro),
      coreAnswers: coreAnswers,
      coreFailure: coreFailure,
      windowsStopped: windowsStopped,
      proxyPort: proxyPort,
      missing: missing,
      adding: adding,
      signedOut: signedOut,
      signInUnread: signInUnread,
      signingIn: signingIn,
      signInWays: signInWays,
    );
  }

  /// It with [remaining], [providers] and [subscriptions] as given, as a
  /// vendor's reading changes them alone, the distro the server runs in,
  /// [wslDistro], whether hc's core [coreAnswers], as its start changes
  /// it, and why that start failed, [coreFailure], its [name], as a rename
  /// changes it, and what it lacks, [missing], what Ruddr [adding] adds and
  /// its agents' logins, [signedOut], [signInUnread] and [signingIn], and the
  /// kinds of account they sign in with, [signInWays], as Ruddr's adds and the
  /// agents' sign-ins change them (A401), [coreFailure], [adding],
  /// [signedOut] and [signingIn] null when given so, and what's wrong with
  /// its disk, [diskTrouble], its [fileWatchers] while they're nearly gone,
  /// and how it stays [awake], too; the rest as it was, why Windows' figures
  /// stopped and its proxy's port too.
  Machine copyWith({
    Object? diskTrouble = _same,
    Object? fileWatchers = _same,
    Object? awake = _same,
    List<UsageWindow>? remaining,
    List<ProviderReading>? providers,
    List<Subscription>? subscriptions,
    String? wslDistro,
    bool? coreAnswers,
    Object? coreFailure = _same,
    String? name,
    List<MachineGap>? missing,
    Object? adding = _same,
    Object? signedOut = _same,
    List<AgentSignInUnread>? signInUnread,
    Object? signingIn = _same,
    List<AgentSignInWay>? signInWays,
  }) => Machine(
    cpu: cpu,
    ramTotal: ramTotal,
    ramUsed: ramUsed,
    wslHolds: wslHolds,
    diskTotal: diskTotal,
    diskFree: diskFree,
    diskName: diskName,
    wslDiskHolds: wslDiskHolds,
    diskUnread: diskUnread,
    windowsDrive: windowsDrive,
    diskTrouble: diskTrouble == _same
        ? this.diskTrouble
        : diskTrouble as DiskTrouble?,
    fileWatchers: fileWatchers == _same
        ? this.fileWatchers
        : fileWatchers as AccountWatchers?,
    awake: awake == _same ? this.awake : awake as MachineAwake?,
    remaining: remaining ?? this.remaining,
    providers: providers ?? this.providers,
    subscriptions: subscriptions ?? this.subscriptions,
    host: host,
    name: name ?? this.name,
    os: os,
    vm: vm,
    holders: holders,
    wslDistro: wslDistro ?? this.wslDistro,
    coreAnswers: coreAnswers ?? this.coreAnswers,
    coreFailure: coreFailure == _same
        ? this.coreFailure
        : coreFailure as String?,
    windowsStopped: windowsStopped,
    proxyPort: proxyPort,
    missing: missing ?? this.missing,
    adding: adding == _same ? this.adding : adding as MachineAdding?,
    signedOut: signedOut == _same
        ? this.signedOut
        : signedOut as List<AgentKind>?,
    signInUnread: signInUnread ?? this.signInUnread,
    signingIn: signingIn == _same ? this.signingIn : signingIn as AgentKind?,
    signInWays: signInWays ?? this.signInWays,
  );

  /// What [copyWith] keeps as it was, of what it can set to none.
  static const _same = Object();
}

/// One of the machine's drives (S920; machine.md, *Machine*), by its [name],
/// as "C:", null for one not known: its size, [total], and what's [free] on it,
/// in bytes, each null where it isn't read.
@immutable
class MachineDrive {
  const MachineDrive({this.name, this.total, this.free});

  final String? name;
  final int? total;
  final int? free;

  /// What's used on it, in bytes; null where it isn't read.
  int? get used => switch ((total, free)) {
    (final total?, final free?) => total - free,
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is MachineDrive &&
      other.name == name &&
      other.total == total &&
      other.free == free;

  @override
  int get hashCode => Object.hash(name, total, free);
}

/// What's wrong with the disk the agents' work stands on, [kind], [since]
/// when; and, nearly full, the drive it is, [drive], as "C:", the drive
/// WSL's own disk grows on where [growsHere], and what's [left] on it, in
/// bytes, each null where it wasn't read.
@immutable
class DiskTrouble {
  const DiskTrouble({
    required this.kind,
    this.since,
    this.drive,
    this.left,
    this.growsHere = false,
  });

  final DiskTroubleKind kind;
  final DateTime? since;
  final String? drive;
  final int? left;
  final bool growsHere;

  /// Whether nothing is kept while it lasts.
  bool get keepsNothing => kind != DiskTroubleKind.low;

  @override
  bool operator ==(Object other) =>
      other is DiskTrouble &&
      other.kind == kind &&
      other.since == since &&
      other.drive == drive &&
      other.left == left &&
      other.growsHere == growsHere;

  @override
  int get hashCode => Object.hash(kind, since, drive, left, growsHere);
}

/// The file watchers your account holds of those its Linux lets it have at once
/// (S972): how many it has [held], of [most].
@immutable
class AccountWatchers {
  const AccountWatchers({required this.held, required this.most});

  final int held;
  final int most;

  @override
  bool operator ==(Object other) =>
      other is AccountWatchers && other.held == held && other.most == most;

  @override
  int get hashCode => Object.hash(held, most);
}

/// Something the server couldn't find on this machine (S137): a tool, by
/// [what], its name, as hc or an agent's command, with what that turns off,
/// in [words]; an agent's names its [agent], whose command it is, as `agy`
/// is Antigravity's (A401). Null [agent] for the server's own tools, and
/// from a server before S580.
@immutable
class MachineGap {
  const MachineGap({required this.what, required this.words, this.agent});

  /// What hc's gap names.
  static const hc = 'hc';

  final String what;
  final String words;
  final AgentKind? agent;

  @override
  bool operator ==(Object other) =>
      other is MachineGap &&
      other.what == what &&
      other.words == words &&
      other.agent == agent;

  @override
  int get hashCode => Object.hash(what, words, agent);
}

/// A kind of account [agent] signs in with (A401; startup.md, *The first
/// minutes*), as Grok Build's Cursor account and Grok account: [id], what
/// its sign-in takes, and [name], what its tile says.
@immutable
class AgentSignInWay {
  const AgentSignInWay({
    required this.agent,
    required this.id,
    required this.name,
  });

  final AgentKind agent;
  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is AgentSignInWay &&
      other.agent == agent &&
      other.id == id &&
      other.name == name;

  @override
  int get hashCode => Object.hash(agent, id, name);
}

/// An agent here whose own login the server doesn't know to be in or out
/// (S864): [why] it didn't say, in words, or null while its first answer is on
/// its way, as for one just found on this machine.
@immutable
class AgentSignInUnread {
  const AgentSignInUnread(this.agent, {this.why});

  final AgentKind agent;
  final String? why;

  @override
  bool operator ==(Object other) =>
      other is AgentSignInUnread && other.agent == agent && other.why == why;

  @override
  int get hashCode => Object.hash(agent, why);
}

/// What Ruddr adds to this machine (A401; startup.md, *The first
/// minutes*): [what], a tool's name as its gap names it, under way, or,
/// with [failed], not added, in its installer's own last words; its
/// [attempt], counted for each tool in the server's run from 1, tells one
/// add from the one before it, a failure in the same words too (A459).
/// None from a server before it.
@immutable
class MachineAdding {
  const MachineAdding(this.what, {this.failed, this.attempt});

  final String what;
  final String? failed;
  final int? attempt;

  @override
  bool operator ==(Object other) =>
      other is MachineAdding &&
      other.what == what &&
      other.failed == failed &&
      other.attempt == attempt;

  @override
  int get hashCode => Object.hash(what, failed, attempt);
}

/// What the server last heard of a vendor (S145; machine.md, *Providers*):
/// when its newest windows were read, from any of its sources, the resets
/// Codex's account holds and when the first of them expires (S363), and
/// how its usage stands (S285): read, failed, why and since when (S286),
/// or not on this machine.
@immutable
class ProviderReading {
  const ProviderReading({
    required this.vendor,
    this.readAt,
    this.resetsLeft,
    this.firstResetExpires,
    this.state,
    this.failure,
    this.failedAt,
    this.refused = const [],
  });

  final AgentKind vendor;

  /// When its newest windows were read, as Providers' "read 2 min ago"
  /// says; null before any was.
  final DateTime? readAt;

  /// How many resets Codex's account holds, as its last read said; null for
  /// Claude, or before Codex's account was read.
  final int? resetsLeft;

  /// When the first of [resetsLeft] expires, as Codex's account said with
  /// them (S363; machine.md, *Codex's resets*): null when none expires, or
  /// the account gave the count alone.
  final DateTime? firstResetExpires;

  /// How its usage stands (S285; other-agents.md, *Usage, read alike*);
  /// null before it was read, and from a server before S285.
  final ProviderReadState? state;

  /// Why its account's last read failed, in its reader's words, and when
  /// (S286), while its [state] is [ProviderReadState.failed]: the windows
  /// read since stand, those read before don't. Null otherwise.
  final String? failure;
  final DateTime? failedAt;

  /// Its subscriptions its agent refused the token of after they were added
  /// unconfirmed (S779), by name and plan alone: the server keeps none of
  /// them, and Providers says why in their place, until you remove that or
  /// add one again under its name.
  final List<RefusedSubscription> refused;

  /// It read at [readAt], as the windows that stand after a failed read
  /// were (S286); the rest as it was.
  ProviderReading withReadAt(DateTime? readAt) => ProviderReading(
    vendor: vendor,
    readAt: readAt,
    resetsLeft: resetsLeft,
    firstResetExpires: firstResetExpires,
    state: state,
    failure: failure,
    failedAt: failedAt,
    refused: refused,
  );

  /// It with its [refused] as given (S779); the rest as it was.
  ProviderReading withRefused(List<RefusedSubscription> refused) =>
      ProviderReading(
        vendor: vendor,
        readAt: readAt,
        resetsLeft: resetsLeft,
        firstResetExpires: firstResetExpires,
        state: state,
        failure: failure,
        failedAt: failedAt,
        refused: refused,
      );

  /// It with [resetsLeft] as given, as a reset spends one; the rest as it
  /// was.
  ProviderReading withResets(int resetsLeft) => ProviderReading(
    vendor: vendor,
    readAt: readAt,
    resetsLeft: resetsLeft,
    firstResetExpires: firstResetExpires,
    state: state,
    failure: failure,
    failedAt: failedAt,
    refused: refused,
  );

  @override
  bool operator ==(Object other) =>
      other is ProviderReading &&
      other.vendor == vendor &&
      other.readAt == readAt &&
      other.resetsLeft == resetsLeft &&
      other.firstResetExpires == firstResetExpires &&
      other.state == state &&
      other.failure == failure &&
      other.failedAt == failedAt &&
      listEquals(other.refused, refused);

  @override
  int get hashCode => Object.hash(
    vendor,
    readAt,
    resetsLeft,
    firstResetExpires,
    state,
    failure,
    failedAt,
    Object.hashAll(refused),
  );
}

/// A subscription its agent refused the token of after it was added
/// unconfirmed (S779; [ProviderReading.refused]): its [id], by which its
/// row is removed, its [name] and its [plan], which Add again starts from,
/// and the [status] its agent's login answered, as 401.
typedef RefusedSubscription = ({
  int id,
  String name,
  SubscriptionPlan? plan,
  int? status,
});

/// How an agent's usage stands (S285; other-agents.md, *Usage, read
/// alike*): read; its account's last read failed, until one works again;
/// or its command isn't on this machine, which Providers and the status
/// bar leave out.
enum ProviderReadState { read, failed, notHere }

/// Grok, as the server's registry names it, whose plans are its tiers.
const _grok = AgentKind('grok');

/// A subscription's plan (S222; subscriptions.md, *Providers*, *Grok's
/// subscriptions*, *Codex's subscriptions*), its agent's, and its week in
/// its agent's first plan's: what its part of its agent's combined bar
/// weighs. This is the one place the weights live (the owner's plans page,
/// providers/p1; Grok's pricing, grok-subs/p2 A): Claude's, set on a
/// token's row, and Grok's and Codex's, its tier as its account reads it
/// (S411, A449). A tier none of its agent's plans names has no published
/// figure, and stands apart.
enum SubscriptionPlan {
  pro(AgentKind.claude, 'Pro', 1),
  max(AgentKind.claude, 'Max', 5),
  ultra(AgentKind.claude, 'Ultra', 10),
  grokPlus(_grok, 'Plus', 1),
  grokPremium(_grok, 'Premium', 4),
  grokSuper(_grok, 'Super', 15),
  grokUltra(_grok, 'Ultra', 50),

  // Codex's, by OpenAI's names for them as the server carries them (A449),
  // each with Plus's room, as OpenAI's Codex pricing page has them
  // (learn.chatgpt.com/docs/pricing, read 2026-12-23): "Plus and Standard
  // Business" share one table, and "Enterprise and Edu plans without
  // flexible pricing have the same per-seat usage limits as Plus". Free,
  // Go and the Pro plans have no figure there.
  codexPlus(AgentKind.codex, 'Plus', 1),
  codexBusiness(AgentKind.codex, 'Business', 1),
  codexEnterprise(AgentKind.codex, 'Enterprise', 1),
  codexEdu(AgentKind.codex, 'Edu', 1);

  const SubscriptionPlan(this.vendor, this.label, this.weeks);

  /// The agent whose plan it is.
  final AgentKind vendor;

  /// Its name, as Add and a subscription's row say it, and as Grok's
  /// account names its tier, and OpenAI Codex's plan.
  final String label;

  /// Its week, in its agent's first plan's: Pro's, Plus's.
  final int weeks;

  /// [vendor]'s plans, in their order, its first the one the others are
  /// weighed in.
  static List<SubscriptionPlan> of(AgentKind vendor) => [
    for (final plan in values)
      if (plan.vendor == vendor) plan,
  ];

  /// [vendor]'s plan named [name], case aside, as Grok's account names its
  /// tier (grok-subs/p2 A), and Codex's its plan (A449); null for none of
  /// its plans' names.
  static SubscriptionPlan? named(AgentKind vendor, String? name) {
    final lower = name?.toLowerCase();
    if (lower == null) return null;
    for (final plan in of(vendor)) {
      if (plan.label.toLowerCase() == lower) return plan;
    }
    return null;
  }
}

/// The window whose use leaves a subscription no room, as the server names
/// it, one rule for a pick refused to it and its chat's card (S414, S421):
/// its week, or Grok's month.
enum RoomWindow {
  week('week'),
  month('month');

  const RoomWindow(this.word);

  /// Its name in a card's words: "Main has no week left".
  final String word;
}

/// One of an agent's subscriptions (subscriptions.md, *One setup*; S383):
/// Main, the stored login, or another, Claude's by its token from `claude
/// setup-token`, Grok's by its login file; with its windows, how many chats
/// run on it, until when it has no room, until when its week is out and
/// which window that is, and its plan.
@immutable
class Subscription {
  const Subscription({
    required this.vendor,
    required this.name,
    this.id,
    this.login = false,
    this.readApart = false,
    this.windows = const [],
    this.readAt,
    this.chats = 0,
    this.tokenEnds,
    this.outUntil,
    this.weekOutUntil,
    this.weekOutWindow = RoomWindow.week,
    this.modelsOutUntil = const {},
    this.startsNew = false,
    this.plan,
    this.stale = const [],
    this.lookingSince,
    this.lookedAt,
    this.unconfirmedSince,
    this.broughtAt,
  });

  /// Its agent, whose subscription it is, as Claude.
  final AgentKind vendor;

  /// Its name, as Main or Second, one of its agent's own.
  final String name;

  /// Its id in the server's store, by which a chat is moved to it (S221);
  /// null for Main.
  final int? id;

  /// Whether it is the stored login, Main, rather than a token.
  final bool login;

  /// Whether it is read on its own, under its own login file (S319, S383),
  /// as Grok's other than Main: its agent's account's failed read leaves
  /// its windows standing ([standing]).
  final bool readApart;

  /// Its windows, as last read: Main's through `get_usage`, another's from
  /// its chats' status lines; none before any was read.
  final List<UsageWindow> windows;

  /// When its windows were last read; null before any was, as for a token
  /// no chat ran on yet.
  final DateTime? readAt;

  /// It with what [was], the same subscription as last read, read of it
  /// where it has none: its windows and when, as a reading that hasn't read
  /// it yet keeps them (S301; [Machine.over]). Until when it's out, of
  /// each model's own week too ([modelsOutUntil]), stands as the server
  /// sends it, held or not: the server keeps its limits in
  /// its own records, so one it no longer sends has ended, never unread
  /// (A220).
  Subscription readAs(Subscription was) => Subscription(
    vendor: vendor,
    name: name,
    id: id,
    login: login,
    readApart: readApart,
    windows: windows.isEmpty ? was.windows : windows,
    readAt: readAt ?? was.readAt,
    chats: chats,
    tokenEnds: tokenEnds,
    outUntil: outUntil,
    weekOutUntil: weekOutUntil,
    weekOutWindow: weekOutWindow,
    modelsOutUntil: modelsOutUntil,
    startsNew: startsNew,
    plan: plan,
    stale: stale,
    lookingSince: lookingSince,
    lookedAt: lookedAt,
    unconfirmedSince: unconfirmedSince,
    broughtAt: broughtAt,
  );

  /// How many chats run on it.
  final int chats;

  /// When its token ends, a year from when it was added; null for Main.
  final DateTime? tokenEnds;

  /// Until when it has no room, counting none: the latest of its week's,
  /// its five hours' and a limit's of no known window ([weekOutUntil] for
  /// its week alone); null while it has room.
  final DateTime? outUntil;

  /// Until when its week is out, its five hours apart (S221, A166): an
  /// agent's card grays it and takes no move to it until then; null while
  /// its week has room, and from a server before it.
  final DateTime? weekOutUntil;

  /// The window out until [weekOutUntil], as the server names it (S421;
  /// wire's ProviderSubscription.weekOutWindow), read while that's set:
  /// its week, else the one its agent's account names a window of no kind
  /// of its own by, as Grok's month. The week from a server before it.
  final RoomWindow weekOutWindow;

  /// Until when each model's own week holds it out, by the name that week
  /// goes by, as Fable (S500, A378; wire's
  /// ProviderSubscription.modelsOutUntil): as the room new chats of that
  /// model start by reads it, its reading's reset or a limit's on that
  /// model; none for a model whose own week has room on it, and from a
  /// server before A378.
  final Map<String, DateTime> modelsOutUntil;

  /// Whether new chats start on it now (p1 A): Main while it has room, then
  /// the next with room.
  final bool startsNew;

  /// Its plan (S222): Main's as its login names it, another's as you gave
  /// it; null while unset, or one this app doesn't know, and for a login
  /// file's, whose plan is its [tier]'s.
  final SubscriptionPlan? plan;

  /// Its tier, as its account named it with its newest window that names
  /// one (S411; grok-subs/p2 A), as Grok's Premium, read since its account's
  /// last read failed or before it ([stale]); null before any was read.
  String? get tier => [
    for (final window in [...windows, ...stale]) ?window.plan,
  ].firstOrNull;

  /// The plan its part of its agent's combined bar is weighed by: its own
  /// ([plan]), else the one of its agent's its [tier] names (S411); null
  /// for neither, as a tier no plan's name names.
  SubscriptionPlan? get weighedBy =>
      plan ?? SubscriptionPlan.named(vendor, tier);

  /// Its windows read before its agent's account's last read failed
  /// (S286), out of [windows]: no figure counts them, but they still say
  /// which windows it has, as its 5 hours. None while no read failed.
  final List<UsageWindow> stale;

  /// When Ruddr's look at it with no message under way started (S663;
  /// wire's ProviderSubscription.lookingSince), which its row says as
  /// "reading…"; null while none is, and from a server before S663.
  final DateTime? lookingSince;

  /// When Ruddr's last look at it with no message ended, while that look
  /// brought no windows and none came since (S663), which its row says for
  /// a minute (L660), and the tip of its "read N min ago"; null otherwise.
  final DateTime? lookedAt;

  /// Since when its token waits for its agent to confirm it (S779; wire's
  /// ProviderSubscription.unconfirmedSince), added while its agent didn't
  /// answer, which its row says as "token not confirmed yet"; null once it's
  /// confirmed, for Main, and from a server before S779.
  final DateTime? unconfirmedSince;

  /// When Ruddr's last look at it with no message ended, while that look
  /// brought its windows, the same figures or others (L660; wire's
  /// ProviderSubscription.broughtAt), which its row says as "read just
  /// now" for a minute; null otherwise, and from a server before L660.
  final DateTime? broughtAt;

  /// What its week weighs in its agent's combined one, in its first plan's,
  /// Pro's or Plus's: its plan's ([weighedBy]), and the first's until it
  /// has one.
  int get weeks =>
      (weighedBy ?? SubscriptionPlan.of(vendor).firstOrNull)?.weeks ?? 1;

  /// It with its token confirmed (S779); the rest as it was.
  Subscription confirmed() => Subscription(
    vendor: vendor,
    name: name,
    id: id,
    login: login,
    readApart: readApart,
    windows: windows,
    readAt: readAt,
    chats: chats,
    tokenEnds: tokenEnds,
    outUntil: outUntil,
    weekOutUntil: weekOutUntil,
    weekOutWindow: weekOutWindow,
    modelsOutUntil: modelsOutUntil,
    startsNew: startsNew,
    plan: plan,
    stale: stale,
    lookingSince: lookingSince,
    lookedAt: lookedAt,
  );

  /// It on [plan], as you pick it on its row (A426); the rest as it was.
  Subscription withPlan(SubscriptionPlan plan) => Subscription(
    vendor: vendor,
    name: name,
    id: id,
    login: login,
    readApart: readApart,
    windows: windows,
    readAt: readAt,
    chats: chats,
    tokenEnds: tokenEnds,
    outUntil: outUntil,
    weekOutUntil: weekOutUntil,
    weekOutWindow: weekOutWindow,
    modelsOutUntil: modelsOutUntil,
    startsNew: startsNew,
    plan: plan,
    stale: stale,
    lookingSince: lookingSince,
    lookedAt: lookedAt,
    unconfirmedSince: unconfirmedSince,
    broughtAt: broughtAt,
  );

  /// It with [windows] as given, and [stale] those a failed read left
  /// stale (S286); the rest as it was.
  Subscription withWindows(
    List<UsageWindow> windows, {
    List<UsageWindow> stale = const [],
  }) => Subscription(
    vendor: vendor,
    name: name,
    id: id,
    login: login,
    readApart: readApart,
    windows: windows,
    readAt: readAt,
    chats: chats,
    tokenEnds: tokenEnds,
    outUntil: outUntil,
    weekOutUntil: weekOutUntil,
    weekOutWindow: weekOutWindow,
    modelsOutUntil: modelsOutUntil,
    startsNew: startsNew,
    plan: plan,
    stale: stale,
    lookingSince: lookingSince,
    lookedAt: lookedAt,
    unconfirmedSince: unconfirmedSince,
    broughtAt: broughtAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Subscription &&
      other.vendor == vendor &&
      other.startsNew == startsNew &&
      other.plan == plan &&
      other.name == name &&
      other.id == id &&
      other.login == login &&
      other.readApart == readApart &&
      listEquals(other.windows, windows) &&
      other.readAt == readAt &&
      other.chats == chats &&
      other.tokenEnds == tokenEnds &&
      other.outUntil == outUntil &&
      other.weekOutUntil == weekOutUntil &&
      other.weekOutWindow == weekOutWindow &&
      mapEquals(other.modelsOutUntil, modelsOutUntil) &&
      listEquals(other.stale, stale) &&
      other.lookingSince == lookingSince &&
      other.lookedAt == lookedAt &&
      other.unconfirmedSince == unconfirmedSince &&
      other.broughtAt == broughtAt;

  @override
  int get hashCode => Object.hash(
    vendor,
    name,
    id,
    login,
    readApart,
    Object.hashAll(windows),
    readAt,
    chats,
    tokenEnds,
    outUntil,
    weekOutUntil,
    weekOutWindow,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in modelsOutUntil.entries) (key, value),
    ]),
    startsNew,
    plan,
    Object.hashAll(stale),
    Object.hash(lookingSince, lookedAt, unconfirmedSince, broughtAt),
  );
}

/// A part's colour on the machine's bars (machine.md, *One bar, four
/// colours*): your work, Ruddr, other, or held but unused.
enum MachineGroup { work, ruddr, other, held }

/// What a holder of the machine's memory and CPU is (S143): an agent, the
/// app, its pages' web views, the server with hc, the rest of the system,
/// or the VM's cache.
enum HolderKind { agent, app, pages, server, other, cache }

/// Something that holds the machine's memory and CPU (S143; machine.md,
/// *Where it's busy and where it's held*). A figure the server couldn't
/// read is null.
@immutable
class MachineHolder {
  const MachineHolder({
    required this.group,
    required this.kind,
    this.inVm = false,
    this.chat,
    this.memory,
    this.cpu,
    this.processes,
    this.parts = const [],
  });

  final MachineGroup group;
  final HolderKind kind;

  /// Whether it's inside the VM, under the bracket of what the VM holds.
  final bool inVm;

  /// The agent's chat, for an agent.
  final ChatId? chat;

  /// What its processes hold in RAM, in bytes.
  final int? memory;

  /// Its busy time, in percent of the whole machine, as the machine's CPU.
  final double? cpu;

  /// How many processes it has: an agent's with all it started, the app's,
  /// its pages' web views, or the server's with hc's.
  final int? processes;

  /// Its parts, by kind, in the server's order (S163; machine.md, *An
  /// agent's parts*, *Server and hc's parts*): an agent's own process, then
  /// its tests, builds, language servers, tools and the rest; the server's
  /// own process, hc, its land checks, its language servers and the rest.
  /// None for the app, its pages, the rest and the cache.
  final List<MachinePart> parts;
}

/// What a part of a holder is (S163): an agent's own process, the
/// server's or hc's, or what they run, by kind: tests, builds, language
/// servers, the agents' tools, Ruddr's land checks, and the rest.
enum MachinePartKind {
  agent,
  tests,
  builds,
  languageServers,
  tools,
  landChecks,
  server,
  hc,
  other,
}

/// One part of a holder of the machine's memory and CPU (S163; machine.md,
/// *A row opens in place to its parts*): its figures, as its holder's are,
/// and what its fact names.
@immutable
class MachinePart {
  const MachinePart({
    required this.kind,
    this.memory,
    this.cpu,
    this.processes = 0,
    this.commands = const [],
    this.units = const [],
    this.reviews = const [],
    this.folders = const [],
  });

  final MachinePartKind kind;

  /// What its processes hold in RAM, in bytes, as its holder's.
  final int? memory;

  /// Its busy time, in percent of the whole machine, as its holder's.
  final double? cpu;

  /// How many processes it has.
  final int processes;

  /// What it runs, the most held first: a runner's command, as
  /// `flutter test`, or a program's name, as `git`.
  final List<String> commands;

  /// The units it runs for, as `A131`.
  final List<String> units;

  /// The reviews its language servers serve, by their page's topic.
  final List<String> reviews;

  /// The worktrees its language servers serve for Files, by their folder.
  final List<String> folders;
}

/// What the disk's watch tells (S144, S363; machine.md, *Where it's
/// kept*): where the disk went at its last reading, none before its first,
/// and whether a measure runs now, whatever started it: ↻, the hour's, or
/// Disk opened on an old reading.
@immutable
class DiskWatch {
  const DiskWatch({this.reading, this.measuring = false});

  final DiskReading? reading;
  final bool measuring;
}

/// Where the disk goes (S144; machine.md, *Where it's kept*), as one walk
/// measured it, in bytes: each project with everything it holds, Ruddr's
/// own data, and the rest. A figure the walk couldn't take is null.
@immutable
class DiskReading {
  const DiskReading({
    required this.at,
    this.diskName,
    this.projects = const [],
    this.ruddr,
    this.vmOther,
    this.hostOther,
    this.vmFree,
    this.other,
  });

  /// When the walk that measured it ended.
  final DateTime at;

  /// The main disk as the walk had it, by its name ([Machine.diskName]), which
  /// [hostOther] is of (S920); null where that wasn't known, and from a server
  /// before S920.
  final String? diskName;

  /// Each project, in the order they were made.
  final List<ProjectDisk> projects;

  /// Ruddr's own data: its database, chats' images, pages and its install.
  final int? ruddr;

  /// Where the VM runs inside Windows: what the VM uses inside its disk,
  /// less the projects and Ruddr.
  final int? vmOther;

  /// Where the VM runs inside Windows: the main disk's used space, less the
  /// VM's disk image. That's Windows' part where one drive holds both, and
  /// what else lies there where Windows has a drive of its own
  /// ([Machine.windowsDrive]).
  final int? hostOther;

  /// Where the VM runs inside Windows: what its disk image holds beyond what
  /// it uses inside, free until it's compacted.
  final int? vmFree;

  /// On a machine of its own: its main disk's used space, less the projects
  /// and Ruddr.
  final int? other;
}

/// What a project holds on the disk (S144), in bytes, each part counted
/// once. Null for a part the walk couldn't measure.
@immutable
class ProjectDisk {
  const ProjectDisk({
    required this.project,
    this.folder,
    this.folderParts,
    this.folderUsedAt,
    this.worktrees = const [],
    this.checkouts,
    this.checkoutCount = 0,
    this.scratchpads,
    this.scratchpadFolders = 0,
    this.sessions,
  });

  final ProjectId project;

  /// Its folder, the main checkout, less its worktrees and checkouts inside
  /// it.
  final int? folder;

  /// Its folder's parts, by kind, as a worktree's, with its git history
  /// (S163); null when it couldn't be split.
  final List<DiskPart>? folderParts;

  /// When its folder was last used, as a worktree's (S163).
  final DateTime? folderUsedAt;

  /// Its worktrees, wherever they sit.
  final List<WorktreeDisk> worktrees;

  /// Ruddr's lands and reviews, together, and how many.
  final int? checkouts;
  final int checkoutCount;

  /// Its agents' scratchpads, together, and how many.
  final int? scratchpads;
  final int scratchpadFolders;

  /// Its agents' sessions for its folders, each agent's together (S180,
  /// A147): Claude's transcripts and Codex's rollouts; null with none
  /// measured.
  final int? sessions;

  /// Its worktrees together, of those measured; null with none measured.
  int? get worktreesSize =>
      sumOf([for (final worktree in worktrees) worktree.size]);

  /// All it holds, of what was measured; null with nothing measured.
  int? get total =>
      sumOf([folder, worktreesSize, checkouts, scratchpads, sessions]);
}

/// One of a project's worktrees on the disk (S144).
@immutable
class WorktreeDisk {
  const WorktreeDisk({
    required this.path,
    this.branch,
    this.size,
    this.parts,
    this.usedAt,
  });

  /// Its folder, absolute.
  final String path;

  /// Its branch; null for one detached.
  final String? branch;

  /// What it holds, less what's inside it of others; null when it couldn't
  /// be measured.
  final int? size;

  /// What it holds, by kind, in the server's order (S163); null when it
  /// couldn't be split.
  final List<DiskPart>? parts;

  /// When it was last used (S163): its files' newest change, or its HEAD's,
  /// whichever came last; null when neither could be read.
  final DateTime? usedAt;
}

/// What a part of a worktree on the disk is (S163; machine.md, *A
/// worktree's parts*): the team's scratch, what its builds leave, its
/// tools' caches, its source, what git neither tracks nor ignores, the rest
/// git ignores, and a project's own folder's git history.
enum DiskPartKind {
  scratch,
  buildOutputs,
  toolCaches,
  source,
  untracked,
  otherIgnored,
  gitHistory,
}

/// One part of a worktree on the disk, by kind (S163), in bytes.
@immutable
class DiskPart {
  const DiskPart({
    required this.kind,
    required this.size,
    this.names = const [],
    this.count = 0,
  });

  final DiskPartKind kind;

  /// What it holds, in bytes.
  final int size;

  /// The folders and files found of it, by name, the biggest first, as
  /// `node_modules`, or `.fidelity` for the scratch; none for the source.
  final List<String> names;

  /// How many were found of them: for the scratch, the folders in it.
  final int count;
}

/// The sum of the figures of [parts] that were read, or null when none
/// was.
int? sumOf(Iterable<int?> parts) {
  int? sum;
  for (final part in parts) {
    if (part != null) sum = (sum ?? 0) + part;
  }
  return sum;
}

/// Which of an agent's windows, by its length (other-agents.md, *Usage,
/// read alike*): its five hours, its week, one of its own name, as a
/// model's or a pool's, or one of another length.
enum UsageWindowKind { fiveHours, week, model, other }

/// A window's length, in minutes, by which its kind is read: the five
/// hours' and the week's.
abstract final class WindowLength {
  static const fiveHours = 300;
  static const week = 7 * 24 * 60;
}

/// One of an agent's usage windows, as last read (SPEC §23): Claude's from
/// its status line, Codex's from its rollouts, Antigravity's from its
/// `/usage`, any agent's alike.
@immutable
class UsageWindow {
  const UsageWindow({
    required this.vendor,
    required this.kind,
    required this.usedPercent,
    this.name,
    this.resetsAt,
    this.restartedAt,
    this.minutes,
    this.readAt,
    this.plan,
    this.subscription,
  });

  final AgentKind vendor;
  final UsageWindowKind kind;

  /// How much of it is used, in percent: 0 past its reset, until a newer
  /// reading.
  final double usedPercent;

  /// Its own name, as a model's, Fable, or a pool's, Auto; none for its
  /// agent's own five hours, week, or other.
  final String? name;

  /// When it starts again; none once past it, until a newer reading.
  final DateTime? resetsAt;

  /// When an account read found this window restarted before its reset.
  final DateTime? restartedAt;

  /// How long it runs, in minutes (S145): 300 for the five hours, 10080 for
  /// a week, a billing period's for a pool of a month; null when unknown,
  /// which places no pace mark.
  final int? minutes;

  /// When its share used was read; null when the server didn't say.
  final DateTime? readAt;

  /// The plan its account named as it read it, as Grok's tier, Premium
  /// (S411); null for a source that names none.
  final String? plan;

  /// The subscription it was read of, by its id, among the machine's own
  /// windows ([Machine.remaining]), the one new chats start on (S411;
  /// S383 round 3): null for Main's, and in a subscription's own windows,
  /// which are its.
  final int? subscription;

  /// It started over: none of it used, with no reset, as past its reset or
  /// once reset, until a newer reading.
  UsageWindow startedOver() => UsageWindow(
    vendor: vendor,
    kind: kind,
    usedPercent: 0,
    name: name,
    minutes: minutes,
    readAt: readAt,
    plan: plan,
    subscription: subscription,
  );

  @override
  bool operator ==(Object other) =>
      other is UsageWindow &&
      other.vendor == vendor &&
      other.kind == kind &&
      other.usedPercent == usedPercent &&
      other.name == name &&
      other.resetsAt == resetsAt &&
      other.restartedAt == restartedAt &&
      other.minutes == minutes &&
      other.readAt == readAt &&
      other.plan == plan &&
      other.subscription == subscription;

  @override
  int get hashCode => Object.hash(
    vendor,
    kind,
    usedPercent,
    name,
    resetsAt,
    restartedAt,
    minutes,
    readAt,
    plan,
    subscription,
  );
}
