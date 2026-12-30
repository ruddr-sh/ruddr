import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/awake.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/machine.dart';
import 'out_of_reach.dart' show serverHereProvider;
import 'pairing_state.dart' show pairedPcProvider;
import 'pc_press.dart' show pcPressProvider;
import 'time.dart';

/// The machine's subscriptions your acts change on their way, by their ids
/// (A426): a plan you pick on a token's row.
const subscriptionActs = ActsOn<Subscription>('subscriptions');

/// What keeps the machine awake, which your pick changes on its way: the
/// machine's own, known by [_awakeKey].
const awakeActs = ActsOn<MachineAwake>('what keeps the machine awake');

/// What [awakeActs] know the one thing they are of by.
const _awakeKey = 'awake';

/// The machine's last reading as the phone kept it (A619), for Home's foot
/// alone, dim, until the server's first one: never [machineProvider]'s, which
/// says that the server answers, that hc does and how its disk is. None once
/// it comes, and on a computer.
final machineKeptProvider = Provider<Machine?>(
  (ref) => ref.watch(machineProvider.select((machine) => machine.hasValue))
      ? null
      : switch (ref.watch(backendProvider).machineKept) {
          final kept? => standing(kept),
          null => null,
        },
);

/// The machine as the server read it last (SPEC §23), the last reading
/// standing while its stream opens again after a drop, each of its windows
/// as it stands ([standing]), and its subscriptions as your acts on their
/// way make them ([subscriptionActs]). Until the first reading comes, it
/// has no figure; from then on, a figure a reading hasn't read keeps the
/// last one, as through a restart of the server (S301; [Machine.over]).
final machineProvider = StreamProvider<Machine>((ref) {
  // A phone that pairs with another PC, or its PC where it moved, as Scan
  // again does, reads that one's from its first reading: none of the PC
  // before stands over it (A315).
  ref.watch(
    pairedPcProvider.select(
      (pc) => pc == null ? null : (pc.key, pc.port, pc.addresses.join(' ')),
    ),
  );
  Machine? last;
  return heldWithActs(
    ref,
    subscriptionActs,
    ref.watch(backendProvider).watchMachine().map((reading) {
      final machine = standing(last = reading.over(last));
      ref
          .read(actsProvider.notifier)
          .heard(awakeActs, [?machine.awake], (_) => _awakeKey, whole: true);
      return machine;
    }),
    (machine) => machine.subscriptions,
    (subscription) => subscription.id,
    withList: (machine, made, {required heard}) =>
        machine.copyWith(subscriptions: made),
    // Each reading tells every subscription as the server holds it then.
    whole: true,
  );
});

/// What keeps the machine awake, and your pick (A668; machine.md, *Awake
/// while your agents work*), as a pick of yours on its way makes it; null
/// before the first reading, and from a server that says nothing of it.
/// [Machine.awake] itself is the server's word, no pick over it.
final machineAwakeProvider = Provider<MachineAwake?>((ref) {
  final told = ref.watch(
    machineProvider.select((machine) => machine.value?.awake),
  );
  return told == null ? null : actedOn(ref, awakeActs, _awakeKey, told);
});

/// Sets what you pick of the machine, each an act of yours (A426), read from
/// the frame you pick it, until the server answered it and its next reading
/// tells it, or tells another since, as another device's: a token's plan on
/// its row (subscriptions.md, *Providers*), which its chip and all that
/// weighs the subscription by its plan read, and what keeps the computer
/// awake (A668). Picks of one thing go to the server in turn, so that the
/// last one is what it keeps, however its answers come; one it refuses goes
/// back, the toast saying why (A685).
final machinePicksProvider = Provider<MachinePicks>(MachinePicks.new);

class MachinePicks {
  MachinePicks(this._ref);

  final Ref _ref;

  /// The last pick of each thing sent in turn, which the next one waits for,
  /// by its kind and its key.
  final _turns = <(ActsOn<Object>, Object), Future<void>>{};

  /// Sets the plan of subscription [id], [name], to [plan]
  /// ([Backend.setSubscriptionPlan]).
  void plan(int id, SubscriptionPlan plan, {required String name}) => _pick(
    Touch<Subscription>(
      subscriptionActs,
      id,
      makes: (held) => held.withPlan(plan),
      shows: (held) => held.plan == plan,
      reads: (held) => held.plan,
    ),
    id,
    (backend) => backend.setSubscriptionPlan(id, plan),
    "while setting a subscription's plan",
    on: name,
  );

  /// Sets what keeps the computer awake to [pick] ([Backend.setAwakePick]).
  void awake(AwakePick pick) => _pick(
    Touch<MachineAwake>(
      awakeActs,
      _awakeKey,
      makes: (held) => held.copyWith(pick: pick),
      shows: (held) => held.pick == pick,
      reads: (held) => held.pick,
    ),
    _awakeKey,
    (backend) => backend.setAwakePick(pick),
    'while setting what keeps your computer awake',
  );

  void _pick(
    Touch<Object> touch,
    Object key,
    Future<void> Function(Backend backend) send,
    String doing, {
    String? on,
  }) {
    final of = (touch.on, key);
    final before = _turns[of] ?? Future<void>.value();
    late final Future<void> turn;
    turn = _turns[of] = _ref
        .read(actsProvider.notifier)
        .act([
          touch,
        ], () => before.then((_) => send(_ref.read(backendProvider))))
        .then(
          (_) {},
          onError: (Object error, StackTrace stack) {
            if (!_ref.mounted) return;
            _ref.read(pcPressProvider).failed(error, stack, doing, of: on);
          },
        )
        .whenComplete(() {
          if (identical(_turns[of], turn)) _turns.remove(of);
        });
  }
}

/// [machine] with the windows that stand (S286; other-agents.md, *Usage,
/// read alike*): an agent whose account's last read failed keeps those read
/// since it alone, of its own and of each subscription's, so that a failed
/// read hides nothing fresh and nothing it may have left stale shows, in
/// Providers, on the status bar or on the phone's foot; and it reads as
/// read when the newest of them was (machine.md, *Providers*), never when
/// one it hides was. A subscription keeps the others apart, as [stale],
/// for the windows it has, but one read under its own login file, as
/// Grok's other than Main, which its agent's account's read speaks not
/// for (S383; [Subscription.readApart]); and so do the status bar's
/// windows of one of those, as each says whose it is
/// ([UsageWindow.subscription]), never its agent's (S411; S383 round 3).
/// The server keeps them with their time, as it read them.
Machine standing(Machine machine) {
  final failedAt = _failedAt(machine);
  if (failedAt.isEmpty) return machine;
  bool stands(UsageWindow window) => _stands(failedAt, window);
  // The subscriptions read apart, by their agent and their id (S383).
  final readApart = {
    for (final subscription in machine.subscriptions)
      if (subscription.readApart) (subscription.vendor, subscription.id),
  };
  final remaining = [
    for (final window in machine.remaining)
      if (readApart.contains((window.vendor, window.subscription)) ||
          stands(window))
        window,
  ];
  final subscriptions = [
    for (final subscription in machine.subscriptions)
      // One read under its own login stands apart from its agent's
      // account's (S383).
      if (subscription.readApart)
        subscription
      else
        subscription.withWindows(
          [
            for (final window in subscription.windows)
              if (stands(window)) window,
          ],
          stale: [
            for (final window in subscription.windows)
              if (!stands(window)) window,
          ],
        ),
  ];
  DateTime? newestOf(AgentKind vendor) =>
      [
        for (final window in [
          ...remaining,
          for (final subscription in subscriptions) ...subscription.windows,
        ])
          if (window.vendor == vendor) ?window.readAt,
      ].fold(
        null,
        (newest, at) => newest == null || at.isAfter(newest) ? at : newest,
      );
  return machine.copyWith(
    remaining: remaining,
    providers: [
      for (final reading in machine.providers)
        failedAt.containsKey(reading.vendor)
            ? reading.withReadAt(newestOf(reading.vendor))
            : reading,
    ],
    subscriptions: subscriptions,
  );
}

/// When each agent whose account's last read failed failed, by its kind
/// (S286), as [machine]'s readings say it.
Map<AgentKind, DateTime?> _failedAt(Machine machine) => {
  for (final reading in machine.providers)
    if (reading.state == ProviderReadState.failed)
      reading.vendor: reading.failedAt,
};

/// Whether [window] stands ([standing]) while the accounts in [failedAt]
/// failed their last read ([_failedAt]): its own account's didn't, or it
/// was read since. Whatever stands for none read since, with no time of
/// its own, doesn't.
bool _stands(Map<AgentKind, DateTime?> failedAt, UsageWindow window) =>
    !failedAt.containsKey(window.vendor) ||
    switch ((window.readAt, failedAt[window.vendor])) {
      (final read?, final since?) => read.isAfter(since),
      _ => false,
    };

/// A figure's level, by its fixed levels (shell.md, *Machine colours, in
/// the panel only*): green, orange or red. Only the Machine panel colours by
/// it; the status bar stays plain.
enum Level { ok, warn, bad }

