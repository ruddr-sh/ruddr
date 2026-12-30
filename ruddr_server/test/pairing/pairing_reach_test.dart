@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart' show shownQr;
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
            ).pairing.claimWithKeys(DevicePlatform.windows, null),
          );

          expect(
            refusal,
            'enter the code $yourPc shows',
          );
        },
      );

      test(
        'when a desktop app asks to be paired in another\'s place through the tailnet, '
        'then it is refused, as only its server\'s own computer takes that (A537).',
        () async {
          final refusal = await refusalOf(
            () => keyless(
              tailnet.port,
            ).pairing.claimInstead(DevicePlatform.windows),
          );

          expect(
            refusal,
            'an app is paired in another\'s place on its server\'s own '
            'computer alone',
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
            'only a terminal on $yourPc or a paired app can reset pairing',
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

          expect(
            refusal,
            'savings can be read only on $yourPc, or with a token',
          );
        },
      );

      test(
        'when savings carry no token through the proxy that adds Forwarded, '
        'then they are refused, as read on this machine or with a token.',
        () async {
          final refusal = await refusalOf(
            () => keyless(forwarded.port).ruddr.savings(7),
          );

          expect(
            refusal,
            'savings can be read only on $yourPc, or with a token',
          );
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
          final qr = await shownQr(server, await server.appToken);
          final phone = Client('http://127.0.0.1:${tailnet.port}/');
          addTearDown(phone.close);
          phone.authKeyProvider = PairedKey(
            (await phone.pairing.claimWithKeys(
              DevicePlatform.android,
              qr.code,
            )).token,
          );

          final state = await phone.pairing.watch('phone-target').first;

          expect(state.stand, PairingStand.paired);
        },
      );

      test(
        'when a desktop app with no token watches its pairing from this machine, '
        'then it is told the pairing is held, and that it can be paired in its place (A537).',
        () async {
          final desktop = Client('http://127.0.0.1:${server.port}/');
          addTearDown(desktop.close);

          final state = await untilDone(
            desktop.pairing.watch(null).first,
            'the desktop app to be told where it stands',
          );

          expect((state.stand, state.pairsHere), (PairingStand.held, true));
        },
      );

      test(
        'when a desktop app with no token watches its pairing through the tailnet, '
        'then it is told the pairing is held, and that it can\'t be paired in its place (A537).',
        () async {
          final desktop = Client('http://127.0.0.1:${tailnet.port}/');
          addTearDown(desktop.close);

          final state = await untilDone(
            desktop.pairing.watch(null).first,
            'the desktop app to be told where it stands',
          );

          expect((state.stand, state.pairsHere), (PairingStand.held, false));
        },
      );

      test(
        'when a phone\'s app asks to be paired in its place from this machine, '
        'then it is refused, a phone pairing by its code alone (A537).',
        () async {
          final phone = Client('http://127.0.0.1:${server.port}/');
          addTearDown(phone.close);

          final refusal = await refusalOf(
            () => phone.pairing.claimInstead(DevicePlatform.android),
          );

          expect(
            refusal,
            'an app is paired in another\'s place on its server\'s own '
            'computer alone',
          );
        },
      );
    },
  );

  group(
    'Given the server with your desktop app paired from this machine, and Ruddr put in again there, its app holding no token,',
    () {
      late StartedServer server;
      late Client again;

      setUpAll(() async {
        // No Codex, as above.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        server = await StartedServer.start(
          environment: {'RUDDR_CODEX': '${noCodex.path}/codex'},
        );
        addTearDown(server.stop);
        await server.appToken;
        again = Client('http://127.0.0.1:${server.port}/');
        addTearDown(again.close);
      });

      group(
        'when that app is paired in its place, with the secret "of-this-app" (A537),',
        () {
          late String token;
          late PairingState state;

          setUpAll(() async {
            token = (await again.pairing.claimInstead(
              DevicePlatform.windows,
              secret: 'of-this-app',
            )).token;
            again.authKeyProvider = PairedKey(token);
            state = await untilDone(
              again.pairing.watch(null).first,
              'the app to be told where it stands',
            );
          });

          test('then its watch says it stands paired.', () {
            expect(state.stand, PairingStand.paired);
          });

          test('then the server\'s log says it was paired so.', () {
            expect(
              server.output,
              contains(
                'paired a windows app (open), in the place of the one paired '
                'before it',
              ),
            );
          });

          test(
            'then the server\'s log names neither its token nor its secret.',
            () {
              expect(
                server.output,
                allOf(isNot(contains(token)), isNot(contains('of-this-app'))),
              );
            },
          );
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
