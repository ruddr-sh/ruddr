import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/model_lists.dart' show ModelLists;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show TokenCheck;
import 'package:ruddr_server/src/machine/subscription_limits.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../machine/support/given_accounts.dart';
import '../../machine/support/machine_world.dart';
import '../../machine/support/subscriptions.dart';
import '../../team/support/team_support.dart' show runOf;
import '../../transcripts/support/fixtures.dart' show scratchFolder;
import 'fake_clock.dart';
import 'resume_world.dart';

/// Claude's chats on several subscriptions, a usage limit holding them
/// (S219; subscriptions.md, The switch, at the limit): Main's account reads
/// the windows a test gives; each other subscription reads the windows
/// the test gives it, in Providers' order, as its read with no message's
/// status line labels them (S223), as the server starts and as it's added;
/// the machine's room on them all, what ran out kept in
/// the database as `run` keeps it; and the chats' services with
/// AutoResume, on one clock. Its start leaves out the chats the tests
/// before it left. Stopped, and what ran out cleared, after the test or
/// group that started it.
final class LimitWorld {
  LimitWorld._(this.machine, this.subscriptions, this.accounts, this.limits);

  /// Starts the world on [clock], Main's account reading [main], then
  /// adds [others], name by name, each with its windows. With [kept],
  /// what a server before it kept of what ran out is in the database
  /// first, read back at its start, as after a restart. With [models], the
  /// chats read models.yaml's names from them, as a model's own week
  /// counts them (S500). The machine's account timer comes each
  /// [accountsEvery], an hour when null, as a [MachineWorld]'s. A read with no
  /// message whose windows never show, as one of [others] with none, is given
  /// up after [readWait]. Each token
  /// added is checked by [check], taken when null (S779). The agents' own
  /// writes run through [agentSessions] when given, as a [ResumeWorld]'s, and
  /// what each last ran on is read at [ranOnPace] when given
  /// (ChatWorld.start).
  static Future<LimitWorld> start(
    TestSessionBuilder builder, {
    required FakeClock clock,
    required List<UsageWindow> main,
    Map<String, List<UsageWindow>> others = const {},
    List<SubscriptionLimit> kept = const [],
    ModelLists? models,
    Duration? accountsEvery,
    Duration readWait = const Duration(minutes: 1),
    Future<TokenCheck> Function(String token)? check,
    WithSession? agentSessions,
    Future<void> Function(int chatId)? ranOnPace,
  }) async {
    final limits = SubscriptionLimits(
      withSession: <T>(Future<T> Function(Session session) action) =>
          action(builder.build()),
    );
    Future<void> cleared() => SubscriptionLimit.db.deleteWhere(
      builder.build(),
      where: (t) => t.id.notEquals(null),
    );
    await cleared();
    addTearDown(cleared);
    // The chats the tests before it left in its file's database go as a
    // deleted chat does, which the server never reads (S101): its chats
    // are its test's alone, none of theirs taken up, relaunched or tried
    // beside them on its clock (S231).
    await Chat.db.updateWhere(
      builder.build(),
      columnValues: (t) => [t.deletedAt(clock.now())],
      where: (t) => t.deletedAt.equals(null),
      noReturn: true,
    );
    final windowsOf = <String, List<UsageWindow>>{};
    final subscriptions = await keptSubscriptions(
      builder,
      check: check,
      now: clock.now,
    );
    final accounts = GivenAccounts(claude: main, at: clock.now);
    final ids = <String, int>{};
    for (final MapEntry(key: name, value: windows) in others.entries) {
      windowsOf[name] = windows;
      ids[name] = (await subscriptions.add(name, _tokenOf(name))).id!;
    }
    for (final limit in kept) {
      await limits.keep(limit);
    }
    final machine = await _machineOn(
      clock,
      subscriptions,
      accounts,
      limits,
      windowsOf,
      accountsEvery: accountsEvery,
      readWait: readWait,
    );
    await machine.machine.readProviders();
    final limitWorld = LimitWorld._(machine, subscriptions, accounts, limits)
      .._accountsEvery = accountsEvery
      .._readWait = readWait
      .._windowsOf = windowsOf
      .._ids.addAll(ids);
    final credentials = '${(await scratchFolder()).path}/credentials';
    limitWorld._startChats = ({ranOnPace, waitsForHc = true}) =>
        ResumeWorld.start(
          builder,
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: credentials,
          startsOn: () async => limitWorld._startsOn,
          rooms: machine.machine,
          questionWithin: const Duration(seconds: 1),
          models: models,
          agentSessions: agentSessions,
          waitsForHc: waitsForHc,
          ranOnPace: ranOnPace,
        );
    limitWorld.chats = await limitWorld._startChats(ranOnPace: ranOnPace);
    return limitWorld;
  }

