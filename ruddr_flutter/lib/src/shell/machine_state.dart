import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import 'time.dart';

/// The machine as the server read it last (SPEC §23), the last reading
/// standing while its stream opens again after a drop. Until the first
/// reading comes, it has no figure.
final machineProvider = StreamProvider<Machine>(
  (ref) => ref.watch(backendProvider).watchMachine(),
);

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

/// How full C: is (shell.md, *Only the main disk*): orange from 85%, red
/// over 90%.
Figure diskOf(Machine machine) => _inUse(
  switch ((machine.diskTotal, machine.diskFree)) {
    (final total?, final free?) => _percentOf(total - free, total),
    _ => null,
  },
  orangeFrom: 85,
  redOver: 90,
);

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

/// The vendors, in the order the bar and the panel show them: Claude, then
/// Codex, each whether or not it was read yet.
const vendors = [AgentKind.claude, AgentKind.codex];

/// [vendor]'s week, if it was read.
UsageWindow? weekOf(Machine machine, AgentKind vendor) => machine.remaining
    .where(
      (window) =>
          window.vendor == vendor && window.kind == UsageWindowKind.week,
    )
    .firstOrNull;

/// [vendor]'s models' own windows, in the order the server gives them.
List<UsageWindow> modelsOf(Machine machine, AgentKind vendor) => [
  for (final window in machine.remaining)
    if (window.vendor == vendor && window.kind == UsageWindowKind.model) window,
];

/// What the server last heard of [vendor], if it heard anything.
ProviderReading? providerOf(Machine machine, AgentKind vendor) =>
    machine.providers.where((reading) => reading.vendor == vendor).firstOrNull;

/// [vendor]'s windows as Providers lists them (machine.md, *Providers*):
/// its five hours when it has one, its week whether or not it was read,
/// then its models' own, each with its name.
List<(String, UsageWindow?)> windowsOf(Machine machine, AgentKind vendor) => [
  if (fiveHoursOf(machine, vendor) case final hours?) ('5 h', hours),
  ('Week', weekOf(machine, vendor)),
  for (final model in modelsOf(machine, vendor)) (model.name!, model),
];

/// Whether Providers shows Claude combined (subscriptions.md, *Providers*,
/// p2 A): once it has a subscription beside Main.
bool combinesClaude(Machine machine) => machine.subscriptions.length > 1;

/// The subscription new chats start on, once Claude has two or more
/// (subscriptions.md, *Providers*); none with one, whose figure reads as
/// the machine's.
Subscription? newChatsOn(Machine machine) => combinesClaude(machine)
    ? machine.subscriptions.where((each) => each.startsNew).firstOrNull
    : null;

/// [machine] as the status bar reads its vendors: Claude's windows those of
/// the subscription new chats start on, once there are two or more.
Machine barReadingOf(Machine machine) => switch (newChatsOn(machine)) {
  final on? => machine.copyWith(
    remaining: [
      ...on.windows,
      for (final window in machine.remaining)
        if (window.vendor != AgentKind.claude) window,
    ],
  ),
  null => machine,
};

/// [subscription]'s windows as Providers lists them when it's opened per
/// subscription, as [windowsOf] lists a vendor's.
List<(String, UsageWindow?)> windowsOfSubscription(Subscription subscription) =>
    windowsOf(Machine(remaining: subscription.windows), AgentKind.claude);

/// One of Claude's windows across its subscriptions (subscriptions.md,
/// *Providers*, p2 A): each one's room, one after the other from the left,
/// as shares of the bar, and what's left in all, with the pace mark of the
/// subscription new chats start on ([newChatsOn]) in its part.
@immutable
class CombinedWindow {
  const CombinedWindow({
    required this.name,
    required this.rooms,
    required this.left,
    this.on,
    this.onWindow,
    this.onFrom = 0,
    this.onShare = 0,
  });

  /// The subscription new chats start on, by name, as the pace mark's tip
  /// names it; none with none.
  final String? on;

  /// Its own of this window, where it read it: the only one whose pace
  /// mark the bar shows, as the subscriptions' allowances may differ (the
  /// owner, 2026-11-25; subscriptions.md, *Providers*, "Its pace mark is
  /// the active subscription's").
  final UsageWindow? onWindow;

