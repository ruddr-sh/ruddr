@Tags(['server'])
library;

import 'dart:async';
import 'dart:io' show InternetAddress, SocketException;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show NoWayIn;
import 'package:ruddr_flutter/src/backend/phone_key.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/anywhere_ways.dart' show testServerId;
import '../support/iroh.dart';
import '../support/local_servers.dart';
import '../support/pc_tls.dart';

/// A phone that Ruddr's relay refused (A441; anywhere.md, *How the two
/// meet*): it dials Anywhere again after 1 minute, then 5, then every 15,
/// as its server does (S608), and at once as you come back, as its network
/// changes or as you ask. Each dial asks ruddr.sh for the server's home
/// relay, so what a stand-in of ruddr.sh was asked counts the dials. iroh
/// and its relay are this machine's; the time is the test's.
void main() {
  // PhoneWays makes its https the app's own: each test puts back the one
  // before.
  setUp(reachLoopback);

  group(
    'Given a phone away from home, its ways in to Studio-PC not answering, that a relay refused as it dialled Anywhere at 10:00,',
    () {
      late DateTime now;
      late int port;
      late StandInRuddrSh ruddrSh;
      late StreamController<PhoneMove> networkChanges;
      late IrohAnywhere anywhere;
      late PhoneWays ways;

      int dials() =>
          ruddrSh.calls.where((call) => call == 'anywhere.homeRelay').length;

      setUp(() async {
        now = DateTime(2026, 12, 23, 10);
        [port] = await freePorts(1);
        final key = await PhoneKey.make();
        final keep = MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
            endpointId: testServerId,
          ),
          key,
        );
        final relay = await LocalRelay.start(
          await RelayGate.admitting((id) => id != key.endpointId),
        );
        ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(testServerId)!] = relay.url;
        anywhere = irohAnywhere(
          keep: keep,
          ruddrSh: ruddrSh.address,
          relays: [relay.url],
          now: () => now,
        );
        ways = await PhoneWays.start(
          keep: keep,
          built: null,
          anywhere: anywhere,
        );
        addTearDown(ways.end);
        networkChanges = StreamController(sync: true);
        ways.hear(networkChanges.stream, Reach());
      });

      test('when it looks for its PC at 10:00:59, '
          'then it dials nothing, and finds no way in.', () async {
        now = DateTime(2026, 12, 23, 10, 0, 59);
        await ways.server.lookAgain();

        expect(
          (dials: dials(), found: ways.server.found),
          (dials: 1, found: false),
        );
      });

      test('when it looks for its PC at 10:01, '
          'then it dials Anywhere again.', () async {
        now = DateTime(2026, 12, 23, 10, 1);
        await ways.server.lookAgain();

        expect(dials(), 2);
      });

      group('and that refused it again at 10:01,', () {
        setUp(() async {
          now = DateTime(2026, 12, 23, 10, 1);
          await ways.server.lookAgain();
        });

        test('when it looks for its PC at 10:05:59, '
            'then it dials nothing.', () async {
          now = DateTime(2026, 12, 23, 10, 5, 59);
          await ways.server.lookAgain();

          expect(dials(), 2);
        });

        test('when it looks for its PC at 10:06, '
            'then it dials Anywhere again.', () async {
          now = DateTime(2026, 12, 23, 10, 6);
          await ways.server.lookAgain();

          expect(dials(), 3);
        });
      });

      group('and that refused it again at 10:01 and at 10:06,', () {
        setUp(() async {
          now = DateTime(2026, 12, 23, 10, 1);
          await ways.server.lookAgain();
          now = DateTime(2026, 12, 23, 10, 6);
          await ways.server.lookAgain();
        });

        test('when it looks for its PC at 10:20:59, '
            'then it dials nothing.', () async {
          now = DateTime(2026, 12, 23, 10, 20, 59);
          await ways.server.lookAgain();

          expect(dials(), 3);
        });

        test('when it looks for its PC at 10:21, '
            'then it dials Anywhere again.', () async {
          now = DateTime(2026, 12, 23, 10, 21);
          await ways.server.lookAgain();

          expect(dials(), 4);
        });
      });

      group('and that refused it again at 10:01, at 10:06 and at 10:21,', () {
        setUp(() async {
          now = DateTime(2026, 12, 23, 10, 1);
          await ways.server.lookAgain();
          now = DateTime(2026, 12, 23, 10, 6);
          await ways.server.lookAgain();
          now = DateTime(2026, 12, 23, 10, 21);
          await ways.server.lookAgain();
        });

        test('when it looks for its PC at 10:35:59, '
            'then it dials nothing.', () async {
          now = DateTime(2026, 12, 23, 10, 35, 59);
          await ways.server.lookAgain();

          expect(dials(), 4);
        });

        test('when it looks for its PC at 10:36, '
            'then it dials Anywhere again.', () async {
          now = DateTime(2026, 12, 23, 10, 36);
          await ways.server.lookAgain();

          expect(dials(), 5);
        });
      });

      test('when its network changes, and it looks for its PC at 10:00:10, '
          'then it dials Anywhere again.', () async {
        now = DateTime(2026, 12, 23, 10, 0, 10);
        networkChanges.add(PhoneMove.network);
        await ways.server.lookAgain();

        expect(dials(), 2);
      });

      test('when you ask it to try again, and it looks for its PC at 10:00:10, '
          'then it dials Anywhere again.', () async {
        now = DateTime(2026, 12, 23, 10, 0, 10);
        ways.tryNow();
        await ways.server.lookAgain();

        expect(dials(), 2);
      });

      test(
        'when a push comes behind the app at 10:00:10, and its handler reaches for the PC, '
        'then the phone dials Anywhere again.',
        () async {
          now = DateTime(2026, 12, 23, 10, 0, 10);
          anywhere.lendBehind();
          final behind = AnywhereBehind(
            own: () => throw StateError('the app runs, and answers'),
          );
          await behind.reach(ways.pc!);

          expect(dials(), 2);
        },
      );

      test(
        'when ruddr.sh admits it by the ticket of a QR you scan at 10:00:10, '
        'then the pairing dials Anywhere at once.',
        () async {
          now = DateTime(2026, 12, 23, 10, 0, 10);
          Object? ended;
          try {
            await ways.pairingWith(
              ways.pc!,
              (_) async {},
              ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
            );
          } on NoWayIn catch (none) {
            ended = none;
          }

          expect([ended, dials()], [isA<NoWayIn>(), 2]);
        },
      );

      group(
        'when its Wi-Fi comes back, where the PC answers, and it looks for its PC at 10:00:10,',
        () {
          setUp(() async {
            await fakeRuddr(
              port,
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
            );
            now = DateTime(2026, 12, 23, 10, 0, 10);
            await ways.server.lookAgain();
          });

          test("then it reaches the PC by its Wi-Fi's way in.", () {
            expect(ways.server.address.host, '127.0.0.2');
          });

          test('then it dialled nothing.', () {
            expect(dials(), 1);
          });
        },
      );

      test(
        'when its Wi-Fi reaches the PC, goes again, and it looks for its PC at 10:00:20, '
        'then it dials Anywhere again.',
        () async {
          final wifiGoes = await fakeRuddr(
            port,
            address: InternetAddress('127.0.0.2'),
            secure: testPcSecurity(),
          );
          await ways.server.lookAgain();
          await wifiGoes.stop();
          now = DateTime(2026, 12, 23, 10, 0, 20);
          await ways.server.lookAgain();

          expect(dials(), 2);
        },
      );
    },
  );

  group(
    'Given a phone away from home that reached Studio-PC directly through Anywhere at 10:00, and that a relay refuses since,',
    () {
      late DateTime now;
      late bool relayAdmits;
      late RelayGate gate;
      late String phone;
      late EndpointBehind studio;
      late EndpointBehind office;
      late PairedPc officePc;
      late IrohAnywhere anywhere;
      late PhoneWays ways;

      setUp(() async {
        now = DateTime(2026, 12, 23, 10);
        relayAdmits = false;
        final [port] = await freePorts(1);
        final behind = (await fakeRuddr(0, secure: testPcSecurity())).port;
        final key = await PhoneKey.make();
        phone = key.endpointId;
        gate = await RelayGate.admitting((id) => id != phone || relayAdmits);
        final relay = await LocalRelay.start(gate);
        final ruddrSh = await StandInRuddrSh.start();
        Future<EndpointBehind> atTheRelay() async {
          final endpoint = await EndpointBehind.bind(
            behind: behind,
            relays: [relay.url],
          );
          await endpoint.untilAtItsRelay();
          ruddrSh.homeRelays[endpointIdHex(endpoint.id)!] = relay.url;
          return endpoint;
        }

        studio = await atTheRelay();
        office = await atTheRelay();
        PairedPc pc(String name, EndpointBehind endpoint) => PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: name,
          endpointId: endpoint.id,
        );
        officePc = pc('Office-PC', office);
        final keep = MemoryTokens('phone-token', pc('Studio-PC', studio), key)
          ..anywhere = (server: studio.id, at: studio.direct);
        anywhere = irohAnywhere(
          keep: keep,
          ruddrSh: ruddrSh.address,
          relays: [relay.url],
          now: () => now,
        );
        ways = await PhoneWays.start(
          keep: keep,
          built: null,
          anywhere: anywhere,
        );
        addTearDown(ways.end);
        // It has no direct path to Office-PC: a dial there ends as the phone
        // hears of the refusal.
        await anywhere.reach(officePc);
      });

      test(
        'when it looks for its PC, '
        'then it finds it through Anywhere, on the connection it had.',
        () async {
          await ways.server.lookAgain();

          expect(
            (address: ways.server.address, connections: studio.taken),
            (address: PhoneWays.anywhere, connections: 1),
          );
        },
      );

      test('when that connection closes, and it looks for its PC at 10:00:59, '
          'then it dials nothing.', () async {
        studio.closeConnections();
        await _untilNoneStands(anywhere, ways.pc!);
        now = DateTime(2026, 12, 23, 10, 0, 59);
        await ways.server.lookAgain();

        expect(
          (dialled: studio.taken - 1, found: ways.server.found),
          (dialled: 0, found: false),
        );
      });

      test('when that connection closes, and it looks for its PC at 10:01, '
          'then it reaches it on a connection dialled anew.', () async {
        studio.closeConnections();
        await _untilNoneStands(anywhere, ways.pc!);
        now = DateTime(2026, 12, 23, 10, 1);
        await ways.server.lookAgain();

        expect(
          (dialled: studio.taken - 1, found: ways.server.found),
          (dialled: 1, found: true),
        );
      });

      test(
        'when the relay lets it in, that connection closes, and it looks for its PC at 10:00:30, '
        'then it reaches it on a connection dialled anew.',
        () async {
          relayAdmits = true;
          // Office-PC is there through the relay alone.
          await until(
            () => anywhere.reach(officePc),
            what: 'the phone to reach Office-PC',
          );
          studio.closeConnections();
          await _untilNoneStands(anywhere, ways.pc!);
          now = DateTime(2026, 12, 23, 10, 0, 30);
          await ways.server.lookAgain();

          expect(
            (dialled: studio.taken - 1, found: ways.server.found),
            (dialled: 1, found: true),
          );
        },
      );
    },
  );

  group(
    'Given a phone away from home that dials Studio-PC through Anywhere, its direct path passing nothing yet, and that a relay refused meanwhile,',
    () {
      late SlowPath path;
      late EndpointBehind studio;
      late PhoneWays ways;
      late Future<void> looking;

      setUp(() async {
        final [port] = await freePorts(1);
        final behind = (await fakeRuddr(0, secure: testPcSecurity())).port;
        final key = await PhoneKey.make();
        final gate = await RelayGate.admitting((id) => id != key.endpointId);
        final relay = await LocalRelay.start(gate);
        studio = await EndpointBehind.bind(behind: behind);
        path = await SlowPath.bind(
          to: int.parse(studio.direct.directs.single.split(':').last),
        );
        final keep =
            MemoryTokens(
                'phone-token',
                PairedPc(
                  addresses: const ['127.0.0.2', '127.0.0.1'],
                  port: port,
                  key: testPcKey,
                  name: 'Studio-PC',
                  endpointId: studio.id,
                ),
                key,
              )
              ..anywhere = (
                server: studio.id,
                at: (relays: const [], directs: ['127.0.0.1:${path.port}']),
              );
        final ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(testServerId)!] = relay.url;
        final anywhere = irohAnywhere(
          keep: keep,
          ruddrSh: ruddrSh.address,
          relays: [relay.url],
        );
        ways = await PhoneWays.ready(
          keep: keep,
          built: null,
          anywhere: anywhere,
        );
        addTearDown(ways.end);
        looking = ways.begin();
        // A dial to a PC it could reach through that relay alone ends as the
        // phone hears of the refusal.
        await anywhere.reach(
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Office-PC',
            endpointId: testServerId,
          ),
        );
      });

      test('when the direct path opens, '
          'then the phone reaches its PC on it.', () async {
        path.open();
        await looking;

        expect(
          (found: ways.server.found, connections: studio.taken),
          (found: true, connections: 1),
        );
      });
    },
  );
}

/// Until no connection stands to [pc]'s server, as the phone sees it.
Future<void> _untilNoneStands(IrohAnywhere anywhere, PairedPc pc) =>
    until(() async {
      try {
        (await anywhere.open(pc)).destroy();
        return false;
      } on SocketException {
        return true;
      } on Object {
        // One that closes meanwhile: asked again.
        return false;
      }
    }, what: 'the connection to close');
