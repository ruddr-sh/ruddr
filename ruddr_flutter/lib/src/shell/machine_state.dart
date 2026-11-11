import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/machine.dart';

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

/// Windows' own RAM figure, with all of WSL's VM, of its RAM: plain, as the
/// panel draws it under the bar's figure.
Figure windowsRamOf(Machine machine) =>
    Figure(_percentOf(machine.windowsRamUsed, machine.ramTotal));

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

/// What WSL's disk image holds of C:'s size (shell.md, *Only the main
/// disk*): plain, as the panel draws it under C:'s figure.
Figure wslDiskOf(Machine machine) =>
    Figure(_percentOf(machine.wslDiskHolds, machine.diskTotal));

/// How much of [window] is left: orange under 50%, red under 20%; none
/// without the window.
Figure leftOf(UsageWindow? window) {
  if (window == null) return const Figure(null);
  final shown = (100 - window.usedPercent).round().clamp(0, 100);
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

/// What the status bar's [vendor] says of itself at [now], as its tip: its
/// week left and when it resets, then each model's own window.
String vendorTip(Machine machine, AgentKind vendor, DateTime now) {
  final week = weekOf(machine, vendor);
  final resets = resetWords(week?.resetsAt, now);
  final head = switch (leftOf(week).shown) {
    final left? when resets != null =>
      '$left% of the week left, resets in $resets',
    final left? => '$left% of the week left',
    null => 'no reading yet',
  };
  final models = [
    for (final model in modelsOf(machine, vendor))
      "; ${model.name}'s own limit has ${leftOf(model).label} left",
  ];
  return '${vendor.label}: $head${models.join()}';
}

/// RAM's line in the Machine panel: how much of Windows' RAM is really in
/// use, in GB; none without both.
String? ramDetail(Machine machine) =>
    switch ((machine.ramUsed, machine.ramTotal)) {
      (final used?, final total?) =>
        '${gigabytes(used)} of ${gigabytes(total)} GB in use',
      _ => null,
    };

/// Windows' own RAM's line in the Machine panel: what WSL's VM holds of it,
/// and what WSL itself uses, in GB; none without both.
String? wslDetail(Machine machine) =>
    switch ((machine.wslHolds, machine.wslUses)) {
      (final holds?, final uses?) =>
        'WSL holds ${gigabytes(holds)} GB, uses ${gigabytes(uses)}',
      _ => null,
    };

/// Disk's line in the Machine panel: how much of C: is free, in GB; none
/// without both.
String? diskDetail(Machine machine) =>
    switch ((machine.diskFree, machine.diskTotal)) {
      (final free?, final total?) =>
        '${gigabytes(free)} of ${gigabytes(total)} GB free',
      _ => null,
    };

/// WSL's disk's line in the Machine panel, under C:: what its image holds
/// of C:, and what its disk uses inside, in GB; none without both, and
/// then no row.
String? wslDiskDetail(Machine machine) =>
    switch ((machine.wslDiskHolds, machine.wslDiskUses)) {
      (final holds?, final uses?) =>
        'holds ${gigabytes(holds)} GB, uses ${gigabytes(uses)}',
      _ => null,
    };

/// How long from [now] until [resetsAt], as Orca shows it: 2d 18h, then
/// 2h 10m, then 45m, in whole minutes, rounded up; none without a reset, or
/// once it has come.
String? resetLabel(DateTime? resetsAt, DateTime now) {
  final minutes = _minutesTo(resetsAt, now);
  if (minutes == null) return null;
  if (minutes >= _day) return '${minutes ~/ _day}d ${minutes % _day ~/ 60}h';
  if (minutes >= 60) return '${minutes ~/ 60}h ${minutes % 60}m';
  return '${minutes}m';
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
