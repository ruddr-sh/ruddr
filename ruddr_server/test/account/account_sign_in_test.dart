import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_pass/ruddr_pass.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/account_world.dart';
import 'support/passes.dart';
import 'support/stand_in_cloud.dart';

/// This machine signed in to its Ruddr account through its owner's browser,
/// and the pass it keeps (S418; payments.md, Signing in and the pass;
/// payments/p3 A): the server asks Ruddr's cloud for a sign-in, gives the
/// app its link, and collects it until the browser finished it, with no
/// port opened; it keeps the credential and the pass in a file readable by
/// you alone, renews the pass right after and each day, keeps it while it
/// checks, and forgets both as it signs out. Through the account's
/// endpoints, against a stand-in cloud on a clock the test moves, each pass
/// checked against the test's own key pair.
void main() {
  withServerpod('This machine\'s Ruddr account', (builder, endpoints) {
    group(
      'Given the server signed out, on a machine whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592, named devbox, and Ruddr\'s cloud whose account holds Anywhere,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts(name: 'devbox');
          world.cloud.holding = Plan.anywhere;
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
              read = await world.appReads(RuddrAccountStage.signedIn);
              await world.serverWaitsFor(DateTime.utc(2026, 12, 11, 9, 0, 6));
            });

            test(
              'then the app reads it signed in to that account, on Anywhere, until 14 days from the second collect.',
              () {
                expect(
                  [read.account, read.plan, read.until],
                  [account, 'anywhere', DateTime.utc(2026, 12, 24, 9, 0, 6)],
                );
              },
            );

            test(
              'then the app reads it with no email, as its pass names none (L389).',
              () {
                expect(read.email, isNull);
              },
            );

            test(
              'then the cloud was asked to collect twice, then to renew the pass at once, and to read its plan (S419).',
              () {
                expect(world.cloud.calls, [
                  'machineSignIn.start',
                  'machineSignIn.collect',
                  'machineSignIn.collect',
                  'machine.renewPass',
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
      'Given the server signed out, and Ruddr\'s cloud whose account holds Anywhere, its passes naming you@example.com,',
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
            ..holding = Plan.anywhere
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

    group('Given a sign-in under way, started at 09:00,', () {
      late AccountWorld world;

      setUp(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = Plan.anywhere;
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
      'Given the server signed in at 09:00:03 to an account holding Anywhere, with credential credential-of-devbox,',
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
          world.cloud.holding = Plan.anywhere;
          world.appWatches(endpoints.account.watch(builder));
          await world.signsIn(
            () => endpoints.account.signIn(builder),
            credential: 'credential-of-devbox',
            account: account,
          );
        });

        test(
          'when a day passes, '
          'then the server renews the pass, which the app reads until 14 days from then, and reads its plan after it (S419).',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.seen.last.until == DateTime.utc(2026, 12, 25, 9, 0, 3),
              what: 'the renewed pass',
            );
            await world.serverWaitsFor(DateTime.utc(2026, 12, 12, 9, 0, 3));

            expect(
              [
                world.seen.last.plan,
                ...world.cloud.calls.skip(world.cloud.calls.length - 2),
              ],
              ['anywhere', 'machine.renewPass', 'machine.plan'],
            );
          },
        );

        test(
          'when a day passes, the cloud\'s passes now naming you@example.com, '
          'then the app reads the renewed pass\'s email, you@example.com (L389).',
          () async {
            world.cloud.email = 'you@example.com';
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () =>
                  world.seen.last.until == DateTime.utc(2026, 12, 25, 9, 0, 3),
              what: 'the renewed pass',
            );

            expect(world.seen.last.email, 'you@example.com');
          },
        );

        group('when a day passes with the account holding nothing,', () {
          late RuddrAccount read;

          setUp(() async {
            world.cloud.holding = null;
            world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
            await until(
              () => world.seen.last.plan == null,
              what: 'the pass to go',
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

          test('then its file keeps no pass.', () {
            expect(
              jsonDecode(File(world.file).readAsStringSync())['pass'],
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
                what: 'the renewed pass',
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
                    (call) => call == 'machine.renewPass',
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
                what: 'the pass to go',
              );
              await world.account.written;
              read = world.seen.last;
            });

            test(
              'then the app reads it signed in, with no plan, as its pass ended.',
              () {
                expect(
                  [read.stage, read.plan, read.until],
                  [RuddrAccountStage.signedIn, null, null],
                );
              },
            );

            test('then its file keeps no pass.', () {
              expect(
                jsonDecode(File(world.file).readAsStringSync())['pass'],
                isNull,
              );
            });
          },
        );

        group(
          'when the cloud holds the day\'s renewal unanswered past the pass\'s end, 14 days on,',
          () {
            late RuddrAccount read;

            setUp(() async {
              final held = world.cloud.renewalsHeld = Completer<void>();
              addTearDown(held.complete);
              world.clock.moveTo(DateTime.utc(2026, 12, 11, 9, 0, 3));
              await until(
                () =>
                    world.cloud.calls
                        .where((call) => call == 'machine.renewPass')
                        .length ==
                    2,
                what: 'the day\'s renewal to reach the cloud',
              );
              world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
              await until(
                () => world.seen.last.plan == null,
                what: 'the pass to go',
              );
              await world.account.written;
              read = world.seen.last;
            });

            test(
              'then the app reads it signed in, with no plan, as its pass ended.',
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
                        .where((call) => call == 'machine.renewPass')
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
              'then the server renews the new sign-in\'s pass right after, with its credential, which the app reads until 14 days on.',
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
          'when the server stops, its file\'s pass swapped for one naming desk until 14 days on, as the cloud signed before it stopped selling Desk (go-to-market/p1 A), and starts again on its data folder,',
          () {
            late RuddrAccount read;

            setUp(() async {
              await world.account.close();
              final kept =
                  jsonDecode(File(world.file).readAsStringSync())
                      as Map<String, dynamic>;
              kept['pass'] = passNaming(
                world.key,
                plan: 'desk',
                account: account.uuid,
                machine: world.cloud.starts.single.machineId,
                issuedAt: DateTime.utc(2026, 12, 10, 9, 0, 3),
                endsAt: DateTime.utc(2026, 12, 24, 9, 0, 3),
              );
              File(world.file).writeAsStringSync(jsonEncode(kept));
              world.seen.clear();
              await world.serverStarts(dataFolder: world.dataFolder);
              world.appWatches(endpoints.account.watch(builder));
              read = await world.appReads(RuddrAccountStage.signedIn);
            });

            test(
              'then the app reads it signed in to the same account, with no plan, as that pass isn\'t kept.',
              () {
                expect(
                  [read.account, read.plan, read.until],
                  [account, null, null],
                );
              },
            );

            test(
              'then the server\'s log says that pass was refused as malformed.',
              () {
                expect(
                  world.said,
                  contains('a pass was refused, and isn\'t kept: malformed'),
                );
              },
            );
          },
        );

        test(
          'when the server stops, and starts again on its data folder 14 days on, with the cloud unreachable, '
          'then the app reads it signed in, with no plan, as its pass ended.',
          () async {
            await world.account.close();
            world.cloud.reachable = false;
            world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
            world.seen.clear();
            await world.serverStarts(dataFolder: world.dataFolder);
            world.appWatches(endpoints.account.watch(builder));
            final read = await world.appReads(RuddrAccountStage.signedIn);

            expect([read.plan, read.until], [null, null]);
          },
        );
      },
    );

    group(
      'Given Ruddr\'s cloud whose account holds Anywhere, its passes signed by a key the server doesn\'t know,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.anywhere;
          world.cloud.signer = PassSigningKey.generate(id: 'another-key');
          world.appWatches(endpoints.account.watch(builder));
        });

        group('when the app signs it in, and the browser finishes it,', () {
          late RuddrAccount read;

          setUp(() async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: UuidValue.fromString(
                '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
              ),
            );
            read = world.seen.last;
          });

          test('then the app reads it signed in, with no plan.', () {
            expect([read.plan, read.until], [null, null]);
          });

          test('then its file keeps no pass.', () {
            expect(
              jsonDecode(File(world.file).readAsStringSync())['pass'],
              isNull,
            );
          });
        });
      },
    );

    group(
      'Given Ruddr\'s cloud whose account holds Anywhere, its passes naming another machine,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.anywhere;
          world.cloud.passMachine = 'another-machines-id';
          world.appWatches(endpoints.account.watch(builder));
        });

        group('when the app signs it in, and the browser finishes it,', () {
          late RuddrAccount read;

          setUp(() async {
            await world.signsIn(
              () => endpoints.account.signIn(builder),
              credential: 'credential-of-devbox',
              account: UuidValue.fromString(
                '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
              ),
            );
            read = world.seen.last;
          });

          test('then the app reads it signed in, with no plan.', () {
            expect([read.plan, read.until], [null, null]);
          });

          test('then its file keeps no pass.', () {
            expect(
              jsonDecode(File(world.file).readAsStringSync())['pass'],
              isNull,
            );
          });
        });
      },
    );

    group(
      'Given Ruddr\'s cloud whose account holds Anywhere, its passes naming another account than the one signed in to (S418 answer 2),',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.anywhere;
          world.cloud.passAccount = 'a3c9e5f1-7b2d-4e6a-8c0f-1d3b5a7c9e2f';
          world.appWatches(endpoints.account.watch(builder));
        });

        group(
          'when the app signs it in, and the browser finishes it for account 0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13,',
          () {
            late RuddrAccount read;

            setUp(() async {
              await world.signsIn(
                () => endpoints.account.signIn(builder),
                credential: 'credential-of-devbox',
                account: UuidValue.fromString(
                  '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
                ),
              );
              read = world.seen.last;
            });

            test(
              'then the app reads it signed in to that account, with no plan.',
              () {
                expect(
                  [read.account, read.plan, read.until],
                  [
                    UuidValue.fromString(
                      '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
                    ),
                    null,
                    null,
                  ],
                );
              },
            );

            test('then its file keeps no pass.', () {
              expect(
                jsonDecode(File(world.file).readAsStringSync())['pass'],
                isNull,
              );
            });
          },
        );
      },
    );

    group(
      'Given the server signed in at 09:00:03 with credential credential-of-devbox, the link the app was given kept,',
      () {
        late AccountWorld world;
        late String link;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = Plan.anywhere;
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
              what: 'the renewed pass',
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
