@Tags(['here'])
@Timeout(Duration(minutes: 4))
library;

import 'package:ruddr_pass/ruddr_pass.dart' show Plan;
import 'package:ruddr_server/src/pairing/anywhere_endpoint.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../account/support/account_world.dart';
import '../hc/support/waits.dart';
import 'support/anywhere_phones.dart';
import 'support/iroh_relays.dart';

/// Anywhere's endpoint follows the machine's pass (S479; anywhere.md, The
/// relays; payments.md: "An ended plan stops those, never the desk"), in
/// the test's own process, on this machine's iroh library: the machine's
/// account against a stand-in cloud on a clock the test moves
/// (AccountWorld), the endpoint following it, each stream it admits
/// passed on to a listener that echoes, and phones of the test's own
/// dialling it directly on loopback.
void main() {
  final account = UuidValue.fromString(
    '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  );

  group(
    'Given the machine signed in, its account holding Anywhere, so it keeps a pass, Anywhere\'s endpoint following it, and a phone connected to it, its stream echoed,',
    () {
      late AccountWorld world;
      late StringBuffer said;
      late PhoneConnection connection;

      setUpAll(() async {
        world = await AccountWorld.make(
          machineId: '5d41402abc4b2a76b9719d911017c592',
        );
        await world.serverStarts();
        world.cloud.holding = Plan.anywhere;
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
        'when its next renewal answers no pass, as its account holds nothing then,',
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
            'then the endpoint closes, the phone\'s connection with it, as the machine keeps no pass with Anywhere.',
            () {
              expect(
                [closed, closureLog],
                [
                  isNotEmpty,
                  contains(
                    'Anywhere\'s endpoint closed: this machine keeps no pass with Anywhere',
                  ),
                ],
              );
            },
          );

          group('and the renewal after it answers a pass again,', () {
            late Object? echoed;

            setUpAll(() async {
              world.cloud.holding = Plan.anywhere;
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
    'Given the machine signed in, its account holding Anywhere, so it keeps a pass, a relay whose gate denies every key, and Anywhere\'s endpoint following the account, dialing that relay,',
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
        world.cloud.holding = Plan.anywhere;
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
          await until(
            () => anywhereBound.allMatches('$said').length == 2,
            what: 'the endpoint to bind again, direct',
          );
          asksAfterRebind = gate.asksAbout(endpoint.key.id);
          denialAndBindLog = '$said'.split('\n');
        });

        test('then the gate was asked about this server\'s key.', () {
          expect(asksAtDenial, greaterThan(0));
        });

        test(
          'then the endpoint says it runs direct, its relays dialed again at the next pass, and binds again.',
          () {
            final denial = denialAndBindLog.indexWhere(
              (line) => line.contains(
                'it runs direct, its relays dialed again at the next pass',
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

            group('and the next pass comes, with another end,', () {
              late int asksAtPass;

              setUpAll(() async {
                await world.nextWait();
                await until(
                  () => '$said'.contains('a new pass came'),
                  what: 'the endpoint to take the new pass',
                );
                await until(
                  () => gate.asksAbout(endpoint.key.id) > asksAfter,
                  what: 'the gate to be asked about the server\'s key again',
                );
                asksAtPass = gate.asksAbout(endpoint.key.id);
              });

              test(
                'then the endpoint dials its relay again, the gate asked about its key once more.',
                () {
                  expect(asksAtPass, greaterThan(asksAfter));
                },
              );
            });
          },
        );
      });
    },
  );
}
