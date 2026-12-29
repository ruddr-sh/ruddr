@Tags(['server'])
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/local_server.dart' show findWithin;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/backend/phone_key.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/anywhere_ways.dart';
import '../support/iroh.dart';
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';

/// A push's pairing code (S269), behind the app, reaches the PC through
/// Anywhere when its Wi-Fi and its tailnet don't answer (A332; anywhere.md, *How the two meet*:
/// "The phone tries your Wi-Fi, then your tailnet, then Anywhere"): while
/// the app runs, through the app's own way, lent to the push handler
/// ([IrohAnywhere.lendBehind]), so that the two dial once; while it
/// doesn't, through the handler's own dial ([AnywhereBehind]). The app
/// runs in an isolate of its own, as it does beside the handler's, on this
/// machine's iroh library, with an endpoint in the test's own process in
/// the server's place, its streams passed on to a test PC on loopback over
/// https, and a stand-in of ruddr.sh.
void main() {
  // The handler makes its https its isolate's own: each test puts back
  // the one before.
  setUp(reachLoopback);

  group("Given an endpoint in the server's place, passing each stream to the test PC behind it, which gives 'new-token' for the code C1, "
      "and the phone keeping 'old-token' and the PC Studio-PC, with that endpoint's EndpointId and where it reached it directly, its ways in answering at neither,", () {
    late EndpointBehind endpoint;
    late StandInRuddrSh ruddrSh;
    late MemoryTokens Function() keep;

    setUp(() async {
      final [port] = await freePorts(1);
      final behind = (await fakeRuddr(
        0,
        secure: testPcSecurity(),
        calls: {
          '/pairing/claimWithKeys': (arguments) => arguments['code'] == 'C1'
              ? wire.PairingToken(token: 'new-token').toJson()
              : null,
        },
      )).port;
      endpoint = await EndpointBehind.bind(behind: behind);
      ruddrSh = await StandInRuddrSh.start();
      final pc = PairedPc(
        addresses: const ['127.0.0.2', '127.0.0.1'],
        port: port,
        key: testPcKey,
        name: 'Studio-PC',
        endpointId: endpoint.id,
      );
      final at = endpoint.direct;
      final key = await PhoneKey.make();
      // The app's and the handler's isolates each read the one keychain.
      keep = () =>
          MemoryTokens('old-token', pc, key)
            ..anywhere = (server: endpoint.id, at: at);
      // An app that ends leaves its name behind it, as one that's gone.
      addTearDown(
        () => IsolateNameServer.removePortNameMapping(AnywhereBehind.portName),
      );
    });

    test(
      "when the app runs, its connection through Anywhere standing, and a push brings the code C1 behind it, "
      "then the phone keeps 'new-token', claimed through the app's connection, the one the endpoint took.",
      () async {
        final said = ReceivePort();
        final heard = StreamIterator<Object?>(said);
        final app = withPhoneWays(
          keep(),
          _runsUntilStopped(said.sendPort),
          anywhere: _lentThroughIroh(ruddrSh.address, said.sendPort),
        );
        await heard.moveNext().timeout(_within);
        await heard.moveNext().timeout(_within);
        final stop = heard.current! as SendPort;

        final token = await _pairBehind(keep(), ruddrSh.address);
        stop.send(null);
        await app.timeout(_within);
        await heard.cancel();

        expect([token, endpoint.taken], ['new-token', 1]);
      },
    );

    test(
      "when the app doesn't run, and a push brings the code C1, "
      "then the phone keeps 'new-token', claimed through the handler's own dial, the one connection the endpoint took.",
      () async {
        final token = await _pairBehind(keep(), ruddrSh.address);

        expect([token, endpoint.taken], ['new-token', 1]);
      },
    );

    test(
      'when the app starts, and a push brings the code C1 behind it as it looks for its PC, '
      "then the phone keeps 'new-token', the two having dialled once: the endpoint took one connection.",
      () async {
        final said = ReceivePort();
        final heard = StreamIterator<Object?>(said);
        final app = withPhoneWays(
          keep(),
          _runsUntilStopped(said.sendPort),
          anywhere: _lentThroughIroh(ruddrSh.address, said.sendPort),
        );
        await heard.moveNext().timeout(_within);

        final token = await _pairBehind(keep(), ruddrSh.address);
        await heard.moveNext().timeout(_within);
        (heard.current! as SendPort).send(null);
        await app.timeout(_within);
        await heard.cancel();

        expect([token, endpoint.taken], ['new-token', 1]);
      },
    );

    test(
      "when the app doesn't run and two pushes bring the code C1, then the app starts and a third brings it, "
      "then one connection stands at the endpoint, the app's, each handler's own closed as its push ended.",
      () async {
        await _pairBehind(keep(), ruddrSh.address);
        await _pairBehind(keep(), ruddrSh.address);
        final said = ReceivePort();
        final heard = StreamIterator<Object?>(said);
        final app = withPhoneWays(
          keep(),
          _runsUntilStopped(said.sendPort),
          anywhere: _lentThroughIroh(ruddrSh.address, said.sendPort),
        );
        await heard.moveNext().timeout(_within);
        await heard.moveNext().timeout(_within);
        final stop = heard.current! as SendPort;
        await _pairBehind(keep(), ruddrSh.address);
        await endpoint.untilStanding(1).timeout(_closeWithin, onTimeout: () {});
        final standing = endpoint.standing;
        stop.send(null);
        await app.timeout(_within);
        await heard.cancel();

        expect([standing, endpoint.taken], [1, 3]);
      },
    );
  });

  test(
    "Given the phone keeping 'old-token' and the PC Studio-PC with its server's EndpointId, its ways in answering at neither, "
    "and the push handler's own dial through Anywhere never answering, "
    'when a push brings the code C1 with the app gone, its time ending halfway through its own dial, past its look at its ways in, '
    "then the phone keeps 'old-token', and the one way of its own the handler dialled is closed.",
    () async {
      final [port, behind] = await freePorts(2);
      final keep = MemoryTokens(
        'old-token',
        PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
          endpointId: testServerId,
        ),
      );
      final made = <StandInAnywhere>[];

      await withServerBehind(
        (api) => pairBehind('C1', api: api, keep: keep),
        keep: keep,
        built: () => null,
        anywhere: AnywhereBehind(
          own: () {
            final own = StandInAnywhere(
              behind: behind,
              answering: Completer<void>().future,
            );
            made.add(own);
            return own;
          },
        ),
        // Its look at its ways in has their whole time, as the product
        // gives it, though they refuse at once: on a slow machine it can
        // take it all (L524). Its dial then has five of its ten seconds,
        // so the push's time ends with the dial under way.
        within: findWithin + IrohAnywhere.dialsWithin ~/ 2,
      );

      expect(
        (
          await keep.read(),
          made.length,
          made.where((own) => !own.closed).length,
        ),
        ('old-token', 1, 0),
      );
    },
  );

  test(
    "Given the push handler's way through Anywhere closed, as its push's time ended before it dialled, with the app gone, "
    'when it is asked to reach the PC Studio-PC by its server\'s EndpointId, '
    'then it reaches none, and makes no way of its own.',
    () async {
      var made = 0;
      final way = AnywhereBehind(
        own: () {
          made++;
          return StandInAnywhere(behind: 1);
        },
      );
      await way.close();

      final reached = await way.reach(
        const PairedPc(
          addresses: ['127.0.0.2', '127.0.0.1'],
          port: 1,
          key: testPcKey,
          name: 'Studio-PC',
          endpointId: testServerId,
        ),
      );

      expect((reached, made), (false, 0));
    },
  );
}