  /// The chats' services, AutoResume's among them.
  late ResumeWorld chats;

  late Future<ResumeWorld> Function({
    Future<void> Function(int chatId)? ranOnPace,
    bool waitsForHc,
  })
  _startChats;

  /// Starts the chats' services again, [chats] closed before, on the same
  /// hc, subscriptions, room and clock, as the server's restart does. With
  /// [ranOnPace], at once, what each agent last ran on read at that pace
  /// (ChatWorld.start).
  Future<void> restartChats({
    Future<void> Function(int chatId)? ranOnPace,
  }) async {
    // Held, it takes up no chat before that read.
    chats = await _startChats(
      ranOnPace: ranOnPace,
      waitsForHc: ranOnPace == null,
    );
  }

  final MachineWorld machine;
  final Subscriptions subscriptions;

  /// Main's account, whose windows a test may change, read again by
  /// [readMain].
  final GivenAccounts accounts;

  /// What ran out, as the database keeps each chat's report of it.
  final SubscriptionLimits limits;

  /// A machine started again on the same database, subscriptions and
  /// Main's account, as the server's restart starts one: its room from
  /// the reports kept and the windows' readings alone, each subscription's
  /// read with no message as it starts.
  Future<MachineWorld> machineAgain() => _machineOn(
    clock,
    subscriptions,
    accounts,
    limits,
    _windowsOf,
    accountsEvery: _accountsEvery,
    readWait: _readWait,
  );

  /// A machine on [subscriptions], [accounts] and [limits], each of
  /// [subscriptions] read with no message as the server starts, its status
  /// line labelling the windows [windowsOf] gives it by its name.
  static Future<MachineWorld> _machineOn(
    FakeClock clock,
    Subscriptions subscriptions,
    GivenAccounts accounts,
    SubscriptionLimits limits,
    Map<String, List<UsageWindow>> windowsOf, {
    required Duration? accountsEvery,
    required Duration readWait,
  }) async {
    final machine = await MachineWorld.start(
      now: clock.now,
      accountsEvery: accountsEvery ?? const Duration(hours: 1),
      subscriptions: subscriptions,
      accounts: accounts,
      limits: limits,
      readWait: readWait,
      readsShow: (id) => switch (windowsOf[subscriptions.byId(id)?.name]) {
        final windows? when windows.isNotEmpty => limitsLabelOf(
          windows,
          at: clock.now(),
        ),
        _ => null,
      },
    );
    await machine.machine.readUnread();
    return machine;
  }

  var _windowsOf = <String, List<UsageWindow>>{};
  Duration? _accountsEvery;
  var _readWait = const Duration(minutes: 1);

  /// Has subscription [name]'s next read with no message label [windows],
  /// as its account reads them then.
  void readsOf(String name, List<UsageWindow> windows) =>
      _windowsOf[name] = windows;
  final _ids = <String, int>{};

  /// The subscription the next chat starts on; null for Main.
  int? _startsOn;

  FakeClock get clock => chats.clock;

  /// Subscription [name]'s id; null for Main.
  int? idOf(String name) => name == Subscriptions.main ? null : _ids[name]!;

  /// Adds subscription [name], its read with no message labelling
  /// [windows], as you add one in Providers: its id, once its windows
  /// show.
  Future<int> add(String name, List<UsageWindow> windows) async {
    _windowsOf[name] = windows;
    final id = (await subscriptions.add(name, _tokenOf(name))).id!;
    _ids[name] = id;
    if (windows.isNotEmpty) {
      await until(
        () =>
            machine.machine.machine.providers
                ?.singleWhere((provider) => provider.vendor == AgentKind.claude)
                .subscriptions
                ?.any((row) => row.id == id && row.readAt != null) ??
            false,
        what: '$name\'s windows',
      );
    }
    return id;
  }

  /// Reads Main's account again, as Providers does, its windows now
  /// [windows].
  Future<void> readMain(List<UsageWindow> windows) async {
    accounts.claude = windows;
    await machine.machine.readProviders();
  }

