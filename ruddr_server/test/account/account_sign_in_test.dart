import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/account_world.dart';
import 'support/stand_in_cloud.dart';

/// This machine signed in to its Ruddr account through its owner's browser,
/// and what it keeps of whose account it is and what it holds (S418, S576,
/// S678; payments.md, Signing in; payments/p3 A): the server asks Ruddr's cloud for a sign-in,
/// gives the app its link, and collects it until the browser finished it,
/// with no port opened; it asks the cloud for the account's email and what
/// it holds right after and each day, keeps the email, a plan or none, and
/// the plan until the end it names, with the credential, in a file readable
/// by you alone, and forgets them all as it signs out. Through the account's endpoints, against a stand-in cloud on
/// a clock the test moves.
void main() {
  withServerpod('This machine\'s Ruddr account', (builder, endpoints) {
    group(
      'Given the server signed out, on a machine whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592, named devbox, and Ruddr\'s cloud whose account holds Anywhere, with no email,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts(name: 'devbox');
          world.cloud.holding = MachinePlanName.anywhere;
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        group('when the app signs in,', () {
          late String link;
          late RuddrAccount read;

          setUp(() async {
            link = await endpoints.account.signIn(builder);
            read = await world.appReads(RuddrAccountStage.signingIn);
          });

          test('then the server answers with the cloud\'s link.', () {
            expect(link, StandInCloud.link);
          });

          test(
            'then the app reads it signing in, with that link, which ends 15 minutes on.',
            () {
              expect(
                [read.link, read.linkEndsAt],
                [StandInCloud.link, DateTime.utc(2026, 12, 10, 9, 15)],
              );
            },
          );

          test(
            'then the cloud was asked a sign-in of devbox, by the SHA-256 of Ruddr\'s salt and its /etc/machine-id.',
            () {
              expect(world.cloud.starts, [
                (
                  machineId:
                      'c35dcd2957d62a1a980ff1fdb23a07db8d9bbc3340d3f65c23d9848f84006ad0',
                  name: 'devbox',
                ),
              ]);
            },
          );
        });

        group(
          'when the app signs in, the server collects once before the browser finishes it for account 0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13 with credential credential-of-devbox, and once after,',
          () {
            final account = UuidValue.fromString(
              '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
            );
            late RuddrAccount read;

            setUp(() async {
              await endpoints.account.signIn(builder);
              await world.nextWait();
              await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 9, 0, 6));
              world.cloud.finish(
                credential: 'credential-of-devbox',
                account: account,
              );
              await world.nextWait();
              // Its first renewal, right after, is done: the app read it
              // signed in with no plan for as long as that took.
              await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 9, 0, 6));
              read = await world.appReadsNow();
            });

            test(
              'then the app reads it signed in to that account, on Anywhere, until 14 days from the second collect.',
              () {
                expect(
                  [read.stage, read.account, read.plan, read.until],
                  [
                    RuddrAccountStage.signedIn,
                    account,
                    'anywhere',
                    DateTime.utc(2026, 12, 24, 9, 0, 6),
                  ],
                );
              },
            );

            test(
              'then the app reads it with no email, as its account has none (L389).',
              () {
                expect(read.email, isNull);
              },
            );

            test(
              'then the cloud was asked to collect twice, then what the account holds at once, and its plan (S419).',
              () {
                expect(world.cloud.calls, [
                  'machineSignIn.start',
                  'machineSignIn.collect',
                  'machineSignIn.collect',
                  'machine.account',
                  'machine.plan',
                ]);
              },
            );

            test(
              'then its credential sits in its file, the file and its folder readable by you alone.',
              () {
                expect(
                  [
                    AccountWorld.modeOf(world.file),
                    AccountWorld.modeOf(File(world.file).parent.path),
                    jsonDecode(
                      File(world.file).readAsStringSync(),
                    )['credential'],
                  ],
                  ['rw-------', 'rwx------', 'credential-of-devbox'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account holds Anywhere and signed up with you@example.com,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..email = 'you@example.com';
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in, and the browser finishes it, '
          'then the app reads it signed in on Anywhere, with you@example.com (L389).',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
            final read = world.seen.last;

            expect(
              [read.stage, read.plan, read.email],
              [RuddrAccountStage.signedIn, 'anywhere', 'you@example.com'],
            );
          },
        );

        test(
          'when the app signs in, the browser finishes it, and the app signs out, '
          'then the app reads it signed out, with no email (L389).',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
            await endpoints.account.signOut(builder);
            final read = await world.appReads(RuddrAccountStage.signedOut);

            expect(read.email, isNull);
          },
        );
      },
    );

    group(
      'Given the server signed out, and Ruddr\'s cloud whose account signed up with you@example.com and never bought a plan,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud
            ..holding = null
            ..email = 'you@example.com';
          world.appWatches(endpoints.account.watch(builder));
          await world.appReads(RuddrAccountStage.signedOut);
        });

        test(
          'when the app signs in, and the browser finishes it, '
          'then the app reads it signed in with no plan, with you@example.com (S678).',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
            final read = world.seen.last;

            expect(
              [read.stage, read.plan, read.email],
              [RuddrAccountStage.signedIn, null, 'you@example.com'],
            );
          },
        );

        test(
          'when the app signs in, the browser finishes it, and the server starts again on its data folder with the cloud unreachable, '
          'then the app reads it signed in with no plan, with you@example.com (S678).',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
            await world.account.close();
            world.cloud.reachable = false;
            world.seen.clear();
            await world.serverStarts(dataFolder: world.dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            final read = await world.appReads(RuddrAccountStage.signedIn);

            expect([read.plan, read.email], [null, 'you@example.com']);
          },
        );

        test(
          'when the app signs in, the browser finishes it, and a day passes, the account\'s email changed to new@example.com since, '
          'then the app reads new@example.com (S678).',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
            world.cloud.email = 'new@example.com';
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 12, 9, 0, 3));
            final read = await world.appReadsNow();

            expect(read.email, 'new@example.com');
          },
        );

        group(
          'when the app signs in, the browser finishes it, and the cloud can\'t say whose account it is until an hour on,',
          () {
            late RuddrAccount before;
            late RuddrAccount after;

            setUp(() async {
              world.cloud.failing.add('machine.account');
              await endpoints.account.signIn(builder);
              world.cloud.finish(
                credential: 'credential-of-devbox',
                account: account,
              );
              await world.nextWait();
              await world.appReads(RuddrAccountStage.signedIn);
              await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 10, 0, 3));
              before = await world.appReadsNow();
              world.cloud.failing.clear();
              world.clock.moveTo(DateTime.utc(2026, 12, 10, 10, 0, 3));
              await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 10, 0, 3));
              after = await world.appReadsNow();
            });

            test('then the app reads it signed in with no email first.', () {
              expect(
                [before.stage, before.email],
                [RuddrAccountStage.signedIn, null],
              );
            });

            test(
              'then the app reads you@example.com from that hour (S678).',
              () {
                expect(after.email, 'you@example.com');
              },
            );
          },
        );
      },
    );

    group('Given a sign-in under way, started at 09:00,', () {
      final account = UuidValue.fromString(
        '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
      );
      late AccountWorld world;

      setUp(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(endpoints.account.watch(builder));
        await endpoints.account.signIn(builder);
        await world.appReads(RuddrAccountStage.signingIn);
      });

      test(
        'when its link ends unfinished at 09:15, '
        'then the app reads it signed out, and no file is kept.',
        () async {
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 15));
          await world.appReads(RuddrAccountStage.signedOut);

          expect(File(world.file).existsSync(), isFalse);
        },
      );

      test(
        'when its collects come back with a credential the client can\'t read, and its link ends at 09:15, '
        'then the app reads it signed out, and no file is kept.',
        () async {
          world.cloud.malformedCollects = true;
          await world.nextWait();
          await until(
            () => world.said.any(
              (line) => line.startsWith(
                'the sign-in couldn\'t be collected now: its answer '
                'couldn\'t be read',
              ),
            ),
            what: 'the collect that failed',
          );
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 15));
          await world.appReads(RuddrAccountStage.signedOut);

          expect(File(world.file).existsSync(), isFalse);
        },
      );

      test(
        'when your browser finishes it at 09:00:10, '
        'then it\'s collected at 09:00:12, and the app reads it signed in.',
        () async {
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 10));
          world.cloud.finish(
            credential: 'credential-of-devbox',
            account: account,
          );
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 12));
          final read = await world.appReads(RuddrAccountStage.signedIn);

          expect(
            [read.account, world.cloud.askedAt('machineSignIn.collect').last],
            [account, DateTime.utc(2026, 12, 10, 9, 0, 12)],
          );
        },
      );

      test(
        'when 5 minutes pass with it unfinished, '
        'then it was collected every 3 s until 09:02, then every 15 s (S784).',
        () async {
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 5));

          expect(world.cloud.askedAt('machineSignIn.collect'), [
            for (var s = 3; s <= 120; s += 3)
              DateTime.utc(2026, 12, 10, 9, 0, s),
            for (var s = 135; s <= 300; s += 15)
              DateTime.utc(2026, 12, 10, 9, 0, s),
          ]);
        },
      );

      test(
        'when your browser finishes it just after 09:05, '
        'then it\'s collected at 09:05:15, and the app reads it signed in.',
        () async {
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 5, 1));
          world.cloud.finish(
            credential: 'credential-of-devbox',
            account: account,
          );
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 5, 15));
          final read = await world.appReads(RuddrAccountStage.signedIn);

          expect(
            [read.account, world.cloud.askedAt('machineSignIn.collect').last],
            [account, DateTime.utc(2026, 12, 10, 9, 5, 15)],
          );
        },
      );

      test(
        'when your browser finishes it just after 09:05, and Ruddr comes to the front at 09:05:02, '
        'then the app reads it signed in then (S784).',
        () async {
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 5, 2));
          world.cloud.finish(
            credential: 'credential-of-devbox',
            account: account,
          );
          await endpoints.account.readPlan(builder);
          final read = await world.appReads(RuddrAccountStage.signedIn);

          expect(
            [read.account, world.clock.now()],
            [account, DateTime.utc(2026, 12, 10, 9, 5, 2)],
          );
        },
      );

      test(
        'when a collect is under way as your browser finishes it and Ruddr comes to the front, '
        'then the app reads it signed in with no more time passing.',
        () async {
          final held = world.cloud.collectsHeld = Completer<void>();
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 3));
          await until(
            () => world.cloud.calls.contains('machineSignIn.collect'),
            what: 'the collect to reach the cloud',
          );
          world.cloud
            ..collectsHeld = null
            ..finish(credential: 'credential-of-devbox', account: account);
          final asked = endpoints.account.readPlan(builder);
          held.complete();
          await asked;
          final read = await world.appReads(RuddrAccountStage.signedIn);

          expect(
            [read.account, world.clock.now()],
            [account, DateTime.utc(2026, 12, 10, 9, 0, 3)],
          );
        },
      );

      test(
        'when Ruddr comes to the front at 09:00:01, the cloud slow to answer, and again at 09:00:07, your browser having finished it between, '
        'then the app reads it signed in then (S784).',
        () async {
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 1));
          final held = world.cloud.collectsHeld = Completer<void>();
          final first = endpoints.account.readPlan(builder);
          await until(
            () => world.cloud.calls.contains('machineSignIn.collect'),
            what: 'the first return\'s collect to reach the cloud',
          );
          world.cloud
            ..collectsHeld = null
            ..finish(credential: 'credential-of-devbox', account: account);
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 7));
          final second = endpoints.account.readPlan(builder);
          held.complete();
          await untilDone(Future.wait([first, second]), 'both returns\' asks');
          final read = await world.appReads(RuddrAccountStage.signedIn);

          expect(
            [read.account, world.cloud.askedAt('machineSignIn.collect')],
            [
              account,
              [
                DateTime.utc(2026, 12, 10, 9, 0, 1),
                DateTime.utc(2026, 12, 10, 9, 0, 7),
              ],
            ],
          );
        },
      );

      test(
        'when two windows of Ruddr\'s come to the front at once at 09:00:01, '
        'then it\'s collected once then, and next at 09:00:04 (S784).',
        () async {
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 0, 1));
          await Future.wait([
            endpoints.account.readPlan(builder),
            endpoints.account.readPlan(builder),
          ]);

          expect(
            [
              world.cloud.askedAt('machineSignIn.collect'),
              world.clock.waiting,
            ],
            [
              [DateTime.utc(2026, 12, 10, 9, 0, 1)],
              [
                DateTime.utc(2026, 12, 10, 9, 0, 4),
                DateTime.utc(2026, 12, 10, 9, 15),
              ],
            ],
          );
        },
      );

      test(
        'when the cloud fails its collect at 09:00:03, and answers from then on, '
        'then it\'s collected at 09:00:18, then every 3 s again (S784).',
        () async {
          world.cloud.failing.add('machineSignIn.collect');
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 4));
          world.cloud.failing.clear();
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 24));

          expect(world.cloud.askedAt('machineSignIn.collect'), [
            DateTime.utc(2026, 12, 10, 9, 0, 3),
            DateTime.utc(2026, 12, 10, 9, 0, 18),
            DateTime.utc(2026, 12, 10, 9, 0, 21),
            DateTime.utc(2026, 12, 10, 9, 0, 24),
          ]);
        },
      );

      test(
        'when the server stops at 09:00:10, starts again on its data folder, and 5 minutes pass, '
        'then the cloud is collected no more, as it starts signed out.',
        () async {
          await world.passesUntil(DateTime.utc(2026, 12, 10, 9, 0, 10));
          await world.account.close();
          await world.serverStarts(dataFolder: world.dataFolder);
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 5, 10));
          final stands = await untilDone(
            world.account.watch().first,
            'where it stands',
          );

          expect(
            [
              stands.stage,
              world.cloud.askedAt('machineSignIn.collect').last,
              world.clock.waiting,
            ],
            [
              RuddrAccountStage.signedOut,
              DateTime.utc(2026, 12, 10, 9, 0, 9),
              isEmpty,
            ],
          );
        },
      );

      group('when the app cancels it, and a minute passes,', () {
        late RuddrAccount read;

        setUp(() async {
          await endpoints.account.cancelSignIn(builder);
          read = await world.appReads(RuddrAccountStage.signedOut);
          world.clock.moveTo(DateTime.utc(2026, 12, 10, 9, 1));
        });

        test('then the app reads it signed out, and no file is kept.', () {
          expect(
            [read.stage, File(world.file).existsSync()],
            [RuddrAccountStage.signedOut, false],
          );
        });

        test('then the cloud is asked no collect after its start.', () {
          expect(world.cloud.calls, ['machineSignIn.start']);
        });
      });
    });

    group(
      'Given the server signed in at 09:00:03 to an account holding Anywhere, signed up with you@example.com, with credential credential-of-devbox,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..email = 'you@example.com';
          world.appWatches(endpoints.account.watch(builder));
          await world.signsIn(
            () => endpoints.account.signIn(builder),
            credential: 'credential-of-devbox',
            account: account,
          );
        });

        test(
          'when a day passes, '
          'then the server asks what the account holds, which the app reads until 14 days from then, and its plan after it (S419).',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.seen.last.until == DateTime.utc(2026, 12, 25, 9, 0, 3),
              what: 'the renewal',
            );
            await world.serverWaitsFor(DateTime.utc(2026, 12, 12, 9, 0, 3));

            expect(
              [
                world.seen.last.plan,
                ...world.cloud.calls.skip(world.cloud.calls.length - 2),
              ],
              ['anywhere', 'machine.account', 'machine.plan'],
            );
          },
        );

        test(
          'when a day passes, the account\'s email changed to new@example.com since, '
          'then the app reads new@example.com (L389).',
          () async {
            world.cloud.email = 'new@example.com';
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.seen.last.until == DateTime.utc(2026, 12, 25, 9, 0, 3),
              what: 'the renewal',
            );

            expect(world.seen.last.email, 'new@example.com');
          },
        );

        group('when a day passes with the account holding nothing,', () {
          late RuddrAccount read;

          setUp(() async {
            world.cloud.holding = null;
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () => world.seen.last.plan == null,
              what: 'Anywhere to go',
            );
            await world.account.written;
            read = world.seen.last;
          });

          test('then the app reads it signed in, with no plan.', () {
            expect(
              [read.stage, read.account, read.plan, read.until],
              [RuddrAccountStage.signedIn, account, null, null],
            );
          });

          test('then the app reads it with you@example.com still (S678).', () {
            expect(read.email, 'you@example.com');
          });

          test('then its file keeps nothing the account holds.', () {
            expect(
              jsonDecode(File(world.file).readAsStringSync())['holds'],
              isNull,
            );
          });
        });

        group(
          'when a day passes with the cloud refusing its credential, as no machine\'s,',
          () {
            setUp(() async {
              world.cloud.refusesCredentials = true;
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
              await world.appReads(RuddrAccountStage.signedOut);
            });

            test(
              'then the app reads it signed out, and its file is gone (S418 answer 2).',
              () {
                expect(File(world.file).existsSync(), isFalse);
              },
            );
          },
        );

        group(
          'when the cloud can\'t be reached at the day\'s renewal, and is back an hour on,',
          () {
            setUp(() async {
              world.cloud.reachable = false;
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
              await until(
                () => world.clock.waiting.contains(
                  DateTime.utc(2026, 12, 11, 10, 0, 3),
                ),
                what: 'the server to try again an hour on',
              );
              world.cloud.reachable = true;
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 10, 0, 3));
              await until(
                () =>
                    world.seen.last.until ==
                    DateTime.utc(2026, 12, 25, 10, 0, 3),
                what: 'the renewal',
              );
              await world.serverWaitsBetween(
                DateTime.utc(2026, 12, 11, 10, 0, 3),
                DateTime.utc(2026, 12, 25, 10, 0, 3),
              );
            });

            test(
              'then the server renewed it at that hour, which the app reads until 14 days from then (S418 answer 4).',
              () {
                expect(
                  world.cloud.calls.where(
                    (call) => call == 'machine.account',
                  ),
                  hasLength(3),
                );
              },
            );

            test(
              'then the next renewal is due a day after the one that went through (S418 answer 4).',
              () {
                expect(
                  world.clock.waiting,
                  contains(DateTime.utc(2026, 12, 12, 10, 0, 3)),
                );
              },
            );
          },
        );

        group(
          'when the cloud can\'t be reached from then on, and 14 days pass,',
          () {
            late RuddrAccount read;

            setUp(() async {
              world.cloud.reachable = false;
              world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
              await until(
                () => world.seen.last.plan == null,
                what: 'Anywhere to go',
              );
              await world.account.written;
              read = world.seen.last;
            });

            test(
              'then the app reads it signed in, with no plan, as Anywhere ended.',
              () {
                expect(
                  [read.stage, read.plan, read.until],
                  [RuddrAccountStage.signedIn, null, null],
                );
              },
            );

            test(
              'then the app reads it with you@example.com still (S678).',
              () {
                expect(read.email, 'you@example.com');
              },
            );

            test('then its file keeps nothing the account holds.', () {
              expect(
                jsonDecode(File(world.file).readAsStringSync())['holds'],
                isNull,
              );
            });
          },
        );

        group(
          'when the cloud holds the day\'s renewal unanswered past Anywhere\'s end, 14 days on,',
          () {
            late RuddrAccount read;

            setUp(() async {
              final held = world.cloud.renewalsHeld = Completer<void>();
              addTearDown(held.complete);
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
              await until(
                () =>
                    world.cloud.calls
                        .where((call) => call == 'machine.account')
                        .length ==
                    2,
                what: 'the day\'s renewal to reach the cloud',
              );
              world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
              await until(
                () => world.seen.last.plan == null,
                what: 'Anywhere to go',
              );
              await world.account.written;
              read = world.seen.last;
            });

            test(
              'then the app reads it signed in, with no plan, as Anywhere ended.',
              () {
                expect(
                  [read.stage, read.plan, read.until],
                  [RuddrAccountStage.signedIn, null, null],
                );
              },
            );
          },
        );

        group(
          'when the cloud holds the day\'s renewal unanswered, and meanwhile the app signs out and in again, the browser finishing it with credential credential-of-devbox-again,',
          () {
            late RuddrAccount read;

            setUp(() async {
              final held = world.cloud.renewalsHeld = Completer<void>();
              addTearDown(held.complete);
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
              await until(
                () =>
                    world.cloud.calls
                        .where((call) => call == 'machine.account')
                        .length ==
                    2,
                what: 'the day\'s renewal to reach the cloud',
              );
              world.cloud.renewalsHeld = null;
              await endpoints.account.signOut(builder);
              await world.appReads(RuddrAccountStage.signedOut);
              await world.signsIn(
                () => endpoints.account.signIn(builder),
                credential: 'credential-of-devbox-again',
                account: account,
              );
              read = world.seen.last;
            });

            test(
              'then the server asks what the new sign-in\'s account holds right after, with its credential, which the app reads until 14 days on.',
              () {
                expect(
                  [world.cloud.credentials.last, read.plan, read.until],
                  [
                    'credential-of-devbox-again',
                    'anywhere',
                    DateTime.utc(2026, 12, 25, 9, 0, 6),
                  ],
                );
              },
            );
          },
        );

        group(
          'when the app signs out, and the cloud answers 400 with its credential in the body,',
          () {
            setUp(() async {
              world.cloud.failure = (
                status: HttpStatus.badRequest,
                body: 'credential-of-devbox',
              );
              await endpoints.account.signOut(builder);
              await world.appReads(RuddrAccountStage.signedOut);
            });

            test(
              'then the server\'s log says the cloud answered 400, and never holds the credential.',
              () {
                expect(
                  [
                    world.said.contains(
                      'Ruddr\'s cloud couldn\'t be told of the sign-out (the '
                      'cloud answered 400): the machine forgets its sign-in '
                      'all the same',
                    ),
                    world.said.any(
                      (line) => line.contains('credential-of-devbox'),
                    ),
                  ],
                  [true, false],
                );
              },
            );
          },
        );

        group('when the app signs out,', () {
          late RuddrAccount read;

          setUp(() async {
            await endpoints.account.signOut(builder);
            read = await world.appReads(RuddrAccountStage.signedOut);
          });

          test(
            'then the cloud was asked to sign out, with its credential.',
            () {
              expect(
                [world.cloud.calls.last, world.cloud.credentials.last],
                ['machine.signOut', 'credential-of-devbox'],
              );
            },
          );

          test('then the app reads it signed out, and its file is gone.', () {
            expect(
              [read.stage, File(world.file).existsSync()],
              [RuddrAccountStage.signedOut, false],
            );
          });
        });

        group('when the app signs out with the cloud unreachable,', () {
          late RuddrAccount read;

          setUp(() async {
            world.cloud.reachable = false;
            await endpoints.account.signOut(builder);
            read = await world.appReads(RuddrAccountStage.signedOut);
          });

          test('then the app reads it signed out, and its file is gone.', () {
            expect(
              [read.stage, File(world.file).existsSync()],
              [RuddrAccountStage.signedOut, false],
            );
          });
        });

        group('when the server stops, and starts again on its data folder,', () {
          late RuddrAccount read;

          setUp(() async {
            await world.account.close();
            world.seen.clear();
            await world.serverStarts(dataFolder: world.dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            read = await world.appReads(RuddrAccountStage.signedIn);
          });

          test(
            'then the app reads it signed in to the same account, on Anywhere, until the same time.',
            () {
              expect(
                [read.account, read.plan, read.until],
                [account, 'anywhere', DateTime.utc(2026, 12, 24, 9, 0, 3)],
              );
            },
          );
        });

        group(
          'when the cloud can\'t be reached from then on, and the server starts again on its data folder 13 days on,',
          () {
            late RuddrAccount read;

            setUp(() async {
              await world.account.close();
              world.cloud.reachable = false;
              world.clock.moveTo(DateTime.utc(2026, 12, 23, 9, 0, 3));
              world.seen.clear();
              await world.serverStarts(dataFolder: world.dataFolder);
              world.appWatches(endpoints.account.watch(builder));
              await world.serverWaitsFor(DateTime.utc(2026, 12, 23, 10, 0, 3));
              read = await world.appReadsNow();
            });

            test(
              'then the app reads it on Anywhere still, with its email, until the same time.',
              () {
                expect(
                  [read.plan, read.email, read.until],
                  [
                    'anywhere',
                    'you@example.com',
                    DateTime.utc(2026, 12, 24, 9, 0, 3),
                  ],
                );
              },
            );
          },
        );

        test(
          'when the server stops, and starts again on its data folder 14 days on, with the cloud unreachable, '
          'then the app reads it signed in, with no plan, as Anywhere ended, with you@example.com still (S678).',
          () async {
            await world.account.close();
            world.cloud.reachable = false;
            world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
            world.seen.clear();
            await world.serverStarts(dataFolder: world.dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            final read = await world.appReads(RuddrAccountStage.signedIn);

            expect(
              [read.plan, read.until, read.email],
              [null, null, 'you@example.com'],
            );
          },
        );
      },
    );

    group(
      'Given Ruddr\'s cloud whose account holds a plan named team, one a later cloud sells, and signed up with you@example.com,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..planWord = 'team'
            ..email = 'you@example.com';
          world.appWatches(endpoints.account.watch(builder));
        });

        test(
          'when the app signs it in, and the browser finishes it, '
          'then the app reads it signed in, its plan unknown, with you@example.com.',
          () async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: account,
            );
            final read = world.seen.last;

            expect(
              [read.stage, read.account, read.plan, read.email],
              [
                RuddrAccountStage.signedIn,
                account,
                'unknown',
                'you@example.com',
              ],
            );
          },
        );
      },
    );

    group(
      'Given the file a server from before S576 kept of a machine signed in, a signed pass and its renewal 23 hours away in it, and its account holding Anywhere, signed up with you@example.com,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;
        late String dataFolder;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..email = 'you@example.com'
            ..knows(credential: 'credential-of-devbox', account: account);
          dataFolder = await keptBeforePlainAnswers(
            credential: 'credential-of-devbox',
            account: account,
            renewAt: DateTime.utc(2026, 12, 11, 8),
          );
        });

        group('when the server starts on it,', () {
          late RuddrAccount read;

          setUp(() async {
            await world.serverStarts(dataFolder: dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 9));
            read = await world.appReadsNow();
          });

          test(
            'then the app reads it signed in to the same account, on Anywhere, with its email, until 14 days on.',
            () {
              expect(
                [read.stage, read.account, read.plan, read.email, read.until],
                [
                  RuddrAccountStage.signedIn,
                  account,
                  'anywhere',
                  'you@example.com',
                  DateTime.utc(2026, 12, 24, 9),
                ],
              );
            },
          );

          test(
            'then the cloud was asked what the account holds, and its plan, and no sign-in.',
            () {
              expect(world.cloud.calls, ['machine.account', 'machine.plan']);
            },
          );
        });

        group('when the server starts on it with the cloud unreachable,', () {
          late RuddrAccount read;

          setUp(() async {
            world.cloud.reachable = false;
            await world.serverStarts(dataFolder: dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 10));
            read = await world.appReadsNow();
          });

          test(
            'then the app reads it signed in to the same account, with no plan.',
            () {
              expect(
                [read.stage, read.account, read.plan],
                [RuddrAccountStage.signedIn, account, null],
              );
            },
          );
        });
      },
    );

    group(
      'Given the file a server from before S678 kept of a machine signed in to an account that holds nothing, no email in it and its renewal 23 hours away, the account signed up with you@example.com,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;
        late String dataFolder;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          world.cloud
            ..holding = null
            ..email = 'you@example.com'
            ..knows(credential: 'credential-of-devbox', account: account);
          dataFolder = await keptBeforeEmailAlone(
            credential: 'credential-of-devbox',
            account: account,
            holds: null,
            renewAt: DateTime.utc(2026, 12, 11, 8),
          );
        });

        test(
          'when the server starts on it, '
          'then the app reads it signed in with no plan, with you@example.com, at once.',
          () async {
            await world.serverStarts(dataFolder: dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 9));
            final read = await world.appReadsNow();

            expect(
              [read.stage, read.plan, read.email],
              [RuddrAccountStage.signedIn, null, 'you@example.com'],
            );
          },
        );

        test(
          'when the server starts on it with the cloud unreachable, which is back an hour on, '
          'then the app reads it with you@example.com from that hour.',
          () async {
            world.cloud.reachable = false;
            await world.serverStarts(dataFolder: dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 10));
            world.cloud.reachable = true;
            world.clock.moveTo(DateTime.utc(2026, 12, 10, 10));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 10));
            final read = await world.appReadsNow();

            expect(read.email, 'you@example.com');
          },
        );
      },
    );

    group(
      'Given the file a server from before S678 kept of a machine signed in to an account holding Anywhere until 2026-12-24, signed up with you@example.com,',
      () {
        final account = UuidValue.fromString(
          '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
        );
        late AccountWorld world;
        late String dataFolder;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          world.cloud.knows(
            credential: 'credential-of-devbox',
            account: account,
          );
          dataFolder = await keptBeforeEmailAlone(
            credential: 'credential-of-devbox',
            account: account,
            holds: (
              plan: 'anywhere',
              email: 'you@example.com',
              until: DateTime.utc(2026, 12, 24),
            ),
            renewAt: DateTime.utc(2026, 12, 11, 8),
          );
        });

        test(
          'when the server starts on it with the cloud unreachable, '
          'then the app reads it on Anywhere until 2026-12-24, with you@example.com, as before.',
          () async {
            world.cloud.reachable = false;
            await world.serverStarts(dataFolder: dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            await world.serverWaitsFor(DateTime.utc(2026, 12, 10, 10));
            final read = await world.appReadsNow();

            expect(
              [read.plan, read.until, read.email],
              ['anywhere', DateTime.utc(2026, 12, 24), 'you@example.com'],
            );
          },
        );
      },
    );

    group(
      'Given the server signed in at 09:00:03 to an account signed up with you@example.com, with credential credential-of-devbox, the link the app was given kept,',
      () {
        late AccountWorld world;
        late String link;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud
            ..holding = MachinePlanName.anywhere
            ..email = 'you@example.com';
          world.appWatches(endpoints.account.watch(builder));
          await world.signsIn(
            () async => link = await endpoints.account.signIn(builder),
            credential: 'credential-of-devbox',
            account: UuidValue.fromString(
              '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
            ),
          );
        });

        group('when a day passes for its renewal, and the app signs out,', () {
          setUp(() async {
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.seen.last.until == DateTime.utc(2026, 12, 25, 9, 0, 3),
              what: 'the renewal',
            );
            await endpoints.account.signOut(builder);
            await world.appReads(RuddrAccountStage.signedOut);
          });

          test(
            'then neither the server\'s log nor what the app read holds the credential, nor the sign-in\'s secret.',
            () {
              final read = [
                link,
                ...world.said,
                for (final account in world.seen) jsonEncode(account.toJson()),
              ].join('\n');

              expect(
                [
                  world.said,
                  read.contains('credential-of-devbox'),
                  read.contains(StandInCloud.secret),
                ],
                [isNotEmpty, false, false],
              );
            },
          );

          test('then the server\'s log never holds the account\'s email.', () {
            expect(
              [
                world.said.isNotEmpty,
                world.seen.any((read) => read.email == 'you@example.com'),
                world.said.any((line) => line.contains('you@example.com')),
              ],
              [true, true, false],
            );
          });
        });
      },
    );

    group(
      'Given a machine whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
        });

        test(
          'when its server signs in from one data folder, then from a fresh one, '
          'then both sign-ins name the same machine id.',
          () async {
            await world.serverStarts();
            await endpoints.account.signIn(builder);
            await endpoints.account.cancelSignIn(builder);
            await world.serverStarts();
            await endpoints.account.signIn(builder);

            expect(
              {for (final start in world.cloud.starts) start.machineId},
              {
                'c35dcd2957d62a1a980ff1fdb23a07db8d9bbc3340d3f65c23d9848f84006ad0',
              },
            );
          },
        );
      },
    );
  });
}
