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
  /// Claude's five hours, its week and Fable's, then Codex's week, both
  /// vendors read as the figures were.
  static final drawn = drawnWith(cpu: 48);

  /// The machine as drawn, with its CPU at [cpu]% instead, and WSL's disk
  /// read as [wslDiskHolds], what its image holds of C:, which the drawing
  /// doesn't read.
  static Machine drawnWith({required double cpu, int? wslDiskHolds}) => Machine(
    cpu: cpu,
    ramTotal: 80 * gb,
    ramUsed: 44 * gb,
    wslHolds: 22 * gb,
    diskTotal: 930 * gb,
    diskFree: 124 * gb,
    wslDiskHolds: wslDiskHolds,
    remaining: [claudeFiveHours, claudeWeek, fable, codexWeek],
    providers: [
      ProviderReading(vendor: AgentKind.claude, readAt: readAt),
      ProviderReading(vendor: AgentKind.codex, readAt: readAt),
    ],
  );
}

/// Design page 24's providers (design/machine/index.html, `#d-prov`,
/// `#d-pace` and `#p-pprov`), on its PC ([MachineDrawn.pc]), read as the
/// shell page's figures were ([MachinePage.readAt]): Claude's five hours
/// with 82% left, resetting in 3h 12m, its week with 53% and Fable's with
/// all of it, resetting in 2d 20h, read 2 minutes before; Codex's week with
/// 68% left, resetting in 6d 7h, read a minute before, and its account's 2
/// resets. Each window's length is its own: 300 minutes, or a week's 10080.
abstract final class ProvidersDrawn {
  /// When the page's figures were read.
  static final now = MachinePage.readAt;

  /// When Claude's windows and Codex's were read.
  static final claudeReadAt = now.subtract(const Duration(minutes: 2));
  static final codexReadAt = now.subtract(const Duration(minutes: 1));

  /// A week, in minutes.
  static const week = 7 * 24 * 60;

  /// Claude's five hours: 82% left, resetting in 3h 12m, lasting past it.
  static final claudeFiveHours = UsageWindow(
    vendor: AgentKind.claude,
    kind: UsageWindowKind.fiveHours,
    usedPercent: 18,
    resetsAt: now.add(const Duration(hours: 3, minutes: 12)),
    minutes: 300,
    readAt: claudeReadAt,
  );

  /// Claude's week: 53% left, resetting in 2d 20h, lasting past it.
  static final claudeWeek = UsageWindow(
    vendor: AgentKind.claude,
    kind: UsageWindowKind.week,
    usedPercent: 47,
    resetsAt: now.add(const Duration(days: 2, hours: 20)),
    minutes: week,
    readAt: claudeReadAt,
  );

  /// Fable's own: all of it left, resetting with Claude's week.
  static final fable = UsageWindow(
    vendor: AgentKind.claude,
    kind: UsageWindowKind.model,
    name: 'Fable',
    usedPercent: 0,
    resetsAt: now.add(const Duration(days: 2, hours: 20)),
    minutes: week,
    readAt: claudeReadAt,
  );

  /// Codex's week: 68% left, resetting in 6d 7h, 17 hours into it, so that
  /// at this pace it runs out on Sunday at 02:35, 5 days before it resets.
  static final codexWeek = UsageWindow(
    vendor: AgentKind.codex,
    kind: UsageWindowKind.week,
    usedPercent: 32,
    resetsAt: now.add(const Duration(days: 6, hours: 7)),
    minutes: week,
    readAt: codexReadAt,
  );

  /// The PC with the providers as drawn, and Codex's account holding
  /// [resets].
  static Machine machineWith({int resets = 2}) => MachineDrawn.pc.copyWith(
    remaining: [claudeFiveHours, claudeWeek, fable, codexWeek],
    providers: [
      ProviderReading(vendor: AgentKind.claude, readAt: claudeReadAt),
      ProviderReading(
        vendor: AgentKind.codex,
        readAt: codexReadAt,
        resetsLeft: resets,
      ),
    ],
  );

  /// The PC with the providers as drawn.
  static final machine = machineWith();

