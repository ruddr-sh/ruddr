// A330: the phone's build carries iroh's Rust core (anywhere.md, *The
// binding*), and an endpoint binds on it as Anywhere's will, with an
// address lookup of the app's own in place of n0's and no relays. It needs
// an Android device and runs on an emulator alone, never the owner's phone
// (AGENTS.md), started by whoever changes the iroh it carries:
//
//   flutter test integration_test/anywhere_bind_test.dart -d <emulator>
@Tags(['hand'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:iroh_flutter/iroh_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(Iroh.init);

  group('Given a key of the phone\'s own,', () {
    late SecretKey key;

    setUpAll(() {
      key = SecretKey.generate();
    });

    group(
      'when the phone binds an endpoint with it, an address lookup of its own and no relays,',
      () {
        late Endpoint endpoint;

        setUpAll(() async {
          endpoint = await Endpoint.bindWithAddressLookup(
            resolve: (_) => null,
            secretKey: key,
            relayMode: RelayMode.disabled,
          );
        });

        tearDownAll(() => endpoint.close());

        test('then its EndpointId is the key\'s public key.', () {
          expect(endpoint.id, key.publicKey);
        });

        test('then it holds a socket of its own.', () {
          expect(endpoint.boundSockets, isNotEmpty);
        });

        test('then it stands open.', () {
          expect(endpoint.isClosed, isFalse);
        });
      },
    );

    group('when the phone binds such an endpoint and closes it,', () {
      late Endpoint endpoint;

      setUpAll(() async {
        endpoint = await Endpoint.bindWithAddressLookup(
          resolve: (_) => null,
          secretKey: key,
          relayMode: RelayMode.disabled,
        );
        await endpoint.close();
      });

      test('then the endpoint stands closed.', () {
        expect(endpoint.isClosed, isTrue);
      });
    });
  });
}