/// One of the machine's figures as the status bar and the Machine panel
/// read it: [shown], the whole percent, or null while the server has none,
/// never 0 (machine.md, A41), and its [level] at that percent, so that a
/// colour never disagrees with the number beside it. A figure drawn plain,
/// as Windows' own RAM, has none.
@immutable
class Figure {
  const Figure(this.shown, [this.level]);

  final int? shown;
  final Level? level;

  /// What it reads: its percent, or – while there is none.
  String get label => switch (shown) {
    final shown? => '$shown%',
    null => '–',
  };
}

/// Windows' CPU in use: orange from 50%, red over 70%.
Figure cpuOf(Machine machine) =>
    _inUse(machine.cpu?.round().clamp(0, 100), orangeFrom: 50, redOver: 70);

/// RAM as really used, of Windows' RAM (shell.md, *RAM as really used*):
/// orange from 90%, red over 95%.
Figure ramOf(Machine machine) => _inUse(
  _percentOf(machine.ramUsed, machine.ramTotal),
  orangeFrom: 90,
  redOver: 95,
);

/// How full Disk's drive is ([diskDriveOf]), as its tile, the status bar and
/// the phone's foot say it.
Figure diskOf(Machine machine) => driveFigure(diskDriveOf(machine));

/// How full [drive] is: orange from 85%, red over 90%; none for one that isn't
/// read.
Figure driveFigure(MachineDrive drive) =>
    _inUse(_percentOf(drive.used, drive.total), orangeFrom: 85, redOver: 90);

/// The drives Disk tells (design page 140): the machine's main disk, the one
/// your work is on, and after it Windows' own, where WSL's disk stands on
/// another ([Machine.windowsDrive]).
List<MachineDrive> drivesOf(Machine machine) => [
  MachineDrive(
    name: mainDiskOf(machine),
    total: machine.diskTotal,
    free: machine.diskFree,
  ),
  ?machine.windowsDrive,
];

/// The one of the machine's drives that Disk's one figure is of, wherever it
/// stands (two-drives/p1 A): the closest to full, by the share of it in use,
/// however alike the two read, and the one your work is on where it's the same.
/// One that isn't read never counts as the fuller.
MachineDrive diskDriveOf(Machine machine) {
  double full(MachineDrive drive) => switch ((drive.used, drive.total)) {
    (final used?, final total?) when total > 0 => used / total,
    _ => -1,
  };
  return drivesOf(
    machine,
  ).reduce((fullest, each) => full(each) > full(fullest) ? each : fullest);
}

/// What the walk [disk] read on [machine]'s main disk outside the VM's disk
/// image ([DiskReading.hostOther]): Windows' part where one drive holds both,
/// and what else lies there where Windows has a drive of its own. None for a
/// walk of another disk, as the last one before WSL's disk moved, which stands
/// until the next: by the name it has, or, from a server before S920, which
/// names none, for a machine that tells two drives.
int? besideVmOf(Machine machine, DiskReading disk) {
  final ofMain = switch (disk.diskName) {
    final name? => name == mainDiskOf(machine),
    null => machine.windowsDrive == null,
  };
  return ofMain ? disk.hostOther : null;
}

/// What's wrong with the drive that Disk's figure is of ([diskDriveOf]): none
/// while the figure is Windows' own drive's, as the server tells it of the one
/// your work is on alone (S749).
DiskTrouble? _troubleOf(Machine machine) =>
    diskDriveOf(machine) == machine.windowsDrive ? null : machine.diskTrouble;

/// Disk by the name of the drive its figure is of ([diskDriveOf]), as "C:",
/// where the machine tells two; null where it has one to tell.
String? diskNamed(Machine machine) =>
    machine.windowsDrive == null ? null : diskDriveOf(machine).name;

/// How much of [window] is left: orange under 50%, red under 20%; none
/// without the window.
Figure leftOf(UsageWindow? window) {
  if (window == null) return const Figure(null);
  return _leftFigure((100 - window.usedPercent).round());
}

/// [shown], a whole percent left, at its level, as [leftOf] reads one.
Figure _leftFigure(int left) {
  final shown = left.clamp(0, 100);
  return Figure(
    shown,
    shown < 20
        ? Level.bad
        : shown < 50
        ? Level.warn
        : Level.ok,
  );
}

Figure _inUse(int? shown, {required int orangeFrom, required int redOver}) {
  if (shown == null) return const Figure(null);
  return Figure(
    shown,
    shown > redOver
        ? Level.bad
        : shown >= orangeFrom
        ? Level.warn
        : Level.ok,
  );
}

/// The whole percent [part] is of [whole], or null without either.
int? _percentOf(int? part, int? whole) {
  if (part == null || whole == null || whole <= 0) return null;
  return (part * 100 / whole).round().clamp(0, 100);
}

/// [bytes] in whole GB, as Windows counts them (1024³).
int gigabytes(int bytes) => (bytes / (1 << 30)).round();

/// [bytes] in whole GB, as "105 GB", under one in the unit below, as "500 MB",
/// where it matters most, and from 1024 of them in TB, as "1.5 TB".
String wholeSizeLabel(int bytes) => bytes < 1 << 30 || bytes >= 1 << 40
    ? sizeLabel(bytes)
    : '${gigabytes(bytes)} GB';

/// [used] of [total], both in GB, as "42 of 80 GB", or with less than one
/// used, "500 MB of 80 GB".
String usedOfLabel(int used, int total) =>
    '${used < 1 << 30 ? wholeSizeLabel(used) : gigabytes(used)} of '
    '${gigabytes(total)} GB';

/// The agents Providers and the status bar show (other-agents.md, *Usage,
/// read alike*), in the registry's order ([Agents]): each it lists, whether
/// or not it was read yet, then any other whose windows or reading the
/// server sent, as it sent them, an agent the app has never heard of
/// among them; but none the server says isn't on this machine (S285).
List<AgentKind> agentsShown(Machine machine, Agents agents) {
  final listed = agents.kinds;
  final notHere = {
    for (final reading in machine.providers)
      if (reading.state == ProviderReadState.notHere) reading.vendor,
  };
  return [
    for (final kind in [
      ...listed,
      ...{
        for (final window in machine.remaining) window.vendor,
        for (final reading in machine.providers) reading.vendor,
      }.where((kind) => !listed.contains(kind)),
    ])
      if (!notHere.contains(kind)) kind,
  ];
}

/// How long [window] runs, in words, as its name says it (other-agents.md,
/// *Usage, read alike*): "5 h", "week", "month" for 28 to 31 days, and any
/// other length exactly, so that two lengths never read alike: in hours and
/// minutes under a day, as "2 h" or "1 h 30 m", in days and hours from one,
/// as "3 d" or "1 d 12 h"; its kind's, the five hours' or the week's, where
/// the server gave no length; none for another with none.
String? lengthWords(UsageWindow window) {
  final minutes =
      window.minutes ??
      switch (window.kind) {
        UsageWindowKind.fiveHours => WindowLength.fiveHours,
        UsageWindowKind.week => WindowLength.week,
        UsageWindowKind.model || UsageWindowKind.other => null,
      };
  if (minutes == null || minutes <= 0) return null;
  if (minutes == WindowLength.week) return 'week';
  if (minutes >= 28 * _day && minutes <= 31 * _day) return 'month';
  final days = minutes ~/ _day;
  final hours = minutes % _day ~/ 60;
  final rest = minutes % 60;
  return [
    if (days > 0) '$days d',
    if (hours > 0) '$hours h',
    if (rest > 0) '$rest m',
  ].join(' ');
}

/// [window]'s name, as its row in Providers and its figure on the status
/// bar say it (other-agents.md, *Usage, read alike*): its own name and its
/// length, as "Fable · week" or "Auto · month"; its length alone for one
/// with no name of its own, as "5 h", "Week" or "Month".
String windowNameOf(UsageWindow window) {
  final length = lengthWords(window);
  return switch ((window.name, length)) {
    (final name?, final length?) => '$name · $length',
    (final name?, null) => name,
    (null, final length?) => '${length[0].toUpperCase()}${length.substring(1)}',
    (null, null) => '',
  };
}

/// What the server last heard of [vendor], if it heard anything.
ProviderReading? providerOf(Machine machine, AgentKind vendor) =>
    machine.providers.where((reading) => reading.vendor == vendor).firstOrNull;

/// [agent]'s windows as Providers lists them (other-agents.md, *Usage, read
/// alike*): one row for each window the server sent, in its order, each by
/// its name ([windowNameOf]); none before any was read.
List<(String, UsageWindow)> windowsOf(Machine machine, AgentKind agent) =>
    _named([
      for (final window in machine.remaining)
        if (window.vendor == agent) window,
    ]);

/// Why [agent]'s account's last read failed, in its reader's words, while
/// it has (S285): what the tip of its head in Providers says.
String? readFailureOf(Machine machine, AgentKind agent) {
  final reading = providerOf(machine, agent);
  return reading?.state == ProviderReadState.failed ? reading?.failure : null;
}