  /// The PC with Claude's windows as drawn, and Codex not read yet.
  static final codexUnread = MachineDrawn.pc.copyWith(
    remaining: [claudeFiveHours, claudeWeek, fable],
    providers: [
      ProviderReading(vendor: AgentKind.claude, readAt: claudeReadAt),
    ],
  );
}

/// Design page 24's machines (design/machine/index.html, `#d-cpu` to
/// `#d-macdisk`): a PC with WSL and a Mac, read when the shell page's
/// figures were ([MachinePage.readAt]), with who holds their memory and
/// their CPU, the shell page's chats as their agents, and where their
/// disks go, by the shell page's projects, measured 14 minutes before.
abstract final class MachineDrawn {
  static const gb = MachinePage.gb;
  static const mb = 1 << 20;

  /// [count] GB, in bytes.
  static int gbOf(double count) => MachinePage.gbOf(count);

  /// When the disks were last measured: 14 minutes before the figures.
  static final measuredAt = MachinePage.readAt.subtract(
    const Duration(minutes: 14),
  );

  /// An agent of [chat], inside WSL where [inVm].
  static MachineHolder agent(
    ChatId chat, {
    required double memory,
    required double cpu,
    required int processes,
    bool inVm = true,
  }) => MachineHolder(
    group: MachineGroup.work,
    kind: HolderKind.agent,
    inVm: inVm,
    chat: chat,
    memory: gbOf(memory),
    cpu: cpu,
    processes: processes,
  );

  /// This PC, Windows 11 with WSL: CPU at 23%, 42 of 80 GB of RAM really in
  /// use, with WSL holding 41; C: 89% full with 106 of 1000 GB free, WSL's
  /// disk image holding 496 GB of it. Six agents in WSL, Retry fix the
  /// largest, then Ruddr's app and pages on Windows, its server in WSL,
  /// Windows' apps, the rest of WSL, and WSL's cache.
  static final pc = Machine(
    cpu: 23,
    ramTotal: 80 * gb,
    ramUsed: 42 * gb,
    wslHolds: 41 * gb,
    diskTotal: 1000 * gb,
    diskFree: 106 * gb,
    wslDiskHolds: 496 * gb,
    remaining: MachinePage.drawn.remaining,
    host: 'desk',
    os: 'Windows 11',
    vm: 'WSL',
    holders: [
      agent(ChatState.retryFix.id, memory: 6.2, cpu: 6, processes: 41),
      agent(ChatState.search.id, memory: 3.9, cpu: 5, processes: 23),
      agent(ChatState.designPages.id, memory: 1.6, cpu: 2, processes: 9),
      agent(ChatState.observacoes.id, memory: 1.2, cpu: 1, processes: 7),
      agent(ChatState.contagens.id, memory: 1.3, cpu: .6, processes: 7),
      agent(ChatState.triage.id, memory: .8, cpu: .4, processes: 5),
      MachineHolder(
        group: MachineGroup.ruddr,
        kind: HolderKind.app,
        memory: 400 * mb,
        cpu: 1,
        processes: 1,
      ),
      MachineHolder(
        group: MachineGroup.ruddr,
        kind: HolderKind.pages,
        memory: 500 * mb,
        cpu: .4,
        processes: 7,
      ),
      MachineHolder(
        group: MachineGroup.ruddr,
        kind: HolderKind.server,
        inVm: true,
        memory: 440 * mb,
        cpu: .6,
        processes: 3,
      ),
      MachineHolder(
        group: MachineGroup.other,
        kind: HolderKind.other,
        memory: gbOf(24.5),
        cpu: 5,
      ),
      MachineHolder(
        group: MachineGroup.other,
        kind: HolderKind.other,
        inVm: true,
        memory: gbOf(1.3),
        cpu: 1,
      ),
      MachineHolder(
        group: MachineGroup.held,
        kind: HolderKind.cache,
        inVm: true,
        memory: gbOf(24.3),
      ),
    ],
  );