/// How long a step of the app's isolate waits at most.
const _within = Duration(minutes: 1);

/// Longer than the endpoint takes to hear that a phone's endpoint closed:
/// at once on one machine.
const _closeWithin = Duration(seconds: 10);

/// The token a phone that keeps [keep] has once a push brought it the code
/// C1 behind the app ([withServerBehind]), the handler's own way through
/// Anywhere asking ruddr.sh at [ruddrSh].
Future<String?> _pairBehind(MemoryTokens keep, String ruddrSh) async {
  await withServerBehind(
    (api) => pairBehind('C1', api: api, keep: keep),
    keep: keep,
    built: () => null,
    anywhere: AnywhereBehind(
      own: () => irohAnywhere(keep: keep, ruddrSh: ruddrSh),
    ),
  );
  return keep.read();
}

/// The app's way through Anywhere, lent to the push handler as the app
/// lends it ([IrohAnywhere.lendBehind]); [said] told once it's lent.
AnywhereWay Function(TokenKeep keep) _lentThroughIroh(
  String ruddrSh,
  SendPort said,
) => (keep) {
  final way = irohAnywhere(keep: keep, ruddrSh: ruddrSh)..lendBehind();
  said.send('lent');
  return way;
};

/// The app, once its first look ended, running until it's told to stop:
/// [said] given where to tell it.
Future<void> Function(PhoneWays ways, ClientApi api) _runsUntilStopped(
  SendPort said,
) => (_, _) async {
  final stop = ReceivePort();
  said.send(stop.sendPort);
  await stop.first.timeout(_within);
};
