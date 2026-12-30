@Tags(['server'])
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';

import '../support/iroh.dart' show until;
import '../support/local_servers.dart' show reachLoopback;
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// An app on its server's own computer can always pair, with no terminal
/// (A537; platform.md, *Answering as you*): the app's own pairing against
/// Ruddr's server, on a connection that loses the answer of its first claim,
/// beside another app, and in the place of the one before it.
void main() {
  late ScratchCore core;

  setUpAll(() async {
    reachLoopback();
    core = await ScratchCore.start();
    addTearDown(core.stop);
  });

  /// Ruddr's server with no app paired, stopped as its group ends.
  Future<StartedServer> serverWithNoApp() async {
    final server = await StartedServer.start(core: core);
    addTearDown(server.stop);
    return server;
  }

  /// The app on Linux, started over [api] with no token kept, ended as its
  /// group ends.
  Future<ServerBackend> appOver(ClientApi api) async {
    final app = ServerBackend(api);
    addTearDown(app.end);
    await app.startPairing(
      keep: MemoryTokens(),
      platform: TargetPlatform.linux,
      phone: false,
    );
    return app;
  }

  /// Done once [app] stands at [stand].
  Future<void> untilStands(ServerBackend app, AppPairing stand) =>
      until(() => app.pairing.value == stand, what: 'the app to be $stand');

  test(
    "Given Ruddr's server with no app paired, and an app on its computer whose claim pairs it, the answer lost on its way, "
    'when it has asked again, '
    'then it stands paired.',
    () async {
      final api = LosingApi(await serverWithNoApp(), loses: (claim) => claim());

      final app = await appOver(api);
      await untilStands(app, AppPairing.paired);

      expect((app.pairing.value, api.lost), (AppPairing.paired, 1));
    },
  );

  test(
    "Given Ruddr's server with no app paired, and an app on its computer whose claim is lost before it reaches it, "
    'when it has asked again, '
    'then it stands paired.',
    () async {
      final api = LosingApi(await serverWithNoApp(), loses: (_) async {});

      final app = await appOver(api);
      await untilStands(app, AppPairing.paired);

      expect((app.pairing.value, api.lost), (AppPairing.paired, 1));
    },
  );

  test(
    "Given Ruddr's server with no app paired, and an app on its computer that gives its claim up before its answer comes, "
    'when it has asked again, '
    'then it stands paired.',
    () async {
      final api = LosingApi(
        await serverWithNoApp(),
        loses: (claim) async => unawaited(claim()),
      );

      final app = await appOver(api);
      await untilStands(app, AppPairing.paired);

      expect((app.pairing.value, api.lost), (AppPairing.paired, 1));
    },
  );

  test(
    "Given Ruddr's server with no app paired, and an app on its computer whose claim pairs it, the answer lost as the server restarts, "
    'when it has asked again, '
    'then it stands paired.',
    () async {
      final server = await serverWithNoApp();
      final api = LosingApi(
        server,
        loses: (claim) async {
          await claim();
          await server.restart();
        },
      );

      final app = await appOver(api);
      await untilStands(app, AppPairing.paired);

      expect((app.pairing.value, api.lost), (AppPairing.paired, 1));
    },
  );

  test(
    "Given Ruddr's server with no app paired, "
    'when two apps on its computer start at once, '
    'then one stands paired, and the other is told that one holds the pairing.',
    () async {
      final server = await serverWithNoApp();

      final apps = await Future.wait([
        appOver(apiOf(server)),
        appOver(apiOf(server)),
      ]);
      await until(
        () => apps.every((app) => app.pairing.value != AppPairing.unknown),
        what: 'both apps to be told where they stand',
      );

      expect(
        apps.map((app) => app.pairing.value),
        unorderedEquals([AppPairing.paired, AppPairing.heldHere]),
      );
    },
  );

  group(
    "Given Ruddr's server with an app and a phone paired, and Ruddr put in again on its computer, its app holding no token,",
    () {
      late ServerBackend before;
      late ServerBackend again;
      late ClientApi phone;

      setUpAll(() async {
        final server = await serverWithNoApp();
        final first = apiOf(server);
        before = await appOver(first);
        await untilStands(before, AppPairing.paired);
        final panel = StreamIterator(first.client.pairing.pairPhone());
        addTearDown(panel.cancel);
        await panel.moveNext();
        final code = panel.current.code!.code;
        phone = apiOf(server);
        addTearDown(phone.client.close);
        phone.pairedToken = (await phone.claimPairing(
          wire.DevicePlatform.android,
          code,
        )).token;
        again = await appOver(apiOf(server));
        await untilStands(again, AppPairing.heldHere);
      });

      group('when Pair this app is pressed in it,', () {
        late wire.PairingState? phoneStands;

        setUpAll(() async {
          await again.pairThisApp();
          await untilStands(again, AppPairing.paired);
          await untilStands(before, AppPairing.heldHere);
          phoneStands = await phone
              .watchPairing(null)
              .first
              .timeout(const Duration(minutes: 1));
        });

        test('then it stands paired, and the app before it is told.', () {
          expect(
            (again.pairing.value, before.pairing.value),
            (AppPairing.paired, AppPairing.heldHere),
          );
        });

        test('then the phone stays paired.', () {
          expect(phoneStands?.stand, wire.PairingStand.paired);
        });
      });
    },
  );
}

/// The app's API to [server].
ClientApi apiOf(StartedServer server) =>
    ClientApi.at(Uri.parse('http://localhost:${server.port}/'));

/// The app's API to a server on a connection that loses its first claim's
/// answer: what [loses] does with that claim, sent or not, is all that comes
/// of it.
final class LosingApi extends ClientApi {
  LosingApi(StartedServer server, {required this.loses})
    : super.at(Uri.parse('http://localhost:${server.port}/'));

  final Future<void> Function(Future<void> Function() claim) loses;

  /// How many answers were lost.
  var lost = 0;

  @override
  Future<wire.PairingToken> claimPairing(
    wire.DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
    String? hereKey,
  }) async {
    Future<wire.PairingToken> claim() => super.claimPairing(
      platform,
      code,
      endpointId: endpointId,
      model: model,
      secret: secret,
      hereKey: hereKey,
    );
    if (lost > 0) return claim();
    lost++;
    await loses(claim);
    throw TimeoutException('no answer');
  }
}
