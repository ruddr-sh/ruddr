@Tags(['server'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/anywhere_server.dart';
import '../support/iroh.dart';
import '../support/local_servers.dart';
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// The phone's calls and streams through Anywhere reach Ruddr's server
/// through its own endpoint and its pipe into the Wi-Fi listener (S479;
/// A332; anywhere.md, *How the two meet*): the server the app's tests
/// start, signed in with a pass holding Anywhere, and a phone of the
/// test's own on this machine's iroh library, dialling the server's
/// endpoint directly on loopback.
void main() {
  late ScratchCore core;

  setUpAll(() async {
    // The group's own setUpAll calls the server, before any setUp.
    reachLoopback();
    core = await ScratchCore.start();
    addTearDown(core.stop);
  });

  group(
    "Given Ruddr's server signed in with a pass holding Anywhere, its Wi-Fi listener and Anywhere's endpoint on, and a code of its Pair a phone,",
    () {
      late StartedServer server;
      late wire.PairingQr qr;
      late ({String id, AnywhereAt at}) anywhere;

      setUpAll(() async {
        server = await StartedServer.start(
          core: core,
          environment: await anywhereEnvironment(),
          files: await signedInWithAnywhere(),
        );
        addTearDown(server.stop);
        await until(
          () => server.output.contains(anywhereBound),
          what: "the server's endpoint to bind",
        );
        anywhere = anywhereSaid(server.output);
        final desktop = ClientApi.at(
          Uri.parse('http://localhost:${server.port}/'),
        );
        addTearDown(() => desktop.client.close());
        await pairAsDesktop(desktop);
        // Its panel stays open while the phone pairs: closed, it ends the
        // code it shows.
        final shown = Completer<wire.PairingQr>();
        final panel = desktop.pairPhone().listen((event) {
          if (event?.code case final code? when !shown.isCompleted) {
            shown.complete(code);
          }
        });
        addTearDown(panel.cancel);
        qr = await shown.future.timeout(const Duration(minutes: 1));
      });

      test(
        'when a phone that paired with it on the Wi-Fi by that code, away from the Wi-Fi and the tailnet, keeping where Anywhere reaches the server directly, asks for its changes and watches the machine at once, '
        "then both answer through the server's endpoint and its pipe to the Wi-Fi listener.",
        () async {
          final (code, port, key, endpointId, at) = (
            qr.code.replaceAll('-', ''),
            qr.port!,
            qr.key!,
            qr.endpointId!,
            anywhere.at,
          );

          final answered = await pairedThenAway(
            code: code,
            port: port,
            key: key,
            endpointId: endpointId,
            at: at,
          );

          expect(answered, (asked: true, heard: wire.MachineEventKind.reading));
        },
      );
    },
  );
}

/// What a phone hears through Anywhere once it paired with the server on
/// its Wi-Fi, at 127.0.0.1's [port], by [code], [key] and [endpointId],
/// then went away from it, keeping where Anywhere reaches the server,
/// [at]: whether its changes came, and what its watch of the machine heard
/// first, asked at once. In an isolate of its own, as the phone's app runs
/// in one: its https stands before the isolate's first WebSocket.
Future<({bool asked, wire.MachineEventKind heard})> pairedThenAway({
  required String code,
  required int port,
  required String key,
  required String endpointId,
  required AnywhereAt at,
}) => Isolate.run(() async {
  final [gone] = await freePorts(1);
  final home = MemoryTokens();
  final homeWays = await PhoneWays.start(
    keep: home,
    built: Uri.parse('http://127.0.0.1:$gone/'),
  );
  final homeApi = ClientApi.local(homeWays.server);
  final homeBackend = ServerBackend(homeApi);
  try {
    await homeBackend.startPairing(
      keep: home,
      platform: TargetPlatform.android,
      phone: true,
      ways: homeWays,
    );
    await homeBackend.pairOnWiFi(
      PairingQr(
        addresses: const ['127.0.0.1'],
        port: port,
        code: code,
        key: key,
        name: 'Studio-PC',
        endpointId: endpointId,
      ),
    );
  } finally {
    homeApi.client.close();
  }
  final away = MemoryTokens(
    await home.read(),
    PairedPc(
      addresses: const ['127.0.0.1'],
      port: gone,
      key: key,
      name: 'Studio-PC',
      endpointId: endpointId,
    ),
    home.key,
  )..anywhere = (server: endpointId, at: at);
  final ways = await PhoneWays.start(
    keep: away,
    built: null,
    anywhere: irohAnywhere(keep: away, ruddrSh: 'http://127.0.0.1:$gone/'),
  );
  final api = ClientApi.local(ways.server)..pairedTokenLoading = away.read();
  try {
    final (_, event) = await (api.changes(), api.watchMachine().first).wait;
    // Its changes came, whatever build the server names.
    return (asked: true, heard: event.kind);
  } finally {
    api.client.close();
  }
});
