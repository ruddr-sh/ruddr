import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show
        BillingCycle,
        MachinePlan,
        MachinePlanCycle,
        MachinePlanHolding,
        MachinePlanName,
        MachinePlanStatus,
        Plan,
        PlanPrice,
        SiteLinkPage;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/account_world.dart';

/// Anywhere as the app's R offers it (A438; payments.md, The paywall,
/// Starting): its price by the month, which the server reads from Ruddr's
/// cloud, taking no account, and keeps for a while; and the checkout that
/// Start and Renew open, which the server looks for, asking what the
/// account holds every 5 s, until it holds a plan or 30 minutes have
/// passed. Through the account's endpoints, against a stand-in cloud on a
/// clock the test moves.
void main() {
  withServerpod('Anywhere\'s offer', (builder, endpoints) {
    final account = UuidValue.fromString(
      '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
    );
    final trialing = MachinePlan(
      plan: MachinePlanName.anywhere,
      cycle: MachinePlanCycle.monthly,
      through: MachinePlanHolding.subscription,
      status: MachinePlanStatus.trialing,
    );

    /// Anywhere at [amount] USD for each [cycle], as the cloud's catalog
    /// gives it.
    PlanPrice anywhereAt(String amount, BillingCycle cycle) => PlanPrice(
      plan: Plan.anywhere,
      cycle: cycle,
      amount: amount,
      currency: 'USD',
      trialDays: 7,
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud selling Anywhere at 9900 USD a year and 999 USD a month,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.prices = [
            anywhereAt('9900', BillingCycle.yearly),
            anywhereAt('999', BillingCycle.monthly),
          ];
        });

        test(
          'when the app asks the price, '
          'then it reads 999 USD, the month\'s.',
          () async {
            final price = await endpoints.account.price(builder);

            expect([price?.amount, price?.currency], ['999', 'USD']);
          },
        );

        test(
          'when the app asks the price, and again 59 minutes later, '
          'then the cloud was asked it once.',
          () async {
            await endpoints.account.price(builder);
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 59));
            await endpoints.account.price(builder);

            expect(world.cloud.calls, ['plans.prices']);
          },
        );

        test(
          'when the app asks the price, the cloud sells it at 1099 USD a month since, and the app asks again an hour later, '
          'then it reads 1099 USD.',
          () async {
            await endpoints.account.price(builder);
            world.cloud.prices = [anywhereAt('1099', BillingCycle.monthly)];
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 10));
            final price = await endpoints.account.price(builder);

            expect(price?.amount, '1099');
          },
        );

        test(
          'when the app asks the price, and again an hour later with the cloud unreachable, '
          'then it reads 999 USD, the one read before.',
          () async {
            await endpoints.account.price(builder);
            world.cloud.reachable = false;
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 10));
            final price = await endpoints.account.price(builder);

            expect(price?.amount, '999');
          },
        );
      },
    );

    test(
      'Given the server signed out, and Ruddr\'s cloud unreachable, '
      'when the app asks the price, '
      'then it reads none, as the server logs the read that failed.',
      () async {
        final world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.reachable = false;

        final price = await endpoints.account.price(builder);

        expect(
          [price, world.said.last],
          [
            null,
            'Anywhere\'s price couldn\'t be read now: the cloud couldn\'t be '
                'reached',
          ],
        );
      },
    );

    group(
      'Given the server signed in at 09:00:03 to an account that holds nothing, and the app asking a link to Anywhere\'s checkout, monthly, then,',
      () {
        late AccountWorld world;
        late int before;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.appWatches(endpoints.account.watch(builder));
          await world.signsIn(
            () => endpoints.account.signIn(builder),
            credential: 'credential-of-devbox',
            account: account,
          );
          before = world.cloud.calls.length;
          await endpoints.account.siteLink(
            builder,
            SiteLinkPage.checkout,
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.monthly,
          );
        });

        test(
          'when 5 s pass, '
          'then the cloud was asked what the account holds, and nothing more, and the next look waits for 09:00:13.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 8));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 0, 13));

            expect(world.cloud.calls.sublist(before), [
              'machine.siteLink',
              'machine.holding',
            ]);
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, after the first look, and 5 s more pass, '
          'then the app reads it, its plan read once, and only the next renewal and the end of what it holds wait, 14 days on.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 8));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 0, 13));
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 13));
            final read = await world.appReadsWhen(
              (read) => read.planHeld != null,
              what: 'the app to read the plan',
            );

            expect(
              (
                plan: read.plan,
                status: read.planHeld?.status,
                plansRead: world.cloud.calls
                    .sublist(before)
                    .where((call) => call == 'machine.plan')
                    .length,
                waiting: world.clock.waiting.join(', '),
              ),
              (
                plan: 'anywhere',
                status: MachinePlanStatus.trialing,
                plansRead: 1,
                waiting: [
                  DateTime.utc(2026, 12, 11, 9, 0, 3),
                  DateTime.utc(2026, 12, 24, 9, 0, 13),
                ].join(', '),
              ),
            );
          },
        );

        test(
          'when 30 minutes pass with the account holding nothing, and the look after them comes, '
          'then the looks end, only the next renewal waiting.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 30, 3));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 30, 8));
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 30, 8));
            await until(
              () => world.clock.waiting.length == 1,
              what: 'the looks to end',
            );

            expect(world.clock.waiting, [DateTime.utc(2026, 12, 11, 9, 0, 3)]);
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, and the app reads the plan 2 s later, as its window comes to the front, '
          'then the app reads it then, before the next look.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 5));
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            await endpoints.account.readPlan(builder);
            final read = await world.appReadsNow();

            expect(
              [read.plan, read.planHeld?.status],
              ['anywhere', MachinePlanStatus.trialing],
            );
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, and the app reads the plan 2 s later, as its window comes to the front, '
          'then the cloud is asked what the account holds, then its plan, once.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 5));
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            await endpoints.account.readPlan(builder);

            expect(world.cloud.calls.sublist(before), [
              'machine.siteLink',
              'machine.holding',
              'machine.plan',
            ]);
          },
        );

        test(
          'when the app signs out 2 s later, '
          'then nothing waits, no look among them.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 5));
            await endpoints.account.signOut(builder);
            await world.appReads(RuddrAccountStage.signedOut);

            expect(world.clock.waiting, isEmpty);
          },
        );
      },
    );

    group(
      'Given the server signed in at 09:00:03 to an account on Anywhere, past due, what it holds read then, and by 12:00 the cloud holding nothing and its plan ended, as the app reads it, and the app asking a link to renew it, monthly, then,',
      () {
        late AccountWorld world;
        late int before;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.appWatches(endpoints.account.watch(builder));
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..machinePlan = MachinePlan(
              plan: MachinePlanName.anywhere,
              cycle: MachinePlanCycle.monthly,
              through: MachinePlanHolding.subscription,
              status: MachinePlanStatus.pastDue,
            );
          await world.signsIn(
            () => endpoints.account.signIn(builder),
            credential: 'credential-of-devbox',
            account: account,
          );
          world.cloud
            ..holding = null
            ..machinePlan = MachinePlan(
              plan: MachinePlanName.anywhere,
              cycle: MachinePlanCycle.monthly,
              through: MachinePlanHolding.subscription,
              status: MachinePlanStatus.ended,
            );
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 12));
          await endpoints.account.readPlan(builder);
          await world.appReadsWhen(
            (read) => read.planHeld?.status == MachinePlanStatus.ended,
            what: 'the app to read the plan ended',
          );
          before = world.cloud.calls.length;
          await endpoints.account.siteLink(
            builder,
            SiteLinkPage.checkout,
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.monthly,
          );
        });

        test(
          'when 5 s pass, '
          'then the cloud is asked what the account holds anew, and the looks go on, the next at 12:00:10.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 12, 0, 5));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 12, 0, 10));

            expect(world.cloud.calls.sublist(before), [
              'machine.siteLink',
              'machine.holding',
            ]);
          },
        );

        test(
          'when the account comes to hold Anywhere, active, after the first look, and 5 s more pass, '
          'then the app reads it.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 12, 0, 5));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 12, 0, 10));
            world.cloud
              ..holding = MachinePlanName.anywhere
              ..machinePlan = MachinePlan(
                plan: MachinePlanName.anywhere,
                cycle: MachinePlanCycle.monthly,
                through: MachinePlanHolding.subscription,
                status: MachinePlanStatus.active,
              );
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 12, 0, 10));
            final read = await world.appReadsWhen(
              (read) => read.planHeld?.status == MachinePlanStatus.active,
              what: 'the app to read the plan renewed',
            );

            expect(
              [read.plan, read.planHeld?.status],
              [
                'anywhere',
                MachinePlanStatus.active,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account holds nothing,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in for Anywhere, monthly, the browser finishes it at 09:00:03, and the account comes to hold Anywhere, trialing, 5 s later, '
          'then the app reads it at the look then.',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(
                builder,
                plan: MachinePlanName.anywhere,
                cycle: MachinePlanCycle.monthly,
              ),
              credential: 'credential-of-devbox',
              account: account,
            );
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 8));
            final read = await world.appReadsWhen(
              (read) => read.planHeld != null,
              what: 'the app to read the plan',
            );

            expect(
              [read.plan, read.planHeld?.status],
              ['anywhere', MachinePlanStatus.trialing],
            );
          },
        );

        test(
          'when the app signs in with no plan, and the browser finishes it at 09:00:03, '
          'then nothing is looked for, only the next renewal waiting.',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );

            expect(world.clock.waiting, [DateTime.utc(2026, 12, 11, 9, 0, 3)]);
          },
        );
      },
    );
  });
}
