import 'dart:async';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show
        MachinePlan,
        MachinePlanHolding,
        MachinePlanName,
        MachinePlanStatus,
        SiteLinkPage;
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/account_world.dart';

/// One read of the account (S891; payments.md, *What the R shows, your server
/// holds*): whoever asks, the R as it opens or you back at the window, what
/// the cloud answers is what the server holds by from then on, a plan that
/// began as a gift or by a slow card, and one that ended, alike. Against a
/// stand-in cloud, on a clock the test moves.
void main() {
  final account = UuidValue.fromString('0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13');

  /// Anywhere, given on the site.
  final given = MachinePlan(
    plan: MachinePlanName.anywhere,
    through: MachinePlanHolding.grant,
    status: MachinePlanStatus.active,
  );

  /// Anywhere, bought by the card.
  final bought = MachinePlan(
    plan: MachinePlanName.anywhere,
    through: MachinePlanHolding.subscription,
    status: MachinePlanStatus.trialing,
  );

  /// A server signed in at 09:00:03 to an account that holds [holding], and
  /// the app watching it (mechanics only).
  Future<AccountWorld> signedIn({MachinePlan? holding}) async {
    final world = await AccountWorld.make(
      machineId: '5d41402abc4b2a76b9719d911017c592',
    );
    await world.serverStarts();
    world.cloud.holding = holding?.plan;
    world.cloud.machinePlan = holding;
    world.appWatches(world.account.watch());
    await world.signsIn(
      () => world.account.signIn(),
      credential: 'credential-of-devbox',
      account: account,
    );
    return world;
  }

  group(
    'Given the server signed in at 09:00:03 to an account that holds nothing,',
    () {
      late AccountWorld world;
      late int before;

      setUp(() async {
        world = await signedIn();
        before = world.cloud.calls.length;
      });

      /// What the cloud was asked since.
      List<String> asked() => world.cloud.calls.sublist(before);

      /// The account comes to hold [plan] at the cloud.
      void comesToHold(MachinePlan plan) {
        world.cloud.holding = plan.plan;
        world.cloud.machinePlan = plan;
      }

      test(
        'when Anywhere is given to it on the site, and you come back to the window, '
        'then the server holds Anywhere, as the R shows it.',
        () async {
          comesToHold(given);
          await world.account.cameToFront();
          final read = await world.appReadsNow();

          expect(
            (read.plan, read.planHeld?.through),
            ('anywhere', MachinePlanHolding.grant),
          );
        },
      );

      test(
        'when Anywhere is given to it on the site, and the R opens, the window never left, '
        'then the server holds Anywhere, as the R shows it.',
        () async {
          comesToHold(given);
          await world.account.readPlan();
          final read = await world.appReadsNow();

          expect(
            (read.plan, read.planHeld?.through),
            ('anywhere', MachinePlanHolding.grant),
          );
        },
      );

      test(
        'when Anywhere is given to it, and the R opens, what it holds answered and its plan not yet, '
        'then the server holds Anywhere already.',
        () async {
          comesToHold(given);
          final held = world.cloud.plansHeld = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          final reading = world.account.readPlan();
          final read = await world.appReadsWhen(
            (read) => read.plan != null,
            what: 'the server to hold a plan',
          );
          held.complete();
          await reading;

          expect((read.plan, read.planHeld), ('anywhere', null));
        },
      );

      test(
        'when Anywhere is given to it, and the R opens, the cloud answering its plan and failing what it holds, '
        'then the R shows no plan, as the server holds none.',
        () async {
          comesToHold(given);
          world.cloud.failing.add('machine.account');
          await world.account.readPlan();
          final read = await world.appReadsNow();

          expect((read.plan, read.planHeld), (null, null));
        },
      );

      test(
        'when a card takes 40 minutes to buy Anywhere, and you come back to the window then, '
        'then the server holds Anywhere, as the R shows it.',
        () async {
          await world.account.siteLink(
            SiteLinkPage.checkout,
            plan: MachinePlanName.anywhere,
          );
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 29, 40));
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 40, 3));
          comesToHold(bought);
          await world.account.cameToFront();
          final read = await world.appReadsNow();

          expect(
            (read.plan, read.planHeld?.status),
            ('anywhere', MachinePlanStatus.trialing),
          );
        },
      );

      test(
        'when you come back to the window, and again 59 s later, '
        'then the cloud is asked once.',
        () async {
          await world.account.cameToFront();
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 1, 2));
          await world.account.cameToFront();

          expect(asked(), ['machine.account', 'machine.plan']);
        },
      );

      test(
        'when you come back to the window, Anywhere is given to it 20 s later, and you come back again 10 s after, '
        'then the server holds it as the minute ends.',
        () async {
          await world.account.cameToFront();
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 23));
          comesToHold(given);
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 33));
          await world.account.cameToFront();
          final sooner = world.seen.last.plan;
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 1, 3));
          final read = await world.appReadsWhen(
            (read) => read.planHeld != null,
            what: 'the app to read a plan',
          );

          expect((sooner, read.plan), (null, 'anywhere'));
        },
      );

      test(
        'when you come back to the window with the cloud unreachable, and again 59 s later, '
        'then the cloud is asked no more before the minute ends.',
        () async {
          world.cloud.reachable = false;
          await world.account.cameToFront();
          final first = asked().length;
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 1, 2));
          await world.account.cameToFront();

          expect(asked().length, first);
        },
      );

      test(
        'when you sign out, and come back to the window, '
        'then the cloud is asked nothing more.',
        () async {
          await world.account.signOut();
          await world.account.cameToFront();
          await world.account.readPlan();

          expect(asked(), ['machine.signOut']);
        },
      );

      test(
        'when you come back to the window twice in a minute, and sign out before it ends, '
        'then the cloud is asked nothing as it ends.',
        () async {
          await world.account.cameToFront();
          await world.account.cameToFront();
          await world.account.signOut();
          final before = world.cloud.calls.length;
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 2));

          expect(world.cloud.calls.sublist(before), isEmpty);
        },
      );
    },
  );

  group(
    'Given the server signed in at 09:00:03 to an account that holds Anywhere,',
    () {
      late AccountWorld world;
      late int before;

      setUp(() async {
        world = await signedIn(holding: bought);
        before = world.cloud.calls.length;
      });

      test(
        'when you come back to the window, '
        'then the cloud is asked nothing.',
        () async {
          await world.account.cameToFront();

          expect(world.cloud.calls.sublist(before), isEmpty);
        },
      );

      test(
        'when the plan ends, and the R opens, '
        'then the server holds nothing, as the R shows it ended.',
        () async {
          world.cloud.holding = null;
          world.cloud.machinePlan = bought.copyWith(
            status: MachinePlanStatus.ended,
          );
          await world.account.readPlan();
          final read = await world.appReadsNow();

          expect(
            (read.plan, read.until, read.planHeld?.status),
            (null, null, MachinePlanStatus.ended),
          );
        },
      );

      test(
        'when the R opens, and the cloud learns that the plan ended from its seller, as it reads the plan, '
        'then the server holds nothing, as the R shows it ended.',
        () async {
          final held = world.cloud.plansHeld = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          world.cloud.machinePlan = bought.copyWith(
            status: MachinePlanStatus.ended,
          );
          final reading = world.account.readPlan();
          await until(
            () => world.cloud.calls.last == 'machine.plan',
            what: 'the plan\'s read to reach the cloud',
          );
          world.cloud.holding = null;
          held.complete();
          await reading;
          final read = await world.appReadsNow();

          expect(
            (read.plan, read.planHeld?.status),
            (null, MachinePlanStatus.ended),
          );
        },
      );

      test(
        'when the R opens with the cloud unreachable, '
        'then the server holds Anywhere still, as the R shows it.',
        () async {
          world.cloud.reachable = false;
          await world.account.readPlan();
          final read = await world.appReadsNow();

          expect(
            (read.plan, read.planHeld?.status),
            ('anywhere', MachinePlanStatus.trialing),
          );
        },
      );

      test(
        'when the R opens at 15:00, '
        'then the next day\'s ask is due a day from then.',
        () async {
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 15));
          await world.account.readPlan();

          expect(
            world.clock.waiting.first,
            DateTime.utc(2026, 12, 11, 15),
          );
        },
      );
    },
  );
}
