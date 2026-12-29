import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

UsageWindow shownWeek(MachineWorld world, AgentKind vendor) =>
    world.machine.machine.remaining!.singleWhere(
      (window) =>
          window.vendor == vendor && window.kind == UsageWindowKind.week,
    );

void main() {
  final end = DateTime.utc(2026, 12, 28, 11);

  test(
    'Given Claude read its week 2% used as it opened at 11:00, '
    'when its account reads 0% at 11:01 with the same end, '
    'then its week restarts at 11:01.',
    () async {
      var at = DateTime.utc(2026, 12, 21, 11);
      final accounts = GivenAccounts(
        claude: [weekWindow(used: 2, resetsAt: end)],
        at: () => at,
      );
      final world = await MachineWorld.start(now: () => at, accounts: accounts);
      await world.machine.readProviders();

      at = DateTime.utc(2026, 12, 21, 11, 1);
      accounts.claude = [weekWindow(used: 0, resetsAt: end)];
      await world.machine.readProviders();
      final week = shownWeek(world, AgentKind.claude);

      expect((week.usedPercent, week.restartedAt, week.resetsAt), (0, at, end));
    },
  );

  test(
    'Given Codex read its week 98% used two minutes before it ends, '
    'when its account reads 0% in the last minute and then 3% of the next week, '
    'then the early restart belongs to the expiring week alone.',
    () async {
      var at = DateTime.utc(2026, 12, 28, 10, 58);
      final accounts = GivenAccounts(
        codex: [weekWindow(used: 98, resetsAt: end)],
        at: () => at,
      );
      final world = await MachineWorld.start(now: () => at, accounts: accounts);
      await world.machine.readProviders();

      final lastMinute = DateTime.utc(2026, 12, 28, 10, 59);
      at = lastMinute;
      accounts.codex = [weekWindow(used: 0, resetsAt: end)];
      await world.machine.readProviders();
      final expiring = shownWeek(world, AgentKind.codex);
      at = end;
      accounts.codex = null;
      await world.machine.readProviders();
      final expired = shownWeek(world, AgentKind.codex);
      final nextEnd = DateTime.utc(2027, 1, 4, 11);
      accounts.codex = [weekWindow(used: 3, resetsAt: nextEnd)];
      await world.machine.readProviders();
      final next = shownWeek(world, AgentKind.codex);

      expect((expiring.restartedAt, expiring.resetsAt), (lastMinute, end));
      expect((expired.restartedAt, expired.resetsAt), (null, null));
      expect(
        (next.usedPercent, next.restartedAt, next.resetsAt),
        (3, null, nextEnd),
      );
    },
  );

  test(
    'Given Claude read its week 70% used at 10:00, '
    'when a chat reports 40% and a delayed account read from 09:00 reports 20%, '
    'then the chat figure stands with no early restart.',
    () async {
      var readAt = DateTime.utc(2026, 12, 24, 10);
      final chatReadAt = DateTime.utc(2026, 12, 24, 11);
      final accounts = GivenAccounts(
        claude: [weekWindow(used: 70, resetsAt: end)],
        at: () => readAt,
      );
      final world = await MachineWorld.start(
        now: () => chatReadAt,
        accounts: accounts,
      );
      await world.machine.readProviders();
      final chat = await world.agent(AgentKind.claude, chatId: 1);

      world.limits(
        chat,
        limitsLabelOf([weekWindow(used: 40, resetsAt: end)], at: chatReadAt),
      );
      await until(
        () => shownWeek(world, AgentKind.claude).readAt == chatReadAt,
        what: 'the chat reading in Providers',
      );
      readAt = DateTime.utc(2026, 12, 24, 9);
      accounts.claude = [weekWindow(used: 20, resetsAt: end)];
      await world.machine.readProviders();
      final week = shownWeek(world, AgentKind.claude);

      expect(
        (week.usedPercent, week.restartedAt, week.readAt),
        (40, null, chatReadAt),
      );
    },
  );

  test(
    'Given Claude read its week 80% used at 11:00 and a chat showed 1% at 11:06, '
    'when the account confirms 1% at 11:08, '
    'then Providers starts the pace at 11:08.',
    () async {
      var at = DateTime.utc(2026, 12, 24, 11);
      final accounts = GivenAccounts(
        claude: [weekWindow(used: 80, resetsAt: end)],
        at: () => at,
      );
      final world = await MachineWorld.start(now: () => at, accounts: accounts);
      await world.machine.readProviders();
      final chat = await world.agent(AgentKind.claude, chatId: 1);
      final chatAt = DateTime.utc(2026, 12, 24, 11, 6);
      at = chatAt;
      world.limits(
        chat,
        limitsLabelOf([weekWindow(used: 1, resetsAt: end)], at: chatAt),
      );
      await until(
        () => shownWeek(world, AgentKind.claude).readAt == chatAt,
        what: 'Providers shows the chat reading',
      );

      at = DateTime.utc(2026, 12, 24, 11, 8);
      accounts.claude = [weekWindow(used: 1, resetsAt: end)];
      await world.machine.readProviders();

      final week = shownWeek(world, AgentKind.claude);
      expect((week.usedPercent, week.restartedAt, week.readAt), (1, at, at));
    },
  );

  test(
    'Given Claude read its week 40% used at 11:00 and a chat showed 41% at 11:06, '
    'when the account reads 40% again at 11:08, '
    'then Providers shows 40% with no early restart.',
    () async {
      var at = DateTime.utc(2026, 12, 24, 11);
      final accounts = GivenAccounts(
        claude: [weekWindow(used: 40, resetsAt: end)],
        at: () => at,
      );
      final world = await MachineWorld.start(now: () => at, accounts: accounts);
      await world.machine.readProviders();
      final chat = await world.agent(AgentKind.claude, chatId: 1);
      final chatAt = DateTime.utc(2026, 12, 24, 11, 6);
      at = chatAt;
      world.limits(
        chat,
        limitsLabelOf([weekWindow(used: 41, resetsAt: end)], at: chatAt),
      );
      await until(
        () => shownWeek(world, AgentKind.claude).readAt == chatAt,
        what: 'Providers shows the chat reading',
      );

      at = DateTime.utc(2026, 12, 24, 11, 8);
      accounts.claude = [weekWindow(used: 40, resetsAt: end)];
      await world.machine.readProviders();

      final week = shownWeek(world, AgentKind.claude);
      expect((week.usedPercent, week.restartedAt, week.readAt), (40, null, at));
    },
  );

  test(
    'Given Claude read its week 80% used at 11:00 and a chat showed 4% at 11:06, '
    'when the account returns a 1% reading it took at 11:05, '
    'then Providers keeps the chat figure and counts its pace from 11:05.',
    () async {
      var at = DateTime.utc(2026, 12, 24, 11);
      var sampledAt = at;
      final accounts = GivenAccounts(
        claude: [weekWindow(used: 80, resetsAt: end)],
        at: () => sampledAt,
      );
      final world = await MachineWorld.start(now: () => at, accounts: accounts);
      await world.machine.readProviders();
      final chat = await world.agent(AgentKind.claude, chatId: 1);
      final chatAt = DateTime.utc(2026, 12, 24, 11, 6);
      at = chatAt;
      world.limits(
        chat,
        limitsLabelOf([weekWindow(used: 4, resetsAt: end)], at: chatAt),
      );
      await until(
        () => shownWeek(world, AgentKind.claude).readAt == chatAt,
        what: 'Providers shows the chat reading',
      );

      sampledAt = DateTime.utc(2026, 12, 24, 11, 5);
      accounts.claude = [weekWindow(used: 1, resetsAt: end)];
      await world.machine.readProviders();

      final week = shownWeek(world, AgentKind.claude);
      expect(
        (week.usedPercent, week.restartedAt, week.readAt),
        (4, sampledAt, chatAt),
      );
    },
  );

  test(
    'Given an account reset its five-hour pace at 11:05 and a later chat reading omits that window, '
    'when the chat reports the five-hour window again, '
    'then Providers still counts its pace from 11:05.',
    () async {
      var at = DateTime.utc(2026, 12, 24, 11);
      final fiveEnd = DateTime.utc(2026, 12, 24, 16);
      final week = weekWindow(used: 30, resetsAt: end);
      final accounts = GivenAccounts(
        claude: [
          week,
          fiveHoursWindow(used: 80, resetsAt: fiveEnd),
        ],
        at: () => at,
      );
      final world = await MachineWorld.start(now: () => at, accounts: accounts);
      await world.machine.readProviders();
      final restart = DateTime.utc(2026, 12, 24, 11, 5);
      at = restart;
      accounts.claude = [week, fiveHoursWindow(used: 2, resetsAt: fiveEnd)];
      await world.machine.readProviders();
      final chat = await world.agent(AgentKind.claude, chatId: 1);
      final onlyWeekAt = DateTime.utc(2026, 12, 24, 11, 6);
      at = onlyWeekAt;
      world.limits(chat, limitsLabelOf([week], at: onlyWeekAt));
      await until(
        () => shownWeek(world, AgentKind.claude).readAt == onlyWeekAt,
        what: 'Providers shows the chat reading without five hours',
      );
      final shownWithoutFive = world.machine.machine.remaining!.any(
        (window) => window.kind == UsageWindowKind.fiveHours,
      );

      final bothAt = DateTime.utc(2026, 12, 24, 11, 7);
      at = bothAt;
      world.limits(
        chat,
        limitsLabelOf([
          week,
          fiveHoursWindow(used: 3, resetsAt: fiveEnd),
        ], at: bothAt),
      );
      await until(
        () => shownWeek(world, AgentKind.claude).readAt == bothAt,
        what: 'Providers shows the chat reading with five hours',
      );

      final five = world.machine.machine.remaining!.singleWhere(
        (window) => window.kind == UsageWindowKind.fiveHours,
      );
      expect(shownWithoutFive, isFalse);
      expect((five.usedPercent, five.restartedAt), (3, restart));
    },
  );

  withServerpod(
    'Early subscription resets across server starts',
    (builder, _) {
      test(
        'Given Claude read 80% at 11:00 and a 1% chat reading was kept at 11:06, '
        'when the server restarts and the account reads 1% at 11:08, '
        'then Providers starts the pace at 11:08.',
        () async {
          var at = DateTime.utc(2026, 12, 24, 11);
          final subscriptions = await keptSubscriptions(builder, now: () => at);
          final accounts = GivenAccounts(
            claude: [weekWindow(used: 80, resetsAt: end)],
            at: () => at,
          );
          final before = await MachineWorld.start(
            now: () => at,
            accounts: accounts,
            subscriptions: subscriptions,
          );
          await before.machine.readProviders();
          final chat = await before.agent(AgentKind.claude, chatId: 1);
          final chatAt = DateTime.utc(2026, 12, 24, 11, 6);
          at = chatAt;
          before.limits(
            chat,
            limitsLabelOf([weekWindow(used: 1, resetsAt: end)], at: chatAt),
          );
          await until(
            () => subscriptions.windowsOf(AgentKind.claude, null)?.at == chatAt,
            what: 'the chat reading kept in the database',
          );

          await before.machine.close();
          at = DateTime.utc(2026, 12, 24, 11, 8);
          accounts.claude = [weekWindow(used: 1, resetsAt: end)];
          final after = await MachineWorld.start(
            now: () => at,
            accounts: accounts,
            subscriptions: await keptAgain(builder, now: () => at),
          );
          await after.machine.readProviders();

          final week = shownWeek(after, AgentKind.claude);
          expect(
            (week.usedPercent, week.restartedAt, week.readAt),
            (1, at, at),
          );
        },
      );

      test(
        'Given Claude read 80% and then dropped to 5% at 11:05 with the same end, '
        'when the server restarts and reads 60% followed by another drop at 18:00, '
        'then Providers keeps the first restart across startup and uses the second for the latest pace.',
        () async {
          var at = DateTime.utc(2026, 12, 24, 11);
          final subscriptions = await keptSubscriptions(builder, now: () => at);
          final accounts = GivenAccounts(
            claude: [weekWindow(used: 80, resetsAt: end)],
            at: () => at,
          );
          final before = await MachineWorld.start(
            now: () => at,
            accounts: accounts,
            subscriptions: subscriptions,
          );
          await before.machine.readProviders();
          final first = DateTime.utc(2026, 12, 24, 11, 5);
          at = first;
          accounts.claude = [weekWindow(used: 5, resetsAt: end)];
          await before.machine.readProviders();
          await until(
            () => subscriptions.windowsOf(AgentKind.claude, null)?.at == first,
            what: 'the 11:05 reading kept in the database',
          );
          await before.machine.close();

          at = DateTime.utc(2026, 12, 26, 17);
          final after = await MachineWorld.start(
            now: () => at,
            accounts: accounts..claude = null,
            subscriptions: await keptAgain(builder, now: () => at),
          );
          final restored = shownWeek(after, AgentKind.claude);
          accounts.claude = [weekWindow(used: 60, resetsAt: end)];
          await after.machine.readProviders();
          final increased = shownWeek(after, AgentKind.claude);
          final second = DateTime.utc(2026, 12, 26, 18);
          at = second;
          accounts.claude = [weekWindow(used: 10, resetsAt: end)];
          await after.machine.readProviders();
          final latest = shownWeek(after, AgentKind.claude);

          expect((restored.usedPercent, restored.restartedAt), (5, first));
          expect((increased.usedPercent, increased.restartedAt), (60, first));
          expect(
            (latest.usedPercent, latest.restartedAt, latest.resetsAt),
            (10, second, end),
          );
        },
      );

      test(
        'Given Second is idle and a subscription look read 70% used earlier, '
        'when a new look on Second reports 10% with the same end, '
        'then Second shows a restart at the time of that look.',
        () async {
          var at = DateTime.utc(2026, 12, 24, 11);
          var used = 70.0;
          final subscriptions = await keptSubscriptions(builder, now: () => at);
          final second = (await subscriptions.add(
            'Second',
            'sk-ant-oat01-second-made-up',
          )).id!;
          final world = await MachineWorld.start(
            now: () => at,
            subscriptions: subscriptions,
            readsShow: (_) => limitsLabelOf([
              weekWindow(used: used, resetsAt: end),
            ], at: at),
          );
          await world.machine.readProviders();

          at = DateTime.utc(2026, 12, 24, 11, 5);
          used = 10;
          await world.machine.readProviders();
          final week = world.machine.machine.providers!
              .singleWhere((provider) => provider.vendor == AgentKind.claude)
              .subscriptions!
              .singleWhere((subscription) => subscription.id == second)
              .windows!
              .single;

          expect(
            (week.usedPercent, week.restartedAt, week.resetsAt),
            (10, at, end),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
