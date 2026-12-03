import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';

import '../support/heard.dart';
import '../support/keychains.dart';
import '../support/local_servers.dart';

/// The pairing over the wire (S269; platform.md, *Answering as you*): the
/// app's API against a server on the loopback, through the server's own
/// client, as the phone's, and a desktop's with a server set, reach theirs.
void main() {
  setUpAll(reachLoopback);

  group(
    'Given a server with pairing that says the app stands paired, and the app\'s API holding the token "stored-token",',
    () {
      late StreamController<OpenedStream> opened;
      late Heard<OpenedStream> openings;
      late ClientApi api;

      setUp(() async {
        final [port] = await freePorts(1);
        opened = StreamController<OpenedStream>();
        addTearDown(opened.close);
        openings = Heard(opened.stream);
        await fakeRuddr(
          port,
          pairing: wire.PairingStand.paired,
          opened: opened,
        );
        api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'))
          ..pairedToken = 'stored-token';
        addTearDown(api.client.close);
      });

      group('when the app watches its pairing,', () {
        late wire.PairingState? first;

        setUp(() async {
          first = await api.watchPairing(null).first;
        });

        test('then it hears it stands paired.', () {
          expect(first?.stand, wire.PairingStand.paired);
        });

        test('then the watch opened with the bearer "stored-token".', () {
          expect(openings.said, [
            (endpoint: 'pairing', method: 'watch', key: 'Bearer stored-token'),
          ]);
        });
      });
    },
  );

  test(
    'Given a server from before pairing, when the app watches its pairing, then it hears none, and the watch ends.',
    () async {
      final [port] = await freePorts(1);
      await fakeRuddr(port);
      final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
      addTearDown(api.client.close);

      final heard = await api.watchPairing(null).toList();

      expect(heard, [null]);
    },
  );

  group(
    'Given a server, and the desktop app starting with "paired-token" in its keychain, slow to read,',
    () {
      late Heard<OpenedStream> openings;
      late ServerBackend backend;
      late SlowKeychain keep;

      setUp(() async {
        final [port] = await freePorts(1);
        final opened = StreamController<OpenedStream>();
        addTearDown(opened.close);
        openings = Heard(opened.stream);
        await fakeRuddr(
          port,
          pairing: wire.PairingStand.paired,
          opened: opened,
        );
        final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
        addTearDown(api.client.close);
        backend = ServerBackend(api);
        keep = SlowKeychain('paired-token')..holdingReads = true;
        unawaited(
          backend.startPairing(
            keep: keep,
            platform: TargetPlatform.windows,
            phone: false,
          ),
        );
      });

      group('when you open a live terminal before the read ends,', () {
        late OpenedStream terminal;

        setUp(() async {
          final watching = backend
              .terminal(
                const ChatId(1),
                const Stream<TerminalViewEvent>.empty(),
              )
              .listen((_) {}, onError: (Object _) {});
          addTearDown(watching.cancel);
          await pumpEventQueue();
          keep.heldReads.single.complete();
          bool isTerminal(OpenedStream opening) =>
              opening.endpoint == 'agents' && opening.method == 'sizedTerminal';
          while (!openings.said.any(isTerminal)) {
            await openings.next;
          }
          terminal = openings.said.firstWhere(isTerminal);
        });

        test('then the terminal opens with the bearer "paired-token".', () {
          expect(terminal.key, 'Bearer paired-token');
        });
      });
    },
  );
}
