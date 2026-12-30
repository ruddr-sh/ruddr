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

  /// The machine as drawn: CPU at 48%, RAM 44 of 80 GB in use (55%),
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

/// Design page 28's Providers with four agents (design/other-agents,
/// `#usage`; other-agents.md, *Usage, read alike*), read when the shell
/// page's figures were: design page 24's Claude, its five hours, its week
/// and Fable's; Codex's five hours with 64% left, resetting in 1h 40m, and
/// its week; Antigravity's two pools, in place of the Cursor the page drew
/// (S316), Auto with 38% left and API with 90%, each a billing period of
/// 30 days that resets on December 1st, read 4 minutes before; and
/// Gemini's, an agent the app has never heard of, its five hours with 90%
/// left and its week with 76%, and the other models' week with 95%, read a
/// minute before.
abstract final class UsageDrawn {
  static final now = ProvidersDrawn.now;

  /// Antigravity's agent, and an agent the app has never heard of, by the
  /// server's names for them.
  static const antigravity = AgentKind('antigravity');
  static const gemini = AgentKind('gemini');

  /// When Antigravity's pools and Gemini's windows were read.
  static final antigravityReadAt = now.subtract(const Duration(minutes: 4));
  static final geminiReadAt = now.subtract(const Duration(minutes: 1));

  /// A billing period of 30 days, in minutes, and its end.
  static const month = 30 * 24 * 60;
  static final monthEnds = DateTime(2026, 12, 1);

  /// Codex's five hours: 64% left, resetting in 1h 40m.
  static final codexFiveHours = UsageWindow(
    vendor: AgentKind.codex,
    kind: UsageWindowKind.fiveHours,
    usedPercent: 36,
    resetsAt: now.add(const Duration(hours: 1, minutes: 40)),
    minutes: 300,
    readAt: ProvidersDrawn.codexReadAt,
  );

  /// Antigravity's Auto pool: 38% left, resetting on December 1st.
  static final antigravityAuto = UsageWindow(
    vendor: antigravity,
    kind: UsageWindowKind.model,
    name: 'Auto',
    usedPercent: 62,
    resetsAt: monthEnds,
    minutes: month,
    readAt: antigravityReadAt,
  );

  /// Antigravity's API pool: 90% left, resetting with Auto.
  static final antigravityApi = UsageWindow(
    vendor: antigravity,
    kind: UsageWindowKind.model,
    name: 'API',
    usedPercent: 10,
    resetsAt: monthEnds,
    minutes: month,
    readAt: antigravityReadAt,
  );

  /// Gemini's windows: its five hours, 90% left, resetting in 2h 05m; its
  /// week, 76% left, and the other models' week, 95% left, each resetting
  /// in 4d 2h.
  static final geminiFiveHours = UsageWindow(
    vendor: gemini,
    kind: UsageWindowKind.model,
    name: 'Gemini',
    usedPercent: 10,
    resetsAt: now.add(const Duration(hours: 2, minutes: 5)),
    minutes: 300,
    readAt: geminiReadAt,
  );
  static final geminiWeek = UsageWindow(
    vendor: gemini,
    kind: UsageWindowKind.model,
    name: 'Gemini',
    usedPercent: 24,
    resetsAt: now.add(const Duration(days: 4, hours: 2)),
    minutes: ProvidersDrawn.week,
    readAt: geminiReadAt,
  );
  static final othersWeek = UsageWindow(
    vendor: gemini,
    kind: UsageWindowKind.model,
    name: 'Others',
    usedPercent: 5,
    resetsAt: now.add(const Duration(days: 4, hours: 2)),
    minutes: ProvidersDrawn.week,
    readAt: geminiReadAt,
  );

  /// The PC with Claude's, Codex's and Antigravity's windows as drawn, in
  /// the server's order, and Codex's account holding 2 resets.
  static final machine = MachineDrawn.pc.copyWith(
    remaining: [
      ProvidersDrawn.claudeFiveHours,
      ProvidersDrawn.claudeWeek,
      ProvidersDrawn.fable,
      codexFiveHours,
      ProvidersDrawn.codexWeek,
      antigravityAuto,
      antigravityApi,
    ],
    providers: [
      ProviderReading(
        vendor: AgentKind.claude,
        readAt: ProvidersDrawn.claudeReadAt,
      ),
      ProviderReading(
        vendor: AgentKind.codex,
        readAt: ProvidersDrawn.codexReadAt,
        resetsLeft: 2,
      ),
      ProviderReading(vendor: antigravity, readAt: antigravityReadAt),
    ],
  );

  /// [machine] with Gemini's windows after Antigravity's, as a server that
  /// reads an agent this app has never heard of sends them.
  static final withGemini = machine.copyWith(
    remaining: [...machine.remaining, geminiFiveHours, geminiWeek, othersWeek],
    providers: [
      ...machine.providers,
      ProviderReading(vendor: gemini, readAt: geminiReadAt),
    ],
  );

