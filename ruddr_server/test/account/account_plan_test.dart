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
        PaymentCard,
        SiteLinkPage,
        SubscriptionRefusal;
import 'package:ruddr_pass/ruddr_pass.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/account_world.dart';

/// The plan this machine's Ruddr account holds, as the app's R reads it,
/// the site opened signed in, and the move from Desk to Anywhere (S419;
/// payments.md, Your plan, in the app): the server reads the plan from
/// Ruddr's cloud as it signs in, as it starts, with each renewal and as
/// the app asks, and carries it in the account's watch as the cloud gives
/// it; it asks the cloud for links to the site, writing what you've built
/// into the fragment of your plan's page's; and it moves Desk to Anywhere,
/// renewing the pass at once. Through the account's endpoints, against a
/// stand-in cloud on a clock the test moves.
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
        world.cloud.holding = Plan.desk;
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
              'this Ruddr doesn\'t know that plan',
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
              'this machine isn\'t signed in: sign in first',
            ],
          );
        },
      );
    });

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account holds Desk, monthly through Paddle, past due since a decline at 08:00, its trial ended on December 9, its next charge 799 USD on December 12, on a Visa ending 4242 that expires 12/2028,',
      () {
        final pastDue = MachinePlan(
          plan: MachinePlanName.desk,
          cycle: MachinePlanCycle.monthly,
          through: MachinePlanHolding.paddle,
          status: MachinePlanStatus.pastDue,
          trialEndsAt: DateTime.utc(2026, 12, 9, 9),
          nextCharge: NextCharge(
            at: DateTime.utc(2026, 12, 12, 9),
            total: Money(amount: '799', currency: 'USD'),
          ),
          card: PaymentCard(
            brand: 'visa',
            last4: '4242',
            expiryMonth: 12,
            expiryYear: 2028,
          ),
          declinedAt: DateTime.utc(2026, 12, 10, 8),
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.desk;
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
            'then the app reads that plan whole, beside its pass\'s Desk.',
            () {
              expect(
                [world.seen.last.plan, world.seen.last.planHeld?.toJson()],
                ['desk', pastDue.toJson()],
              );
            },
          );

          test(
            'then the cloud was asked the plan right after the pass\'s renewal.',
            () {
              expect(world.cloud.calls, [
                'machineSignIn.start',
                'machineSignIn.collect',
                'machine.renewPass',
                'machine.plan',
              ]);
            },
          );

          test(
            'then its file keeps the credential, the account, the pass and the renewal, and no plan.',
            () {
              expect(
                (jsonDecode(File(world.file).readAsStringSync()) as Map).keys,
                ['credential', 'account', 'pass', 'renewAt'],
              );
            },
          );
        });
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account holds a plan named team, one a later cloud sells, monthly through Paddle, active,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.desk;
          world.cloud.machinePlan = MachinePlan(
            plan: MachinePlanName.desk,
            cycle: MachinePlanCycle.monthly,
            through: MachinePlanHolding.paddle,
            status: MachinePlanStatus.active,
          );
          world.cloud.planWord = 'team';
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in, and the browser finishes it, '
          'then the app reads no known plan, monthly through Paddle, active.',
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
                MachinePlanHolding.paddle,
                MachinePlanStatus.active,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account held Anywhere, yearly through Paddle, until its subscription was cancelled, and holds nothing else,',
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
            through: MachinePlanHolding.paddle,
            status: MachinePlanStatus.ended,
          );
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in, and the browser finishes it, '
          'then the app reads its plan ended, keeping Anywhere, yearly.',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );

            final held = world.seen.last.planHeld;
            expect(
              [held?.status, held?.plan, held?.cycle],
              [
                MachinePlanStatus.ended,
                MachinePlanName.anywhere,
                MachinePlanCycle.yearly,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the server signed in at 09:00:03 to an account on Desk, monthly through Paddle, trialing, with credential credential-of-devbox,',
      () {
        final trialing = MachinePlan(
          plan: MachinePlanName.desk,
          cycle: MachinePlanCycle.monthly,
          through: MachinePlanHolding.paddle,
          status: MachinePlanStatus.trialing,
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.desk;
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
          'then the app reads it active once the pass is renewed.',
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
              'then the cloud was asked the plan alone, its renewal due a day after the last.',
              () {
                expect(world.cloud.calls.sublist(before), ['machine.plan']);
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
              world.cloud.failing.add('machine.renewPass');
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

        group('when the app moves to Anywhere,', () {
          late RuddrAccount read;
          late int before;

          setUp(() async {
            before = world.cloud.calls.length;
            await endpoints.account.moveToAnywhere(builder);
            read = await world.appReadsWhen(
              (read) => read.planHeld?.plan != MachinePlanName.desk,
              what: 'the plan read after the move',
            );
          });

          test(
            'then the server renewed the pass at once, then read the plan.',
            () {
              expect(world.cloud.calls.sublist(before), [
                'machine.moveToAnywhere',
                'machine.renewPass',
                'machine.plan',
              ]);
            },
          );

          test('then the app reads Anywhere, on its pass and on its plan.', () {
            expect(
              [read.plan, read.planHeld?.plan],
              ['anywhere', MachinePlanName.anywhere],
            );
          });
        });

        test(
          'when the app moves to Anywhere while the plan\'s read waits on Paddle, '
          'then the move is done with the Anywhere pass in, the plan Desk while its read still waits, none of it failed.',
          () async {
            final held = world.cloud.plansHeld = Completer<void>();
            addTearDown(held.complete);
            await endpoints.account.moveToAnywhere(builder);
            final read = await world.appReadsNow();

            expect(
              [
                read.plan,
                read.planHeld?.plan,
                world.said.where(
                  (line) => line.startsWith('the plan couldn\'t be read'),
                ),
              ],
              ['anywhere', MachinePlanName.desk, isEmpty],
            );
          },
        );

        test(
          'when a day passes, and the app moves to Anywhere while the day\'s renewal waits to give its Desk pass, '
          'then the app reads the Anywhere pass once the move is done.',
          () async {
            final held = world.cloud.renewalsHeld = Completer<void>();
            addTearDown(() {
              if (!held.isCompleted) held.complete();
            });
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.cloud.calls
                      .where((call) => call == 'machine.renewPass')
                      .length ==
                  2,
              what: 'the day\'s renewal to reach the cloud',
            );
            world.cloud.renewalsHeld = null;
            final move = endpoints.account.moveToAnywhere(builder);
            await until(
              () => world.cloud.calls.contains('machine.moveToAnywhere'),
              what: 'the move to reach the cloud',
            );
            held.complete();
            await move;
            final read = await world.appReadsNow();

            expect(read.plan, 'anywhere');
          },
        );

        test(
          'when a day passes, and the app moves to Anywhere while the day\'s plan read waits on Paddle, '
          'then the move is done with the Anywhere pass in, that read still waiting, none of it failed.',
          () async {
            final held = world.cloud.plansHeld = Completer<void>();
            addTearDown(() {
              if (!held.isCompleted) held.complete();
            });
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.cloud.calls
                      .where((call) => call == 'machine.plan')
                      .length ==
                  2,
              what: 'the day\'s plan read to reach the cloud',
            );
            world.cloud.plansHeld = null;
            await endpoints.account.moveToAnywhere(builder);
            final read = await world.appReadsNow();

            expect(
              [
                read.plan,
                world.said.where(
                  (line) => line.startsWith('the plan couldn\'t be read'),
                ),
              ],
              ['anywhere', isEmpty],
            );
          },
        );

        test(
          'when the app asks for the plan as its R opens, and moves to Anywhere while that read waits on Paddle, '
          'then the app reads Anywhere once both reads are answered.',
          () async {
            final held = world.cloud.plansHeld = Completer<void>();
            addTearDown(() {
              if (!held.isCompleted) held.complete();
            });
            final opened = endpoints.account.readPlan(builder);
            await until(
              () =>
                  world.cloud.calls
                      .where((call) => call == 'machine.plan')
                      .length ==
                  2,
              what: 'the R\'s plan read to reach the cloud',
            );
            world.cloud.plansHeld = null;
            await endpoints.account.moveToAnywhere(builder);
            await world.appReadsWhen(
              (read) => read.planHeld?.plan == MachinePlanName.anywhere,
              what: 'the plan read after the move',
            );
            held.complete();
            await opened;
            final read = await world.appReadsNow();

            expect(read.planHeld?.plan, MachinePlanName.anywhere);
          },
        );

        test(
          'when the app moves to Anywhere, and the cloud takes the move but signs the pass after it with a key the server doesn\'t know, '
          'then the server answers unavailable, keeping Desk.',
          () async {
            world.cloud.signer = PassSigningKey.generate(id: 'another-key');
            final refused = await refusalOf(
              () => endpoints.account.moveToAnywhere(builder),
            );
            final read = await world.appReadsNow();

            expect(
              [refused?.kind, refused?.message, read.plan],
              [
                AgentErrorKind.unavailable,
                'your account moved to Anywhere, but this machine didn\'t get '
                    'a pass it can keep: see the server\'s log',
                'desk',
              ],
            );
          },
        );

        test(
          'when the app moves to Anywhere, and the cloud takes the move but fails the renewal after it, '
          'then the server answers unavailable, the pass to follow.',
          () async {
            world.cloud.failing.add('machine.renewPass');
            final refused = await refusalOf(
              () => endpoints.account.moveToAnywhere(builder),
            );

            expect(
              [refused?.kind, refused?.message],
              [
                AgentErrorKind.unavailable,
                'your account moved to Anywhere, but this machine\'s pass '
                    'couldn\'t be renewed now: it\'s tried again within the hour',
              ],
            );
          },
        );

        test(
          'when the app moves to Anywhere with the account on Anywhere already, '
          'then the server refuses it as invalid, in its own words.',
          () async {
            world.cloud.moveRefused = SubscriptionRefusal.samePlan;
            final refused = await refusalOf(
              () => endpoints.account.moveToAnywhere(builder),
            );

            expect(
              [refused?.kind, refused?.message],
              [AgentErrorKind.invalid, 'your account holds Anywhere already'],
            );
          },
        );

        group(
          'with 3 chats, one archived and one deleted; 2 decisions, one withdrawn; 2 pages, one dropped; and an Android phone, an iPhone and a Windows desktop paired,',
          () {
            setUp(() async {
              final session = builder.build();
              await Chat.db.insert(session, [
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: '/work/demo',
                  createdAt: DateTime.utc(2026, 12, 1),
                ),
                withState(
                  Chat(
                    agentKind: AgentKind.codex,
                    cwd: '/work/demo',
                    createdAt: DateTime.utc(2026, 12, 2),
                  ),
                  AgentColumns(archivedAt: DateTime.utc(2026, 12, 5)),
                ),
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: '/work/demo',
                  createdAt: DateTime.utc(2026, 12, 3),
                  deletedAt: DateTime.utc(2026, 12, 6),
                ),
              ]);
              await Decision.db.insert(session, [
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
                Decision(
                  projectId: 1,
                  topic: 'payments',
                  code: 'p2',
                  chatId: 1,
                  state: DecisionState.withdrawn,
                  kind: DecisionKind.one,
                  latestVersion: 1,
                  folder: '/work/demo/.ruddr/decisions/payments-p2',
                ),
              ]);
              await Page.db.insert(session, [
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
                Page(
                  projectId: 1,
                  topic: 'sign-in',
                  chatId: 1,
                  file: 'index.html',
                  folder: '/work/demo/.ruddr/pages/sign-in',
                  latestVersion: 1,
                  openedAt: DateTime.utc(2026, 12, 2),
                  heldSince: DateTime.utc(2026, 12, 2),
                  droppedAt: DateTime.utc(2026, 12, 4),
                ),
              ]);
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
                'then the link carries 2 chats, 2 decisions, 1 page and 2 phones after the cloud\'s own part.',
                () {
                  expect(
                    link,
                    'https://ruddr.sh/account#a-site-token'
                    '&chats=2&decisions=2&pages=1&phones=2',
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
