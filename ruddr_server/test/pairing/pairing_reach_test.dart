@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import '../support/proxy_stand_in.dart';

/// What goes without a token (S446; SPEC §15), against the compiled server:
/// `ruddr.identify`, the pairing's watch and a claim with a code, from
/// anywhere; from this machine alone, the open claim, a reset and
/// savings. A call through the tailnet's `tailscale serve`, which adds
/// `X-Forwarded-For` and `X-Forwarded-Host`, is never this machine's, nor
/// is one through a proxy that adds `Forwarded`.
void main() {
  group(
    'Given the server, its open claim free, tailscale serve in front of it, and a proxy that adds Forwarded alone,',
    () {
      late StartedServer server;
      late ProxyStandIn tailnet;
      late ProxyStandIn forwarded;

      setUpAll(() async {
        // No Codex: the server never runs this machine's for its models,
        // which would write its journal in the scratch home.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        server = await StartedServer.start(
          environment: {'RUDDR_CODEX': '${noCodex.path}/codex'},
        );
        addTearDown(server.stop);
        tailnet = await ProxyStandIn.tailscaleServe(server.port);
        addTearDown(tailnet.close);
        forwarded = await ProxyStandIn.forwarded(server.port);
        addTearDown(forwarded.close);
      });

      /// A client with no token, to the server through [port].
      Client keyless(int port) {
        final client = Client('http://127.0.0.1:$port/');
        addTearDown(client.close);
        return client;
      }

      test(
        'when an app with no token asks identify from this machine, '
        'then the server names itself ruddr.',
        () async {
          final name = await keyless(server.port).ruddr.identify();

          expect(name, 'ruddr');
        },
      );

      test(
        'when an app with no token asks identify through the tailnet, '
        'then the server names itself ruddr.',
        () async {
          final name = await keyless(tailnet.port).ruddr.identify();

          expect(name, 'ruddr');
        },
      );

      test(
        'when a desktop app with no token watches its pairing from this machine, '
        'then it stands open.',
        () async {
          final state = await keyless(server.port).pairing.watch(null).first;

          expect(state.stand, PairingStand.open);
        },
      );

      test(
        'when a desktop app with no token watches its pairing through the tailnet, '
        'then it stands held, the open claim being this machine\'s alone.',
        () async {
          final state = await keyless(tailnet.port).pairing.watch(null).first;

          expect(state.stand, PairingStand.held);
        },
      );

      test(
        'when an app with no token claims with no code through the tailnet, '
        'then it is refused, as it pairs with a code from there.',
        () async {
          final refusal = await refusalOf(
            () => keyless(
              tailnet.port,
            ).pairing.claim(DevicePlatform.windows, null),
          );

          expect(
            refusal,
            'an app pairs with no code on this machine alone: pair with the '
            'code a paired app shows',
          );
        },
      );

      test(
        'when a reset carries no token through the tailnet, '
        'then it is refused, as yours from this machine or a paired app.',
        () async {
          final refusal = await refusalOf(
            () => keyless(tailnet.port).pairing.reset(),
          );

          expect(
            refusal,
            'a reset is yours, from this machine\'s terminal or a paired app',
          );
        },
      );

      test(
        'when savings carry no token from this machine, '
        'then they are read.',
        () async {
          final read = await keyless(server.port).ruddr.savings(7);

          expect(read, contains(': where things stand '));
        },
      );

      test(
        'when savings carry no token through the tailnet, '
        'then they are refused, as read on this machine or with a token.',
        () async {
          final refusal = await refusalOf(
            () => keyless(tailnet.port).ruddr.savings(7),
          );

          expect(refusal, 'savings are read on this machine, or with a token');
        },
      );

      test(
        'when savings carry no token through the proxy that adds Forwarded, '
        'then they are refused, as read on this machine or with a token.',
        () async {
          final refusal = await refusalOf(
            () => keyless(forwarded.port).ruddr.savings(7),
          );

          expect(refusal, 'savings are read on this machine, or with a token');
        },
      );
    },
  );

  group(
    'Given the server with your desktop app paired from this machine, and tailscale serve in front of it,',
    () {
      late StartedServer server;
      late ProxyStandIn tailnet;
      late Client app;

      setUpAll(() async {
        // No Codex: the server never runs this machine's for its models,
        // which would write its journal in the scratch home.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        server = await StartedServer.start(
          environment: {'RUDDR_CODEX': '${noCodex.path}/codex'},
        );
        addTearDown(server.stop);
        tailnet = await ProxyStandIn.tailscaleServe(server.port);
        addTearDown(tailnet.close);
        app = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(app.close);
      });

      test(
        'when a phone with no token claims through the tailnet with a code your app made, '
        'then its watch through the tailnet says it stands paired.',
        () async {
          final code = (await app.pairing.code()).code;
          final phone = Client('http://127.0.0.1:${tailnet.port}/');
          addTearDown(phone.close);
          phone.authKeyProvider = PairedKey(
            await phone.pairing.claim(DevicePlatform.android, code),
          );

          final state = await phone.pairing.watch('phone-target').first;

          expect(state.stand, PairingStand.paired);
        },
      );
    },
  );
}

/// The words the server refused [call] with as unauthorized; a failure
/// for any other end.
Future<String> refusalOf(Future<Object?> Function() call) async {
  try {
    await call();
  } on AgentException catch (error) {
    if (error.kind == AgentErrorKind.unauthorized) return error.message;
    rethrow;
  }
  throw StateError('the server took the call');
}
