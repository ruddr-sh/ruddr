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
        addTearDown(api.close);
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
      addTearDown(api.close);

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
        addTearDown(api.close);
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

  group(
    'Given a server with pairing that says the app stands paired, and the app\'s API holding the token "stored-token", told it isn\'t paired yet (S446),',
    () {
      late Heard<OpenedStream> openings;
      late ClientApi api;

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
        api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'))
          ..pairedToken = 'stored-token'
          ..paired = false;
        addTearDown(api.close);
      });

      group(
        'when the app opens its machine stream and hears its pairing watch,',
        () {
          setUp(() async {
            final machine = api.watchMachine().listen(
              (_) {},
              onError: (Object _) {},
            );
            addTearDown(machine.cancel);
            await api.watchPairing(null).first;
          });

          test(
            'then the pairing\'s watch alone has opened, with the bearer "stored-token".',
            () {
              expect(openings.said, [
                (
                  endpoint: 'pairing',
                  method: 'watch',
                  key: 'Bearer stored-token',
                ),
              ]);
            },
          );
        },
      );

      group(
        'when the app opens its machine stream and is told it\'s paired,',
        () {
          late OpenedStream machine;

          setUp(() async {
            final watching = api.watchMachine().listen(
              (_) {},
              onError: (Object _) {},
            );
            addTearDown(watching.cancel);
            api.paired = true;
            bool isMachine(OpenedStream opening) =>
                opening.endpoint == 'machine';
            while (!openings.said.any(isMachine)) {
              await openings.next;
            }
            machine = openings.said.firstWhere(isMachine);
          });

          test(
            'then the machine stream opens with the bearer "stored-token".',
            () {
              expect(machine.key, 'Bearer stored-token');
            },
          );
        },
      );

      test(
        'when the app asks for the server\'s changes, hears its pairing\'s watch, then is told it\'s paired, '
        'then the call is answered only once told.',
        () async {
          var answered = false;
          final changes = api.changes().then((_) => answered = true);
          await api.watchPairing(null).first;
          final beforeTold = answered;
          api.paired = true;
          await changes;

          expect((beforeTold, answered), (false, true));
        },
      );
    },
  );

  group(
    'Given a server, and the app\'s API holding the token "stored-token" with its machine stream open, then told it isn\'t paired (S446),',
    () {
      late Heard<OpenedStream> openings;
      late ClientApi api;

      setUp(() async {
        final [port] = await freePorts(1);
        final opened = StreamController<OpenedStream>();
        addTearDown(opened.close);
        openings = Heard(opened.stream);
        await fakeRuddr(port, opened: opened);
        api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'))
          ..pairedToken = 'stored-token';
        addTearDown(api.close);
        final read = Completer<void>();
        final first = api.watchMachine().listen((_) {
          if (!read.isCompleted) read.complete();
        });
        addTearDown(first.cancel);
        await read.future;
        api.paired = false;
      });

      test(
        'when a second machine stream\'s listener cancels before the app is told it\'s paired, '
        'then the server opens only the first and the one the app reads once told.',
        () async {
          final cancelled = api.watchMachine().listen((_) {});
          await cancelled.cancel();
          api.paired = true;
          await api.watchMachine().first;

          expect(
            [
              for (final opening in openings.said)
                '${opening.endpoint}.${opening.method}',
            ],
            ['machine.watch', 'machine.watch'],
          );
        },
      );
    },
  );
}