  /// Where its part of the bar starts, the sum of the rooms before it, and
  /// how much of the bar its whole window would fill: one over how many
  /// subscriptions read this window.
  final double onFrom;
  final double onShare;

  /// Where its pace mark stands on the bar at [now]: in its part, at its
  /// own [paceOf] over [onShare], so that its room stops short of the mark
  /// exactly when its own bar's fill does; none where [paceOf] gives none.
  double? paceAt(DateTime now) => switch (onWindow) {
    final window? => switch (paceOf(window, now)) {
      final pace? => onFrom + pace * onShare,
      null => null,
    },
    null => null,
  };

  /// What resting on its pace mark says at [now], its [paceTip] naming it.
  String? paceTipAt(DateTime now) => switch (onWindow) {
    final window? => paceTip(window, now, who: on!),
    null => null,
  };

  /// What the phone's line under the bar adds at [now], its [paceLine]
  /// naming it.
  String? paceLineAt(DateTime now) => switch (onWindow) {
    final window? => paceLine(window, now, who: on),
    null => null,
  };

  /// Which window, as 5 h, Week or a model's own.
  final String name;

  /// Each subscription's room, in their order, each a share of the whole
  /// bar: what's left of it over how many fill the bar.
  final List<double> rooms;

  /// What's left in all, in whole percent, rounded down so that it's never
  /// more than chats can still use; none while no subscription read it.
  final Figure left;

  @override
  bool operator ==(Object other) =>
      other is CombinedWindow &&
      other.name == name &&
      listEquals(other.rooms, rooms) &&
      other.left.shown == left.shown &&
      other.on == on &&
      other.onWindow == onWindow &&
      other.onFrom == onFrom &&
      other.onShare == onShare;

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAll(rooms),
    left.shown,
    on,
    onWindow,
    onFrom,
    onShare,
  );
}

/// Claude's windows across its subscriptions, in the order [windowsOf]
/// gives a vendor's: each subscription with that window read fills its
/// part of the bar, one out of its week counting none until it resets, and
/// one that hasn't read it yet stands out of it.
List<CombinedWindow> combinedOf(Machine machine) {
  final subscriptions = machine.subscriptions;
  final names = <String>[
    if (subscriptions.any(
      (each) =>
          fiveHoursOf(Machine(remaining: each.windows), AgentKind.claude) !=
          null,
    ))
      '5 h',
    'Week',
    for (final each in subscriptions)
      for (final model in each.windows)
        if (model.kind == UsageWindowKind.model) model.name!,
  ];
  final on = newChatsOn(machine);
  final windows = <CombinedWindow>[];
  for (final name in {...names}) {
    final lefts = [
      for (final each in subscriptions)
        if (each.outUntil != null)
          0.0
        else
          switch (windowsOfSubscription(
            each,
          ).where((window) => window.$1 == name).firstOrNull?.$2) {
            final window? => (100 - window.usedPercent).clamp(0.0, 100.0),
            null => null,
          },
    ];
    final read = lefts.nonNulls.length;
    final sum = lefts.nonNulls.fold(0.0, (sum, left) => sum + left);
    final rooms = [
      for (final left in lefts) read == 0 ? 0.0 : (left ?? 0) / 100 / read,
    ];
    final onIndex = on == null ? -1 : subscriptions.indexOf(on);
    windows.add(
      CombinedWindow(
        name: name,
        rooms: rooms,
        left: read == 0 ? const Figure(null) : _leftFigure(sum ~/ read),
        on: on?.name,
        onWindow: on == null
            ? null
            : windowsOfSubscription(
                on,
              ).where((window) => window.$1 == name).firstOrNull?.$2,
        onFrom: onIndex < 0
            ? 0
            : rooms.take(onIndex).fold(0.0, (sum, room) => sum + room),
        onShare: read == 0 ? 0 : 1 / read,
      ),
    );
  }
  return windows;
}

/// The subscription out of its week that comes back first, if any is out.
Subscription? firstBackOf(Machine machine) {
  Subscription? first;
  for (final each in machine.subscriptions) {
    final out = each.outUntil;
    if (out == null) continue;
    if (first == null || out.isBefore(first.outUntil!)) first = each;
  }
  return first;
}

