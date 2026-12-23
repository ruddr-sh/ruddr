@Tags(['here'])
@Timeout(Duration(minutes: 6))
library;

import 'package:iroh_quic/iroh_quic.dart' show EndpointAddr;
import 'package:ruddr_client/anywhere.dart' show closedAsNotAdmitted;
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import 'support/anywhere_phones.dart';
import 'support/unpaired_phones.dart';
import 'support/wifi_clients.dart';

/// Unpairing a phone through Anywhere (S574; phone.md, On your own Wi-Fi;
/// anywhere.md, How the two meet), on this machine's iroh library: the
/// compiled server signed in to an account that holds Anywhere, its Wi-Fi
/// listener behind its endpoint, and phones paired by your app's codes, each
/// naming its EndpointId, which dial the endpoint directly.
void main() {
  group(
    'Given the server on Anywhere, your desktop app paired with it, a Pixel 9 paired and connected through Anywhere, and an iPhone paired,',
    () {
      late StartedServer server;
      late EndpointAddr at;
      late String desktop;
      late String key;
      late AnywherePhone pixel;
      late PhoneConnection connection;
      late String token;
      late int iPhone;

      setUpAll(() async {
        server = await StartedServer.start(
          listeners: 2,
          files: signedInWithAnywhere(),
          environment: await anywhereEnvironment(),
        );
        addTearDown(server.stop);
        at = await anywhereAt(server);
        desktop = await server.appToken;
        key = await keyServedOn(server.wifiPort!);
        // Before the first stream, whose client every later one takes.
        pinStreams(server.wifiPort!, key);
      });

      setUp(() async {
        // Each test's own phones alone.
        await unpairEvery(server, desktop);
        pixel = await AnywherePhone.make();
        token = await pairAway(
          server,
          key,
          model: 'Pixel 9',
          endpointId: pixel.endpointId,
        );
        connection = await pixel.dial(at);
        pinStreams(connection.port, key);
        await pairAway(server, key, model: 'iPhone');
        iPhone = (await phonesOn(server, desktop)).last.id;
      });

      /// The failure of [call] through the Pixel 9's connection [through],
      /// with its token, or null when it went through.
      Future<Object?> failed(
        PhoneConnection through,
        Future<Object?> Function(Client client) call,
      ) => failureOf(() async {
        final client = wifiClient(through.port, key, token: token);
        try {
          return await call(client);
        } finally {
          client.close();
        }
      });

      group(
        'when the Pixel 9 asks for the list of your phones and to unpair the iPhone,',
        () {
          late List<Object?> refusals;
          late List<int> listed;

          setUp(() async {
            refusals = [
              await failed(
                connection,
                (client) => client.pairing.phones().first,
              ),
              await failed(
                connection,
                (client) => client.pairing.unpair(iPhone),
              ),
            ];
            listed = [
              for (final phone in await phonesOn(server, desktop)) phone.id,
            ];
          });

          test('then both are refused as never taken there.', () {
            expect(refusals, everyElement(isA<ServerpodClientForbidden>()));
          });

          test('then the iPhone is paired still.', () {
            expect(listed, contains(iPhone));
          });
        },
      );

      group('when the Pixel 9 leaves,', () {
        late Object? left;
        late String closed;

        setUp(() async {
          left = await failed(
            connection,
            (client) => client.pairing.leave(),
          );
          final again = await pixel.dial(at);
          closed = await untilDone(
            again.closed,
            'the connection it dials next to close',
          );
        });

        test('then its call is answered.', () {
          expect(left, isNull);
        });

        test(
          'then the connection it dials next is closed as not admitted.',
          () {
            expect(closed, contains('not admitted'));
          },
        );
      });

      group(
        'when the Pixel 9 goes off, your desktop unpairs it, and it dials Anywhere again,',
        () {
          late String closed;

          setUp(() async {
            await connection.goesOff();
            await unpairOnDesktop(server, desktop, 'Pixel 9');
            final again = await pixel.dial(at);
            closed = await untilDone(
              again.closed,
              'the connection it dials to close',
            );
          });

          test('then its connection is closed as not admitted.', () {
            expect(closedAsNotAdmitted(closed), isTrue, reason: closed);
          });
        },
      );
    },
  );
}
