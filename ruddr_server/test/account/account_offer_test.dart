import 'dart:async';
import 'dart:io';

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
import 'package:ruddr_server/src/account/cloud_account.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart';
import 'support/account_world.dart';

/// Anywhere as the app's R offers it (A438; payments.md, The paywall,
/// Starting): its price by the month, which the server reads from Ruddr's
/// cloud, taking no account, and keeps for a while; and the checkout that
/// Start and Renew open, which the server looks for, asking what the
/// account holds every 5 s for 3 minutes, then every 30 s (S784), until it
/// holds a plan or 30 minutes have passed, and at once as Ruddr comes to
/// the front. Through the account's endpoints, against a stand-in cloud on
/// a clock the test moves.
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
              'machine.account',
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
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 30, 33));
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 30, 33));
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
              'machine.account',
              'machine.plan',
            ]);
          },
        );

        test(
          'when 5 minutes pass with the account holding nothing, '
          'then what it holds was asked every 5 s until 09:03:03, then every 30 s (S784).',
          () async {
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 5, 3));

            expect(
              world.cloud.askedAt(
                'machine.account',
                since: DateTime.utc(2026, 12, 10, 9, 0, 3),
              ),
              [
                for (var s = 5; s <= 180; s += 5)
                  DateTime.utc(2026, 12, 10, 9, 0, 3 + s),
                for (var s = 210; s <= 300; s += 30)
                  DateTime.utc(2026, 12, 10, 9, 0, 3 + s),
              ],
            );
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, just after 09:05:03, '
          'then the app reads it at the look of 09:05:33.',
          () async {
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 5, 4));
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 5, 33));
            final read = await world.appReadsWhen(
              (read) => read.planHeld != null,
              what: 'the app to read the plan',
            );

            expect(
              [read.plan, world.cloud.askedAt('machine.account').last],
              ['anywhere', DateTime.utc(2026, 12, 10, 9, 5, 33)],
            );
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, just after 09:05:03, and Ruddr comes to the front at 09:05:05, '
          'then the app reads it then (S784).',
          () async {
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 5, 5));
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            await endpoints.account.readPlan(builder);
            final read = await world.appReadsNow();

            expect(
              [read.plan, read.planHeld?.status, world.clock.now()],
              [
                'anywhere',
                MachinePlanStatus.trialing,
                DateTime.utc(2026, 12, 10, 9, 5, 5),
              ],
            );
          },
        );

        test(
          'when two windows of Ruddr\'s come to the front at once 2 s later, the account holding nothing, '
          'then the cloud is asked what it holds, then its plan, once (S784).',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 5));
            await Future.wait([
              endpoints.account.readPlan(builder),
              endpoints.account.readPlan(builder),
            ]);

            expect(world.cloud.calls.sublist(before), [
              'machine.siteLink',
              'machine.account',
              'machine.plan',
            ]);
          },
        );

        test(
          'when the cloud fails the look of 09:00:08, and answers from then on, '
          'then it looks again at 09:00:38, then every 5 s (S784).',
          () async {
            world.cloud.failing.add('machine.account');
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 9));
            world.cloud.failing.clear();
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 48));

            expect(
              world.cloud.askedAt(
                'machine.account',
                since: DateTime.utc(2026, 12, 10, 9, 0, 3),
              ),
              [
                DateTime.utc(2026, 12, 10, 9, 0, 8),
                DateTime.utc(2026, 12, 10, 9, 0, 38),
                DateTime.utc(2026, 12, 10, 9, 0, 43),
                DateTime.utc(2026, 12, 10, 9, 0, 48),
              ],
            );
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, and the cloud fails its plan\'s read at the look of 09:00:08, and answers from then on, '
          'then the app reads its plan at the look of 09:00:38 (S784).',
          () async {
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            world.cloud.failing.add('machine.plan');
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 8));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 0, 38));
            world.cloud.failing.clear();
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 38));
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
          'when nothing more happens, '
          'then the app reads that the server looks for its plan (S784).',
          () async {
            final read = await world.appReadsNow();

            expect(read.looksForPlan, isTrue);
          },
        );

        test(
          'when the account comes to hold Anywhere, trialing, and 5 s pass, '
          'then the app reads that the server looks for its plan no more.',
          () async {
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 8));
            final read = await world.appReadsWhen(
              (read) => read.looksForPlan == false,
              what: 'the app to read the looks over',
            );

            expect(read.planHeld?.status, MachinePlanStatus.trialing);
          },
        );

        test(
          'when the server stops at 09:00:10, and starts again on its data folder, the account holding Anywhere, trialing, meanwhile, '
          'then the app reads it as the server starts (S784).',
          () async {
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 10));
            await world.account.close();
            world.cloud.holding = MachinePlanName.anywhere;
            world.cloud.machinePlan = trialing;
            await world.serverStarts(dataFolder: world.dataFolder);
            world.appWatches(world.account.watch());
            final read = await world.appReadsWhen(
              (read) => read.plan != null && read.planHeld != null,
              what: 'the app to read the plan',
            );

            expect(
              [read.plan, read.planHeld?.status, world.clock.now()],
              [
                'anywhere',
                MachinePlanStatus.trialing,
                DateTime.utc(2026, 12, 10, 9, 0, 10),
              ],
            );
          },
        );

        test(
          'when another checkout\'s link is asked at 09:20, the server dies as it answers, and starts again at 09:40, '
          'then it looks for the plan still, as that checkout\'s 30 minutes aren\'t over (S784).',
          () async {
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 20));
            await endpoints.account.siteLink(
              builder,
              SiteLinkPage.checkout,
              plan: MachinePlanName.anywhere,
              cycle: MachinePlanCycle.monthly,
            );
            // What its file held as the link came.
            final kept = File(world.file).readAsStringSync();
            await world.account.close();
            final folder = await newScratch('account-data');
            await writeFiles(folder, {
              'account/${CloudAccount.fileName}': kept,
            });
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 40));
            await world.serverStarts(dataFolder: folder);
            final read = await untilDone(
              world.account.watch().first,
              'where the account stands',
            );

            expect(read.looksForPlan, isTrue);
          },
        );

        test(
          'when the server stops at 09:05:04, starts again on its data folder then, and a minute passes, '
          'then what the account holds is asked at once, then every 30 s, as before it stopped (S784).',
          () async {
            final stopped = DateTime.utc(2026, 12, 10, 9, 5, 4);
            await world.passesUntil(stopped);
            await world.account.close();
            await world.serverStarts(dataFolder: world.dataFolder);
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 5, 34));
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 6, 4));

            expect(
              world.cloud.askedAt(
                'machine.account',
                since: DateTime.utc(2026, 12, 10, 9, 5, 3),
              ),
              [
                stopped,
                DateTime.utc(2026, 12, 10, 9, 5, 34),
                DateTime.utc(2026, 12, 10, 9, 6, 4),
              ],
            );
          },
        );

        test(
          'when the server stops at 09:00:10, and starts again on its data folder at 09:31, '
          'then it reads the account once, and looks for the plan no more, only the next renewal waiting, a day from then.',
          () async {
            await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 10));
            await world.account.close();
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 31));
            final stopped = world.cloud.calls.length;
            final due = DateTime.utc(2026, 12, 11, 9, 0, 3);
            await world.serverStarts(dataFolder: world.dataFolder);
            await until(
              () =>
                  world.cloud.calls.length > stopped &&
                  !world.clock.waiting.contains(due),
              what: 'the account read as the server starts',
            );

            expect(
              [world.cloud.calls.sublist(stopped), world.clock.waiting],
              [
                ['machine.account', 'machine.plan'],
                [DateTime.utc(2026, 12, 11, 9, 31)],
              ],
            );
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
              'machine.account',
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
      'Given a link to Anywhere\'s checkout the cloud is slow to give, and the app signed out and signing in again since,',
      () {
        late AccountWorld world;
        late Completer<void> held;
        late Future<String> link;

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
          held = world.cloud.siteLinksHeld = Completer<void>();
          link = endpoints.account.siteLink(
            builder,
            SiteLinkPage.checkout,
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.monthly,
          );
          await until(
            () => world.cloud.calls.contains('machine.siteLink'),
            what: 'the link asked',
          );
          await endpoints.account.signOut(builder);
          await endpoints.account.signIn(builder);
          await world.appReads(RuddrAccountStage.signingIn);
        });

        test(
          'when the link comes, and your browser finishes the sign-in, '
          'then the app reads it signed in 3 s after it started.',
          () async {
            held.complete();
            await untilDone(link, 'the link');
            world.cloud.finish(
              credential: 'credential-of-devbox-again',
              account: account,
            );
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 6));
            final read = await world.appReads(RuddrAccountStage.signedIn);

            expect(read.account, account);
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

    group(
      'Given the browser finishing a sign-in for Anywhere at 09:00:03, the cloud finding that the account holds nothing then, and slow to say so, and the plan bought at 09:00:07,',
      () {
        late AccountWorld world;
        late Completer<void> renewal;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.appWatches(endpoints.account.watch(builder));
          await endpoints.account.signIn(
            builder,
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.monthly,
          );
          renewal = world.cloud.renewalsHeld = Completer<void>();
          addTearDown(() {
            if (!renewal.isCompleted) renewal.complete();
          });
          world.cloud.finish(
            credential: 'credential-of-devbox',
            account: account,
          );
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 3));
          await world.appReadsWhen(
            (read) => read.looksForPlan == true,
            what: 'the app to read the checkout looked for',
          );
          // Its renewal, due at once.
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 3));
          await until(
            () => world.cloud.calls.contains('machine.account'),
            what: 'the renewal to reach the cloud',
          );
          world.cloud.renewalsHeld = null;
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 7));
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..machinePlan = trialing;
        });

        test(
          'when Ruddr comes to the front, '
          'then the app reads Anywhere held at once, which starts it, and its plan (A609).',
          () async {
            await endpoints.account.readPlan(builder);
            final read = await world.appReadsNow();

            expect(
              [read.plan, read.planHeld?.status],
              ['anywhere', MachinePlanStatus.trialing],
            );
          },
        );

        test(
          'when Ruddr comes to the front, and the slow answer comes after, '
          'then the app reads Anywhere held still (A609).',
          () async {
            await endpoints.account.readPlan(builder);
            renewal.complete();
            await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 9, 0, 7));
            final read = await world.appReadsNow();

            expect(
              [read.plan, read.planHeld?.status],
              ['anywhere', MachinePlanStatus.trialing],
            );
          },
        );
      },
    );
  });
}
