import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_address.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';

import '../support/local_servers.dart';

/// How long a test waits for what a stalled connect's end brings: past the
/// app's own wait, with room for a loaded machine, and short of the 20 s
/// Serverpod 4.2 waits by itself.
final _waitOut = ClientApi.streamConnectTimeout * 2;

/// A stream's connect to a server that takes it and never answers, as a
/// phone waking on a network that isn't up yet meets, gives up after the
/// app's own wait, [ClientApi.streamConnectTimeout], and the app's
/// reconnect takes over (L487), through the app's clients and a server on
/// the loopback.
void main() {
  setUpAll(reachLoopback);

  test(
    'Given the app\'s client of the server at a scratch port that takes each connection and never answers, '
    'when the app opens its machine stream, '
    'then the stream fails as its connect timed out.',
    () async {
      final [port] = await freePorts(1);
      await stalledServer(port);
      final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
      addTearDown(api.close);

      final failure = await api
          .watchMachine()
          .drain<void>()
          .then<Object?>((_) => null, onError: (Object error) => error)
          .timeout(_waitOut);

      expect(failure, isA<wire.ConnectionAttemptTimedOutException>());
    },
  );

  group(
    'Given the app\'s machine stream, reconnecting as the app\'s does, to the server at a scratch port that takes each connection and never answers,',
    () {
      late int port;
      late Future<void> Function() stopStalled;
      late StreamController<Object> happenings;

      setUp(() async {
        [port] = await freePorts(1);
        stopStalled = await stalledServer(port);
        final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
        addTearDown(api.close);
        happenings = StreamController<Object>.broadcast(sync: true);
        addTearDown(happenings.close);
        final subscription = reconnecting(
          api.watchMachine,
          wait: (attempt) {
            happenings.add('a wait');
            return backoff(attempt);
          },
        ).listen((event) => happenings.add(event.kind));
        addTearDown(subscription.cancel);
      });

      group(
        'when its connect gives up, and Ruddr\'s server comes up there,',
        () {
          late Object read;

          setUp(() async {
            await happenings.stream
                .firstWhere((what) => what == 'a wait')
                .timeout(_waitOut);
            await stopStalled();
            await fakeRuddr(port);
            read = await happenings.stream
                .firstWhere((what) => what is wire.MachineEventKind)
                .timeout(_waitOut);
          });

          test('then the stream reads there.', () {
            expect(read, wire.MachineEventKind.reading);
          });
        },
      );
    },
  );

  group(
    'Given the app\'s client of this machine\'s server, found on the second of two scratch ports, '
    'and that port taking each connection since and never answering, '
    'and Ruddr\'s server up on the first since,',
    () {
      late ClientApi api;

      setUp(() async {
        final ports = await freePorts(2);
        final stopFound = await fakeRuddr(ports[1]);
        final local = await localServerFor(
          defined: '',
          platform: TargetPlatform.linux,
          environment: const {},
          ports: ports,
        );
        api = ClientApi.local(local!);
        addTearDown(api.close);
        await stopFound();
        await stalledServer(ports[1]);
        await fakeRuddr(ports[0]);
      });

      test(
        'when the app opens its machine stream, reconnecting as the app\'s does, '
        'then the stream reads on the first.',
        () async {
          final event = await reconnecting(
            api.watchMachine,
          ).first.timeout(_waitOut);

          expect(event.kind, wire.MachineEventKind.reading);
        },
      );
    },
  );
}