  /// Grok's agent, by the server's name for it, and when its month was read.
  static const grok = AgentKind('grok');
  static final grokReadAt = now.subtract(const Duration(minutes: 3));

  /// Grok's month: 71% left, resetting on December 1st.
  static final grokMonth = UsageWindow(
    vendor: grok,
    kind: UsageWindowKind.other,
    usedPercent: 29,
    resetsAt: monthEnds,
    minutes: month,
    readAt: grokReadAt,
  );

  /// [machine] with Grok's month after Antigravity's, as a server that
  /// describes Grok after it sends them (agents.dart's `withGrok`).
  static final withGrok = machine.copyWith(
    remaining: [...machine.remaining, grokMonth],
    providers: [
      ...machine.providers,
      ProviderReading(vendor: grok, readAt: grokReadAt),
    ],
  );
}

/// Design page 32's subscriptions (design/subscriptions/index.html, `#p-all`
/// and `#p-two`), read when the shell page's figures were, on Friday at
/// 14:31: Main, the stored login, out of its week until Monday at 09:00,
/// and Second, a token, with 81% of its week left and 8 chats on it.
abstract final class SubscriptionsDrawn {
  /// When the page's figures were read.
  static final now = MachinePage.readAt;

  /// When Main's windows were read, through `get_usage`, and Second's,
  /// from its chats' status lines.
  static final mainReadAt = now.subtract(const Duration(minutes: 1));
  static final secondReadAt = now.subtract(const Duration(minutes: 3));

  /// When Main comes back, Monday at 09:00, and when Second's week resets,
  /// Thursday at 14:00.
  static final mainBack = DateTime(2026, 11, 9, 9);
  static final secondResets = DateTime(2026, 11, 12, 14);

  /// When Second's token ends, a year from when it was added.
  static final tokenEnds = DateTime(2027, 11, 5, 10);

  /// [vendor]'s week or a model's own, [usedPercent] used, resetting at
  /// [resetsAt], read at [readAt].
  static UsageWindow _window(
    UsageWindowKind kind,
    double usedPercent,
    DateTime resetsAt,
    DateTime readAt, {
    String? name,
  }) => UsageWindow(
    vendor: AgentKind.claude,
    kind: kind,
    name: name,
    usedPercent: usedPercent,
    resetsAt: resetsAt,
    minutes: ProvidersDrawn.week,
    readAt: readAt,
  );

  /// Main: its week all used, and Fable's own with 72% left.
  static final main = Subscription(
    vendor: AgentKind.claude,
    name: 'Main',
    login: true,
    windows: [
      _window(UsageWindowKind.week, 100, mainBack, mainReadAt),
      _window(UsageWindowKind.model, 28, mainBack, mainReadAt, name: 'Fable'),
    ],
    readAt: mainReadAt,
    outUntil: mainBack,
    weekOutUntil: mainBack,
  );

  /// Second, with [tokenEnds] as given: its week with 81% left and Fable's
  /// own with 64%, read at [readAt], 3 minutes before, unless given, 8
  /// chats on it, and new chats starting on it; Ruddr's look at it under
  /// way since [lookingSince], and its last one ended at [lookedAt], which
  /// brought no figures (S663), or at [broughtAt], which did, as given.
  static Subscription secondWith({
    DateTime? tokenEnds,
    DateTime? readAt,
    DateTime? lookingSince,
    DateTime? lookedAt,
    DateTime? broughtAt,
  }) => Subscription(
    vendor: AgentKind.claude,
    name: 'Second',
    windows: [
      _window(UsageWindowKind.week, 19, secondResets, readAt ?? secondReadAt),
      _window(
        UsageWindowKind.model,
        36,
        secondResets,
        readAt ?? secondReadAt,
        name: 'Fable',
      ),
    ],
    readAt: readAt ?? secondReadAt,
    chats: 8,
    startsNew: true,
    tokenEnds: tokenEnds ?? SubscriptionsDrawn.tokenEnds,
    lookingSince: lookingSince,
    lookedAt: lookedAt,
    broughtAt: broughtAt,
  );

  /// Second as drawn.
  static final second = secondWith();

  /// The PC with the providers of design page 24, and Claude's
  /// subscriptions as [main] and [second] give them.
  static Machine machineWith({Subscription? second}) => ProvidersDrawn.machine
      .copyWith(subscriptions: [main, second ?? SubscriptionsDrawn.second]);

  /// The PC with the subscriptions as drawn.
  static final machine = machineWith();
}

/// The providers page's subscriptions (design/subscriptions/providers.html,
/// `#folded`, `#open` and `#bar`), read a minute before the shell page's
/// figures were: Main, the stored login on Ultra, with no five hours of its
/// own, and Second, a token on Max, with 8 chats on it and new chats
/// starting on it.
abstract final class PlansDrawn {
  /// When the page's figures were read.
  static final now = MachinePage.readAt;

