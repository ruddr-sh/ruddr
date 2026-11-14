import 'package:flutter/foundation.dart';

import 'chat.dart';

/// The machine as the server last read it (SPEC §23; shell.md, *RAM as
/// really used*, *Only the main disk*): Windows' CPU, RAM and C:, WSL's use
/// of RAM and of its disk, and each vendor's remaining. A figure no source
/// gave is null.
@immutable
class Machine {
  const Machine({
    this.cpu,
    this.ramTotal,
    this.ramUsed,
    this.windowsRamUsed,
    this.wslHolds,
    this.wslUses,
    this.diskTotal,
    this.diskFree,
    this.wslDiskHolds,
    this.wslDiskUses,
    this.remaining = const [],
  });

  /// Windows' CPU in use, in percent: busy time, as Process Explorer shows
  /// it.
  final double? cpu;

  /// Windows' RAM, in bytes.
  final int? ramTotal;

  /// RAM really used: Windows' figure less the cache WSL's VM holds and
  /// doesn't use, in bytes.
  final int? ramUsed;

  /// Windows' own figure, with all of WSL's VM, its cache included, in
  /// bytes.
  final int? windowsRamUsed;

  /// What WSL's VM holds of Windows' RAM, in bytes.
  final int? wslHolds;

  /// What WSL itself uses, its cache aside, in bytes.
  final int? wslUses;

  /// C:'s size, in bytes.
  final int? diskTotal;

  /// C:'s free space, in bytes.
  final int? diskFree;

  /// What WSL's disk image holds of C:, the file's size, in bytes (S65).
  /// Freeing space inside never shrinks it; only compacting it from Windows
  /// does.
  final int? wslDiskHolds;

  /// What WSL's disk uses inside, as df reads `/`, in bytes.
  final int? wslDiskUses;

  /// Each vendor's windows, as last read: none for a vendor not read yet.
  final List<UsageWindow> remaining;
}

/// Which of a vendor's windows: its five hours, its week, or a model's own
/// weekly one.
enum UsageWindowKind { fiveHours, week, model }

/// One of a vendor's usage windows, as last read (SPEC §23): Claude's from
/// its status line, Codex's from its rollouts.
@immutable
class UsageWindow {
  const UsageWindow({
    required this.vendor,
    required this.kind,
    required this.usedPercent,
    this.name,
    this.resetsAt,
  });

  final AgentKind vendor;
  final UsageWindowKind kind;

  /// How much of it is used, in percent: 0 past its reset, until a newer
  /// reading.
  final double usedPercent;

  /// A model's own window's name, as Fable.
  final String? name;

  /// When it starts again; none once past it, until a newer reading.
  final DateTime? resetsAt;
}
