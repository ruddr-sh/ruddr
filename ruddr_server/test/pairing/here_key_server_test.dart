@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../machine/support/installed_server.dart';
import '../machine/support/stand_in_installs.dart';

/// What takes no token from this computer takes the key of the account Ruddr
/// runs in (S956; SPEC §15): the compiled server as it's installed, its calls
/// from 127.0.0.1, which every account of a computer shares, with the key it
/// wrote in its data folder, which another account can't read, and without.
void main() {
  group('Given Ruddr installed, its server running, and no app paired,', () {
    late InstalledServer server;

    setUpAll(() async {
      final world = await InstallWorld.make();
      server = await InstalledServer.start(world, await dataFolderIn(world));
      await server.untilSaid('localhost links reach this machine');
    });

    test(
      'when its key is looked at, '
      'then its file is yours alone.',
      () {
        final mode = FileStat.statSync('${server.folder}/here.key').mode;

        expect((mode & 0x1ff).toRadixString(8), '600');
      },
    );

    test(
      'when another account\'s app asks for the free pairing, with no key, '
      'then it is refused, told whose it is and what to do.',
      () async {
        final refusal = await _refusalOf(
          () => server.client().pairing.claimWithKeys(
            DevicePlatform.linux,
            null,
          ),
        );

        expect(refusal, _notYours);
      },
    );

    test(
      'when an app from before the key watches its pairing, '
      'then it is told that your click can pair it, never that the pairing is free.',
      () async {
        final state = await untilDone(
          server.client().pairing.watch(null).first,
          'where the app stands',
        );

        expect(
          (state.stand, state.pairsHere),
          (PairingStand.held, true),
        );
      },
    );

    test(
      'when an app that pairs by the key watches its pairing, '
      'then it is told that the pairing is free.',
      () async {
        final state = await untilDone(
          server.client().pairing.watch(null, byKey: true).first,
          'where the app stands',
        );

        expect(state.stand, PairingStand.open);
      },
    );
  });

  group('Given Ruddr installed, its server running, and your app paired,', () {
    late InstalledServer server;
    late String token;

    setUpAll(() async {
      final world = await InstallWorld.make();
      server = await InstalledServer.start(world, await dataFolderIn(world));
      await server.untilSaid('localhost links reach this machine');
      token =
          (await server
                  .client(key: server.hereKey)
                  .pairing
                  .claimWithKeys(DevicePlatform.linux, null))
              .token;
    });

    Future<PairingStand?> yourAppStands() async =>
        await _standsOf(server, token);

    test(
      'when another account\'s app asks to be paired in its place, with no key, '
      'then it is refused, and your app stays paired.',
      () async {
        final refusal = await _refusalOf(
          () => server.client().pairing.claimInstead(DevicePlatform.linux),
        );

        expect(
          (refusal, await yourAppStands()),
          (
            _notYours,
            PairingStand.paired,
          ),
        );
      },
    );

    test(
      'when another account resets the pairing, with a key of its own making, '
      'then it is refused, and your app stays paired.',
      () async {
        final refusal = await _refusalOf(
          () => server.client(key: 'a' * 43).pairing.reset(),
        );

        expect(
          (refusal, await yourAppStands()),
          (
            _notYours,
            PairingStand.paired,
          ),
        );
      },
    );

    test(
      'when another account asks for your savings, with no key, '
      'then it is refused.',
      () async {
        final refusal = await _refusalOf(
          () => server.client().ruddr.savings(7),
        );

        expect(refusal, _notYours);
      },
    );

    test(
      'when another account asks for the answers you reported, with no key, '
      'then it is refused.',
      () async {
        final refusal = await _refusalOf(
          () => server.client().reportedAnswers.list(onlyNew: false),
        );

        expect(refusal, _notYours);
      },
    );

    test(
      'when you ask for your savings in your own terminal, with the key, '
      'then they are given.',
      () async {
        final savings = await server
            .client(key: server.hereKey)
            .ruddr
            .savings(7);

        expect(savings, isNotEmpty);
      },
    );

    test(
      'when your phone pairs by the code your app shows, with no key, '
      'then it is paired.',
      () async {
        // Its code ends as your app stops showing it.
        final shown = StreamIterator(
          server.client(key: token).pairing.pairPhone(),
        );
        addTearDown(shown.cancel);
        await untilDone(shown.moveNext(), 'the code your app shows');

        final claimed = await server.client().pairing.claimWithKeys(
          DevicePlatform.android,
          shown.current.code!.code,
        );

        expect(claimed.token, isNotEmpty);
      },
    );
  });

  group(
    'Given Ruddr installed, its server started again since your app was paired,',
    () {
      late InstalledServer server;
      late String token;
      late String before;

      setUpAll(() async {
        final world = await InstallWorld.make();
        final folder = await dataFolderIn(world);
        final first = await InstalledServer.start(world, folder);
        await first.untilSaid('localhost links reach this machine');
        before = first.hereKey;
        token =
            (await first
                    .client(key: before)
                    .pairing
                    .claimWithKeys(DevicePlatform.linux, null))
                .token;
        await first.stop();
        server = await InstalledServer.start(world, folder);
        await server.untilSaid('localhost links reach this machine');
      });

      test(
        'when your app, paired already, watches its pairing, '
        'then it stands paired, no key asked of it.',
        () async {
          final stands = await _standsOf(server, token);

          expect(stands, PairingStand.paired);
        },
      );

      test(
        'when someone who has the key of the start before asks to be paired, '
        'then they are refused.',
        () async {
          final refusal = await _refusalOf(
            () => server
                .client(key: before)
                .pairing
                .claimInstead(DevicePlatform.linux),
          );

          expect(refusal, _notYours);
        },
      );
    },
  );

  group(
    'Given Ruddr installed, and an app paired with it before you put Ruddr in again,',
    () {
      late InstalledServer server;
      late String before;

      setUpAll(() async {
        final world = await InstallWorld.make();
        server = await InstalledServer.start(world, await dataFolderIn(world));
        await server.untilSaid('localhost links reach this machine');
        before =
            (await server
                    .client(key: server.hereKey)
                    .pairing
                    .claimWithKeys(DevicePlatform.linux, null))
                .token;
      });

      group('when you press Pair this app, which sends the key,', () {
        late PairingStand? stands;
        late PairingStand? beforeStands;

        setUpAll(() async {
          final paired = await server
              .client(key: server.hereKey)
              .pairing
              .claimInstead(DevicePlatform.linux);
          stands = await _standsOf(server, paired.token);
          beforeStands = await _standsOf(server, before);
        });

        test('then this app is paired.', () {
          expect(stands, PairingStand.paired);
        });

        test('then the app from before is paired no more.', () {
          expect(beforeStands, PairingStand.held);
        });
      });
    },
  );

  test(
    'Given Ruddr installed, and your app paired with it, '
    'when you reset the pairing in your own terminal, which sends the key, '
    'then your app is unpaired, its pairing free again.',
    () async {
      final world = await InstallWorld.make();
      final server = await InstalledServer.start(
        world,
        await dataFolderIn(world),
      );
      await server.untilSaid('localhost links reach this machine');
      final yours = server.client(key: server.hereKey);
      final paired = await yours.pairing.claimWithKeys(
        DevicePlatform.linux,
        null,
      );

      await yours.pairing.reset();

      final stands = await _standsOf(server, paired.token);
      expect(stands, PairingStand.open);
    },
  );
}

/// How a call from this computer without its account's key is refused.
const _notYours =
    'only the account that Ruddr runs in can do this. If this is that '
    'account, update Ruddr\'s app and try again';

/// The words [call] is refused in; fails where it isn't.
Future<String> _refusalOf(Future<Object?> Function() call) async {
  try {
    await call();
  } on AgentException catch (refusal) {
    return refusal.message;
  }
  throw TestFailure('It wasn\'t refused.');
}

/// Where [server] says the app that holds [token] stands.
Future<PairingStand?> _standsOf(InstalledServer server, String token) async {
  final states = server.client(key: token).pairing.watch(null, byKey: true);
  return (await untilDone(states.first, 'where the app stands')).stand;
}