  /// When both were read.
  static final readAt = now.subtract(const Duration(minutes: 1));

  /// When Main's week resets, and Second's, and Second's five hours.
  static final mainResets = now.add(const Duration(days: 2, hours: 22));
  static final secondResets = now.add(const Duration(days: 1, hours: 12));
  static final hoursReset = now.add(const Duration(hours: 4, minutes: 33));

  /// A window of Claude's of [kind], [usedPercent] used, resetting at
  /// [resetsAt] after [minutes], read at [readAt].
  static UsageWindow window(
    UsageWindowKind kind,
    double usedPercent,
    DateTime resetsAt, {
    String? name,
    int minutes = ProvidersDrawn.week,
  }) => UsageWindow(
    vendor: AgentKind.claude,
    kind: kind,
    name: name,
    usedPercent: usedPercent,
    resetsAt: resetsAt,
    minutes: minutes,
    readAt: readAt,
  );

  /// Second's five hours, [usedPercent] used.
  static UsageWindow fiveHours(double usedPercent) => window(
    UsageWindowKind.fiveHours,
    usedPercent,
    hoursReset,
    minutes: 5 * 60,
  );

  /// Main, on Ultra: its week [weekUsed] used and Fable's own all left,
  /// out of its week until it resets while [out]; new chats starting on it
  /// while it isn't, or while [on] says they do.
  static Subscription mainWith({
    required double weekUsed,
    bool out = false,
    bool? on,
  }) => Subscription(
    vendor: AgentKind.claude,
    name: 'Main',
    login: true,
    plan: SubscriptionPlan.ultra,
    windows: [
      window(UsageWindowKind.week, weekUsed, mainResets),
      window(UsageWindowKind.model, 0, mainResets, name: 'Fable'),
    ],
    readAt: readAt,
    chats: out ? 0 : 8,
    outUntil: out ? mainResets : null,
    weekOutUntil: out ? mainResets : null,
    startsNew: on ?? !out,
  );

  /// Second, the subscription with id 1, on Max, out of its week until it
  /// resets, Sun 02:31, its five hours all left, as design page 66 draws
  /// it: no chat on it.
  static final secondOut = secondOutWith();

  /// [secondOut] read at [readAt], a minute before the page's figures
  /// unless given, Ruddr's last look at it ended at [lookedAt], which
  /// brought no figures, or at [broughtAt], which did, as given (L660).
  static Subscription secondOutWith({
    DateTime? readAt,
    DateTime? lookedAt,
    DateTime? broughtAt,
  }) => Subscription(
    vendor: AgentKind.claude,
    name: 'Second',
    id: 1,
    plan: SubscriptionPlan.max,
    windows: [fiveHours(0), window(UsageWindowKind.week, 100, secondResets)],
    readAt: readAt ?? PlansDrawn.readAt,
    tokenEnds: now.add(const Duration(days: 365)),
    outUntil: secondResets,
    weekOutUntil: secondResets,
    lookedAt: lookedAt,
    broughtAt: broughtAt,
  );

  /// Design page 66's Second out (`#desk-folded`): Main with 93% of its
  /// week left and new chats on it, and Second out of its week
  /// ([secondOut]).
  static final secondOutOnly = [mainWith(weekUsed: 7), secondOut];

  /// Design page 24's PC with Main as Claude's one subscription, out of
  /// its week until Mon 12:31 and new chats still starting on it, Fable's
  /// own all left: Claude's windows its own.
  static Machine mainAloneOut() {
    final main = mainWith(weekUsed: 100, out: true, on: true);
    return ProvidersDrawn.machine.copyWith(
      subscriptions: [main],
      remaining: [
        ...main.windows,
        for (final window in ProvidersDrawn.machine.remaining)
          if (window.vendor != AgentKind.claude) window,
      ],
    );
  }

  /// Design page 66's both out (`#desk-out`, `#phone-one`): Main out of its
  /// week until Mon 12:31, new chats still starting on it, and Second out
  /// of its own until Sun 02:31.
  static final bothOut = [
    mainWith(weekUsed: 100, out: true, on: true),
    secondOut,
  ];

  /// Second, the subscription with id 1, on [plan], Max as drawn, or none
  /// set: its five hours [hoursUsed] used and its week [weekUsed], read at
  /// [readAt], a minute before the page's figures unless given, with 8
  /// chats on it and new chats starting on it while [on].
  static Subscription secondWith({
    required double hoursUsed,
    required double weekUsed,
    SubscriptionPlan? plan = SubscriptionPlan.max,
    DateTime? readAt,
    bool on = true,
  }) => Subscription(
    vendor: AgentKind.claude,
    name: 'Second',
    id: 1,
    plan: plan,
    windows: [
      fiveHours(hoursUsed),
      window(UsageWindowKind.week, weekUsed, secondResets),
    ],
    readAt: readAt ?? PlansDrawn.readAt,
    chats: on ? 8 : 0,
    tokenEnds: now.add(const Duration(days: 365)),
    startsNew: on,
  );