/// Whether Providers and the status bar say [agent] is not reported
/// (other-agents.md, *Usage, read alike*): its account's last read failed,
/// and none of its windows stands ([standing]), so it has no row, combined
/// across its subscriptions or not. [read] is the bar's reading of
/// [agent], when it has it ([barReadingOf]), which it reads once.
bool notReported(Machine machine, AgentDescriptor agent, {BarReading? read}) =>
    providerOf(machine, agent.kind)?.state == ProviderReadState.failed &&
    (read ?? barReadingOf(machine, agent)).windows.isEmpty;

/// [windows], each by its name, in their order; a later one of a name an
/// earlier one has stands under it, as one row has one name.
List<(String, UsageWindow)> _named(Iterable<UsageWindow> windows) {
  final names = <String>{};
  return [
    for (final window in windows)
      if (windowNameOf(window) case final name when names.add(name))
        (name, window),
  ];
}

/// Whether [agent] takes subscriptions, as its descriptor says: tokens,
/// as Claude's ([AgentCan.subscriptions]), or login files, as Grok's
/// ([AgentCan.loginSubscriptions]; S383), each with its own
/// ([Machine.subscriptionsOf]).
bool subscribes(AgentDescriptor agent) =>
    agent.can.contains(AgentCan.subscriptions) ||
    agent.can.contains(AgentCan.loginSubscriptions);

/// Whether Providers and the status bar show [agent] combined
/// (subscriptions.md, *Providers*, p2 A; *Grok's subscriptions*): it has a
/// subscription beside Main, and of them one at least is weighed by a plan
/// ([combining]).
bool combines(Machine machine, AgentDescriptor agent) =>
    subscribes(agent) &&
    machine.subscriptionsOf(agent.kind).length > 1 &&
    combining(machine, agent).isNotEmpty;

/// [agent]'s subscriptions whose weeks weigh their parts of its combined
/// bars ([Subscription.weeks]): a token's, on its plan, Pro's until it's
/// set ([AgentCan.subscriptions]); a login file's, on the plan its tier
/// names, as Grok's Premium (S411; grok-subs/p2 A), one whose tier names
/// none, or not read yet, standing apart ([standsApart]).
List<Subscription> combining(Machine machine, AgentDescriptor agent) => [
  for (final each in machine.subscriptionsOf(agent.kind))
    if (!standsApart(agent, each)) each,
];

/// Whether [each], one of [agent]'s subscriptions, stands apart from its
/// combined row, with its own bars: a login file's whose tier names none
/// of its agent's plans, or that wasn't read yet (S411; grok-subs/p2 A).
bool standsApart(AgentDescriptor agent, Subscription each) =>
    agent.can.contains(AgentCan.loginSubscriptions) && each.weighedBy == null;

/// Whether Providers shows each of [agent]'s subscriptions apart, with its
/// own bars (S383): it has one beside Main, and none is weighed by a plan
/// that could combine it ([combining]), as Grok's not read yet.
bool apart(Machine machine, AgentDescriptor agent) =>
    subscribes(agent) &&
    machine.subscriptionsOf(agent.kind).length > 1 &&
    combining(machine, agent).isEmpty;

/// Whether [agent]'s own windows ([windowsOf]), as Providers lists them
/// uncombined, are those of a subscription that's out (design page 66):
/// with its one subscription out until a time.
bool ownOut(Machine machine, AgentDescriptor agent) {
  final subscriptions = machine.subscriptionsOf(agent.kind);
  return subscribes(agent) &&
      subscriptions.length == 1 &&
      subscriptions.single.outUntil != null;
}

/// What Providers and the status bar's vendors draw of the machine's
/// reading: each vendor's windows, its subscriptions, and what the server
/// last heard of each, or of the vendors [only] names those alone. Two are
/// equal when they hold the same, so that a reading that changes only the
/// machine's own figures, its CPU, its memory or what holds them, or
/// another vendor's, leaves the vendors as they stand.
@immutable
class VendorsReading {
  VendorsReading(Machine? machine, {List<AgentKind>? only})
    : remaining = _theirs(machine?.remaining, only, (each) => each.vendor),
      providers = _theirs(machine?.providers, only, (each) => each.vendor),
      subscriptions = _theirs(
        machine?.subscriptions,
        only,
        (each) => each.vendor,
      );

  /// Of [all], what belongs to a vendor [only] names, or all of it.
  static List<T> _theirs<T>(
    List<T>? all,
    List<AgentKind>? only,
    AgentKind Function(T each) vendor,
  ) => all == null
      ? const []
      : only == null
      ? all
      : [
          for (final each in all)
            if (only.contains(vendor(each))) each,
        ];

  final List<UsageWindow> remaining;
  final List<ProviderReading> providers;
  final List<Subscription> subscriptions;

  /// A machine that holds them alone, as Providers' rows read it.
  Machine get machine => Machine(
    remaining: remaining,
    providers: providers,
    subscriptions: subscriptions,
  );

  @override
  bool operator ==(Object other) =>
      other is VendorsReading &&
      listEquals(other.remaining, remaining) &&
      listEquals(other.providers, providers) &&
      listEquals(other.subscriptions, subscriptions);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(remaining),
    Object.hashAll(providers),
    Object.hashAll(subscriptions),
  );
}

/// One of an agent's windows as the status bar shows it (other-agents.md,
/// *Usage, read alike*): its [name], as its row in Providers says it, its
/// [own] name and its [length], what's [left], and when each window it
/// stands for resets, a combined one's of each subscription.
@immutable
class BarWindow {
  const BarWindow({
    required this.name,
    required this.left,
    this.own,
    this.length,
    this.resets = const [],
  });

  final String name;

  /// Its own name, as Fable, by which A167 kept a model's figure off the
  /// bar ([BarWindowsHidden]); none for one with none.
  final String? own;

  /// How long it runs, in words ([lengthWords]); none where unknown.
  final String? length;

  final Figure left;
  final List<DateTime> resets;

  /// The first of its resets after [now]; none with none to come.
  DateTime? resetAfter(DateTime now) => _firstAfter(resets, now);
}

/// What the status bar shows of an agent (other-agents.md, *Usage, read
/// alike*; the providers page's `#bar`): its [windows], the one that leads
/// it first ([lead]), its week, or its longest where it has none, as a
/// pool's month; then the rest in Providers' order. With its
/// subscriptions combined, each is the combined row's, the week's left in
/// all, with no subscription's name, and its time any subscription's next
/// reset. None before any window was read.
@immutable
class BarReading {
  const BarReading(this.windows);

  final List<BarWindow> windows;

  /// The window that leads its figure on the bar, its mini bar's; none
  /// before any was read.
  BarWindow? get lead => windows.firstOrNull;
}

/// [agent] as the status bar reads it ([BarReading]): with its
/// subscriptions combined ([combines]), as [combinedOf] folds them; else
/// its own windows.
BarReading barReadingOf(Machine machine, AgentDescriptor agent) {
  if (combines(machine, agent)) {
    return BarReading(
      _leading([
        for (final row in combinedOf(machine, agent))
          (
            BarWindow(
              name: row.name,
              own: row.own,
              length: row.length,
              left: row.left,
              resets: [for (final reset in row.resets) reset.at],
            ),
            row.kind,
            null,
          ),
      ]),
    );
  }
  return BarReading(
    _leading([
      for (final (name, window) in windowsOf(machine, agent.kind))
        (
          BarWindow(
            name: name,
            own: window.name,
            length: lengthWords(window),
            left: leftOf(window),
            resets: [?window.resetsAt],
          ),
          window.kind,
          window.minutes,
        ),
    ]),
  );
}

/// [windows], each with its kind and its length, the one that leads first
/// (other-agents.md, *Usage, read alike*): the week, the agent's own before
/// one named, as a pool of a week; or where there's none the first of the
/// longest; then the rest in their order.
List<BarWindow> _leading(List<(BarWindow, UsageWindowKind, int?)> windows) {
  if (windows.isEmpty) return const [];
  var lead = windows.indexWhere((each) => each.$2 == UsageWindowKind.week);
  if (lead < 0) {
    lead = windows.indexWhere((each) => each.$3 == WindowLength.week);
  }
  if (lead < 0) {
    lead = 0;
    for (final (index, (_, _, minutes)) in windows.indexed) {
      if ((minutes ?? 0) > (windows[lead].$3 ?? 0)) lead = index;
    }
  }
  return [
    windows[lead].$1,
    for (final (index, (window, _, _)) in windows.indexed)
      if (index != lead) window,
  ];
}

/// When what the status bar and Providers say of the vendors' resets next
/// changes after [now]: as one of the minutes left to a reset either may
/// show goes down by one, of the machine's windows or of any
/// subscription's, or to the return of one out of its week, which the
/// combined week counts as its reset (A220), or of one a model's own week
/// holds out, which that model's bar counts so (A378).
DateTime? barResetChange(Machine machine, DateTime now) => _nextMinuteChange([
  for (final window in machine.remaining) window.resetsAt,
  for (final each in machine.subscriptions) ...[
    for (final window in each.windows) window.resetsAt,
    each.weekOutUntil,
    ...each.modelsOutUntil.values,
  ],
], now);