  /// An idle Claude chat of [session] on subscription [on], by its name,
  /// on [model] and [effort] when given.
  Future<({String agentId, int chatId, String path})> chatOn(
    String on,
    String session, {
    String? model,
    String? effort,
  }) {
    _startsOn = idOf(on);
    return chats.idleAgent(session, model: model, effort: effort);
  }

  /// An idle Claude member of [coordinator]'s team, named [name] there, of
  /// [session], on subscription [on], by its name.
  Future<({String agentId, int chatId, String path})> memberOn(
    String on,
    String session, {
    required ({String agentId, int chatId, String path}) coordinator,
    required String name,
  }) async {
    _startsOn = idOf(on);
    final services = chats.chats;
    final agent = await services.agents.launchMember(
      LaunchRequest(
        kind: AgentKind.claude,
        cwd: services.agents.chat(coordinator.chatId)!.cwd,
      ),
      coordinatorChatId: coordinator.chatId,
      name: name,
      parent: coordinator.agentId,
    );
    await until(
      () => services.agents.agents.containsKey(agent.id),
      what: 'the member $name in the fleet',
    );
    final path = await services.recordFor(agent, const [], session: session);
    await chats.status(agent.id, 'idle');
    return (agentId: agent.id, chatId: agent.chatId, path: path);
  }

  /// The subscription chat [chatId]'s latest process was launched on, by
  /// its name.
  String launchedOn(int chatId) {
    final labels = runOf(machine.core, chatId)['labels']! as Map;
    final id = labels[LaunchRecipe.subscriptionLabel] as String?;
    return id == null
        ? Subscriptions.main
        : subscriptions.byId(int.parse(id))!.name;
  }

  /// Waits for chat [chatId]'s process to be launched again, the
  /// [launches]th in all, and has it report in, idle: the line of its
  /// switch is there then.
  Future<void> movedBy(int chatId, {required int launches}) async {
    await until(
      () => chats.runsFor(chatId).length == launches,
      what: 'chat $chatId\'s launch $launches',
    );
    await chats.status(chats.latestTerminalOf(chatId), 'idle');
    await until(
      () => chats.chats.agents
          .switchLinesOf(chatId)
          .any((line) => line.kind == ChatItemKind.switchedSubscription),
      what: 'chat $chatId\'s switch\'s line',
    );
  }

  /// Ends [agent]'s turn on its usage limit at [at], resetting at [resetsAt],
  /// the window [rateLimitType] labels, as Claude Code 2.1.332 writes it,
  /// then hc says error: its interruption once it's decided. A null
  /// [resetsAt] and [rateLimitType] write a limit that names neither, its
  /// words "You've hit your limit" alone.
  Future<Interruption> limitOf(
    ({String agentId, int chatId, String path}) agent, {
    required String id,
    required DateTime at,
    required DateTime? resetsAt,
    required String? rateLimitType,
  }) async {
    await chats.writes(agent.path, [
      claudeApiError(
        id,
        switch (resetsAt) {
          final reset? =>
            'You\'ve hit your limit · resets ${reset.toIso8601String()}',
          null => 'You\'ve hit your limit',
        },
        at,
        error: 'rate_limit',
        apiError: 'usage_limit_reached',
        resetsAt: resetsAt,
        rateLimitType: rateLimitType,
      ),
    ]);
    await chats.status(agent.agentId, 'error');
    await until(
      () => chats.interruptionOf(agent.chatId)?.lastAt == at.toUtc(),
      what: 'its limit',
    );
    return chats.interruptionOf(agent.chatId)!;
  }

  /// Each stop chat [chatId]'s row says from now on, as its changes tell
  /// it, null for none, until the test or group ends.
  List<AgentStop?> stopsOf(int chatId) {
    final stops = <AgentStop?>[];
    final watch = chats.chats.list.changes.listen((event) {
      if (event.row case final row? when row.chatId == chatId) {
        stops.add(row.stopped);
      }
    });
    addTearDown(watch.cancel);
    return stops;
  }

  /// The subscription chat [chatId] runs on from its next launch, by name.
  String subscriptionOf(int chatId) =>
      subscriptions
          .byId(chats.chats.agents.chat(chatId)?.subscriptionId)
          ?.name ??
      Subscriptions.main;

  static String _tokenOf(String name) => 'sk-ant-oat01-$name-made-up';
}