  /// Where the PC's disk goes: herdr's 49.2 GB, its folder, five worktrees,
  /// its lands and reviews, its scratchpads and its sessions; Serverpod
  /// upkeep's 23.6, Larch's 14.2, field_notebook's 6.8 and pebble_sync's
  /// 4.1; Ruddr's 210 MB; Windows' 398 GB and the rest of WSL's 184; and
  /// 213 GB free in WSL's disk.
  static final pcDisk = DiskReading(
    at: measuredAt,
    projects: [
      ProjectDisk(project: Projects.larch.id, folder: gbOf(14.2)),
      ProjectDisk(project: Projects.fieldNotebook.id, folder: gbOf(6.8)),
      ProjectDisk(
        project: Projects.herdr.id,
        folder: gbOf(1.7),
        worktrees: [
          WorktreeDisk(
            path: '/home/you/code/herdr-cloud',
            branch: 'cloud',
            size: gbOf(14.8),
          ),
          WorktreeDisk(
            path: '/home/you/code/command-phone',
            branch: 'phone',
            size: gbOf(7.3),
          ),
          WorktreeDisk(
            path: '/home/you/code/command-light',
            branch: 'light',
            size: gbOf(6.0),
          ),
          WorktreeDisk(
            path: '/home/you/code/herdr-platform',
            branch: 'platform',
            size: 900 * mb,
          ),
          WorktreeDisk(path: '/home/you/code/s136-wt', size: 260 * mb),
        ],
        checkouts: gbOf(1.8),
        checkoutCount: 7,
        scratchpads: gbOf(7.7),
        scratchpadFolders: 3,
        claudeSessions: gbOf(6.0),
        codexSessions: gbOf(1.5),
      ),
      ProjectDisk(project: Projects.serverpod.id, folder: gbOf(23.6)),
      ProjectDisk(project: Projects.pebbleSync.id, folder: gbOf(4.1)),
    ],
    ruddr: 210 * mb,
    vmOther: 184 * gb,
    hostOther: 398 * gb,
    vmFree: 213 * gb,
  );

  /// This Mac, macOS 27: CPU at 12%, 22 of 36 GB in use, its disk 57% full
  /// with 430 of 1000 GB free. Three agents, Ruddr's app, pages and server,
  /// and the Mac's other apps; no VM, so no cache and no bracket.
  static final mac = Machine(
    cpu: 12,
    ramTotal: 36 * gb,
    ramUsed: 22 * gb,
    diskTotal: 1000 * gb,
    diskFree: 430 * gb,
    remaining: MachinePage.drawn.remaining,
    host: 'studio',
    os: 'macOS 27',
    holders: [
      agent(
        ChatState.retryFix.id,
        memory: 3.1,
        cpu: 4,
        processes: 22,
        inVm: false,
      ),
      agent(
        ChatState.search.id,
        memory: 2.2,
        cpu: 3,
        processes: 14,
        inVm: false,
      ),
      agent(
        ChatState.designPages.id,
        memory: 1.1,
        cpu: 1,
        processes: 6,
        inVm: false,
      ),
      MachineHolder(
        group: MachineGroup.ruddr,
        kind: HolderKind.app,
        memory: 500 * mb,
        cpu: .5,
        processes: 1,
      ),
      MachineHolder(
        group: MachineGroup.ruddr,
        kind: HolderKind.pages,
        memory: 400 * mb,
        cpu: .2,
        processes: 5,
      ),
      MachineHolder(
        group: MachineGroup.ruddr,
        kind: HolderKind.server,
        memory: 400 * mb,
        cpu: .3,
        processes: 3,
      ),
      MachineHolder(
        group: MachineGroup.other,
        kind: HolderKind.other,
        memory: gbOf(14.3),
        cpu: 3,
      ),
    ],
  );

  /// Where the Mac's disk goes: herdr's 18.2 GB, field_notebook's 9.4 and
  /// Larch's 4.2, Ruddr's 120 MB, and 532 GB of the rest.
  static final macDisk = DiskReading(
    at: measuredAt,
    projects: [
      ProjectDisk(project: Projects.larch.id, folder: gbOf(4.2)),
      ProjectDisk(project: Projects.fieldNotebook.id, folder: gbOf(9.4)),
      ProjectDisk(project: Projects.herdr.id, folder: gbOf(18.2)),
    ],
    ruddr: 120 * mb,
    other: 532 * gb,
  );
}