/// [subscription]'s windows as Providers lists them when it's opened per
/// subscription, as [windowsOf] lists an agent's.
List<(String, UsageWindow)> windowsOfSubscription(Subscription subscription) =>
    _named(subscription.windows);

/// One of an agent's windows across its subscriptions on plans
/// (subscriptions.md, *Providers*, p2 A; [combines]), as Claude's: each
/// one's room, one after the
/// other from the left,
/// as shares of the bar, each subscription's part its plan's week, and
/// what's left in all, with one pace mark for the whole bar while it has
/// room ([paceAt]).
@immutable
class CombinedWindow {
  const CombinedWindow({
    required this.name,
    required this.kind,
    required this.rooms,
    required this.left,
    this.own,
    this.length,
    this.resets = const [],
    this.unreported = const [],
    this.paces = const [],
  });

  /// Each subscription's own of this window that adds to the bar's pace,
  /// its room in it and its rate, by the share of the bar its whole window
  /// fills: its plan's week over those of all the subscriptions this
  /// window combines. One out of it adds none (L385).
  final List<({UsageWindow window, double share})> paces;

  /// How fast the bar is used at the pace its subscriptions have kept, as
  /// a share of it a microsecond: each one's used share of its own window
  /// over the time gone in it by its reading, at [now] when the server
  /// didn't say when, times its [paces] share, as [runOutOf] reads a
  /// single window. One that can't tell, without its length or its reset,
  /// adds none.
  double _rateAt(DateTime now) {
    var rate = 0.0;
    for (final (:window, :share) in paces) {
      final start = _paceStart(window);
      if (start == null) continue;
      final gone = (window.readAt ?? now).difference(start);
      if (gone <= Duration.zero) continue;
      rate += window.usedPercent / 100 * share / gone.inMicroseconds;
    }
    return rate;
  }

  /// Where its pace mark stands on the bar at [now] (subscriptions.md,
  /// *Providers*, "Its pace mark is the whole bar's"; L385): at the share
  /// still to run of the week its subscriptions' pace together implies,
  /// within the parts of the bar not out of it: the time their used part
  /// took at that pace, then the time to its reset, the soonest of theirs.
  /// With one subscription that's its own window's, so the mark stands
  /// where [paceOf]'s does; and the bar's fill, their rooms together, stops
  /// short of it exactly when that pace runs out before the reset. None
  /// with nothing left, nothing used, or no reset to come.
  double? paceAt(DateTime now) {
    final shown = left.shown;
    if (shown == null || shown == 0) return null;
    final (reset, rate) = (resetAfter(now), _rateAt(now));
    if (reset == null || rate <= 0) return null;
    final live = paces.fold(0.0, (sum, part) => sum + part.share);
    final toReset = reset.difference(now).inMicroseconds;
    return live * toReset / ((live - _fill) / rate + toReset);
  }

  /// How much of the bar its rooms fill together.
  double get _fill => rooms.fold(0.0, (sum, room) => sum + room);

  /// What resting on its pace mark says at [now], for the whole bar and
  /// naming no subscription, as a single window's [paceTip] says it: when
  /// the bar runs out at its pace, its rooms together used at [_rateAt], or
  /// that it lasts past its reset, with how much faster it could go and
  /// still last, its rooms over what that pace uses of it by the reset.
  /// None where it has no mark.
  String? paceTipAt(DateTime now, Hours hours) {
    final reset = resetAfter(now);
    if (paceAt(now) == null || reset == null) return null;
    final (fill, rate) = (_fill, _rateAt(now));
    final runsOut = now.add(Duration(microseconds: (fill / rate).round()));
    return paceWords(
      now,
      hours,
      resetsAt: reset,
      runsOut: runsOut.isBefore(reset) ? runsOut : null,
      room: fill / (rate * reset.difference(now).inMicroseconds),
    );
  }

  /// Each of [resets] still to come at [now], the soonest first, as a tip
  /// names them: the first's after [what] and "resets", as "Second's week
  /// resets Sun 02:31", or with no [what] "Second's resets Sun 02:31", the
  /// rest by their time alone, as "Main's Mon 12:31". The status bar's
  /// Claude names the week's so ([combinedTip]), and Providers' words each
  /// bar's ([resetsTipAt]).
  List<String> resetsNamed(DateTime now, Hours hours, {String? what}) {
    final coming = [
      for (final reset in resets)
        if (reset.at.isAfter(now)) reset,
    ]..sort((a, b) => a.at.compareTo(b.at));
    return [
      for (final (index, reset) in coming.indexed)
        index == 0
            ? "${reset.name}'s ${what == null ? '' : '$what '}resets "
                  '${tryLabel(reset.at, now, hours)}'
            : "${reset.name}'s ${tryLabel(reset.at, now, hours)}",
    ];
  }

  /// What resting on its words says at [now] (design page 66): each
  /// subscription's reset ([resetsNamed]), the window named by its length
  /// after its own name, as "Second's week resets Sun 02:31 · Main's Mon
  /// 12:31" or "Main's 5 h resets 14:00 · Second's 16:00", then each part
  /// that isn't reported as such ([unreported]), as "Second: not reported,
  /// its week's room" (A378); none with fewer than two resets to come and
  /// no such part, its words saying it all.
  String? resetsTipAt(DateTime now, Hours hours) {
    final window = [?own, ?length].join(' ');
    final named = resetsNamed(now, hours, what: window.isEmpty ? name : window);
    if (unreported.isEmpty && named.length < 2) return null;
    return [
      ...named,
      for (final each in unreported) "$each: not reported, its week's room",
    ].join(' · ');
  }

  /// Which window, by its name ([windowNameOf]), as 5 h, Week or Fable ·
  /// week, and its kind.
  final String name;
  final UsageWindowKind kind;

  /// Its own name, as Fable, and how long it runs, in words, as the
  /// windows it combines have them ([lengthWords]).
  final String? own;
  final String? length;

  /// Each subscription's room, in their order, each a share of the whole
  /// bar: what's left of its own window, over its part of the bar.
  final List<double> rooms;

  /// What's left in all, in whole percent, rounded down so that it's never
  /// more than chats can still use; none while no subscription read it.
  final Figure left;

  /// When each window it combines resets, in the subscriptions' order, by
  /// its subscription's name.
  final List<({String name, DateTime at})> resets;

  /// The subscriptions whose part of a model's own week is their own
  /// week's room, as none of their readings reports that model's (A378),
  /// as a token's Fable: by their names, in their order. One out of its
  /// week names its return in [resets] too, as that part's reset; one a
  /// limit on that model holds out isn't one of them, its part that
  /// limit's, its return in [resets].
  final List<String> unreported;

  /// The first of [resets] after [now], as its row says it; none with none
  /// to come.
  DateTime? resetAfter(DateTime now) =>
      _firstAfter([for (final reset in resets) reset.at], now);

  @override
  bool operator ==(Object other) =>
      other is CombinedWindow &&
      other.name == name &&
      other.kind == kind &&
      other.own == own &&
      other.length == length &&
      listEquals(other.rooms, rooms) &&
      other.left.shown == left.shown &&
      listEquals(other.resets, resets) &&
      listEquals(other.unreported, unreported) &&
      listEquals(other.paces, paces);

  @override
  int get hashCode => Object.hash(
    name,
    kind,
    own,
    length,
    Object.hashAll(rooms),
    left.shown,
    Object.hashAll(resets),
    Object.hashAll(unreported),
    Object.hashAll(paces),
  );
}

