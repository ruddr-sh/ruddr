@Tags(['here'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/anywhere_endpoint.dart';
import 'package:ruddr_server/src/pairing/anywhere_record.dart';
import 'package:ruddr_server/src/pairing/endpoint_key.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../account/support/account_world.dart';
import '../hc/support/waits.dart';
import 'support/anywhere_phones.dart';
import 'support/iroh_relays.dart';

/// Anywhere's endpoint follows what the machine's account holds (S479, S576; anywhere.md, The
/// relays; payments.md: "An ended plan stops those, never the desk"), and
/// Anywhere's record tells ruddr.sh the endpoint's home relay (S480;
/// anywhere.md, What ruddr.sh does), in the test's own process, on this machine's iroh library: the machine's
/// account against a stand-in cloud on a clock the test moves
/// (AccountWorld), the endpoint following it, each stream it admits
/// passed on to a listener that echoes, and phones of the test's own
/// dialling it directly on loopback.
void main() {
  final account = UuidValue.fromString(
    '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  );

  group(
    'Given the machine signed in, its account holding Anywhere, Anywhere\'s endpoint following it, and a phone connected to it, its stream echoed,',
    () {
      late AccountWorld world;
      late StringBuffer said;
      late PhoneConnection connection;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        said = StringBuffer();
        await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: const [],
          said: said,
        );
        await until(
          () => '$said'.contains(anywhereBound),
          what: 'the endpoint to bind',
        );
        connection = await (await AnywherePhone.make()).dial(
          await anywhereSaid('$said'),
        );
        await echoOf(connection.port);
      });

      group(
        'when its account holds nothing at its next renewal,',
        () {
          late String closed;
          late String closureLog;

          setUpAll(() async {
            world.cloud.holding = null;
            await world.nextWait();
            closed = await untilDone(
              connection.closed,
              'the phone\'s connection to close',
            );
            await until(
              () => '$said'.contains('Anywhere\'s endpoint closed'),
              what: 'the endpoint to close',
            );
            closureLog = '$said';
          });

          test(
            'then the endpoint closes, the phone\'s connection with it, as the account holds no Anywhere.',
            () {
              expect(
                [closed, closureLog],
                [
                  isNotEmpty,
                  contains(
                    'Anywhere\'s endpoint closed: this machine\'s account holds no Anywhere',
                  ),
                ],
              );
            },
          );

          group('and holds Anywhere again at the renewal after it,', () {
            late Object? echoed;

            setUpAll(() async {
              world.cloud.holding = MachinePlanName.anywhere;
              await world.nextWait();
              await until(
                () => anywhereBound.allMatches('$said').length == 2,
                what: 'the endpoint to bind again',
              );
              final again = await (await AnywherePhone.make()).dial(
                await anywhereSaid('$said'),
              );
              echoed = await echoOf(
                again.port,
              ).then<Object?>((echo) => echo, onError: (Object error) => error);
            });

            test(
              'then the endpoint binds again, and a phone\'s stream is echoed.',
              () {
                expect(echoed, 'ping');
              },
            );
          });
        },
      );
    },
  );

  group(
    'Given the machine signed in at 09:00:03, its account holding Anywhere until December 24 at 09:00:03, Anywhere\'s endpoint following it, bound, and Ruddr\'s cloud unreachable since,',
    () {
      late AccountWorld world;
      late StringBuffer said;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        said = StringBuffer();
        await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: const [],
          said: said,
        );
        await until(
          () => '$said'.contains(anywhereBound),
          what: 'the endpoint to bind',
        );
        world.cloud.reachable = false;
      });

      group('when 13 days pass, and a phone dials it,', () {
        late String echoed;
        late String saidThen;

        setUpAll(() async {
          world.clock.moveTo(DateTime.utc(2026, 12, 23, 9, 0, 3));
          await world.serverWaitsFor(DateTime.utc(2026, 12, 23, 10, 0, 3));
          final phone = await (await AnywherePhone.make()).dial(
            await anywhereSaid('$said'),
          );
          echoed = await echoOf(phone.port);
          saidThen = '$said';
        });

        test('then its stream is echoed, the endpoint never closed.', () {
          expect(
            [echoed, saidThen],
            ['ping', isNot(contains('Anywhere\'s endpoint closed'))],
          );
        });

        group('and December 24 at 09:00:03 comes,', () {
          late String closureLog;

          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
            await until(
              () => '$said'.contains('Anywhere\'s endpoint closed'),
              what: 'the endpoint to close',
            );
            closureLog = '$said';
          });

          test('then the endpoint closes, as Anywhere ended.', () {
            expect(
              closureLog,
              contains(
                'Anywhere\'s endpoint closed: this machine\'s account holds no Anywhere',
              ),
            );
          });
        });
      });
    },
  );

  group(
    'Given the machine signed in at 09:00:03, its account holding Anywhere until December 24 at 09:00:03, its server stopped, and Ruddr\'s cloud unreachable since,',
    () {
      late AccountWorld world;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        await world.account.close();
        world.cloud.reachable = false;
      });

      group(
        'when the server starts again on its data folder 13 days on, Anywhere\'s endpoint following it, and a phone dials it,',
        () {
          late StringBuffer said;
          late PhoneConnection connection;
          late String echoed;

          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 12, 23, 9, 0, 3));
            await world.serverStarts(dataFolder: world.dataFolder);
            said = StringBuffer();
            await endpointFollowing(
              world.account.watch(),
              wifiPort: (await EchoListener.start()).port,
              admits: (_) async => true,
              relays: const [],
              said: said,
            );
            // The cloud was asked as it started, in vain: the next try is
            // an hour on.
            await world.serverWaitsFor(DateTime.utc(2026, 12, 23, 10, 0, 3));
            await until(
              () => '$said'.contains(anywhereBound),
              what: 'the endpoint to bind',
            );
            connection = await (await AnywherePhone.make()).dial(
              await anywhereSaid('$said'),
            );
            echoed = await echoOf(connection.port);
          });

          test('then its stream is echoed.', () {
            expect(echoed, 'ping');
          });

          group('and December 24 at 09:00:03 comes,', () {
            late String closed;
            late String closureLog;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 24, 9, 0, 3));
              closed = await untilDone(
                connection.closed,
                'the phone\'s connection to close',
              );
              await until(
                () => '$said'.contains('Anywhere\'s endpoint closed'),
                what: 'the endpoint to close',
              );
              closureLog = '$said';
            });

            test(
              'then the endpoint closes, the phone\'s connection with it, as Anywhere ended.',
              () {
                expect(
                  [closed, closureLog],
                  [
                    isNotEmpty,
                    contains(
                      'Anywhere\'s endpoint closed: this machine\'s account holds no Anywhere',
                    ),
                  ],
                );
              },
            );
          });
        },
      );
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, and Anywhere\'s endpoint following it, bound,',
    () {
      late AccountWorld world;
      late StringBuffer said;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        said = StringBuffer();
        await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: const [],
          said: said,
        );
        await until(
          () => '$said'.contains(anywhereBound),
          what: 'the endpoint to bind',
        );
      });

      group(
        'when its next renewal says the account holds a plan named team, one a later cloud sells,',
        () {
          late String closureLog;
          late RuddrAccount read;

          setUpAll(() async {
            world.cloud.planWord = 'team';
            await world.nextWait();
            await until(
              () => '$said'.contains('Anywhere\'s endpoint closed'),
              what: 'the endpoint to close',
            );
            closureLog = '$said';
            read = await world.appReadsNow();
          });

          test(
            'then the endpoint closes, as the account holds no Anywhere, and the machine stays signed in.',
            () {
              expect(
                [read.stage, read.plan, closureLog],
                [
                  RuddrAccountStage.signedIn,
                  'unknown',
                  contains(
                    'Anywhere\'s endpoint closed: this machine\'s account holds no Anywhere',
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the file a server from before S576 kept of a machine signed in, a signed pass and its renewal 23 hours away in it, and its account holding Anywhere,',
    () {
      late AccountWorld world;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        world.cloud
          ..holding = MachinePlanName.anywhere
          ..knows(credential: 'credential-of-devbox', account: account);
      });

      group(
        'when the server starts on it, Anywhere\'s endpoint following the account, and a phone dials it,',
        () {
          late String echoed;

          setUpAll(() async {
            await world.serverStarts(
              dataFolder: await keptBeforePlainAnswers(
                credential: 'credential-of-devbox',
                account: account,
                renewAt: DateTime.utc(2026, 12, 11, 8),
              ),
            );
            final said = StringBuffer();
            await endpointFollowing(
              world.account.watch(),
              wifiPort: (await EchoListener.start()).port,
              admits: (_) async => true,
              relays: const [],
              said: said,
            );
            await until(
              () => '$said'.contains(anywhereBound),
              what: 'the endpoint to bind',
            );
            final phone = await (await AnywherePhone.make()).dial(
              await anywhereSaid('$said'),
            );
            echoed = await echoOf(phone.port);
          });

          test('then its stream is echoed.', () {
            expect(echoed, 'ping');
          });
        },
      );
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, a relay whose gate denies every key, '
    'and Anywhere\'s endpoint following the account, dialing that relay once ruddr.sh took its keys from Anywhere\'s record, which follows them both,',
    () {
      late AccountWorld world;
      late StringBuffer said;
      late RelayGate gate;
      late LocalRelay relay;
      late AnywhereEndpoint endpoint;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        gate = await RelayGate.start(admits: false);
        relay = await LocalRelay.start(gate);
        said = StringBuffer();
        endpoint = await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: [relay.url],
          said: said,
        );
        recordFollowing(world, endpoint);
      });

      group('when the relay denies it,', () {
        late int asksAtDenial;
        late int asksAfterRebind;
        late List<String> denialAndBindLog;

        setUpAll(() async {
          await until(
            () => '$said'.contains('a relay refused this server'),
            what: 'the relay\'s denial',
          );
          asksAtDenial = gate.asksAbout(endpoint.key.id);
          await until(() {
            final lines = '$said'.split('\n');
            final denial = lines.indexWhere(
              (line) => line.contains('a relay refused this server'),
            );
            return lines.lastIndexWhere(
                  (line) => line.contains(anywhereBound),
                ) >
                denial;
          }, what: 'the endpoint to bind again, direct');
          asksAfterRebind = gate.asksAbout(endpoint.key.id);
          denialAndBindLog = '$said'.split('\n');
        });

        test('then the gate was asked about this server\'s key.', () {
          expect(asksAtDenial, greaterThan(0));
        });

        test(
          'then the endpoint says it runs direct, its relays dialed again at the next renewal, and binds again.',
          () {
            final denial = denialAndBindLog.indexWhere(
              (line) => line.contains(
                'it runs direct, its relays dialed again at the next renewal',
              ),
            );
            expect(
              [
                denial,
                denialAndBindLog.lastIndexWhere(
                  (line) => line.contains(anywhereBound),
                ),
              ],
              [isNonNegative, greaterThan(denial)],
            );
          },
        );

        group(
          'and another endpoint the gate denies dials the relay four times over,',
          () {
            late int asksAfter;

            setUpAll(() async {
              final other = await AnywherePhone.make(relays: [relay.url]);
              Future<void> askedAbout(int times) => until(
                () => gate.asksAbout(other.endpointId) >= times,
                what: 'the gate\'s ask $times about the other endpoint',
              );
              await askedAbout(4);
              asksAfter = gate.asksAbout(endpoint.key.id);
            });

            test(
              'then the gate isn\'t asked about this server\'s key again.',
              () {
                expect(asksAfter, asksAfterRebind);
              },
            );

            group(
              'and the next renewal says Anywhere holds, until another end,',
              () {
                late int asksAtRenewal;

                setUpAll(() async {
                  await world.nextWait();
                  await until(
                    () => '$said'.contains('ruddr.sh says Anywhere holds'),
                    what: 'the endpoint to take the renewal',
                  );
                  await until(
                    () => gate.asksAbout(endpoint.key.id) > asksAfter,
                    what: 'the gate to be asked about the server\'s key again',
                  );
                  asksAtRenewal = gate.asksAbout(endpoint.key.id);
                });

                test(
                  'then the endpoint dials its relay again, the gate asked about its key once more.',
                  () {
                    expect(asksAtRenewal, greaterThan(asksAfter));
                  },
                );
              },
            );
          },
        );
      });
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, a relay whose gate denies every key, '
    'and Anywhere\'s endpoint following the account, the relay\'s denial come and the endpoint bound again direct, Anywhere\'s record following them both,',
    () {
      late AccountWorld world;
      late StringBuffer said;
      late StreamController<void> claims;
      late List<Future<void>> taken;

      int bindsIn(String log) =>
          log.split('\n').where((line) => line.contains(anywhereBound)).length;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        final relay = await LocalRelay.start(
          await RelayGate.start(admits: false),
        );
        said = StringBuffer();
        final endpoint = await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: [relay.url],
          said: said,
        );
        claims = StreamController<void>();
        addTearDown(claims.close);
        taken = <Future<void>>[];
        recordFollowing(
          world,
          endpoint,
          pairings: claims.stream,
          taken: taken,
        );
        await until(() {
          final lines = '$said'.split('\n');
          final denial = lines.indexWhere(
            (line) => line.contains('a relay refused this server'),
          );
          return denial >= 0 &&
              lines.lastIndexWhere((line) => line.contains(anywhereBound)) >
                  denial;
        }, what: 'the relay\'s denial and the endpoint bound again, direct');
      });

      group(
        'when a phone is paired, and ruddr.sh takes the keys again before the next renewal,',
        () {
          late int bindsBefore;
          late int bindsAfter;

          setUpAll(() async {
            bindsBefore = bindsIn('$said');
            final asked = taken.length;
            claims.add(null);
            await until(
              () => taken.length > asked,
              what: 'ruddr.sh to take the keys again',
            );
            await untilDone(taken.last, 'the endpoint to take that in');
            bindsAfter = bindsIn('$said');
          });

          test(
            'then the endpoint binds no more, keeping what\'s connected direct and dialing no relay until the next renewal (S479).',
            () {
              expect(bindsAfter, bindsBefore);
            },
          );
        },
      );
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, a relay ruddr.sh holds as its own whose gate admits only the keys ruddr.sh holds, as ruddr.sh\'s gate, '
    'and ruddr.sh holding back the keys Anywhere\'s record tells it, Anywhere\'s endpoint following the account, with that relay, and the record following them both,',
    () {
      late AccountWorld world;
      late StringBuffer said;
      late LocalRelay relay;
      late Completer<void> keysHeld;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        keysHeld = world.cloud.keysHeld = Completer<void>();
        addTearDown(() {
          if (!keysHeld.isCompleted) keysHeld.complete();
        });
        relay = await LocalRelay.start(
          await RelayGate.admitting(
            (id) => world.cloud.keys.any(
              (keys) => keys.server == EndpointKey.hexOf(id),
            ),
          ),
        );
        world.cloud.relays.add(relay.url);
        said = StringBuffer();
        final endpoint = await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: [relay.url],
          said: said,
        );
        recordFollowing(world, endpoint);
        await until(
          () => world.cloud.keysAsked.isNotEmpty,
          what: 'the record to tell ruddr.sh the keys',
        );
      });

      group('when the endpoint binds while ruddr.sh holds its keys back,', () {
        late List<String> bound;

        setUpAll(() async {
          await until(
            () => '$said'.contains(anywhereBound),
            what: 'the endpoint to bind',
          );
          bound = [
            for (final line in '$said'.split('\n'))
              if (line.contains(anywhereBound)) line,
          ];
        });

        test('then it binds direct alone, dialing no relay.', () {
          expect(bound, [isNot(contains(relay.url))]);
        });

        group('and ruddr.sh takes the keys,', () {
          late List<String> told;
          late String saidThen;

          setUpAll(() async {
            keysHeld.complete();
            await until(
              () => world.cloud.homeRelays.isNotEmpty,
              what: 'ruddr.sh to take a home relay',
            );
            told = [...world.cloud.homeRelays];
            saidThen = '$said';
          });

          test(
            'then the endpoint dials its relay, which admits it, and ruddr.sh holds that relay as the machine\'s home relay.',
            () {
              expect(told, [relay.url]);
            },
          );

          test('then no relay refused the server.', () {
            expect(saidThen, isNot(contains('a relay refused this server')));
          });
        });
      });
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, a relay whose gate admits every key and which ruddr.sh holds as one of its own, '
    'and Anywhere\'s endpoint following the account, dialing that relay, and Anywhere\'s record following them both,',
    () {
      late AccountWorld world;
      late LocalRelay relay;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        relay = await LocalRelay.start(await RelayGate.start(admits: true));
        world.cloud.relays.add(relay.url);
        final endpoint = await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: [relay.url],
          said: StringBuffer(),
        );
        recordFollowing(world, endpoint);
      });

      group('when the endpoint takes that relay as its home,', () {
        late List<String> told;

        setUpAll(() async {
          await until(
            () => world.cloud.homeRelays.isNotEmpty,
            what: 'ruddr.sh to take a home relay',
          );
          told = [...world.cloud.homeRelays];
        });

        test('then ruddr.sh holds it as the machine\'s home relay.', () {
          expect(told, [relay.url]);
        });

        group('and your app signs the machine out, and in again,', () {
          late List<String> toldAgain;

          setUpAll(() async {
            await world.account.signOut();
            await world.signsIn(
              () => world.account.signIn(),
              credential: 'credential-of-devbox-again',
              account: account,
            );
            await until(
              () => world.cloud.homeRelays.length == 2,
              what: 'ruddr.sh to take the home relay again',
            );
            toldAgain = [...world.cloud.homeRelays];
          });

          test(
            'then ruddr.sh is told that home relay again, as the sign-in replaced its record there.',
            () {
              expect(toldAgain, [relay.url, relay.url]);
            },
          );
        });
      });
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, two relays whose gates admit every key and which ruddr.sh holds as its own, '
    'and Anywhere\'s endpoint following the account, dialing both, and Anywhere\'s record following them both,',
    () {
      late AccountWorld world;
      late Map<String, LocalRelay> relays;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        relays = {
          for (final relay in [
            await LocalRelay.start(await RelayGate.start(admits: true)),
            await LocalRelay.start(await RelayGate.start(admits: true)),
          ])
            relay.url: relay,
        };
        world.cloud.relays.addAll(relays.keys);
        final endpoint = await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: [...relays.keys],
          said: StringBuffer(),
        );
        recordFollowing(world, endpoint);
      });

      group('when the endpoint takes one as its home, and that relay stops,', () {
        late String first;
        late String other;
        late List<String> told;

        setUpAll(() async {
          await until(
            () => world.cloud.homeRelays.isNotEmpty,
            what: 'ruddr.sh to take a home relay',
          );
          first = world.cloud.homeRelays.first;
          other = relays.keys.singleWhere((url) => url != first);
          await relays[first]!.stop();
          // iroh takes another home relay about a minute after its own
          // went (S480's probe: 57 s).
          await until(
            () => world.cloud.homeRelays.length == 2,
            within: const Duration(minutes: 3),
            what: 'ruddr.sh to take the other relay',
          );
          told = [...world.cloud.homeRelays];
        });

        test(
          'then ruddr.sh holds the other relay as the machine\'s home relay, told after the first.',
          () {
            expect(told, [first, other]);
          },
        );
      });
    },
  );

  group(
    'Given the machine signed in, its account holding Anywhere, a relay whose gate admits every key, which ruddr.sh doesn\'t hold as its own, as before its relays are deployed, '
    'and Anywhere\'s endpoint following the account, dialing that relay, and Anywhere\'s record following them both,',
    () {
      late AccountWorld world;
      late LocalRelay relay;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = MachinePlanName.anywhere;
        world.appWatches(world.account.watch());
        await world.signsIn(
          () => world.account.signIn(),
          credential: 'credential-of-devbox',
          account: account,
        );
        relay = await LocalRelay.start(await RelayGate.start(admits: true));
        final endpoint = await endpointFollowing(
          world.account.watch(),
          wifiPort: (await EchoListener.start()).port,
          admits: (_) async => true,
          relays: [relay.url],
          said: StringBuffer(),
        );
        recordFollowing(world, endpoint);
      });

      group('when the endpoint takes that relay as its home,', () {
        setUpAll(() async {
          await until(
            () => world.said.any((line) => line.contains('holds no relay at')),
            what: 'the server to say ruddr.sh holds no such relay',
          );
        });

        test(
          'then ruddr.sh holds no home relay for the machine, and the server says it holds no relay there yet.',
          () {
            expect(
              [world.cloud.homeRelays, world.said],
              [
                isEmpty,
                contains(
                  'Ruddr\'s cloud holds no relay at ${relay.url} yet: it isn\'t told it',
                ),
              ],
            );
          },
        );
      });
    },
  );
}

/// Anywhere's record of [world]'s machine (S480), following its account,
/// the claims and resets [pairings] tells, none unless given, and
/// [endpoint]'s home relays, and telling [endpoint] as ruddr.sh takes its
/// keys, each tell's end in [taken] when given, with no phone paired;
/// closed as the test ends (mechanics only).
void recordFollowing(
  AccountWorld world,
  AnywhereEndpoint endpoint, {
  Stream<void> pairings = const Stream.empty(),
  List<Future<void>>? taken,
}) {
  final record =
      AnywhereRecord(
          account: world.account,
          server: endpoint.key.id,
          phones: () async => const [],
          keysTaken: () => (taken ?? []).add(endpoint.keysTaken()),
        )
        ..follow(accountWatch: world.account.watch(), pairings: pairings)
        ..followRelays(endpoint.homeRelays);
  addTearDown(record.close);
}
