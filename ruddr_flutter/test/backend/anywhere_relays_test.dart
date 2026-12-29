@Tags(['server'])
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/iroh.dart';
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';
import '../support/relayed_server.dart';

/// A phone away from home as Ruddr's relays change (A564; anywhere.md, *How
/// the two meet*): one restarts by itself for a security update, and the
/// server's home relay moves to another, and back later. The phone dials
/// every relay at once, and closes a connection through a relay that heard
/// nothing for 10 s. iroh, its relays and its endpoints are this machine's.
void main() {
  // PhoneWays makes its https the app's own: each test puts back the one
  // before.
  setUp(reachLoopback);

  group(
    "Given Ruddr's two relays, Studio-PC's server at the second, which ruddr.sh names its home relay, "
    'and a phone away from home that last reached it at the first, each of its dials waiting a minute at most,',
    () {
      late LocalRelay first;
      late LocalRelay second;
      late StandInRuddrSh ruddrSh;
      late MemoryTokens keep;

      setUp(() async {
        final [port, behind] = await freePorts(2);
        await fakeRuddr(behind, build: 'anywhere', secure: testPcSecurity());
        final gate = await RelayGate.admitting((_) => true);
        first = await LocalRelay.start(gate);
        second = await LocalRelay.start(gate);
        final endpoint = await EndpointBehind.bind(
          behind: behind,
          relays: [second.url],
        );
        await endpoint.untilAtItsRelay();
        ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(endpoint.id)!] = second.url;
        keep =
            MemoryTokens(
                'phone-token',
                _studio(port: port, endpointId: endpoint.id),
              )
              ..anywhere = (
                server: endpoint.id,
                at: (relays: [first.url], directs: const []),
              );
      });

      /// The build its PC's changes name, as you open the app.
      Future<String> opens() async {
        const dialWithin = Duration(minutes: 1);
        final ways = await PhoneWays.start(
          keep: keep,
          built: null,
          anywhere: irohAnywhere(
            keep: keep,
            ruddrSh: ruddrSh.address,
            relays: [first.url, second.url],
            dialWithin: dialWithin,
          ),
          anywhereWithin: dialWithin,
        );
        addTearDown(ways.end);
        final api = ClientApi.local(ways.server)
          ..pairedTokenLoading = keep.read();
        addTearDown(() => api.client.close());
        return (await api.changes()).build;
      }

      test(
        'when the first is gone, and you open the app, '
        'then the PC answers through the second, which the phone keeps, ruddr.sh asked nothing.',
        () async {
          await first.goes();
          final build = await opens();

          expect(
            [build, keep.anywhere?.at.relays, ruddrSh.calls],
            [
              'anywhere',
              [second.url],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when both serve, as once its home relay moved, and you open the app, '
        'then the PC answers through the second, which the phone keeps, ruddr.sh asked nothing.',
        () async {
          final build = await opens();

          expect(
            [build, keep.anywhere?.at.relays, ruddrSh.calls],
            [
              'anywhere',
              [second.url],
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    "Given Ruddr's two relays, and a phone away from home that watches Studio-PC through the first, where its server is, no direct path between them,",
    () {
      late LocalRelay first;
      late LocalRelay second;
      late StandInRuddrSh ruddrSh;
      late RelayedServer server;
      late StandingPhone phone;
      late List<Object?> messages;
      late StreamController<void> takes;

      setUp(() async {
        final [port, behind] = await freePorts(2);
        messages = [];
        takes = StreamController.broadcast();
        addTearDown(takes.close);
        await fakeRuddr(
          behind,
          build: 'anywhere',
          secure: testPcSecurity(),
          calls: {
            '/agents/sendToChat': (arguments) {
              messages.add(arguments['text']);
              takes.add(null);
              return Completer<bool>().future;
            },
          },
        );
        final gate = await RelayGate.admitting((_) => true);
        first = await LocalRelay.start(gate);
        second = await LocalRelay.start(gate);
        server = await RelayedServer.start(behind: behind, relay: first);
        ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(server.id)!] = first.url;
        phone = await StandingPhone.start(
          MemoryTokens(
              'phone-token',
              _studio(port: port, endpointId: server.id),
            )
            ..anywhere = (
              server: server.id,
              at: (relays: [first.url], directs: const []),
            ),
          anywhere: throughIroh(
            ruddrSh: ruddrSh.address,
            relays: [first.url, second.url],
          ),
        );
      });

      /// The server takes the second as its home relay, and tells ruddr.sh.
      Future<void> movesToTheSecond() async {
        await server.goesTo(second);
        ruddrSh.homeRelays[endpointIdHex(server.id)!] = second.url;
      }

      test(
        'when the first goes, and the server takes the second as its home relay, '
        'then the phone hears the PC again before iroh would give their connection up.',
        () async {
          final waiting = Stopwatch()..start();
          await (first.goes(), movesToTheSecond()).wait;
          await phone.untilHeard(2).timeout(_within);
          final took = waiting.elapsed;

          expect(took, lessThan(_irohGivesUp));
        },
      );

      test(
        'when you send "On my way.", and the first goes with its answer still to come, and the phone hears the PC again through the second, '
        'then the PC took it once, and the send ends unanswered, for the phone to ask what became of it.',
        () async {
          final taken = takes.stream.first;
          final answered = phone.sends().then(
            (_) => true,
            onError: (Object _) => false,
          );
          await taken.timeout(_within);
          await (first.goes(), movesToTheSecond()).wait;
          await phone.untilHeard(2).timeout(_within);

          expect(
            [await answered, messages],
            [
              false,
              ['On my way.'],
            ],
          );
        },
      );

      test(
        'when their connection carries nothing but six of iroh\'s pings, one every 5 s, '
        'then the phone is on the one connection still.',
        () async {
          final before = server.pings;
          await until(
            () => server.pings >= before + 6,
            what: 'the server to hear six pings',
          );
          final stands = await phone.stands();

          expect(
            (
              openings: stands.openings,
              taken: server.taken,
              standing: server.standing,
            ),
            (openings: 1, taken: 1, standing: 1),
          );
        },
      );

      test(
        'when both go, the phone loses the PC, and the second alone is back, which the server takes as its home relay, '
        'then the phone hears the PC again.',
        () async {
          await (first.goes(), second.goes()).wait;
          await until(
            () async => (await phone.stands()).everLost,
            what: 'the phone to lose its PC',
          );
          await second.serves();
          await movesToTheSecond();
          await phone.untilHeard(2).timeout(_within);
          final answered = await phone.answeredBy();

          expect(answered, 'anywhere');
        },
      );
    },
  );
}

/// Longer than any of it takes, iroh's own limits run out: it dials a relay
/// that has been gone a while again up to 32 s after its last try.
const _within = Duration(minutes: 2);

/// iroh's own limit for a connection that hears nothing, counted from the
/// last it heard: 30 s, less the 5 s that may have passed since as its relay
/// goes.
const _irohGivesUp = Duration(seconds: 25);

/// The PC the phone keeps, its ways in at [port] answering nothing.
PairedPc _studio({required int port, required String endpointId}) => PairedPc(
  addresses: const ['127.0.0.2', '127.0.0.1'],
  port: port,
  key: testPcKey,
  name: 'Studio-PC',
  endpointId: endpointId,
);
