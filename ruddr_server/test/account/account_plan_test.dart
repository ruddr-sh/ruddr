import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show
        MachinePlan,
        MachinePlanCycle,
        MachinePlanHolding,
        MachinePlanName,
        MachinePlanStatus,
        Money,
        NextCharge,
        SiteLinkPage;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/account_world.dart';

/// The plan this machine's Ruddr account holds, as the app's R reads it,
/// and the site opened signed in (S419; payments.md, Your plan, in the
/// app): the server reads the plan from Ruddr's cloud as it signs in, as it
/// starts, with each renewal and as the app asks, and carries it in the
/// account's watch as the cloud gives it; and it asks the cloud for links
/// to the site, writing the phones paired into the fragment of your plan's
/// page's. Through the account's endpoints, against a stand-in cloud on a
/// clock the test moves.
void main() {
  withServerpod('This machine\'s Ruddr plan', (builder, endpoints) {
    final account = UuidValue.fromString(
      '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
    );

    group('Given the server signed out,', () {
      late AccountWorld world;

      setUp(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(endpoints.account.watch(builder));
        await world.appReads(RuddrAccountStage.signedOut);
      });

      test(
        'when the app signs in for Anywhere, yearly, '
        'then the cloud was asked a sign-in for anywhere, yearly.',
        () async {
          await endpoints.account.signIn(
            builder,
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.yearly,
          );

          expect(world.cloud.startedFor, [(plan: 'anywhere', cycle: 'yearly')]);
        },
      );

      test(
        'when the app signs in with no plan, '
        'then the cloud was asked a plain sign-in, with no plan nor cycle.',
        () async {
          await endpoints.account.signIn(builder);

          expect(world.cloud.startedFor, [(plan: null, cycle: null)]);
        },
      );

      test(
        'when the app signs in for a plan this server doesn\'t know, monthly, '
        'then the server refuses it as invalid, and asks the cloud nothing.',
        () async {
          final refused = await refusalOf(
            () => endpoints.account.signIn(
              builder,
              plan: MachinePlanName.unknown,
              cycle: MachinePlanCycle.monthly,
            ),
          );

          expect(
            [refused?.kind, refused?.message, world.cloud.calls],
            [
              AgentErrorKind.invalid,
              'update Ruddr to choose this plan',
              isEmpty,
            ],
          );
        },
      );

      test(
        'when the app asks for a link to its plan\'s page, '
        'then the server refuses it as invalid, as the machine isn\'t signed in.',
        () async {
          final refused = await refusalOf(
            () => endpoints.account.siteLink(builder, SiteLinkPage.account),
          );

          expect(
            [refused?.kind, refused?.message],
            [
              AgentErrorKind.invalid,
              '$yourPc isn\'t signed in: sign in first',
            ],
          );
        },
      );
    });

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account holds Anywhere, monthly by subscription, past due since a decline at 08:00, its trial ended on December 9, its next charge 799 USD on December 12,',
      () {
        final pastDue = MachinePlan(
          plan: MachinePlanName.anywhere,
          cycle: MachinePlanCycle.monthly,
          through: MachinePlanHolding.subscription,
          status: MachinePlanStatus.pastDue,
          trialEndsAt: DateTime.utc(2026, 12, 9, 9),
          nextCharge: NextCharge(
            at: DateTime.utc(2026, 12, 12, 9),
            total: Money(amount: '799', currency: 'USD'),
          ),
          declinedAt: DateTime.utc(2026, 12, 10, 8),
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = MachinePlanName.anywhere;
          world.cloud.machinePlan = pastDue;
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        group('when the app signs in, and the browser finishes it,', () {
          setUp(() async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
          });

          test(
            'then the app reads that plan whole, beside the Anywhere its account holds.',
            () {
              expect(
                [world.seen.last.plan, world.seen.last.planHeld?.toJson()],
                ['anywhere', pastDue.toJson()],
              );
            },
          );

          test(
            'then the cloud was asked the plan right after what the account holds.',
            () {
              expect(world.cloud.calls, [
                'machineSignIn.start',
                'machineSignIn.collect',
                'machine.account',
                'machine.plan',
              ]);
            },
          );

          test(
            'then its file keeps the credential, the account, its email, what it holds and the renewal, and not that plan.',
            () {
              expect(
                (jsonDecode(File(world.file).readAsStringSync()) as Map).keys,
                ['credential', 'account', 'email', 'holds', 'renewAt'],
              );
            },
          );
        });
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account holds a plan named team, one a later cloud sells, monthly by subscription, active,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = MachinePlanName.anywhere;
          world.cloud.machinePlan = MachinePlan(
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.monthly,
            through: MachinePlanHolding.subscription,
            status: MachinePlanStatus.active,
          );
          world.cloud.planWord = 'team';
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in, and the browser finishes it, '
          'then the app reads no known plan, monthly by subscription, active.',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );

            final held = world.seen.last.planHeld;
            expect(
              [held?.plan, held?.cycle, held?.through, held?.status],
              [
                MachinePlanName.unknown,
                MachinePlanCycle.monthly,
                MachinePlanHolding.subscription,
                MachinePlanStatus.active,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account held Anywhere, yearly by subscription, until it ended on Dec 20, and holds nothing else,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = null;
          world.cloud.machinePlan = MachinePlan(
            plan: MachinePlanName.anywhere,
            cycle: MachinePlanCycle.yearly,
            through: MachinePlanHolding.subscription,
            status: MachinePlanStatus.ended,
            until: DateTime.utc(2026, 12, 20, 13),
          );
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in, and the browser finishes it, '
          'then the app reads its plan ended on Dec 20, keeping Anywhere, yearly.',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );

            final held = world.seen.last.planHeld;
            expect(
              [held?.status, held?.until, held?.plan, held?.cycle],
              [
                MachinePlanStatus.ended,
                DateTime.utc(2026, 12, 20, 13),
                MachinePlanName.anywhere,
                MachinePlanCycle.yearly,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the server signed in at 09:00:03 to an account on Anywhere, monthly by subscription, trialing, with credential credential-of-devbox,',
      () {
        final trialing = MachinePlan(
          plan: MachinePlanName.anywhere,
          cycle: MachinePlanCycle.monthly,
          through: MachinePlanHolding.subscription,
          status: MachinePlanStatus.trialing,
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = MachinePlanName.anywhere;
          world.cloud.machinePlan = trialing;
          world.appWatches(endpoints.account.watch(builder));
          await world.signsIn(
            () => endpoints.account.signIn(builder),
            credential: 'credential-of-devbox',
            account: account,
          );
        });

        test(
          'when a day passes with the plan active since, '
          'then the app reads it active once the account is renewed.',
          () async {
            world.cloud.machinePlan = trialing.copyWith(
              status: MachinePlanStatus.active,
            );
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 12, 9, 0, 3));
            final read = await world.appReadsNow();

            expect(read.planHeld?.status, MachinePlanStatus.active);
          },
        );

        test(
          'when a day passes with the plan ended at 15:00 on December 10, '
          'then the app reads it ended then once the account is renewed.',
          () async {
            world.cloud.holding = null;
            world.cloud.machinePlan = trialing.copyWith(
              status: MachinePlanStatus.ended,
              until: DateTime.utc(2026, 12, 10, 15),
            );
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 12, 9, 0, 3));
            final read = await world.appReadsNow();

            expect(
              [read.planHeld?.status, read.planHeld?.until],
              [MachinePlanStatus.ended, DateTime.utc(2026, 12, 10, 15)],
            );
          },
        );

        test(
          'when a day passes with the account holding nothing since, as it never held a plan, '
          'then the app reads it signed in, with no plan held.',
          () async {
            world.cloud.holding = null;
            world.cloud.machinePlan = null;
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 12, 9, 0, 3));
            final read = await world.appReadsNow();

            expect(
              [read.stage, read.planHeld],
              [RuddrAccountStage.signedIn, null],
            );
          },
        );

        test(
          'when the app asks for the plan as its R opens, with the plan active since, '
          'then the app reads it active.',
          () async {
            world.cloud.machinePlan = trialing.copyWith(
              status: MachinePlanStatus.active,
            );
            await endpoints.account.readPlan(builder);
            final read = await world.appReadsNow();

            expect(read.planHeld?.status, MachinePlanStatus.active);
          },
        );

        test(
          'when the app asks for the plan as its R opens while the cloud holds that read, and asks again with the plan active since, '
          'then the app reads it active once both reads are answered, the trialing that came last dropped.',
          () async {
            final held = world.cloud.plansHeld = Completer<void>();
            addTearDown(() {
              if (!held.isCompleted) held.complete();
            });
            final first = endpoints.account.readPlan(builder);
            await until(
              () =>
                  world.cloud.calls
                      .where((call) => call == 'machine.plan')
                      .length ==
                  2,
              what: 'the R\'s first plan read to reach the cloud',
            );
            world.cloud.plansHeld = null;
            world.cloud.machinePlan = trialing.copyWith(
              status: MachinePlanStatus.active,
            );
            await endpoints.account.readPlan(builder);
            held.complete();
            await first;
            final read = await world.appReadsNow();

            expect(read.planHeld?.status, MachinePlanStatus.active);
          },
        );

        test(
          'when the app asks for the plan with the cloud unreachable, '
          'then the app still reads it trialing, as the server logs the read that failed.',
          () async {
            world.cloud.reachable = false;
            await endpoints.account.readPlan(builder);
            final read = await world.appReadsNow();

            expect(
              [read.planHeld?.status, world.said.last],
              [
                MachinePlanStatus.trialing,
                'the plan couldn\'t be read now: the cloud couldn\'t be '
                    'reached',
              ],
            );
          },
        );

        test(
          'when Ruddr comes to the front, '
          'then the cloud is asked nothing, as a plan is held (S891).',
          () async {
            final before = world.cloud.calls.length;
            await endpoints.account.readPlan(builder, atFront: true);

            expect(world.cloud.calls.sublist(before), isEmpty);
          },
        );

        test(
          'when the app asks for the plan with the cloud refusing the credential, '
          'then the app reads it signed out, and its file is gone.',
          () async {
            world.cloud.refusesCredentials = true;
            await endpoints.account.readPlan(builder);
            await world.appReads(RuddrAccountStage.signedOut);

            expect(File(world.file).existsSync(), isFalse);
          },
        );

        group(
          'when the server stops, and starts again on its data folder, with the plan active since,',
          () {
            late RuddrAccount read;
            late int before;

            setUp(() async {
              await world.account.close();
              world.cloud.machinePlan = trialing.copyWith(
                status: MachinePlanStatus.active,
              );
              before = world.cloud.calls.length;
              world.seen.clear();
              await world.serverStarts(dataFolder: world.dataFolder);
              world.appWatches(endpoints.account.watch(builder));
              read = await world.appReadsWhen(
                (read) => read.planHeld != null,
                what: 'the app to read a plan',
              );
            });

            test('then the app reads it active, before it asks.', () {
              expect(read.planHeld?.status, MachinePlanStatus.active);
            });

            test(
              'then the cloud was asked what the account holds, then its plan (payments.md, What the R shows, your server holds).',
              () {
                expect(world.cloud.calls.sublist(before), [
                  'machine.account',
                  'machine.plan',
                ]);
              },
            );
          },
        );

        group(
          'when the server stops, and starts again on its data folder a day on, its renewal due, with the cloud failing renewals and the plan past due since,',
          () {
            late RuddrAccount read;

            setUp(() async {
              await world.account.close();
              world.cloud.failing.add('machine.account');
              world.cloud.machinePlan = trialing.copyWith(
                status: MachinePlanStatus.pastDue,
              );
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
              world.seen.clear();
              await world.serverStarts(dataFolder: world.dataFolder);
              world.appWatches(endpoints.account.watch(builder));
              await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 10, 0, 3));
              read = await world.appReadsNow();
            });

            test(
              'then the app reads the plan past due, as the renewal failed.',
              () {
                expect(read.planHeld?.status, MachinePlanStatus.pastDue);
              },
            );
          },
        );

        group(
          'with a chat, a decision and a page kept, and an Android phone, an iPhone and a Windows desktop paired,',
          () {
            setUp(() async {
              final session = builder.build();
              await Chat.db.insertRow(
                session,
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: '/work/demo',
                  createdAt: DateTime.utc(2026, 12, 1),
                ),
              );
              await Decision.db.insertRow(
                session,
                Decision(
                  projectId: 1,
                  topic: 'payments',
                  code: 'p1',
                  chatId: 1,
                  state: DecisionState.settled,
                  kind: DecisionKind.one,
                  latestVersion: 1,
                  folder: '/work/demo/.ruddr/decisions/payments-p1',
                ),
              );
              await Page.db.insertRow(
                session,
                Page(
                  projectId: 1,
                  topic: 'payments',
                  chatId: 1,
                  file: 'index.html',
                  folder: '/work/demo/.ruddr/pages/payments',
                  latestVersion: 1,
                  openedAt: DateTime.utc(2026, 12, 1),
                  heldSince: DateTime.utc(2026, 12, 1),
                ),
              );
              await PairedDevice.db.insert(session, [
                PairedDevice(
                  tokenHash: 'hash-of-the-android-phone',
                  way: PairingWay.pushed,
                  platform: DevicePlatform.android,
                  pairedAt: DateTime.utc(2026, 12, 1),
                ),
                PairedDevice(
                  tokenHash: 'hash-of-the-iphone',
                  way: PairingWay.pushed,
                  platform: DevicePlatform.iOS,
                  pairedAt: DateTime.utc(2026, 12, 2),
                ),
                PairedDevice(
                  tokenHash: 'hash-of-the-windows-desktop',
                  way: PairingWay.open,
                  platform: DevicePlatform.windows,
                  pairedAt: DateTime.utc(2026, 12, 3),
                ),
              ]);
            });

            group('when the app asks for a link to its plan\'s page,', () {
              late String link;

              setUp(() async {
                link = await endpoints.account.siteLink(
                  builder,
                  SiteLinkPage.account,
                );
              });

              test(
                'then the link carries the 2 phones alone after the cloud\'s own part, none of the chats, decisions or pages (go-to-market/p1 A).',
                () {
                  expect(
                    link,
                    'https://ruddr.sh/account#a-site-token&phones=2',
                  );
                },
              );

              test(
                'then the cloud was asked for the plan\'s page, with no plan nor cycle.',
                () {
                  expect(world.cloud.siteLinks, [
                    (page: 'account', plan: null, cycle: null),
                  ]);
                },
              );
            });

            group(
              'when the app asks for a link to the checkout for Anywhere, yearly,',
              () {
                late String link;

                setUp(() async {
                  link = await endpoints.account.siteLink(
                    builder,
                    SiteLinkPage.checkout,
                    plan: MachinePlanName.anywhere,
                    cycle: MachinePlanCycle.yearly,
                  );
                });

                test(
                  'then the link is the cloud\'s, with nothing after its own part.',
                  () {
                    expect(link, 'https://ruddr.sh/checkout#a-site-token');
                  },
                );

                test(
                  'then the cloud was asked for the checkout, for anywhere, yearly.',
                  () {
                    expect(world.cloud.siteLinks, [
                      (page: 'checkout', plan: 'anywhere', cycle: 'yearly'),
                    ]);
                  },
                );
              },
            );
          },
        );
      },
    );
  });
}

/// What [call] was refused with; null when it went through.
Future<AgentException?> refusalOf(Future<void> Function() call) async {
  try {
    await call();
  } on AgentException catch (refused) {
    return refused;
  }
  return null;
}