/// Where [window]'s pace mark stands on its bar at [now] (machine/p5 A):
/// at the share of its time still to run, from its length and its reset;
/// none without either, or once past its reset.
double? paceOf(UsageWindow window, DateTime now) {
  final (minutes, resetsAt) = (window.minutes, window.resetsAt);
  if (minutes == null || minutes <= 0 || resetsAt == null) return null;
  final left =
      resetsAt.difference(now).inMicroseconds /
      Duration(minutes: minutes).inMicroseconds;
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
  final (minutes, resetsAt) = (window.minutes, window.resetsAt);
  if (minutes == null || minutes <= 0 || resetsAt == null) return null;
  final start = resetsAt.subtract(Duration(minutes: minutes));
  final gone = (window.readAt ?? now).difference(start);
  final used = window.usedPercent;
  if (gone <= Duration.zero || used <= 0) return null;
  final out = start.add(gone * (100 / used));
  return out.isBefore(resetsAt) ? out : null;
}

/// What resting on [window]'s pace mark says at [now] (machine/p5 A): when
/// it runs out at this pace, and how long before its reset, as "At this
/// pace it runs out Sun 05:00, 5 days before it resets"; or that it lasts
/// past its reset. [who] names what runs out, as a subscription's name on
/// Claude's combined bar (L225). None where it has no mark.
String? paceTip(UsageWindow window, DateTime now, {String who = 'it'}) {
  if (paceOf(window, now) == null) return null;
  final out = runOutOf(window, now);
  if (out == null) return 'At this pace $who lasts past its reset';
  return 'At this pace $who runs out ${tryLabel(out, now)}, '
      '${gapLabel(window.resetsAt!.difference(out))} before it resets';
}

/// What the phone's line under [window]'s bar adds at [now] when it would
/// run out before its reset (machine.md, *Providers*), as "at this pace,
/// out Sun 05:00", or with [who] naming what runs out, "at this pace, Main
/// out Sun 05:00" (L225); none while it lasts, or has no mark.
String? paceLine(UsageWindow window, DateTime now, {String? who}) {
  if (paceOf(window, now) == null) return null;
  final out = runOutOf(window, now);
  if (out == null) return null;
  return 'at this pace, ${who == null ? '' : '$who '}out ${tryLabel(out, now)}';
}

/// [span] in its largest unit, rounded: days from a day, hours from an
/// hour, else minutes, at least one, as "5 days" or "1 hour".
String gapLabel(Duration span) {
  String count(int count, String unit) =>
      '$count $unit${count == 1 ? '' : 's'}';
  const minute = Duration.microsecondsPerMinute;
  final minutes = span.inMicroseconds / minute;
  if (minutes >= _day) return count((minutes / _day).round(), 'day');
  if (minutes >= 60) return count((minutes / 60).round(), 'hour');
  return count(math.max(1, minutes.round()), 'minute');
}

/// What Providers says of when [vendor] was read at [now], as "read 2 min
/// ago"; "no reading yet" before it was.
String readLabel(Machine machine, AgentKind vendor, DateTime now) =>
    switch (providerOf(machine, vendor)?.readAt) {
      final at? => 'read ${spanLabel(now.difference(at))} ago',
      null => 'no reading yet',
    };

/// [vendor]'s five hours, if it was read.
UsageWindow? fiveHoursOf(Machine machine, AgentKind vendor) => machine.remaining
    .where(
      (window) =>
          window.vendor == vendor && window.kind == UsageWindowKind.fiveHours,
    )
    .firstOrNull;

/// What the status bar's CPU says of itself, as its tip.
String cpuTip(Machine machine) => switch (cpuOf(machine).shown) {
  final shown? => 'CPU: Windows, $shown% in use',
  null => 'CPU: no reading yet',
};

/// What the status bar's RAM says of itself, as its tip.
String ramTip(Machine machine) =>
    switch ((machine.ramUsed, machine.ramTotal, ramOf(machine).shown)) {
      (final used?, final total?, _?) =>
        'RAM: ${gigabytes(used)} of ${gigabytes(total)} GB really in use',
      _ => 'RAM: no reading yet',
    };

/// What the status bar's Disk says of itself, as its tip.
String diskTip(Machine machine) =>
    switch ((machine.diskFree, machine.diskTotal, diskOf(machine).shown)) {
      (final free?, final total?, final shown?) =>
        'Disk: C:, $shown% in use, ${gigabytes(free)} GB free of '
            '${gigabytes(total)} GB',
      _ => 'Disk: no reading yet',
    };