  /// Main, the stored login on Ultra, with no reading of any window yet,
  /// new chats starting on it (A220).
  static const mainUnread = Subscription(
    vendor: AgentKind.claude,
    name: 'Main',
    login: true,
    plan: SubscriptionPlan.ultra,
    startsNew: true,
  );

  /// Second, the subscription with id 1, on [plan], with [windows] as its
  /// reading, none after a restart that forgot it (A220): out of its week
  /// until [back], or in it while that's null; no chat on it.
  static Subscription secondReading({
    required SubscriptionPlan plan,
    required DateTime? back,
    required List<UsageWindow> windows,
  }) => Subscription(
    vendor: AgentKind.claude,
    name: 'Second',
    id: 1,
    plan: plan,
    windows: windows,
    readAt: windows.isEmpty ? null : readAt,
    tokenEnds: now.add(const Duration(days: 365)),
    outUntil: back,
    weekOutUntil: back,
  );

  /// After the move (`#folded`'s "After it"): Main out of its week, and
  /// Second with 91% of its five hours and 99% of its week left.
  static final after = [
    mainWith(weekUsed: 100, out: true),
    secondWith(hoursUsed: 9, weekUsed: 1),
  ];

  /// Before it ("Before the move"): Main with 1% of its week left and new
  /// chats on it, and Second with all its five hours and 97% of its week.
  static final before = [
    mainWith(weekUsed: 99),
    secondWith(hoursUsed: 0, weekUsed: 3, on: false),
  ];

  /// The PC with the providers of design page 24, and Claude's
  /// [subscriptions], after the move unless given.
  static Machine machineWith([List<Subscription>? subscriptions]) =>
      ProvidersDrawn.machine.copyWith(subscriptions: subscriptions ?? after);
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

  /// Why the server says Windows' figures stopped on this PC (S270): WSL
  /// puts Windows' drive where Windows' own PowerShell isn't.
  static const stoppedWhy =
      "Windows' PowerShell isn't at "
      '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe, '
      "where WSL puts Windows' drive C:, so Windows' figures can't be read.";

  /// This PC as the server sends it once Windows' PowerShell loop stopped
  /// (S270): none of Windows' figures, its system unnamed, its agents'
  /// windows as read, and why, [stoppedWhy].
  static final stopped = Machine(
    remaining: MachinePage.drawn.remaining,
    host: 'desk',
    vm: 'WSL',
    windowsStopped: stoppedWhy,
  );

  /// This PC, Windows 11 with WSL: CPU at 23%, 42 of 80 GB of RAM really in
  /// use, with WSL holding 41; C: 89% full with 106 of 1000 GB free, WSL's
  /// disk image holding 496 GB of it. Six agents in WSL, Retry fix the
  /// largest, then Ruddr's app and pages on Windows, its server in WSL,
  /// Windows' apps, the rest of WSL, and WSL's cache.
  static final pc = pcWith(cpu: 23);

