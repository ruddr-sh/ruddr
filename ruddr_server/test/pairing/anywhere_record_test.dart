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

/// What ruddr.sh keeps of the machine for Anywhere, its keys (S480;
/// anywhere.md, What ruddr.sh does): the machine's account against a
/// stand-in cloud on a clock the test moves (AccountWorld), the pairing on
/// the test's database, and Anywhere's record following both, with the
/// server's EndpointId of the test's own. Each key is 32 bytes of one
/// value, so its hex reads as that byte 32 times.
void main() {
  final account = UuidValue.fromString(
    '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  );
  final server = endpointIdOf(List.filled(32, 0x5e));
  final phoneA = endpointIdOf(List.filled(32, 0xa1));
  final phoneB = endpointIdOf(List.filled(32, 0xb2));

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
    /// EndpointId [server], following its account and [pairing]; closed
    /// as the test ends.
    void recordFollows(AccountWorld world, Pairing pairing) {
      final record =
          AnywhereRecord(
            account: world.account,
            server: server,
            phones: pairing.phoneEndpointIds,
          )..follow(
            accountWatch: world.account.watch(),
            pairings: pairing.pairingsMoved,
          );
      addTearDown(record.close);
    }

    /// A phone's claim, naming [endpointId], of a code your app made.
    Future<void> phoneClaims(Pairing pairing, String endpointId) async {
      final qr = await pairing.makeCode();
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
  });
}