/// What the status bar's [vendor] says of itself at [now], as its tip, by
/// its descriptor's name (A147): the subscription it reads [on], once there
/// are two or more, its week left and when it resets, then each model's
/// own window.
String vendorTip(
  Machine machine,
  AgentDescriptor vendor,
  DateTime now, {
  String? on,
}) {
  final week = weekOf(machine, vendor.kind);
  final resets = resetWords(week?.resetsAt, now);
  final head = switch (leftOf(week).shown) {
    final left? when resets != null =>
      '$left% of the week left, resets in $resets',
    final left? => '$left% of the week left',
    null => 'no reading yet',
  };
  final models = [
    for (final model in modelsOf(machine, vendor.kind))
      "; ${model.name}'s own limit has ${leftOf(model).label} left",
  ];
  final whose = on == null ? vendor.name : '${vendor.name}, on $on';
  return '$whose: $head${models.join()}';
}

/// The Machine panel's tiles (machine.md, *Three tiles*), each showing
/// below where its figure goes.
enum MachineTile { cpu, memory, disk }

/// How old the disk's last reading may be as Disk opens before it's
/// measured again (machine.md, *Where it's kept*), as the server's watch
/// takes it too.
const diskStale = Duration(minutes: 10);

/// The share of [tile]'s bar the machine's VM holds, as its own figure
/// says: what WSL holds of the RAM, or what its disk image holds of C:;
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

/// Where Reset now stands on this device while the app runs (machine/p4
/// A): under way from your confirm until the server answers, whether
/// Providers stays open or not, or what kept the last one from resetting,
/// until Reset now is pressed again. The new count comes with the machine's
/// reading. How many resets you asked here: the reading of Codex's windows
/// that comes after one moves by your action (A135's ruling).
typedef CodexResetting = ({bool underWay, Object? failure, int asked});

/// Reset now as this device asked it ([CodexResetting]), outliving the
/// panel, so that Providers opened again while a reset is under way says
/// so and offers no second one.
final codexResetProvider = NotifierProvider<CodexReset, CodexResetting>(
  CodexReset.new,
);

/// Keeps Reset now as this device asked it ([codexResetProvider]).
class CodexReset extends Notifier<CodexResetting> {
  @override
  CodexResetting build() => (underWay: false, failure: null, asked: 0);

