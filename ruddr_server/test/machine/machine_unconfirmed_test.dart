import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// A subscription Claude hasn't confirmed the token of yet, as the machine
/// has it (S779): Providers says so, no new chat starts on it, and Claude is
/// asked again as Providers opens, until it takes the token, or refuses it,
/// which Providers says in its place.
void main() {
  final now = DateTime.utc(2026, 12, 25, 18);
  final mainBack = DateTime.utc(2026, 12, 28);

  withServerpod(
    'The machine\'s subscriptions not confirmed yet',
    (builder, _) {
      group(
        'Given Main with its week all used until Dec 28, and Second kept unconfirmed since 18:00, as Claude couldn\'t be reached to check its token,',
        () {
          late HeldClaude claude;
          late Subscriptions subscriptions;
          late int second;
          late MachineWorld world;

          /// Claude's row in Providers now.
          ProviderReading providers() => world.machine.machine.providers!
              .singleWhere((reading) => reading.vendor == AgentKind.claude);

          setUp(() async {
            claude = HeldClaude();
            subscriptions = await keptSubscriptions(
              builder,
              check: claude.check,
              now: () => now,
            );
            final adding = subscriptions.add(
              'Second',
              'second-token',
              plan: SubscriptionPlan.max,
            );
            await claude.untilAsked();
            claude.answers(const TokenCheck.untold());
            second = (await adding).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 100, resetsAt: mainBack)],
                at: () => now,
              ),
            );
            // The check asked again as the machine started.
            await claude.untilAsked(2);
            claude.answers(const TokenCheck.untold());
            await subscriptions.askAgain();
          });

          test(
            'when a new chat asks which it starts on, '
            'then it\'s Main, as Second isn\'t confirmed.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, isNull);
            },
          );

          test(
            'when Providers opens, '
            'then Second says it\'s unconfirmed since 18:00.',
            () async {
              final read = world.machine.readProviders();
              await claude.untilAsked(3);
              claude.answers(const TokenCheck.untold());
              await read;

              expect(
                [
                  for (final each in providers().subscriptions!)
                    (each.name, each.unconfirmedSince),
                ],
                [(Subscriptions.main, null), ('Second', now)],
              );
            },
          );

          test(
            'when Providers opens, and Claude takes Second\'s token, '
            'then a new chat starts on Second.',
            () async {
              final read = world.machine.readProviders();
              await claude.untilAsked(3);
              claude.answers(const TokenCheck());
              await read;

              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, second);
            },
          );

          test(
            'when Providers opens, and Claude refuses Second\'s token with 401, '
            'then Providers says that of Second, on Max, with Main alone among its subscriptions.',
            () async {
              final read = world.machine.readProviders();
              await claude.untilAsked(3);
              claude.answers(const TokenCheck(refused: 401));
              await read;
              await until(
                () => providers().refusedSubscriptions != null,
                what: 'its refusal in Providers',
              );
              final told = providers();

              expect(
                [
                  for (final each in told.subscriptions!) each.name,
                  for (final each in told.refusedSubscriptions!)
                    (each.id, each.name, each.plan, each.refusedWith),
                ],
                [
                  Subscriptions.main,
                  (second, 'Second', SubscriptionPlan.max, 401),
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
