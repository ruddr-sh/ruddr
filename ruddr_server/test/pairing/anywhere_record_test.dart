import 'dart:async';

import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/anywhere_record.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../account/support/account_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/shown_code.dart';

/// What ruddr.sh keeps of the machine for Anywhere, its keys and its home
/// relay (S480, S633; anywhere.md, What ruddr.sh does): the machine's
/// account against a stand-in cloud on a clock the test moves
/// (AccountWorld), the pairing on the test's database, and Anywhere's
/// record following both, and the home relays the test gives as Anywhere's
/// endpoint would, with the server's EndpointId of the test's own. Each key
/// is 32 bytes of one value, so its hex reads as that byte 32 times.
void main() {
  final account = UuidValue.fromString(
    '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  );
  final server = endpointIdOf(List.filled(32, 0x5e));
  final phoneA = endpointIdOf(List.filled(32, 0xa1));
  final phoneB = endpointIdOf(List.filled(32, 0xb2));
  const relayOne = 'https://relay-one.example/';
  const relayTwo = 'https://relay-two.example/';

  withServerpod('Anywhere\'s record', (sessionBuilder, endpoints) {
    /// The pairing on the test's database.
    Pairing pairingHere() =>
        Pairing(withSession: <T>(action) => action(sessionBuilder.build()));

    /// A world whose machine is signed in, the browser finishing it as
    /// the cloud gives `credential-of-devbox`.
    Future<AccountWorld> signedIn({required MachinePlanName? holding}) async {
      final world = await AccountWorld.make(
        machineId: '5d41402abc4b2a76b9719d911017c592',
      );
      await world.serverStarts();
      world.cloud.holding = holding;
      world.appWatches(world.account.watch());
      await world.signsIn(
        () => world.account.signIn(),
        credential: 'credential-of-devbox',
        account: account,
      );
      return world;
    }

    /// Anywhere's record of [world]'s machine, with the server's
    /// EndpointId [server], following its account, [pairing], and the home
    /// relays [relays] gives, as Anywhere's endpoint takes them; told
    /// [keysTaken] as ruddr.sh takes its keys. It runs on the world's
    /// clock, its lines among what the world said, and is closed as the
    /// test ends.
    AnywhereRecord recordFollows(
      AccountWorld world,
      Pairing pairing, {
      Stream<String> relays = const Stream.empty(),
      void Function()? keysTaken,
    }) {
      final record =
          AnywhereRecord(
              account: world.account,
              server: server,
              phones: pairing.phoneEndpointIds,
              keysTaken: keysTaken,
              log: world.said.add,
              timer: world.clock.timer,
            )
            ..follow(
              accountWatch: world.account.watch(),
              pairings: pairing.pairingsMoved,
            )
            ..followRelays(relays);
      addTearDown(record.close);
      return record;
    }

    /// Waits until the record said, [count] times in all, that ruddr.sh
    /// didn't take [what], and timed its next try.
    Future<void> recordMissed(AccountWorld world, String what, int count) =>
        until(
          () =>
              world.said
                  .where(
                    (line) => line.startsWith('ruddr.sh didn\'t take $what:'),
                  )
                  .length ==
              count,
          what: 'the record to say ruddr.sh didn\'t take $what, $count times',
        );

    /// The home relays [world]'s cloud was asked to take, those it failed
    /// among them.
    int relaysAsked(AccountWorld world) => world.cloud.calls
        .where((call) => call == 'machine.setHomeRelay')
        .length;

    /// A phone's claim, naming [endpointId], of a code your app made.
    Future<void> phoneClaims(Pairing pairing, String endpointId) async {
      final qr = await codeShown(pairing);
      await pairing.claim(
        DevicePlatform.android,
        code: qr.code,
        deviceEndpointId: endpointId,
      );
    }

    /// Waits until [world]'s cloud took [count] sets of keys.
    Future<void> keysTaken(AccountWorld world, int count) => until(
      () => world.cloud.keys.length == count,
      what: 'ruddr.sh to take $count sets of keys',
    );

    String hex(int byte) => byte.toRadixString(16) * 32;

    group(
      'Given the machine signed in, with no phone paired, and Anywhere\'s record following it and its pairings, its first keys taken,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          pairing = pairingHere();
          recordFollows(world, pairing);
          await keysTaken(world, 1);
        });

        test(
          'when a phone claims a code your app made, naming its EndpointId, '
          'then ruddr.sh takes the keys as they then stand: the server\'s, and that phone\'s, in hex.',
          () async {
            await phoneClaims(pairing, phoneA);
            await keysTaken(world, 2);

            final taken = world.cloud.keys.last;

            expect(
              [taken.server, taken.phones],
              [
                hex(0x5e),
                [hex(0xa1)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, a phone paired naming its EndpointId, and Anywhere\'s record following it and its pairings, its first keys taken,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          pairing = pairingHere();
          await phoneClaims(pairing, phoneA);
          recordFollows(world, pairing);
          await keysTaken(world, 1);
        });

        test(
          'when you reset pairing, '
          'then ruddr.sh takes the keys as they then stand: the server\'s alone.',
          () async {
            await pairing.reset();
            await keysTaken(world, 2);

            final taken = world.cloud.keys.last;

            expect([taken.server, taken.phones], [hex(0x5e), <String>[]]);
          },
        );
      },
    );

    group(
      'Given the machine signed out, a phone paired naming its EndpointId, and Anywhere\'s record following it and its pairings,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.cloud.holding = MachinePlanName.anywhere;
          world.appWatches(world.account.watch());
          pairing = pairingHere();
          await phoneClaims(pairing, phoneA);
          recordFollows(world, pairing);
        });

        test(
          'when the machine signs in, '
          'then ruddr.sh takes the keys as they stand then, as a sign-in replaced its record there.',
          () async {
            await world.signsIn(
              () => world.account.signIn(),
              credential: 'credential-of-devbox',
              account: account,
            );
            await keysTaken(world, 1);

            final taken = world.cloud.keys.single;

            expect(
              [taken.server, taken.phones],
              [
                hex(0x5e),
                [hex(0xa1)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, and a phone paired naming its EndpointId, as the server stops,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          pairing = pairingHere();
          await phoneClaims(pairing, phoneA);
          await world.account.close();
        });

        test(
          'when the server starts again on its data folder, and Anywhere\'s record follows it, '
          'then ruddr.sh takes the keys as they stand.',
          () async {
            await world.serverStarts(dataFolder: world.dataFolder);
            recordFollows(world, pairing);
            await keysTaken(world, 1);

            final taken = world.cloud.keys.single;

            expect(
              [taken.server, taken.phones],
              [
                hex(0x5e),
                [hex(0xa1)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, Anywhere\'s record following it and its pairings, its first keys taken, '
      'and a phone that claimed naming its EndpointId while ruddr.sh failed to take keys,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          pairing = pairingHere();
          recordFollows(world, pairing);
          await keysTaken(world, 1);
          world.cloud.failing.add('machine.setKeys');
          await phoneClaims(pairing, phoneA);
          await until(
            () => world.said.any(
              (line) => line.startsWith(
                'Ruddr\'s cloud couldn\'t be told its keys now',
              ),
            ),
            what: 'the server to say ruddr.sh failed to take the keys',
          );
        });

        test(
          'when ruddr.sh takes keys again, and a second phone claims, naming its EndpointId, '
          'then ruddr.sh takes the keys of both phones.',
          () async {
            world.cloud.failing.remove('machine.setKeys');
            await phoneClaims(pairing, phoneB);
            await keysTaken(world, 2);

            final taken = world.cloud.keys.last;

            expect(
              [taken.server, taken.phones],
              [
                hex(0x5e),
                [hex(0xa1), hex(0xb2)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, holding Anywhere, its record following it, its keys taken, '
      'and ruddr.sh out of reach as a relay it holds lets the server in,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          world.cloud.relays.add(relayOne);
          final relays = StreamController<String>.broadcast();
          addTearDown(relays.close);
          recordFollows(world, pairingHere(), relays: relays.stream);
          await keysTaken(world, 1);
          world.cloud.reachable = false;
          relays.add(relayOne);
          await recordMissed(world, 'its home relay', 1);
        });

        test(
          'when ruddr.sh is back, and the record\'s next try comes, '
          'then ruddr.sh takes that relay as the server\'s home relay.',
          () async {
            world.cloud.reachable = true;
            await world.nextWait();
            await until(
              () => world.cloud.homeRelays.isNotEmpty,
              what: 'ruddr.sh to take a home relay',
            );

            expect(world.cloud.homeRelays, [relayOne]);
          },
        );

        test(
          'when four of the record\'s tries come with ruddr.sh still out of reach, '
          'then each comes after the one before as the record\'s tries say, the last of them again after the third.',
          () async {
            final missed = [world.clock.now()];
            for (var tried = 1; tried <= 4; tried++) {
              await world.nextWait();
              missed.add(world.clock.now());
              await recordMissed(world, 'its home relay', tried + 1);
            }

            final apart = [
              for (var i = 1; i < missed.length; i++)
                missed[i].difference(missed[i - 1]),
            ];
            expect(apart, [...AnywhereRecord.tries, AnywhereRecord.tries.last]);
          },
        );
      },
    );

    group(
      'Given the machine signed in, holding Anywhere, its record following it, its keys taken, '
      'and ruddr.sh out of reach as a relay it holds lets the server in, then another it holds,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          world.cloud.relays.addAll([relayOne, relayTwo]);
          final relays = StreamController<String>.broadcast();
          addTearDown(relays.close);
          recordFollows(world, pairingHere(), relays: relays.stream);
          await keysTaken(world, 1);
          world.cloud.reachable = false;
          relays.add(relayOne);
          await recordMissed(world, 'its home relay', 1);
          relays.add(relayTwo);
          await until(
            () => relaysAsked(world) == 2,
            what: 'ruddr.sh to be asked the second relay',
          );
        });

        test(
          'when ruddr.sh is back, and the record\'s next try comes, '
          'then ruddr.sh takes the second relay alone as the server\'s home relay.',
          () async {
            world.cloud.reachable = true;
            await world.nextWait();
            await until(
              () => world.cloud.homeRelays.isNotEmpty,
              what: 'ruddr.sh to take a home relay',
            );

            expect(world.cloud.homeRelays, [relayTwo]);
          },
        );
      },
    );

    group(
      'Given the machine signed in, holding Anywhere, its record following it, its keys taken, '
      'and ruddr.sh out of reach as a relay it holds lets the server in, and the server stopped then,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          world.cloud.relays.add(relayOne);
          pairing = pairingHere();
          final relays = StreamController<String>.broadcast();
          addTearDown(relays.close);
          final record = recordFollows(world, pairing, relays: relays.stream);
          await keysTaken(world, 1);
          world.cloud.reachable = false;
          relays.add(relayOne);
          await recordMissed(world, 'its home relay', 1);
          await record.close();
          await world.account.close();
        });

        test(
          'when the server starts again on its data folder with ruddr.sh still out of reach, its record following it, '
          'and its endpoint let in by that relay once ruddr.sh takes its keys, '
          'and ruddr.sh is back at the record\'s next try, '
          'then ruddr.sh takes the keys again, and that relay as the server\'s home relay.',
          () async {
            await world.serverStarts(dataFolder: world.dataFolder);
            final relays = StreamController<String>.broadcast();
            addTearDown(relays.close);
            recordFollows(
              world,
              pairing,
              relays: relays.stream,
              keysTaken: () => relays.add(relayOne),
            );
            await recordMissed(world, 'its keys', 1);
            world.cloud.reachable = true;
            await world.nextWait();
            await until(
              () => world.cloud.homeRelays.isNotEmpty,
              what: 'ruddr.sh to take a home relay',
            );

            expect(
              [world.cloud.keys.length, world.cloud.homeRelays],
              [
                2,
                [relayOne],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, holding Anywhere, its record following it, its keys taken, '
      'and ruddr.sh failing to take a relay it holds as the relay lets the server in, '
      'and the account\'s plan ended at its next renewal, the record\'s try before it missed too, '
      'and ruddr.sh taking relays again,',
      () {
        late AccountWorld world;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          final renewal = world.clock.now().add(world.account.renewEvery);
          world.cloud.relays.add(relayOne);
          final relays = StreamController<String>.broadcast();
          addTearDown(relays.close);
          recordFollows(world, pairingHere(), relays: relays.stream);
          await keysTaken(world, 1);
          world.cloud.failing.add('machine.setHomeRelay');
          relays.add(relayOne);
          await recordMissed(world, 'its home relay', 1);
          world.cloud.holding = null;
          world.clock.moveTo(renewal);
          await world.appReadsWhen(
            (read) => read.plan == null,
            what: 'the app to read the plan ended',
          );
          await recordMissed(world, 'its home relay', 2);
          world.cloud.failing.remove('machine.setHomeRelay');
        });

        test(
          'when the record\'s next try comes, and it times the one after, '
          'then ruddr.sh is asked no relay, as the account holds no Anywhere.',
          () async {
            final asked = relaysAsked(world);
            await world.nextWait();
            final tried = world.clock.now();
            await world.serverWaitsBetween(
              tried,
              tried.add(AnywhereRecord.tries.last * 2),
            );

            expect(
              [relaysAsked(world) - asked, world.cloud.homeRelays],
              [0, isEmpty],
            );
          },
        );
      },
    );
  });
}
