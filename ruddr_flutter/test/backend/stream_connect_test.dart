import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_address.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/anywhere_ways.dart';
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';

/// How long a test waits for what a stalled connect's end brings: past the
/// app's own wait, with room for a loaded machine, and short of the 20 s
/// Serverpod 4.2 waits by itself.
final _waitOut = ClientApi.streamConnectTimeout * 2;

/// A stream's connect to a server that takes it and never answers, as a
/// phone waking on a network that isn't up yet meets, gives up after the
/// app's own wait, [ClientApi.streamConnectTimeout], and the app's
/// reconnect takes over (L487), through the app's clients and a server on
/// the loopback; through Anywhere, after the wait a relayed link's
/// handshake takes, [ClientApi.anywhereStreamConnectTimeout] (S528).
void main() {
  setUpAll(reachLoopback);

  test(
    'Given the app\'s client of the server at a scratch port that takes each connection and never answers, '
    'when the app opens its machine stream, '
    'then the stream fails as its connect timed out.',
    () async {
      final port = (await stalledServer(0)).port;
      final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
      addTearDown(api.close);

      final failure = await _failureOf(api);

      expect(failure, isA<wire.ConnectionAttemptTimedOutException>());
    },
  );

  test(
    "Given the app's client of a port of its PC that nothing listens at, "
    'when the app opens its machine stream, '
    "then the stream fails as its PC's word that the server isn't there.",
    () async {
      final [port] = await freePorts(1);
      final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
      addTearDown(api.close);

      final failure = await _failureOf(api);

      expect(failure, isA<ServerGone>());
    },
  );

  test(
    "Given the app's client of a port of its PC that closes each connection it takes, as a relay there whose server stopped, "
    'when the app opens its machine stream, '
    "then the stream fails as its PC's word that the server isn't there.",
    () async {
      final relay = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(relay.close);
      relay.listen((taken) => taken.destroy());
      final api = ClientApi.at(Uri.parse('http://127.0.0.1:${relay.port}/'));
      addTearDown(api.close);

      final failure = await _failureOf(api);

      expect(failure, isA<ServerGone>());
    },
  );

  group(
    "Given the app's client of its PC's server, last reached at a port that refuses since,",
    () {
      late Uri refuses;

      setUp(() async {
        final [port] = await freePorts(1);
        refuses = Uri.parse('http://127.0.0.1:$port/');
      });

      test(
        'when the app opens its machine stream, and the look for the server finds it at another port, '
        "then the stream fails, and never as its PC's word that the server isn't there.",
        () async {
          final elsewhere = Uri.parse(
            'http://127.0.0.1:${(await fakeRuddr(0)).port}/',
          );
          final local = LocalServer(
            find: () async => elsewhere,
            fallback: refuses,
          )..heard();
          final api = ClientApi.local(local);
          addTearDown(api.close);

          final failures = await _failuresOf(api);

          expect(
            (
              failed: failures.isNotEmpty,
              gone: failures.whereType<ServerGone>().length,
            ),
            (failed: true, gone: 0),
          );
        },
      );

      test(
        'when the app opens its machine stream, and the look for the server finds it nowhere, '
        "then the stream fails as its PC's word that the server isn't there.",
        () async {
          final local = LocalServer(find: () async => null, fallback: refuses)
            ..heard();
          final api = ClientApi.local(local);
          addTearDown(api.close);

          final failures = await _failuresOf(api);

          expect(failures.last, isA<ServerGone>());
        },
      );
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
        stopStalled = (await stalledServer(port)).stop;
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
        final found = await fakeRuddr(ports[1]);
        final local = await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: const {},
          ports: ports,
        );
        api = ClientApi.local(local!);
        addTearDown(api.close);
        await found.stop();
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

  group(
    "Given the phone keeping the PC Studio-PC with its server's EndpointId, its ways in at 127.0.0.2 and 127.0.0.1 answering at neither, "
    "and Anywhere reaching the test PC behind it, which answers its calls and never a stream's upgrade,",
    () {
      late PairedPc kept;
      late int behind;

      setUp(() async {
        final [port] = await freePorts(1);
        behind = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          stallsStreams: true,
        )).port;
        kept = PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
          endpointId: testServerId,
        );
      });

      test(
        'when the phone watches the machine, '
        "then its connect gives up as timed out once Anywhere's wait has passed, longer than the Wi-Fi's.",
        () async {
          final through = behind;

          final (timedOut, waited) = await withPhoneWays(
            MemoryTokens('phone-token', kept),
            (_, api) => _gaveUp(api),
            anywhere: (_) => StandInAnywhere(behind: through),
          );

          expect(
            (
              timedOut,
              waited >= ClientApi.anywhereStreamConnectTimeout,
              ClientApi.anywhereStreamConnectTimeout >
                  ClientApi.streamConnectTimeout,
            ),
            (true, true, true),
          );
        },
      );
    },
  );

  group(
    'Given the phone reaching the PC Studio-PC through Anywhere alone, '
    "and its connection there ending at each stream's upgrade, as its relay restarts,",
    () {
      late PairedPc kept;
      late int behind;

      setUp(() async {
        final [port] = await freePorts(1);
        late final FakeServer server;
        server = await fakeRuddr(
          0,
          secure: testPcSecurity(),
          // Never answered: its connection ends first.
          upgrades: () {
            unawaited(server.stop());
            return Completer<void>().future;
          },
        );
        behind = server.port;
        kept = PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
          endpointId: testServerId,
        );
      });

      test(
        'when the phone watches the machine, '
        "then the stream fails, and not as its PC's word that the server isn't there.",
        () async {
          final through = behind;

          final (failed, gone) = await withPhoneWays(
            MemoryTokens('phone-token', kept),
            (_, api) async {
              final failure = await _failureOf(api);
              return (failure != null, failure is ServerGone);
            },
            anywhere: (_) => StandInAnywhere(behind: through),
          );

          expect((failed: failed, gone: gone), (failed: true, gone: false));
        },
      );
    },
  );

  group(
    "Given the phone keeping the PC Studio-PC at its Wi-Fi's way in, 127.0.0.2, "
    "and the PC answering its calls there and never a stream's upgrade,",
    () {
      late PairedPc kept;

      setUp(() async {
        final port = (await fakeRuddr(
          0,
          address: InternetAddress('127.0.0.2'),
          secure: testPcSecurity(),
          stallsStreams: true,
        )).port;
        kept = PairedPc(
          addresses: const ['127.0.0.2'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        );
      });

      test(
        'when the phone watches the machine, '
        "then its connect gives up as timed out before Anywhere's wait has passed.",
        () async {
          final (timedOut, waited) = await withPhoneWays(
            MemoryTokens('phone-token', kept),
            (_, api) => _gaveUp(api),
          );

          expect(
            (timedOut, waited < ClientApi.anywhereStreamConnectTimeout),
            (true, true),
          );
        },
      );
    },
  );
  group(
    "Given the phone keeping the PC Studio-PC at its Wi-Fi's way in, 127.0.0.2, where it answers nothing, "
    "and at its tailnet's, 127.0.0.1, where it answers its calls and never a stream's upgrade,",
    () {
      late PairedPc kept;

      setUp(() async {
        final [port] = await freePorts(1);
        await fakeRuddr(
          port,
          address: InternetAddress.loopbackIPv4,
          secure: testPcSecurity(),
          stallsStreams: true,
        );
        kept = PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        );
      });

      test(
        'when the phone watches the machine, '
        "then its connect gives up as timed out before Anywhere's wait has passed.",
        () async {
          final (timedOut, waited) = await withPhoneWays(
            MemoryTokens('phone-token', kept),
            (_, api) => _gaveUp(api),
          );

          expect(
            (timedOut, waited < ClientApi.anywhereStreamConnectTimeout),
            (true, true),
          );
        },
      );
    },
  );
}

/// What [api]'s machine stream failed with; null where it ended.
Future<Object?> _failureOf(ClientApi api) => api
    .watchMachine()
    .drain<void>()
    .then<Object?>((_) => null, onError: (Object error) => error)
    .timeout(_waitOut);

/// All that [api]'s machine stream fails with until it ends, in turn.
Future<List<Object>> _failuresOf(ClientApi api) async {
  final failures = <Object>[];
  final ended = Completer<void>();
  api.watchMachine().listen(
    null,
    onError: failures.add,
    onDone: ended.complete,
  );
  await ended.future.timeout(_waitOut);
  return failures;
}

/// Whether [api]'s machine stream gave up as its connect timed out, and
/// how long it waited: what the phone's isolate sends back.
Future<(bool, Duration)> _gaveUp(ClientApi api) async {
  final watch = Stopwatch()..start();
  final failure = await api
      .watchMachine()
      .drain<void>()
      .then<Object?>((_) => null, onError: (Object error) => error)
      .timeout(ClientApi.anywhereStreamConnectTimeout * 2);
  return (failure is wire.ConnectionAttemptTimedOutException, watch.elapsed);
}