/// The windows across the subscriptions (subscriptions.md, *Providers*),
/// each by its name, as the subscriptions read them, Main's first:
/// - the five hours only while every subscription with its week left has
///   five hours of its own, as read since a failed read or before it
///   ([Subscription.stale]), combining those read since alone;
/// - then the week, combining each subscription that read it and each out
///   of it;
/// - then each other window, combining each subscription that read it;
///   a model's own week, as Fable's, combining each of them (A378;
///   subscriptions.md, *A model's own week counts for that model's
///   chats*): one that reads it as it reads it, and one none of whose
///   readings reports it, as a token's, by its own week's room, as new
///   chats of that model start on it, none while that model's own week
///   holds it out as the server's room reads it
///   ([Subscription.modelsOutUntil]), that its reset.
///
/// Each subscription's part of a bar is its plan's week ([Subscription.weeks]),
/// filled by what's left of its own window. One out of its week counts none
/// until it resets, in the windows it has, and in the week's whether it read
/// it or not, its reset there its return, as Providers says it, whatever its
/// reading names (A220): the week stands while one is out of it, though none
/// read it, unless its account's last read failed, which says it's not
/// reported ([notReported]). One that hasn't read a window stands out of
/// it. Those that stand apart take no part ([combining]; S411), nor does
/// one whose token isn't confirmed yet (S779), whose room no rule of
/// Ruddr's uses.
List<CombinedWindow> combinedOf(Machine machine, AgentDescriptor agent) {
  final subscriptions = [
    for (final each in combining(machine, agent))
      if (each.unconfirmedSince == null) each,
  ];
  bool hasWeek(Subscription each) => each.weekOutUntil == null;
  UsageWindow? windowOf(Subscription each, String name) =>
      windowsOfSubscription(
        each,
      ).where((window) => window.$1 == name).firstOrNull?.$2;
  // Each window's name, with the first of it a subscription read.
  final named = <String, UsageWindow>{};
  for (final each in subscriptions) {
    for (final (name, window) in windowsOfSubscription(each)) {
      named.putIfAbsent(name, () => window);
    }
  }
  // The week none read, as every row, stands through the failed-read
  // check ([standing]): never while its account's read failed (A198).
  if (subscriptions.any((each) => !hasWeek(each)) &&
      !named.values.any((window) => window.kind == UsageWindowKind.week) &&
      _stands(_failedAt(machine), _unreadWeek)) {
    named[windowNameOf(_unreadWeek)] = _unreadWeek;
  }
  bool ofKind(UsageWindow window, UsageWindowKind kind) => window.kind == kind;
  final withWeek = subscriptions.where(hasWeek);
  CombinedWindow combine(
    String name,
    UsageWindow first, {
    required UsageWindow? Function(Subscription each) windowOf,
    required bool Function(Subscription each) out,
    DateTime? Function(Subscription each)? backOf,
    bool Function(Subscription each)? unreported,
  }) => _combine(
    subscriptions,
    name,
    first.kind,
    own: first.name,
    length: lengthWords(first),
    windowOf: windowOf,
    out: out,
    backOf: backOf,
    unreported: unreported,
  );
  // Whether it has window [name], read since its account's read failed
  // or before it (S286): a stale window still says it has it.
  bool has(Subscription each, String name) =>
      windowOf(each, name) != null ||
      each.stale.any((window) => windowNameOf(window) == name);
  // Its own week, which a model's own it doesn't report takes the room of
  // (A378).
  UsageWindow? weekOf(Subscription each) => each.windows
      .where((window) => ofKind(window, UsageWindowKind.week))
      .firstOrNull;
  return [
    for (final MapEntry(key: name, value: first) in named.entries)
      if (ofKind(first, UsageWindowKind.fiveHours) &&
          withWeek.isNotEmpty &&
          withWeek.every((each) => has(each, name)))
        combine(
          name,
          first,
          windowOf: (each) => hasWeek(each) ? windowOf(each, name) : null,
          // With its week left, it's out of its five hours, or of a window
          // no reading names.
          out: (each) => each.outUntil != null,
        ),
    for (final MapEntry(key: name, value: first) in named.entries)
      if (ofKind(first, UsageWindowKind.week))
        combine(
          name,
          first,
          windowOf: (each) => windowOf(each, name),
          out: (each) => !hasWeek(each),
          // Out of its week, it counts none in the week's bar whether it
          // read it or not, back once its week is (A220).
          backOf: (each) => each.weekOutUntil,
        ),
    for (final MapEntry(key: name, value: first) in named.entries)
      if (ofKind(first, UsageWindowKind.model))
        combine(
          name,
          first,
          // One that doesn't report it, by its own week's room (A378).
          windowOf: (each) =>
              has(each, name) ? windowOf(each, name) : weekOf(each),
          out: (each) =>
              !hasWeek(each) ||
              (!has(each, name) && each.modelsOutUntil[first.name] != null),
          // One that doesn't report it is back once that model's own week
          // and its week both are, the later of them: its room comes back
          // then, which the bar's soonest reset says (subscriptions.md,
          // *Providers*).
          backOf: (each) => has(each, name)
              ? null
              : _later(each.modelsOutUntil[first.name], each.weekOutUntil),
          unreported: (each) =>
              !has(each, name) && each.modelsOutUntil[first.name] == null,
        )
      else if (ofKind(first, UsageWindowKind.other))
        combine(
          name,
          first,
          windowOf: (each) => windowOf(each, name),
          out: (each) => !hasWeek(each),
        ),
  ];
}

/// Window [name] across [subscriptions]: each that takes part, the one
/// [windowOf] gives, filling its plan's part of the bar with what's left of
/// it, or none while it's [out]; one [out] that [backOf] says is back at a
/// time, taking its part with none left whether it has one to give or not,
/// and resetting then, whatever its own names; the rest standing out of it.
/// One [unreported] fills its part from the window [windowOf] gives in this
/// one's place, whose reset isn't this window's, and is named apart,
/// [backOf] saying when it's back while it's [out] (A378).
CombinedWindow _combine(
  List<Subscription> subscriptions,
  String name,
  UsageWindowKind kind, {
  required String? own,
  required String? length,
  required UsageWindow? Function(Subscription each) windowOf,
  required bool Function(Subscription each) out,
  DateTime? Function(Subscription each)? backOf,
  bool Function(Subscription each)? unreported,
}) {
  final windows = [for (final each in subscriptions) windowOf(each)];
  final backs = [
    for (final each in subscriptions) out(each) ? backOf?.call(each) : null,
  ];
  // Those whose part isn't reported as such, whose window's reset isn't
  // this window's.
  final aside = [
    for (final each in subscriptions) unreported?.call(each) ?? false,
  ];
  final lefts = [
    for (final (index, each) in subscriptions.indexed)
      switch (windows[index]) {
        null when backs[index] != null => 0.0,
        null => null,
        _ when out(each) => 0.0,
        final window => (100 - window.usedPercent).clamp(0.0, 100.0),
      },
  ];
  final whole = [
    for (final (index, each) in subscriptions.indexed)
      if (lefts[index] != null) each.weeks,
  ].fold(0, (sum, weeks) => sum + weeks);
  final rooms = [
    for (final (index, each) in subscriptions.indexed)
      switch (lefts[index]) {
        final left? when whole > 0 => left / 100 * each.weeks / whole,
        _ => 0.0,
      },
  ];
  final inAll = [
    for (final (index, each) in subscriptions.indexed)
      if (lefts[index] case final left?) left * each.weeks,
  ].fold(0.0, (sum, part) => sum + part);
  return CombinedWindow(
    name: name,
    kind: kind,
    own: own,
    length: length,
    rooms: rooms,
    // Rounded down, past what a sum of fractions can lose.
    left: whole == 0
        ? const Figure(null)
        : _leftFigure((inAll / whole + 1e-9).floor()),
    resets: [
      for (final (index, window) in windows.indexed)
        if (backs[index] ?? (aside[index] ? null : window?.resetsAt)
            case final at?)
          (name: subscriptions[index].name, at: at),
    ],
    unreported: [
      for (final (index, each) in subscriptions.indexed)
        if (aside[index] && lefts[index] != null) each.name,
    ],
    paces: [
      for (final (index, each) in subscriptions.indexed)
        if (windows[index] case final window?
            when lefts[index] != null && !out(each) && whole > 0)
          (window: window, share: each.weeks / whole),
    ],
  );
}

/// The later of [a] and [b]; either without the other; none with neither.
DateTime? _later(DateTime? a, DateTime? b) =>
    a == null || (b != null && b.isAfter(a)) ? b : a;

/// The week as Claude's combined row names it while no subscription read
/// one ([combinedOf]): its kind and length alone, by which [windowNameOf]
/// and [lengthWords] say it, as a read week with no name of its own.
const _unreadWeek = UsageWindow(
  vendor: AgentKind.claude,
  kind: UsageWindowKind.week,
  usedPercent: 0,
  minutes: WindowLength.week,
);

/// The first of [times] after [now]; none with none.
DateTime? _firstAfter(List<DateTime> times, DateTime now) {
  DateTime? first;
  for (final at in times) {
    if (!at.isAfter(now)) continue;
    if (first == null || at.isBefore(first)) first = at;
  }
  return first;
}

/// The start used by all pace projections. A window that restarted early
/// keeps its end, but its used share was spent since the restart.
DateTime? _paceStart(UsageWindow window) {
  final (reset, restarted, minutes) = (
    window.resetsAt,
    window.restartedAt,
    window.minutes,
  );
  if (reset == null) return null;
  if (restarted != null && restarted.isBefore(reset)) return restarted;
  if (minutes == null || minutes <= 0) return null;
  return reset.subtract(Duration(minutes: minutes));
}

/// Where [window]'s pace mark stands on its bar at [now] (machine/p5 A):
/// at the share of its time still to run, from its start to its reset;
/// none without both, or once past its reset. A window has a pace only
/// while it has something left and its subscription isn't [out] (design
/// page 66): with nothing left, its subscription says when it's back.
double? paceOf(UsageWindow window, DateTime now, {bool out = false}) {
  if (out || leftOf(window).shown == 0) return null;
  final (start, resetsAt) = (_paceStart(window), window.resetsAt);
  if (start == null || resetsAt == null) return null;
  final left =
      resetsAt.difference(now).inMicroseconds /
      resetsAt.difference(start).inMicroseconds;
  if (left <= 0) return null;
  return math.min(left, 1.0);
}