  /// Reset now, confirmed: Codex resets its windows, unless a reset is under
  /// way already, beside which it would spend a second of the account's
  /// resets.
  Future<void> reset() async {
    if (state.underWay) return;
    final asked = state.asked + 1;
    state = (underWay: true, failure: null, asked: asked);
    Object? failure;
    try {
      await ref.read(backendProvider).resetUsage(AgentKind.codex);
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
/// measures at once when its last reading is over ten minutes old.
final diskProvider = StreamProvider.autoDispose<DiskReading>(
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

/// CPU's bar: each group's busy time, of the whole machine's; none where
/// the processes weren't read.
List<BarPart> cpuParts(Machine machine) {
  final holders = machine.holders;
  if (holders == null) return const [];
  return [
    for (final group in _groups)
      if (_sum(holders, group, (holder) => holder.cpu) case final busy?
          when busy > 0)
        BarPart(group, busy / 100),
  ];
}

/// Memory's bar: what each group holds of the machine's RAM, first what the
/// VM holds, then the rest; none where the processes weren't read.
List<BarPart> memoryParts(Machine machine) {
  final (holders, total) = (machine.holders, machine.ramTotal);
  if (holders == null || total == null || total <= 0) return const [];
  return [
    for (final inVm in [true, false])
      for (final group in _groups)
        if (_sum(
              holders.where((holder) => holder.inVm == inVm),
              group,
              (holder) => holder.memory?.toDouble(),
            )
            case final held? when held > 0)
          BarPart(group, held / total, inVm: inVm),
  ];
}

/// Disk's bar: the projects, Ruddr's data, the rest, and what the VM's disk
/// holds free, first inside the VM's disk image, then C:'s rest; on a
/// machine of its own, its main disk's. None before the first walk.
List<BarPart> diskParts(Machine machine, DiskReading? disk) {
  final total = machine.diskTotal;
  if (disk == null || total == null || total <= 0) return const [];
  final inVm = machine.vm != null;
  final parts = [
    (MachineGroup.work, sumOf([for (final p in disk.projects) p.total]), inVm),
    (MachineGroup.ruddr, disk.ruddr, inVm),
    if (inVm) ...[
      (MachineGroup.other, disk.vmOther, true),
      (MachineGroup.held, disk.vmFree, true),
      (MachineGroup.other, disk.hostOther, false),
    ] else
      (MachineGroup.other, disk.other, false),
  ];
  return [
    for (final (group, size, inVm) in parts)
      if (size != null && size > 0) BarPart(group, size / total, inVm: inVm),
  ];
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

/// The machine's system beside its name, as Windows 11 · WSL or macOS 27;
/// none before it's read.
String? machineSystem(Machine machine) =>
    switch ([?machine.os, ?machine.vm].join(' · ')) {
      '' => null,
      final system => system,
    };

/// Where something runs, as a row's fact says it: in the VM, by its name,
/// or on the machine itself, by its system's name, as Windows or macOS.
String sideOf(Machine machine, {required bool inVm}) => switch (inVm) {
  true => machine.vm ?? '',
  false => machine.os?.split(' ').first ?? '',
};

/// [bytes] as the Machine panel's lists write a size: MB under a GB, GB
/// with a tenth under 100, whole GB from there, as Windows counts them
/// (1024³); – without it.
String sizeLabel(int? bytes) {
  if (bytes == null) return '–';
  const mb = 1 << 20, gb = 1 << 30;
  if (bytes < gb) return '${(bytes / mb).round()} MB';
  if (bytes < 100 * gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  return '${(bytes / gb).round()} GB';
}

/// [busy], a share of the machine's CPU in percent, as a whole percent; –
/// without it.
String busyLabel(double? busy) => switch (busy) {
  final busy? => '${busy.round()}%',
  null => '–',
};

/// [count] [one]s, or [many] past one, as 23 processes or 1 worktree.
String countLabel(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// What a tile says beside its share: CPU busy, Memory as 42 of 80 GB,
/// Disk as 105 GB free; none without its figures.
String? tileFact(Machine machine, MachineTile tile) => switch (tile) {
  MachineTile.cpu => machine.cpu == null ? null : 'busy',
  MachineTile.memory => switch ((machine.ramUsed, machine.ramTotal)) {
    (final used?, final total?) =>
      '${gigabytes(used)} of ${gigabytes(total)} GB',
    _ => null,
  },
  MachineTile.disk => switch (machine.diskFree) {
    final free? => '${gigabytes(free)} GB free',
    null => null,
  },
};

/// How long from [now] until [resetsAt], as Orca shows it: 2d 18h, then
/// 2h 10m, then 45m, in whole minutes, rounded up; none without a reset, or
/// once it has come.
String? resetLabel(DateTime? resetsAt, DateTime now) {
  final minutes = _minutesTo(resetsAt, now);
  if (minutes == null) return null;
  return shortSpanLabel(minutes);
}

/// [resetLabel] in words, as a tip says it: 2 days 18 hours, 2 hours 10
/// minutes, 45 minutes.
String? resetWords(DateTime? resetsAt, DateTime now) {
  final minutes = _minutesTo(resetsAt, now);
  if (minutes == null) return null;
  String count(int count, String unit) =>
      '$count $unit${count == 1 ? '' : 's'}';
  if (minutes >= _day) {
    return '${count(minutes ~/ _day, 'day')} '
        '${count(minutes % _day ~/ 60, 'hour')}';
  }
  if (minutes >= 60) {
    return '${count(minutes ~/ 60, 'hour')} ${count(minutes % 60, 'minute')}';
  }
  return count(minutes, 'minute');
}

/// When what [resetLabel] says of any of [machine]'s windows next changes
/// after [now]: as one's minutes left, rounded up, go down by one.
DateTime? nextResetChange(Machine machine, DateTime now) {
  DateTime? next;
  for (final window in machine.remaining) {
    final minutes = _minutesTo(window.resetsAt, now);
    if (minutes == null) continue;
    final at = window.resetsAt!.subtract(Duration(minutes: minutes - 1));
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
