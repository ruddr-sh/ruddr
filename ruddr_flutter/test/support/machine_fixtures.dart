import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import 'fixtures.dart';

/// The shell page's machine (design/shell/index.html: the status bar, the
/// machine state's panel and the phone's home), its figures as drawn, read
/// when the page's rows were drawn ([ChatState.drawnAt]).
abstract final class MachinePage {
  /// A GB, as Windows counts them.
  static const gb = 1 << 30;

  /// [count] GB, in bytes.
  static int gbOf(double count) => (count * gb).round();

  /// When the page's figures were read.
  static final readAt = ChatState.drawnAt;

  /// Claude's five hours: 66% left, resetting in 2h 10m.
  static final claudeFiveHours = UsageWindow(
    vendor: AgentKind.claude,
    kind: UsageWindowKind.fiveHours,
    usedPercent: 34,
    resetsAt: readAt.add(const Duration(hours: 2, minutes: 10)),
  );

  /// Claude's week: 39% left, resetting in 2d 18h.
  static final claudeWeek = UsageWindow(
    vendor: AgentKind.claude,
    kind: UsageWindowKind.week,
    usedPercent: 61,
    resetsAt: readAt.add(const Duration(days: 2, hours: 18)),
  );

  /// Fable's own limit: 71% left, resetting with Claude's week.
  static final fable = UsageWindow(
    vendor: AgentKind.claude,
    kind: UsageWindowKind.model,
    name: 'Fable',
    usedPercent: 29,
    resetsAt: readAt.add(const Duration(days: 2, hours: 18)),
  );

  /// Codex's week: 28% left, resetting in 2d 16h.
  static final codexWeek = UsageWindow(
    vendor: AgentKind.codex,
    kind: UsageWindowKind.week,
    usedPercent: 72,
    resetsAt: readAt.add(const Duration(days: 2, hours: 16)),
  );

  /// The machine as drawn: CPU at 48%, RAM 44 of 80 GB really in use (55%),
  /// Windows' own at 67% with WSL holding 22 GB and using 13, C: 87% full
  /// with 124 of 930 GB free, and the windows above, in the server's order:
  /// Claude's five hours, its week and Fable's, then Codex's week.
  static final drawn = drawnWith(cpu: 48);

  /// The machine as drawn, with WSL's disk under C: (A55): its image holding
  /// 486 GB of C:, 52% of it, while its disk uses 346 GB inside.
  static final withWslDisk = drawnWith(
    cpu: 48,
    wslDiskHolds: 486 * gb,
    wslDiskUses: 346 * gb,
  );

  /// The machine as drawn, with its CPU at [cpu]% instead, and WSL's disk
  /// read as [wslDiskHolds], what its image holds of C:, and [wslDiskUses],
  /// what its disk uses inside, which the drawing doesn't read.
  static Machine drawnWith({
    required double cpu,
    int? wslDiskHolds,
    int? wslDiskUses,
  }) => Machine(
    cpu: cpu,
    ramTotal: 80 * gb,
    ramUsed: 44 * gb,
    windowsRamUsed: gbOf(53.6),
    wslHolds: 22 * gb,
    wslUses: 13 * gb,
    diskTotal: 930 * gb,
    diskFree: 124 * gb,
    wslDiskHolds: wslDiskHolds,
    wslDiskUses: wslDiskUses,
    remaining: [claudeFiveHours, claudeWeek, fable, codexWeek],
  );
}