/// When [window] runs out at the pace it has kept, or null when it lasts
/// past its reset, or nothing tells. The run-out time is a straight line
/// from what's used over the time gone: by its reading, at [now] when the
/// server didn't say when, the window had run from its start and used its
/// share, so it uses the rest at that rate and runs out once the time gone
/// is 100 over that share of what it was then.
DateTime? runOutOf(UsageWindow window, DateTime now) {
  final (start, resetsAt) = (_paceStart(window), window.resetsAt);
  if (start == null || resetsAt == null) return null;
  final gone = (window.readAt ?? now).difference(start);
  final used = window.usedPercent;
  if (gone <= Duration.zero || used <= 0) return null;
  final out = start.add(gone * (100 / used));
  return out.isBefore(resetsAt) ? out : null;
}

/// How much faster [window] could go and still last to its reset (design
/// page 66): what's left over the time left, against what's used over the
/// time gone, both at its reading, as [runOutOf] takes them; none with
/// nothing used, or without its length or its reset.
double? roomOf(UsageWindow window, DateTime now) {
  final (start, resetsAt) = (_paceStart(window), window.resetsAt);
  if (start == null || resetsAt == null) return null;
  final at = window.readAt ?? now;
  final gone = at.difference(start);
  final left = resetsAt.difference(at);
  final used = window.usedPercent;
  if (gone <= Duration.zero || left <= Duration.zero || used <= 0) return null;
  return (100 - used) / left.inMicroseconds / (used / gone.inMicroseconds);
}

/// [room] as its tip says it, before ×: one decimal under 10, as 2.4, and
/// whole from 10, as 19.
String roomLabel(double room) {
  final tenths = (room * 10).round();
  return tenths >= 100 ? '${room.round()}' : (tenths / 10).toStringAsFixed(1);
}

/// What resting on [window]'s pace mark says at [now] (machine/p5 A): when
/// it runs out at this pace, and how long before its reset, as "At this
/// pace it runs out Sun 05:00, 5 days before it resets"; or that it lasts
/// past its reset, and how much faster it could go and still last
/// ([roomOf]), as "At this pace it lasts past its reset, with room for 2.4×
/// this pace" (design page 66), in [paceWords]. None where it has no mark
/// ([paceOf]), as while its subscription is [out].
String? paceTip(
  UsageWindow window,
  DateTime now,
  Hours hours, {
  bool out = false,
}) {
  if (paceOf(window, now, out: out) == null) return null;
  return paceWords(
    now,
    hours,
    resetsAt: window.resetsAt!,
    runsOut: runOutOf(window, now),
    room: roomOf(window, now),
  );
}

/// What a pace mark's tip says at [now], a single window's ([paceTip]) or
/// Claude's combined bar's ([CombinedWindow.paceTipAt]): when it [runsOut],
/// and how long before it [resetsAt], as "At this pace it runs out Sun
/// 05:00, 5 days before it resets"; or, with none, that it lasts past its
/// reset, with its [room] where it has one, as "At this pace it lasts past
/// its reset, with room for 2.4× this pace".
String paceWords(
  DateTime now,
  Hours hours, {
  required DateTime resetsAt,
  required DateTime? runsOut,
  required double? room,
}) {
  if (runsOut == null) {
    return switch (room) {
      final room? =>
        'At this pace it lasts past its reset, '
            'with room for ${roomLabel(room)}× this pace',
      null => 'At this pace it lasts past its reset',
    };
  }
  return 'At this pace it runs out ${tryLabel(runsOut, now, hours)}, '
      '${gapLabel(resetsAt.difference(runsOut))} before it resets';
}

/// [span] in its largest unit, rounded: days from a day, hours from an
/// hour, else minutes, at least one, as "5 days" or "1 hour".
String gapLabel(Duration span) {
  const minute = Duration.microsecondsPerMinute;
  final minutes = span.inMicroseconds / minute;
  if (minutes >= _day) return countLabel((minutes / _day).round(), 'day');
  if (minutes >= 60) return countLabel((minutes / 60).round(), 'hour');
  return countLabel(math.max(1, minutes.round()), 'minute');
}

/// What Providers says of when [vendor] was read at [now], as "read 2 min
/// ago"; "not reported" while its read failed with no window read since
/// ([notReported], from [read], the bar's reading of it, when given); "no
/// reading yet" before it was.
String readLabel(
  Machine machine,
  AgentDescriptor vendor,
  DateTime now, {
  BarReading? read,
}) {
  if (notReported(machine, vendor, read: read)) return 'not reported';
  return switch (providerOf(machine, vendor.kind)?.readAt) {
    final at? => 'read ${spanLabel(now.difference(at))} ago',
    null => 'no reading yet',
  };
}

/// Whether every one of [vendor]'s windows reads 100% left, as Codex's do
/// after a reset, a reset spending one for nothing (n6); not while none
/// was read.
bool nothingUsed(Machine machine, AgentKind vendor) {
  final windows = [
    for (final window in machine.remaining)
      if (window.vendor == vendor) window,
  ];
  return windows.isNotEmpty &&
      windows.every((window) => leftOf(window).shown == 100);
}

/// What the status bar's CPU says of itself, as its tip: "CPU: 6% in use",
/// and whose it is only where a VM runs inside the machine, as "CPU:
/// Windows, 6% in use" with WSL (L628).
String cpuTip(Machine machine) => switch (cpuOf(machine).shown) {
  final shown? when machine.vm != null =>
    'CPU: ${sideOf(machine, inVm: false)}, $shown% in use',
  final shown? => 'CPU: $shown% in use',
  null => _unread('CPU', machine),
};

/// What the status bar's RAM says of itself, as its tip.
String ramTip(Machine machine) =>
    switch ((machine.ramUsed, machine.ramTotal, ramOf(machine).shown)) {
      (final used?, final total?, _?) =>
        'Memory: ${usedOfLabel(used, total)} in use',
      _ => _unread('Memory', machine),
    };

/// What the status bar's Disk says of itself, as its tip, by its drive's own
/// name ([diskDriveOf]) once it's known, as "Disk: Macintosh HD, 57% in use,
/// 430 GB free of 1000 GB".
String diskTip(Machine machine) {
  final drive = diskDriveOf(machine);
  return switch ((drive.free, drive.total, driveFigure(drive).shown)) {
    (final free?, final total?, final shown?) => [
      'Disk: ${[?drive.name, '$shown% in use'].join(', ')}',
      '${wholeSizeLabel(free)} free of ${wholeSizeLabel(total)}',
    ].join(', '),
    _ => _unread('Disk', machine),
  };
}

/// What the status bar's figure [name] says of itself with no reading of
/// it: that Windows' figures stopped, and why, in the words the server
/// gives (S270; platform.md, *Windows with WSL*), while they have; else
/// that none came yet.
String _unread(String name, Machine machine) =>
    switch (machine.windowsStopped) {
      final why? => '$name: ${stoppedWords(why)}',
      null => '$name: no reading yet',
    };

/// What the machine says once Windows' figures stopped, as the status
/// bar's figures' tips and Machine's line say it, why after it.
const windowsStopped = "Windows' figures stopped updating";

/// [windowsStopped], then [why].
String stoppedWords(String why) => '$windowsStopped · $why';

/// What the status bar's [vendor] says of itself at [now], as its tip, by
/// its descriptor's name (A147): what's left of the window that leads it
/// and when it resets, as "39% of the week left" or "62% of Auto's month
/// left", then each other window of its own name, as a model's; not
/// reported ([notReported]), with why, as "Antigravity: not reported ·
/// didn't answer", combined or not; else with its subscriptions combined
/// ([combines]), as [combinedTip] says it. [read] is the bar's reading of
/// [vendor], when it has it, which its figures show ([barReadingOf]): the
/// tip reads the same, folded once.
String vendorTip(
  Machine machine,
  AgentDescriptor vendor,
  DateTime now,
  Hours hours, {
  BarReading? read,
}) {
  final bar = read ?? barReadingOf(machine, vendor);
  if (notReported(machine, vendor, read: bar)) {
    return [
      '${vendor.name}: not reported',
      ?readFailureOf(machine, vendor.kind),
    ].join(' · ');
  }
  if (combines(machine, vendor)) {
    return combinedTip(machine, bar, vendor, now, hours);
  }
  final lead = bar.lead;
  final head = switch ((lead, lead?.left.shown)) {
    (final lead?, final left?) => [
      '$left% of ${_windowWords(lead)} left',
      ?switch (resetWords(lead.resets.firstOrNull, now)) {
        final resets? => 'resets in $resets',
        null => null,
      },
    ].join(', '),
    _ => 'no reading yet',
  };
  final models = [
    for (final window in bar.windows.skip(1))
      if (window.own case final own?)
        "; $own's own limit has ${window.left.label} left",
  ];
  return '${vendor.name}: $head${models.join()}';
}

/// [window] as a tip names it after "of": "the week", "the month", or by
/// its own name, "Auto's month".
String _windowWords(BarWindow window) => switch ((window.own, window.length)) {
  (null, final length) => 'the ${length ?? window.name}',
  (final own?, final length?) => "$own's $length",
  (final own?, null) => own,
};