  /// The PC as [pc] is, its CPU at [cpu], or its work on [main] rather than
  /// C:, of which WSL's disk [wslDiskHolds] as given, or on [diskUnread], which
  /// can't be read, and Windows on [windowsDrive] of its own (design page 140;
  /// [DrivesDrawn]).
  static Machine pcWith({
    double cpu = 23,
    MachineDrive main = const MachineDrive(
      name: 'C:',
      total: 1000 * gb,
      free: 106 * gb,
    ),
    int? wslDiskHolds = 496 * gb,
    String? diskUnread,
    MachineDrive? windowsDrive,
  }) => Machine(
    cpu: cpu,
    ramTotal: 80 * gb,
    ramUsed: 42 * gb,
    wslHolds: 41 * gb,
    diskTotal: main.total,
    diskFree: main.free,
    diskName: main.name,
    wslDiskHolds: wslDiskHolds,
    diskUnread: diskUnread,
    windowsDrive: windowsDrive,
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

  /// Where the PC's disk goes: kestrel's 49.2 GB, its folder, five worktrees,
  /// its lands and reviews, its scratchpads and its sessions; Basalt
  /// upkeep's 23.6, Larch's 14.2, field_notebook's 6.8 and pebble_sync's
  /// 4.1; Ruddr's 210 MB; Windows' 398 GB and the rest of WSL's 184; and
  /// 213 GB free in WSL's disk.
  static final pcDisk = DiskReading(
    at: measuredAt,
    diskName: 'C:',
    projects: [
      ProjectDisk(project: Projects.larch.id, folder: gbOf(14.2)),
      ProjectDisk(project: Projects.fieldNotebook.id, folder: gbOf(6.8)),
      ProjectDisk(
        project: Projects.kestrel.id,
        folder: gbOf(1.7),
        worktrees: [
          WorktreeDisk(
            path: '/home/you/code/kestrel-cloud',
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
            path: '/home/you/code/kestrel-platform',
            branch: 'platform',
            size: 900 * mb,
          ),
          WorktreeDisk(path: '/home/you/code/s136-wt', size: 260 * mb),
        ],
        checkouts: gbOf(1.8),
        checkoutCount: 7,
        scratchpads: gbOf(7.7),
        scratchpadFolders: 3,
        sessions: gbOf(6.0) + gbOf(1.5),
      ),
      ProjectDisk(project: Projects.basalt.id, folder: gbOf(23.6)),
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
    diskName: 'Macintosh HD',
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

  /// A Linux machine, bench, on Ubuntu 24.04, its server on the machine
  /// itself: the Mac's figures and agents, its disk `/`.
  static final linux = Machine(
    cpu: mac.cpu,
    ramTotal: mac.ramTotal,
    ramUsed: mac.ramUsed,
    diskTotal: mac.diskTotal,
    diskFree: mac.diskFree,
    diskName: '/',
    remaining: mac.remaining,
    host: 'bench',
    os: 'Ubuntu 24.04',
    holders: mac.holders,
  );

  /// Where the Mac's disk goes: kestrel's 18.2 GB, field_notebook's 9.4 and
  /// Larch's 4.2, Ruddr's 120 MB, and 532 GB of the rest.
  static final macDisk = DiskReading(
    at: measuredAt,
    projects: [
      ProjectDisk(project: Projects.larch.id, folder: gbOf(4.2)),
      ProjectDisk(project: Projects.fieldNotebook.id, folder: gbOf(9.4)),
      ProjectDisk(project: Projects.kestrel.id, folder: gbOf(18.2)),
    ],
    ruddr: 120 * mb,
    other: 532 * gb,
  );
}

/// Design page 140's PC with two drives (design/machine/drives.html, `#disk-a`
/// and `#disk-fills`): [MachineDrawn.pc], WSL's disk on L:, a drive of 2000 GB,
/// and Windows on C:.
abstract final class DrivesDrawn {
  static const gb = MachineDrawn.gb;

  /// Windows' own drive: 398 of C:'s 1000 GB in use, 40% of them.
  static const windows = MachineDrive(
    name: 'C:',
    total: 1000 * gb,
    free: 602 * gb,
  );

  /// The PC with [used] of L:'s 2000 GB in use, all of it WSL's disk's unless
  /// it [holds] another part of it, and Windows on [windows].
  static Machine withWork({
    required int used,
    int? holds,
    MachineDrive windows = windows,
  }) => MachineDrawn.pcWith(
    main: MachineDrive(name: 'L:', total: 2000 * gb, free: 2000 * gb - used),
    wslDiskHolds: holds ?? used,
    windowsDrive: windows,
  );

  /// The PC while L: can't be read, as the server says it: its name alone, and
  /// Windows on [windows].
  static final unread = MachineDrawn.pcWith(
    main: const MachineDrive(),
    wslDiskHolds: null,
    diskUnread: 'L:',
    windowsDrive: windows,
  );

  /// As it's drawn: 496 GB of L: in use, 25% of it, and 40% of C:.
  static final roomy = withWork(used: 496 * gb);

  /// Once L: fills: 1740 GB of it in use, 87%, past C:'s 40%.
  static final filled = withWork(used: 1740 * gb);

  /// Where the PC's drives go, as [MachineDrawn.pcDisk], [beside] what else
  /// lies on L: outside WSL's disk.
  static DiskReading diskWith({int beside = 0}) => DiskReading(
    at: MachineDrawn.measuredAt,
    diskName: 'L:',
    projects: MachineDrawn.pcDisk.projects,
    ruddr: MachineDrawn.pcDisk.ruddr,
    vmOther: MachineDrawn.pcDisk.vmOther,
    hostOther: beside,
    vmFree: MachineDrawn.pcDisk.vmFree,
  );

  /// As they're drawn: nothing on L: but WSL's disk.
  static final disk = diskWith();

  /// Where they go once L: fills: kestrel's 310 GB, Basalt upkeep's 168,
  /// Larch's 96, field_notebook's 44 and pebble_sync's 22, 980 GB of the rest
  /// of WSL, and 118 GB free in its disk.
  static final filledDisk = DiskReading(
    at: MachineDrawn.measuredAt,
    diskName: 'L:',
    projects: [
      ProjectDisk(project: Projects.larch.id, folder: 96 * gb),
      ProjectDisk(project: Projects.fieldNotebook.id, folder: 44 * gb),
      ProjectDisk(project: Projects.kestrel.id, folder: 310 * gb),
      ProjectDisk(project: Projects.basalt.id, folder: 168 * gb),
      ProjectDisk(project: Projects.pebbleSync.id, folder: 22 * gb),
    ],
    ruddr: 2 * gb,
    vmOther: 980 * gb,
    hostOther: 0,
    vmFree: 118 * gb,
  );
}

/// Design page 24's round 2 (design/machine/detail.html, `#d-agent` to
/// `#d-wt`): This PC as [MachineDrawn.pc] is, but read as the round's
/// drawing reads it, with Ruddr's own team as its agents, each with its
/// parts, Server and hc with its own, and kestrel's worktrees on the disk,
/// each with its parts and when it was last used.
abstract final class MachineDetail {
  static const gb = MachinePage.gb;
  static const mb = MachineDrawn.mb;

  /// [count] GB, in bytes.
  static int gbOf(double count) => MachinePage.gbOf(count);

  /// When the figures were read, as the shell page's were.
  static final readAt = MachinePage.readAt;

  /// Ruddr's coordinator, in kestrel, with its eight members.
  static final coordinator = Chat(
    id: const ChatId(70),
    name: 'Ruddr Coordinator',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'aa53',
    latest: 'kestrel-cloud holds 34.1 GB, most of it the team scratch.',
    latestAt: DateTime(2026, 11, 6, 14, 30),
    runsOn: const RunsOn('Opus', 'max'),
  );

  /// One of [coordinator]'s members, named [name], running on [model].
  static Chat member(
    int id,
    String name, {
    required String seed,
    AgentKind kind = AgentKind.claude,
    String model = 'Opus',
  }) => TeamState.member(
    id: id,
    name: name,
    of: coordinator,
    kind: kind,
    seed: seed,
  ).copyWith(runsOn: RunsOn(model, 'high'));

  static final appImplementer = member(71, 'app-implementer', seed: 'akq2');
  static final lightImplementer = member(72, 'light-implementer', seed: 'a9x1');
  static final serverImplementer = member(
    73,
    'server-implementer',
    seed: 'am3k',
  );
  static final platformImplementer = member(
    74,
    'platform-implementer',
    seed: 'ap4t',
  );
  static final serverReviewer = member(
    75,
    'server-reviewer',
    seed: 'asr9',
    kind: AgentKind.codex,
    model: 'Sol 6.2',
  );
  static final appReviewer = member(
    76,
    'app-reviewer',
    seed: 'ar8c',
    kind: AgentKind.codex,
    model: 'Sol 6.2',
  );
  static final navigator = member(77, 'navigator', seed: 'anv8');
  static final serverImplementer2 = member(
    78,
    'server-implementer-2',
    seed: 'as2x',
  );

  static final members = [
    appImplementer,
    lightImplementer,
    serverImplementer,
    platformImplementer,
    serverReviewer,
    appReviewer,
    navigator,
    serverImplementer2,
  ];

  /// The team's chats: its coordinator, on its model, then its members.
  static final chats = [
    TeamState.teamOf(coordinator, members).copyWith(runsOn: coordinator.runsOn),
    ...members,
  ];

  /// A part of a holder: [memory] GB of it, [cpu]% of the machine, in
  /// [processes] processes, running [commands] for [units].
  static MachinePart part(
    MachinePartKind kind, {
    required double memory,
    double cpu = 0,
    int processes = 1,
    List<String> commands = const [],
    List<String> units = const [],
    List<String> reviews = const [],
  }) => MachinePart(
    kind: kind,
    memory: gbOf(memory),
    cpu: cpu,
    processes: processes,
    commands: commands,
    units: units,
    reviews: reviews,
  );

  /// The agent of [chat], in WSL, with its [parts], holding what they hold.
  static MachineHolder agent(Chat chat, List<MachinePart> parts) =>
      MachineHolder(
        group: MachineGroup.work,
        kind: HolderKind.agent,
        inVm: true,
        chat: chat.id,
        memory: sumOf([for (final part in parts) part.memory]),
        cpu: parts.fold<double>(0, (sum, part) => sum + (part.cpu ?? 0)),
        processes: parts.fold<int>(0, (sum, part) => sum + part.processes),
        parts: parts,
      );

  /// The agent tools app-implementer runs: git, dart and 15 more.
  static const tools = [
    'git',
    'dart',
    'bash',
    'node',
    'rg',
    'sed',
    'grep',
    'python3',
    'find',
    'cat',
    'awk',
    'sort',
    'head',
    'tail',
    'jq',
    'curl',
    'make',
  ];

  /// This PC: CPU at 23%, 46 of 80 GB in use with WSL holding 41, C: 89%
  /// full with 105 GB free. Ruddr Coordinator's agent the largest, then
  /// app-implementer's, its own process, A131's flutter test and its
  /// tools, light-implementer's and server-implementer's, and five more;
  /// Ruddr's app and pages, and its server with hc, its land check for
  /// L203 and S147's review's language server; Windows' apps, the rest of
  /// WSL, and WSL's cache.
  static final pc = Machine(
    cpu: 23,
    ramTotal: 80 * gb,
    ramUsed: 46 * gb,
    wslHolds: 41 * gb,
    diskTotal: 1000 * gb,
    diskFree: 105 * gb,
    wslDiskHolds: 496 * gb,
    remaining: MachinePage.drawn.remaining,
    host: 'desk',
    os: 'Windows 11',
    vm: 'WSL',
    holders: [
      agent(coordinator, [
        part(MachinePartKind.agent, memory: .4, cpu: 1),
        part(
          MachinePartKind.tests,
          memory: 4.9,
          cpu: 3,
          processes: 24,
          commands: ['dart test'],
          units: ['S163'],
        ),
        part(
          MachinePartKind.languageServers,
          memory: .6,
          cpu: 1,
          processes: 2,
          commands: ['dart language-server'],
        ),
        part(
          MachinePartKind.tools,
          memory: .3,
          cpu: 1,
          processes: 14,
          commands: ['git', 'bash'],
        ),
      ]),
      agent(appImplementer, [
        part(MachinePartKind.agent, memory: 350 / 1024, cpu: 1),
        part(
          MachinePartKind.tests,
          memory: 3.1,
          cpu: 3,
          processes: 5,
          commands: ['flutter test'],
          units: ['A131'],
        ),
        part(
          MachinePartKind.tools,
          memory: 450 / 1024,
          cpu: 1,
          processes: 17,
          commands: tools,
        ),
      ]),
      agent(lightImplementer, [
        part(MachinePartKind.agent, memory: .3, cpu: .5),
        part(
          MachinePartKind.tests,
          memory: 1.1,
          cpu: 1,
          processes: 4,
          commands: ['flutter test'],
          units: ['L210'],
        ),
        part(
          MachinePartKind.tools,
          memory: .2,
          cpu: .5,
          processes: 4,
          commands: ['git', 'dart'],
        ),
      ]),
      agent(serverImplementer, [
        part(MachinePartKind.agent, memory: .3, cpu: .5),
        part(
          MachinePartKind.tests,
          memory: .7,
          cpu: .3,
          processes: 3,
          commands: ['dart test'],
          units: ['S186'],
        ),
        part(
          MachinePartKind.tools,
          memory: .2,
          cpu: .2,
          processes: 3,
          commands: ['git'],
        ),
      ]),
      agent(platformImplementer, [
        part(MachinePartKind.agent, memory: .4, cpu: .2),
        part(
          MachinePartKind.tools,
          memory: .2,
          cpu: .1,
          processes: 3,
          commands: ['git', 'dart'],
        ),
      ]),
      agent(serverReviewer, [
        part(MachinePartKind.agent, memory: .3, cpu: .2),
        part(
          MachinePartKind.tools,
          memory: .2,
          cpu: .1,
          processes: 2,
          commands: ['git'],
        ),
      ]),
      agent(appReviewer, [
        part(MachinePartKind.agent, memory: .3, cpu: .2),
        part(
          MachinePartKind.tools,
          memory: .1,
          cpu: .1,
          processes: 2,
          commands: ['git'],
        ),
      ]),
      agent(navigator, [
        part(MachinePartKind.agent, memory: .2, cpu: .1),
        part(MachinePartKind.tools, memory: .1, cpu: .1, commands: ['git']),
      ]),
      agent(serverImplementer2, [
        part(MachinePartKind.agent, memory: .2, cpu: .1),
        part(MachinePartKind.tools, memory: .1, cpu: .1, commands: ['git']),
      ]),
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
        memory: gbOf(4.6),
        cpu: 1,
        processes: 12,
        parts: [
          part(
            MachinePartKind.server,
            memory: 1,
            cpu: .4,
            commands: ['ruddr-server'],
          ),
          part(
            MachinePartKind.hc,
            memory: 17 / 1024,
            cpu: .1,
            commands: ['hc serve'],
          ),
          part(
            MachinePartKind.landChecks,
            memory: 3,
            cpu: .4,
            processes: 8,
            commands: ['flutter test'],
            units: ['L203'],
          ),
          part(
            MachinePartKind.languageServers,
            memory: 600 / 1024,
            cpu: .1,
            processes: 2,
            commands: ['dart language-server'],
            reviews: ['S147'],
          ),
        ],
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
        memory: gbOf(20.1),
      ),
    ],
  );

  /// When a worktree was last used, [days] days before the figures were
  /// read: an hour before them, that day.
  static DateTime usedDaysAgo(int days) =>
      readAt.subtract(Duration(days: days, hours: 1));

  /// One of kestrel's worktrees, in `~/code`, named [name], on
  /// [branch], with its [parts], last used [days] days before.
  static WorktreeDisk worktree(
    String name,
    String? branch, {
    required int days,
    required List<DiskPart> parts,
  }) => WorktreeDisk(
    path: '/home/you/code/$name',
    branch: branch,
    size: sumOf([for (final part in parts) part.size]),
    parts: parts,
    usedAt: usedDaysAgo(days),
  );

  /// A worktree's [kind] of part, holding [gigabytes] GB, of [names].
  static DiskPart disk(
    DiskPartKind kind,
    double gigabytes, {
    List<String> names = const [],
    int count = 0,
  }) => DiskPart(kind: kind, size: gbOf(gigabytes), names: names, count: count);

  /// kestrel-cloud: its scratch's 33.6 GB in `.fidelity`'s 104 folders, its
  /// tool caches' 100 MB in `.dart_tool`, its source's 380 MB, and 20 MB
  /// untracked in `notes.md`; used today.
  static final kestrelCloud = worktree(
    'kestrel-cloud',
    'cloud',
    days: 0,
    parts: [
      disk(DiskPartKind.scratch, 33.6, names: ['.fidelity'], count: 104),
      disk(DiskPartKind.toolCaches, .1, names: ['.dart_tool'], count: 1),
      disk(DiskPartKind.source, .38),
      disk(DiskPartKind.untracked, .02, names: ['notes.md'], count: 1),
    ],
  );

  /// A worktree's tool caches and its source: [caches] GB in `.dart_tool`,
  /// and [source] GB.
  static List<DiskPart> cachesAndSource(double caches, double source) => [
    disk(DiskPartKind.toolCaches, caches, names: ['.dart_tool'], count: 1),
    disk(DiskPartKind.source, source),
  ];

  /// Where the PC's disk goes: kestrel's 68.7 GB, its folder, nine
  /// worktrees, its lands and reviews, its scratchpads and its sessions;
  /// the shell page's other projects; Ruddr's data; Windows' and the rest
  /// of WSL's; and what WSL's disk holds free.
  static final pcDisk = DiskReading(
    at: MachineDrawn.measuredAt,
    projects: [
      for (final project in MachineDrawn.pcDisk.projects)
        if (project.project == Projects.kestrel.id)
          ProjectDisk(
            project: Projects.kestrel.id,
            folder: gbOf(1.7),
            folderParts: [
              disk(DiskPartKind.toolCaches, .4, names: ['.dart_tool']),
              disk(DiskPartKind.source, .4),
              disk(DiskPartKind.gitHistory, .9, names: ['.git']),
            ],
            folderUsedAt: usedDaysAgo(0),
            worktrees: [
              kestrelCloud,
              worktree(
                'command-phone',
                'phone',
                days: 10,
                parts: [
                  disk(
                    DiskPartKind.buildOutputs,
                    4,
                    names: ['build'],
                    count: 1,
                  ),
                  ...cachesAndSource(2.7, .4),
                ],
              ),
              worktree(
                'command-light',
                'light',
                days: 0,
                parts: cachesAndSource(6.1, .4),
              ),
              worktree(
                'kestrel-platform',
                'platform',
                days: 0,
                parts: cachesAndSource(.5, .4),
              ),
              worktree(
                'kestrel-app2',
                'app2',
                days: 5,
                parts: cachesAndSource(.3, .4),
              ),
              worktree(
                's136-wt',
                null,
                days: 2,
                parts: cachesAndSource(.06, .2),
              ),
              worktree(
                's141-wt',
                null,
                days: 2,
                parts: cachesAndSource(.04, .2),
              ),
              worktree(
                'kestrel-cli',
                'cli',
                days: 4,
                parts: [disk(DiskPartKind.source, .2)],
              ),
              worktree(
                'kestrel-cloud-deploy',
                null,
                days: 0,
                parts: [disk(DiskPartKind.source, .05)],
              ),
            ],
            checkouts: gbOf(1.8),
            checkoutCount: 7,
            scratchpads: gbOf(7.7),
            scratchpadFolders: 3,
            sessions: gbOf(6.0) + gbOf(1.5),
          )
        else
          project,
    ],
    ruddr: MachineDrawn.pcDisk.ruddr,
    vmOther: MachineDrawn.pcDisk.vmOther,
    hostOther: MachineDrawn.pcDisk.hostOther,
    vmFree: MachineDrawn.pcDisk.vmFree,
  );
}

/// [machine]'s reading, but the agent of chat [left] out, as when it ends.
Machine withoutAgentOf(Machine machine, ChatId left) => Machine(
  cpu: machine.cpu,
  ramTotal: machine.ramTotal,
  ramUsed: machine.ramUsed,
  wslHolds: machine.wslHolds,
  remaining: machine.remaining,
  host: machine.host,
  os: machine.os,
  vm: machine.vm,
  holders: [
    for (final holder in machine.holders!)
      if (holder.chat != left) holder,
  ],
);

/// [machine] with the first of Codex's resets expiring [at], as its account
/// says (S363; machine.md, *Codex's resets*); the rest as it was.
Machine codexResetsExpiring(Machine machine, DateTime at) => machine.copyWith(
  providers: [
    for (final reading in machine.providers)
      if (reading.vendor == AgentKind.codex)
        ProviderReading(
          vendor: reading.vendor,
          readAt: reading.readAt,
          resetsLeft: reading.resetsLeft,
          firstResetExpires: at,
          state: reading.state,
          failure: reading.failure,
          failedAt: reading.failedAt,
        )
      else
        reading,
  ],
);