/// What the status bar's Claude, the agent that takes subscriptions, says
/// at [now] once it has two or more (the providers page's `#bar`), from [read], its reading
/// in all ([barReadingOf]): how many, the week left in all, and when each
/// one's week resets, the next first, as "Claude, 2 subscriptions: 33% of
/// the week left in all · Second's resets Sun 01:00, Main's Mon 11:00"; one
/// out of its week, when it's back, as Providers says it, whatever its
/// reading names (A220).
String combinedTip(
  Machine machine,
  BarReading read,
  AgentDescriptor vendor,
  DateTime now,
  Hours hours,
) {
  final week = read.lead?.left.shown;
  // The combined week's, as Providers' week names them.
  final whens = [
    for (final row in combinedOf(machine, vendor))
      if (row.kind == UsageWindowKind.week) ...row.resetsNamed(now, hours),
  ];
  final count = machine.subscriptionsOf(vendor.kind).length;
  return [
    '${vendor.name}, ${countLabel(count, 'subscription')}: '
        '${week == null ? 'no reading yet' : '$week% of the week left in all'}',
    if (whens.isNotEmpty) whens.join(', '),
  ].join(' · ');
}

/// The Machine panel's tiles (machine.md, *Three tiles*), each showing
/// below where its figure goes.
enum MachineTile { cpu, memory, disk }

/// How old the disk's last reading may be as Disk opens before it's
/// measured again (machine.md, *Where it's kept*), as the server's watch
/// takes it too.
const diskStale = Duration(minutes: 10);

/// The share of [tile]'s bar the machine's VM holds, as its own figure
/// says: what WSL holds of the RAM, or what its disk image holds of the disk;
/// null with no VM, or no such figure.
double? vmShareOf(Machine machine, MachineTile tile) {
  if (machine.vm == null) return null;
  final (part, whole) = switch (tile) {
    MachineTile.cpu => (null, null),
    MachineTile.memory => (machine.wslHolds, machine.ramTotal),
    MachineTile.disk => (machine.wslDiskHolds, machine.diskTotal),
  };
  if (part == null || whole == null || whole <= 0) return null;
  return part / whole;
}

/// The tile picked last while the app runs (A126): the one whose figure on
/// the status bar opened Machine, or the one you picked in it; CPU at
/// first. The machine's half of the phone's foot, one figure for all three,
/// opens on it.
final machineTileProvider = NotifierProvider<MachineTilePick, MachineTile>(
  MachineTilePick.new,
);

/// Keeps the tile picked last ([machineTileProvider]).
class MachineTilePick extends Notifier<MachineTile> {
  @override
  MachineTile build() => MachineTile.cpu;

  void pick(MachineTile tile) => state = tile;
}

/// Where an agent's Reset now stands on this device while the app runs
/// (machine/p4 A), for one whose account holds resets
/// ([AgentCan.resets]), as Codex's: under way from your confirm until the
/// server answers, whether Providers stays open or not, or what kept the
/// last one from resetting, until Reset now is pressed again. The new
/// count comes with the machine's reading. How many resets you asked here:
/// the reading of its windows that comes after one moves by your action
/// (A135's ruling).
typedef Resetting = ({bool underWay, Object? failure, int asked});

/// Each agent's Reset now as this device asked it ([Resetting]), outliving
/// the panel, so that Providers opened again while a reset is under way
/// says so and offers no second one.
final resetNowProvider =
    NotifierProvider.family<ResetNow, Resetting, AgentKind>(ResetNow.new);

/// Keeps an agent's Reset now as this device asked it ([resetNowProvider]).
class ResetNow extends Notifier<Resetting> {
  ResetNow(this.agent);

  final AgentKind agent;

  @override
  Resetting build() => (underWay: false, failure: null, asked: 0);

  /// Reset now, confirmed: [agent] resets its windows, unless a reset is
  /// under way already, beside which it would spend a second of the
  /// account's resets.
  Future<void> reset() async {
    if (state.underWay) return;
    final asked = state.asked + 1;
    state = (underWay: true, failure: null, asked: asked);
    Object? failure;
    try {
      await ref.read(backendProvider).resetUsage(agent);
    } catch (error) {
      failure = error;
    }
    if (ref.mounted) {
      state = (underWay: false, failure: failure, asked: asked);
    }
  }
}

/// Where the disk goes, by project (S144), watched while Machine shows,
/// since its Disk tile's bar draws it whatever tile is picked: the server
/// measures at once when its last reading is over ten minutes old; and
/// whether a measure runs (S363), which ↻ turns for.
final diskProvider = StreamProvider.autoDispose<DiskWatch>(
  (ref) => ref.watch(backendProvider).watchDisk(),
);

/// One part of the machine's stacked bar (machine.md, *One bar, four
/// colours*): its group, its [share] of the whole, and whether it lies in
/// what the VM holds, under the bracket, which a bar draws first.
@immutable
class BarPart {
  const BarPart(this.group, this.share, {this.inVm = false});

  final MachineGroup group;

  /// Its share of the whole bar, 0 to 1.
  final double share;

  final bool inVm;

  @override
  bool operator ==(Object other) =>
      other is BarPart &&
      other.group == group &&
      other.share == share &&
      other.inVm == inVm;

  @override
  int get hashCode => Object.hash(group, share, inVm);

  @override
  String toString() => 'BarPart($group, $share, inVm: $inVm)';
}

/// The groups in the order a bar and a list put them.
const _groups = [
  MachineGroup.work,
  MachineGroup.ruddr,
  MachineGroup.other,
  MachineGroup.held,
];

/// [known], the parts of a bar that were read, filled to [figure], the
/// share its tile says, whatever part of it is known (L656): the machine's
/// own other is the rest of it, what no reading names with it, so it goes
/// on to the figure, and a part read past the figure ends there. Where
/// [heldApart], what's held but unused isn't in the figure, as Memory's,
/// and stands whole beside it. With no figure, what's known alone.
List<BarPart> _filledTo(
  double? figure,
  List<BarPart> known, {
  bool heldApart = false,
}) {
  if (figure == null) return known;
  var rest = figure.clamp(0.0, 1.0);
  final parts = <BarPart>[];
  for (final part in known) {
    if (part.group == MachineGroup.other && !part.inVm) continue;
    if (heldApart && part.group == MachineGroup.held) {
      parts.add(part);
      continue;
    }
    final share = math.min(part.share, rest);
    if (share <= 0) continue;
    parts.add(BarPart(part.group, share, inVm: part.inVm));
    rest -= share;
  }
  return [...parts, if (rest > 0) BarPart(MachineGroup.other, rest)];
}

/// CPU's bar: each group's busy time, of the whole machine's, filled to
/// the CPU in use ([_filledTo]), all of it other where the processes
/// weren't read.
List<BarPart> cpuParts(Machine machine) {
  final holders = machine.holders ?? const <MachineHolder>[];
  final cpu = machine.cpu;
  return _filledTo(cpu == null ? null : cpu / 100, [
    for (final group in _groups)
      if (_sum(holders, group, (holder) => holder.cpu) case final busy?
          when busy > 0)
        BarPart(group, busy / 100),
  ]);
}

/// Memory's bar: what each group holds of the machine's RAM, first what the
/// VM holds, then the rest, filled to the RAM really used ([_filledTo]),
/// all of it other where the processes weren't read, and the VM's cache
/// beside it.
List<BarPart> memoryParts(Machine machine) {
  final (used, total) = (machine.ramUsed, machine.ramTotal);
  if (total == null || total <= 0) return const [];
  final holders = machine.holders ?? const <MachineHolder>[];
  return _filledTo(used == null ? null : used / total, heldApart: true, [
    for (final inVm in [true, false])
      for (final group in _groups)
        if (_sum(
              holders.where((holder) => holder.inVm == inVm),
              group,
              (holder) => holder.memory?.toDouble(),
            )
            case final held? when held > 0)
          BarPart(group, held / total, inVm: inVm),
  ]);
}

/// Disk's bar, its drive's ([diskDriveOf], [driveParts]).
List<BarPart> diskParts(Machine machine, DiskReading? disk) =>
    driveParts(machine, diskDriveOf(machine), disk);

/// The bar of [drive], one of [machine]'s ([drivesOf]). The main disk's: the
/// projects, Ruddr's data, the rest, and what the VM's disk holds free, first
/// inside the VM's disk image, then the disk's rest; filled to how full it is
/// ([_filledTo]), all of it other before the first walk. Windows' own is other
/// from end to end, as none of your work is on it.
List<BarPart> driveParts(
  Machine machine,
  MachineDrive drive,
  DiskReading? disk,
) {
  final MachineDrive(:total, :used) = drive;
  if (total == null || total <= 0) return const [];
  final inVm = machine.vm != null;
  final parts = [
    if (disk != null && drive != machine.windowsDrive) ...[
      (
        MachineGroup.work,
        sumOf([for (final p in disk.projects) p.total]),
        inVm,
      ),
      (MachineGroup.ruddr, disk.ruddr, inVm),
      if (inVm) ...[
        (MachineGroup.other, disk.vmOther, true),
        (MachineGroup.held, disk.vmFree, true),
        (MachineGroup.other, besideVmOf(machine, disk), false),
      ] else
        (MachineGroup.other, disk.other, false),
    ],
  ];
  return _filledTo(used == null ? null : used / total, [
    for (final (group, size, inVm) in parts)
      if (size != null && size > 0) BarPart(group, size / total, inVm: inVm),
  ]);
}

/// The sum of [figure] over [holders] of [group], or null when none has
/// one.
double? _sum(
  Iterable<MachineHolder> holders,
  MachineGroup group,
  double? Function(MachineHolder holder) figure,
) {
  double? sum;
  for (final holder in holders) {
    if (holder.group != group) continue;
    if (figure(holder) case final value?) sum = (sum ?? 0) + value;
  }
  return sum;
}

/// Machine's head (machine.md, *Its head*): This PC where a VM runs inside
/// Windows, This Mac, or the machine's own name; Machine before anything
/// tells which.
String machineName(Machine machine) => switch (machine) {
  Machine(vm: _?) => 'This PC',
  Machine(:final os?) when os.startsWith('macOS') => 'This Mac',
  Machine(:final host?) => host,
  _ => 'Machine',
};

/// What this app calls the machine your agents run on, by where it is
/// ([serverHereProvider]): Machine's head's ([machineName]), as This PC, on
/// that machine itself; elsewhere, on the phone or a desktop whose server is
/// another computer's (A652), the name it was given, as its info tells it,
/// else as the phone kept it as it paired (phone.md, *On your own Wi-Fi*;
/// A315), the PC's before it while its reading of the new one comes, and
/// Machine's head's with neither.
final machineCalledProvider = Provider<String>((ref) {
  final head = ref.watch(
    machineProvider.select(
      (machine) => machineName(machine.value ?? const Machine()),
    ),
  );
  if (ref.watch(serverHereProvider)) return head;
  final given = ref.watch(
    machineProvider.select(
      (machine) => machine.isLoading ? null : machine.value?.name,
    ),
  );
  final kept = ref.watch(pairedPcProvider.select((pc) => pc?.name));
  return switch ((given, kept)) {
    (final given?, _) when given.isNotEmpty => given,
    (_, final kept?) when kept.isNotEmpty => kept,
    _ => head,
  };
});

/// The machine's system beside its name, as Windows 11 · WSL or macOS 27;
/// none before it's read.
String? machineSystem(Machine machine) =>
    switch ([?machine.os, ?machine.vm].join(' · ')) {
      '' => null,
      final system => system,
    };

/// The machine's system by the name its own settings go by, as the awake
/// line says who sets its sleep: Windows around a VM, as only WSL's is one,
/// macOS, or Linux, whichever Linux it is.
String systemKindOf(Machine machine) => switch (machine) {
  Machine(vm: _?) => 'Windows',
  Machine(:final os?) when os.startsWith('Windows') => 'Windows',
  Machine(:final os?) when os.startsWith('macOS') => 'macOS',
  _ => 'Linux',
};

/// Where something runs, as a row's fact says it: in the VM, by its name,
/// or on the machine itself, by its system's own name without its version,
/// as Windows, macOS, Ubuntu or Linux Mint; before it's read, Windows
/// around a VM, as only WSL's is one, and none on a machine of its own.
String sideOf(Machine machine, {required bool inVm}) => switch (inVm) {
  true => machine.vm ?? '',
  false =>
    machine.os?.replaceFirst(_version, '') ??
        (machine.vm == null ? '' : 'Windows'),
};

/// The version a system's name ends in, as "Ubuntu 24.04"'s.
final _version = RegExp(r' \d\S*$');

/// The machine's main disk, by its own name ([Machine.diskName]), while it
/// can't be read too ([Machine.diskUnread]): C: around a VM before it's known,
/// as only WSL's is one; null where it isn't.
String? mainDiskOf(Machine machine) =>
    machine.diskName ??
    machine.diskUnread ??
    (machine.vm == null ? null : 'C:');

/// [bytes] as the Machine panel's lists write a size: KB under a MB, MB under a GB, GB
/// with a tenth under 100, whole GB from there, and TB with a tenth from 1024
/// of them, as Windows counts them (1024³); – without it.
String sizeLabel(int? bytes) {
  if (bytes == null) return '–';
  const kb = 1 << 10, mb = 1 << 20, gb = 1 << 30, tb = 1 << 40;
  if (bytes > 0 && bytes < mb) return '${(bytes / kb).ceil()} KB';
  if (bytes < gb) return '${(bytes / mb).round()} MB';
  if (bytes < 100 * gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes < tb) return '${(bytes / gb).round()} GB';
  return '${(bytes / tb).toStringAsFixed(1)} TB';
}

/// [busy], a share of the machine's CPU in percent, as a whole percent; –
/// without it.
String busyLabel(double? busy) => switch (busy) {
  final busy? => '${busy.round()}%',
  null => '–',
};

/// What a tile says beside its share: CPU busy, Memory as 42 of 80 GB,
/// Disk as 105 GB free, or what's wrong with it while it keeps nothing
/// (A536), after its drive's name where the machine tells two, as "C: · 601 GB
/// free" ([diskNamed]); none without its figures.
String? tileFact(Machine machine, MachineTile tile) => switch (tile) {
  MachineTile.cpu => machine.cpu == null ? null : 'busy',
  MachineTile.memory => switch ((machine.ramUsed, machine.ramTotal)) {
    (final used?, final total?) => usedOfLabel(used, total),
    _ => null,
  },
  MachineTile.disk => switch ([
    ?diskNamed(machine),
    ?switch ((_troubleOf(machine)?.kind, diskDriveOf(machine).free)) {
      (DiskTroubleKind.refuses, _) => 'takes no writes',
      (DiskTroubleKind.full, _) => 'full',
      (_, final free?) => '${wholeSizeLabel(free)} free',
      _ => null,
    },
  ]) {
    [] => null,
    final says => says.join(' · '),
  },
};

/// The level [tile] takes from what's wrong with the drive Disk's figure is of
/// (A536): red while it keeps nothing, orange while it's nearly full; none
/// while all is well, and for any other tile.
Level? tileTrouble(Machine machine, MachineTile tile) =>
    switch (_troubleOf(machine)) {
      final trouble? when tile == MachineTile.disk =>
        trouble.keepsNothing ? Level.bad : Level.warn,
      _ => null,
    };

/// How long from [now] until [resetsAt], as Orca shows it: 2d 18h, then
/// 2h 10m, then 45m, in whole minutes, rounded up; or its day, as "Dec 1",
/// once it's more than a week away, as a month's pool's is (design page
/// 28's); none without a reset, or once it has come.
String? resetLabel(DateTime? resetsAt, DateTime now) {
  final minutes = _minutesTo(resetsAt, now);
  if (minutes == null) return null;
  if (minutes > WindowLength.week) return dayLabel(resetsAt!, now);
  return shortSpanLabel(minutes);
}

/// When what [resetLabel] says of [resetsAt] next changes after [now]: as
/// the minutes left to it, rounded up, go down by one; none once it has
/// come.
DateTime? resetLabelChanges(DateTime? resetsAt, DateTime now) =>
    _nextMinuteChange([resetsAt], now);

/// What a window's row in Providers says of when [resetsAt] comes, as
/// [resetLabel] reads it: "resets in 2d 18h", or "resets Dec 1"; none
/// without a reset, or once it has come.
String? resetsWords(DateTime? resetsAt, DateTime now) {
  final minutes = _minutesTo(resetsAt, now);
  return switch (resetLabel(resetsAt, now)) {
    final reset? when minutes! > WindowLength.week => 'resets $reset',
    final reset? => 'resets in $reset',
    null => null,
  };
}

/// [resetLabel] in words, as a tip says it: 2 days 18 hours, 2 hours 10
/// minutes, 45 minutes.
String? resetWords(DateTime? resetsAt, DateTime now) {
  final minutes = _minutesTo(resetsAt, now);
  if (minutes == null) return null;
  if (minutes >= _day) {
    return '${countLabel(minutes ~/ _day, 'day')} '
        '${countLabel(minutes % _day ~/ 60, 'hour')}';
  }
  if (minutes >= 60) {
    return '${countLabel(minutes ~/ 60, 'hour')} ${countLabel(minutes % 60, 'minute')}';
  }
  return countLabel(minutes, 'minute');
}

/// When what [resetLabel] says of any of [times] next changes after [now]:
/// as the minutes left to one, rounded up, go down by one.
DateTime? _nextMinuteChange(Iterable<DateTime?> times, DateTime now) {
  DateTime? next;
  for (final time in times) {
    final minutes = _minutesTo(time, now);
    if (minutes == null) continue;
    final at = time!.subtract(Duration(minutes: minutes - 1));
    if (next == null || at.isBefore(next)) next = at;
  }
  return next;
}

/// A day, in minutes.
const _day = 24 * 60;

/// The whole minutes from [now] until [at], rounded up; none without it, or
/// once it has come.
int? _minutesTo(DateTime? at, DateTime now) {
  if (at == null) return null;
  final left = at.difference(now).inMicroseconds;
  if (left <= 0) return null;
  const minute = Duration.microsecondsPerMinute;
  return (left + minute - 1) ~/ minute;
}
