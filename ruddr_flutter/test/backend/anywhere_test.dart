@Tags(['server'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/anywhere.dart' show anywhereNotAdmitted;
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/anywhere_way.dart' show IrohAnywhere;
import 'package:ruddr_flutter/src/backend/phone_key.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/iroh.dart';
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';

/// The phone's third way to its PC through iroh (A332; anywhere.md, *How
/// the two meet*): its calls and streams as streams of one connection to
/// its server's EndpointId, the address it kept, else ruddr.sh's lookup of
/// its home relay, a relay's denial, and a pairing by its QR's ticket.
/// Each runs on this machine's iroh library and iroh-relay, with an
/// endpoint in the test's own process in the server's place, its streams
/// passed on to a test PC on loopback over https, and a stand-in of
/// ruddr.sh.
void main() {
  // PhoneWays makes its https the app's own: each test puts back the one
  // before.
  setUp(reachLoopback);

  group(
    "Given an endpoint in the server's place, passing each stream to the test PC behind it, which answers with its build anywhere, "
    "and the phone keeping the PC Studio-PC, with that endpoint's EndpointId and where it reached it directly, its ways in answering at neither,",
    () {
      late EndpointBehind endpoint;
      late StandInRuddrSh ruddrSh;
      late MemoryTokens keep;

      setUp(() async {
        final [port] = await freePorts(1);
        final behind = (await fakeRuddr(
          0,
          build: 'anywhere',
          secure: testPcSecurity(),
        )).port;
        endpoint = await EndpointBehind.bind(behind: behind);
        ruddrSh = await StandInRuddrSh.start();
        keep = MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
            endpointId: endpoint.id,
          ),
        )..anywhere = (server: endpoint.id, at: endpoint.direct);
      });

      test(
        'when the phone asks for its changes and watches the machine at once, '
        'then both answer, through the one connection the endpoint took.',
        () async {
          final (build, heard) = await withPhoneWays(
            keep,
            _changesAndWatchAtOnce,
            anywhere: throughIroh(ruddrSh: ruddrSh.address),
          );

          expect(
            [build, heard, endpoint.taken],
            ['anywhere', wire.MachineEventKind.reading, 1],
          );
        },
      );

      test(
        'when the endpoint closes its connection as the phone watches the machine, '
        'then the watch opened again hears its reading, through a connection the phone dialled again.',
        () async {
          final heard = ReceivePort();
          final closed = heard.first.then((_) => endpoint.closeConnections());

          final again = await withPhoneWays(
            keep,
            _watchedAgainOnceLost(heard.sendPort),
            anywhere: throughIroh(ruddrSh: ruddrSh.address),
          );
          await closed.timeout(_watchWithin);

          expect([again, endpoint.taken], [wire.MachineEventKind.reading, 2]);
        },
      );

      test(
        'when the phone looks for its PC again while its connection stands, '
        'then it finds the server through Anywhere, on the one connection the endpoint took.',
        () async {
          final found = await withPhoneWays(
            keep,
            _looksAgain,
            anywhere: throughIroh(ruddrSh: ruddrSh.address),
          );

          expect([found, endpoint.taken], [true, 1]);
        },
      );
    },
  );

  group(
    "Given an endpoint in the server's place, passing each stream to the test PC behind it, "
    'and a phone away from home watching Studio-PC there through Anywhere, a message of yours on its way,',
    () {
      late int port;
      late EndpointBehind endpoint;
      late StandingPhone phone;
      late Completer<void> answersSend;
      late Future<bool> sending;

      setUp(() async {
        final [ways] = await freePorts(1);
        port = ways;
        final sent = Completer<void>();
        answersSend = Completer();
        final behind = (await fakeRuddr(
          0,
          build: 'anywhere',
          secure: testPcSecurity(),
          calls: {
            '/agents/sendToChat': (_) async {
              sent.complete();
              await answersSend.future.timeout(const Duration(seconds: 20));
              return true;
            },
          },
        )).port;
        endpoint = await EndpointBehind.bind(behind: behind);
        final ruddrSh = await StandInRuddrSh.start();
        phone = await StandingPhone.start(
          MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: endpoint.id,
            ),
          )..anywhere = (server: endpoint.id, at: endpoint.direct),
          anywhere: throughIroh(ruddrSh: ruddrSh.address),
        );
        sending = phone.sends();
        await sent.future.timeout(const Duration(seconds: 20));
      });

      group(
        "when it joins its Wi-Fi, where the PC answers, and the PC then takes the message,",
        () {
          late int standingAsItWent;
          late bool took;

          setUp(() async {
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
            );
            await phone.networkChanges();
            await phone.untilHeard(2);
            standingAsItWent = endpoint.standing;
            answersSend.complete();
            took = await sending;
            await endpoint.untilStanding(0).timeout(_watchWithin);
          });

          test(
            "then Anywhere's connection carried the message to its answer, and closed after.",
            () {
              expect((standingAsItWent, took, endpoint.standing), (1, true, 0));
            },
          );
        },
      );

      group(
        "when it joins its Wi-Fi, the PC takes the message, and the Wi-Fi's way in then goes,",
        () {
          late String answered;

          setUp(() async {
            final wifiGoes = await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
            );
            await phone.networkChanges();
            await phone.untilHeard(2);
            answersSend.complete();
            await sending;
            await endpoint.untilStanding(0).timeout(_watchWithin);
            await wifiGoes.stop();
            await phone.untilHeard(3).timeout(_watchWithin);
            answered = await phone.answeredBy();
          });

          test(
            'then it reaches the PC through Anywhere again, on a connection dialled anew.',
            () {
              expect((answered, endpoint.taken), ('anywhere', 2));
            },
          );
        },
      );
    },
  );

  group(
    "Given a phone paired with Studio-PC, keeping its server's EndpointId and where it reached it directly, its ways in answering at neither,",
    () {
      late int port;
      late StandInRuddrSh ruddrSh;

      setUp(() async {
        [port] = await freePorts(1);
        ruddrSh = await StandInRuddrSh.start();
      });

      /// Starts the phone, its keychain holding "phone-token", whose first
      /// look for its PC ends once it dialled [endpoint].
      Future<({ServerBackend backend, MemoryTokens keep})> starts(
        EndpointBehind endpoint,
      ) async {
        final keep = MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
            endpointId: endpoint.id,
          ),
        )..anywhere = (server: endpoint.id, at: endpoint.direct);
        final ways = await PhoneWays.start(
          keep: keep,
          built: null,
          anywhere: irohAnywhere(keep: keep, ruddrSh: ruddrSh.address),
        );
        addTearDown(ways.end);
        final backend = ServerBackend(ClientApi.local(ways.server));
        addTearDown(backend.end);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
        );
        return (backend: backend, keep: keep);
      }

      test(
        "when it starts, and that server closes its connection as it doesn't admit it, as one unpaired while the phone was off, "
        'then it stands unpaired, its token forgotten.',
        () async {
          final phone = await starts(
            await EndpointBehind.bind(
              behind: port,
              closes: anywhereNotAdmitted,
            ),
          );
          await until(
            () => phone.backend.tokenForgotten.value,
            what: 'the phone to forget its token',
          );
          await pumpEventQueue();

          expect(
            (phone.backend.pairing.value, await phone.keep.read()),
            (AppPairing.unpaired, null),
          );
        },
      );

      test(
        "when it starts, and that server closes its connection as it couldn't read whether it admits it, "
        'then it holds its token still, not unpaired.',
        () async {
          final endpoint = await EndpointBehind.bind(
            behind: port,
            closes: (errorCode: 2, reason: 'admission not read'),
          );

          final phone = await starts(endpoint);
          await endpoint.untilStanding(0);
          await pumpEventQueue();

          // One it retried takes another connection, closed the same.
          expect(
            [
              endpoint.taken,
              phone.backend.pairing.value,
              await phone.keep.read(),
            ],
            [greaterThanOrEqualTo(1), AppPairing.unknown, 'phone-token'],
          );
        },
      );
    },
  );

  group(
    "Given a relay, and an endpoint in the server's place at it, passing each stream to the test PC behind it, which answers with its build anywhere, "
    'and ruddr.sh naming that relay its home relay, one the phone doesn\'t know, as one Ruddr added since its version, '
    'and the phone keeping the PC Studio-PC with its EndpointId, and where it reached it once, which answers no more, its ways in answering at neither, '
    'and each of its dials through Anywhere waiting two seconds at most,',
    () {
      late LocalRelay relay;
      late EndpointBehind endpoint;
      late MemoryTokens keep;
      late StandInRuddrSh ruddrSh;
      late ClientApi api;

      setUp(() async {
        final [port, gone] = await freePorts(2);
        final behind = (await fakeRuddr(
          0,
          build: 'anywhere',
          secure: testPcSecurity(),
        )).port;
        relay = await LocalRelay.start(await RelayGate.admitting((_) => true));
        endpoint = await EndpointBehind.bind(
          behind: behind,
          relays: [relay.url],
        );
        await endpoint.untilAtItsRelay();
        ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(endpoint.id)!] = relay.url;
        final known = await LocalRelay.start(
          await RelayGate.admitting((_) => true),
        );
        keep =
            MemoryTokens(
                'phone-token',
                PairedPc(
                  addresses: const ['127.0.0.2', '127.0.0.1'],
                  port: port,
                  key: testPcKey,
                  name: 'Studio-PC',
                  endpointId: endpoint.id,
                ),
              )
              ..anywhere = (
                server: endpoint.id,
                at: (relays: const [], directs: ['127.0.0.1:$gone']),
              );
        final ways = await PhoneWays.start(
          keep: keep,
          built: null,
          anywhere: irohAnywhere(
            keep: keep,
            ruddrSh: ruddrSh.address,
            relays: [known.url],
            dialWithin: const Duration(seconds: 2),
          ),
        );
        api = ClientApi.local(ways.server)..pairedTokenLoading = keep.read();
        addTearDown(() => api.client.close());
      });

      test(
        'when the phone asks for its changes, '
        'then the PC answers through the relay ruddr.sh named, which the phone keeps as where it reached it.',
        () async {
          final changes = await api.changes();

          expect(
            [changes.build, ruddrSh.calls, keep.anywhere?.at.relays],
            [
              'anywhere',
              ['anywhere.homeRelay'],
              [relay.url],
            ],
          );
        },
      );

      test(
        'when the phone asks for its changes, and iroh opens a direct path to the server beside the relay\'s, '
        'then the phone keeps the relay and that path\'s address, one of the server\'s own, as where the server stands.',
        () async {
          await api.changes();
          final at = await _keptWithDirect(keep);

          expect(
            [
              at?.relays,
              at?.directs.isNotEmpty,
              at?.directs.every(endpoint.directs.contains),
            ],
            [
              [relay.url],
              true,
              true,
            ],
          );
        },
      );
    },
  );

  group(
    "Given a relay whose gate denies the phone's key, ruddr.sh naming it the home relay of the PC's server, "
    "and the phone keeping the PC Studio-PC with that server's EndpointId, its ways in answering at neither,",
    () {
      late RelayGate gate;
      late LocalRelay relay;
      late StandInRuddrSh ruddrSh;
      late PhoneKey key;
      late MemoryTokens keep;

      setUp(() async {
        final [port] = await freePorts(1);
        key = await PhoneKey.make();
        keep = MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
            endpointId: _denyingServer,
          ),
          key,
        );
        gate = await RelayGate.admitting((id) => id != key.endpointId);
        relay = await LocalRelay.start(gate);
        ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(_denyingServer)!] = relay.url;
      });

      test(
        'when the phone starts, each of its dials and tries through Anywhere waiting a minute at most, '
        'then its first look ends at the relay\'s denial, before its dial would give up, finding no way in.',
        () async {
          const dialWithin = Duration(minutes: 1);
          final looking = Stopwatch()..start();

          final found = await withPhoneWays(
            keep,
            _foundAtFirst,
            anywhere: throughIroh(
              ruddrSh: ruddrSh.address,
              relays: [relay.url],
              dialWithin: dialWithin,
            ),
            anywhereWithin: dialWithin,
          );
          final took = looking.elapsed;

          expect([took < dialWithin, found], [true, false]);
        },
      );

      test(
        "when the phone starts, waits past its endpoint's close and then past iroh's redials, looks again and waits past the close once more, "
        "then the gate was asked about the phone's key at its first look alone, and the phone found no way in (A441).",
        () async {
          final said = ReceivePort();
          final asks = <int>[];
          said.listen((_) => asks.add(gate.asksAbout(key.endpointId)));

          final found = await withPhoneWays(
            keep,
            _looksTwiceDenied(said.sendPort),
            anywhere: throughIroh(
              ruddrSh: ruddrSh.address,
              relays: [relay.url],
            ),
          );
          said.close();

          final [atFirst, beforeSecond, atSecond] = asks;
          expect(
            [atFirst, beforeSecond - atFirst, atSecond - beforeSecond, found],
            [greaterThan(0), 0, 0, false],
          );
        },
      );
    },
  );

  group(
    "Given a relay that admits the server's key, and a phone's once ruddr.sh admitted it by a pairing's ticket, "
    "and an endpoint in the server's place at it, passing each stream to the test PC behind it, which gives the token \"phone-token\" for the code KTF4QX, "
    "and ruddr.sh naming that relay its home relay, and a phone that keeps nothing, the PC's Wi-Fi's way in answering nothing,",
    () {
      late int port;
      late EndpointBehind endpoint;
      late StandInRuddrSh ruddrSh;
      late MemoryTokens keep;
      late PhoneWays ways;
      late ServerBackend backend;
      late List<Object?> codes;

      setUp(() async {
        final [wifi, nowhere] = await freePorts(2);
        port = wifi;
        codes = [];
        final behind = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) {
              codes.add(arguments['code']);
              return arguments['code'] == 'KTF4QX'
                  ? wire.PairingToken(
                      token: 'phone-token',
                      endpointId: endpoint.id,
                    ).toJson()
                  : null;
            },
          },
        )).port;
        final admitted = <String>{};
        ruddrSh = await StandInRuddrSh.start()
          ..onAdmit = (phone) => admitted.add(phone);
        final relay = await LocalRelay.start(
          await RelayGate.admitting(
            (id) => id == endpoint.id || admitted.contains(endpointIdHex(id)),
          ),
        );
        endpoint = await EndpointBehind.bind(
          behind: behind,
          relays: [relay.url],
        );
        await endpoint.untilAtItsRelay();
        ruddrSh.homeRelays[endpointIdHex(endpoint.id)!] = relay.url;
        keep = MemoryTokens();
        ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
          anywhere: irohAnywhere(
            keep: keep,
            ruddrSh: ruddrSh.address,
            relays: [relay.url],
          ),
        );
        final api = ClientApi.local(ways.server);
        addTearDown(() => api.client.close());
        backend = ServerBackend(api);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
        );
      });

      test(
        "when the phone pairs by the QR of 127.0.0.2, its port, KTF4QX, its key, Studio-PC, the server's EndpointId and the ticket 8tWqf3vZ…, "
        'then ruddr.sh admitted its key by that ticket, and it claimed with KTF4QX through Anywhere, keeping "phone-token".',
        () async {
          final phone = endpointIdHex((await keep.phoneKey()).endpointId)!;

          await backend.pairOnWiFi(
            PairingQr(
              addresses: const ['127.0.0.2'],
              port: port,
              code: 'KTF4QX',
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: endpoint.id,
              ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
            ),
          );

          expect(
            [ruddrSh.admissions, codes, await keep.read(), ways.server.address],
            [
              [
                (
                  server: endpointIdHex(endpoint.id)!,
                  ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
                  phone: phone,
                ),
              ],
              ['KTF4QX'],
              'phone-token',
              PhoneWays.anywhere,
            ],
          );
        },
      );
    },
  );

  group(
    "Given a relay, and an endpoint in the server's place at it, passing each stream to the test PC behind it, which answers with its build anywhere and says the phone is paired, and ruddr.sh naming no home relay for it, "
    'and the PC\'s Wi-Fi way in at 127.0.0.2, which says the phone is paired too, answering a claim with KTF4QX with "phone-token", the server\'s EndpointId, that relay as its home relay and, as its direct address, one that answers no more (S610), '
    'and a phone that keeps nothing, dialing that relay,',
    () {
      late int port;
      late EndpointBehind endpoint;
      late StandInRuddrSh ruddrSh;
      late FakeServer wifiPc;
      late List<String> relays;

      setUp(() async {
        final [wifi, gone] = await freePorts(2);
        port = wifi;
        final behind = (await fakeRuddr(
          0,
          build: 'anywhere',
          pairing: wire.PairingStand.paired,
          secure: testPcSecurity(),
        )).port;
        final relay = await LocalRelay.start(
          await RelayGate.admitting((_) => true),
        );
        endpoint = await EndpointBehind.bind(
          behind: behind,
          relays: [relay.url],
        );
        await endpoint.untilAtItsRelay();
        ruddrSh = await StandInRuddrSh.start();
        wifiPc = await fakeRuddr(
          wifi,
          address: InternetAddress('127.0.0.2'),
          pairing: wire.PairingStand.paired,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) =>
                arguments['code'] == 'KTF4QX'
                ? wire.PairingToken(
                    token: 'phone-token',
                    endpointId: endpoint.id,
                    homeRelay: relay.url,
                    directs: ['127.0.0.1:$gone'],
                  ).toJson()
                : null,
          },
        );
        relays = [relay.url];
      });

      test(
        "when the phone pairs by the QR of 127.0.0.2, its port, KTF4QX, its key, Studio-PC and the server's EndpointId, and hears it's paired, and the Wi-Fi goes, and the phone looks for its PC again and asks for its changes, "
        'then the PC answers through Anywhere, by the relay the claim named, and ruddr.sh was asked nothing.',
        () async {
          final paired = ReceivePort();
          addTearDown(paired.close);
          final away = _pairsThenAway(
            port: port,
            endpointId: endpoint.id,
            ruddrSh: ruddrSh.address,
            relays: relays,
            dialWithin: IrohAnywhere.dialsWithin,
            paired: paired.sendPort,
          );
          final wifiGoes = await paired.first.timeout(_pairsWithin);
          await wifiPc.stop();
          (wifiGoes as SendPort).send(null);
          final (:found, :build) = await away.timeout(_pairsWithin);

          expect(
            [found, build, ruddrSh.calls],
            [PhoneWays.anywhere, 'anywhere', isEmpty],
          );
        },
      );
    },
  );

  group(
    "Given a relay, and an endpoint in the server's place at it, passing each stream to the test PC behind it, which answers with its build anywhere and says the phone is paired, and ruddr.sh naming that relay its home relay, "
    'and a socket at a port of 127.0.0.1 that takes what comes to it and answers nothing, '
    'and the PC\'s Wi-Fi way in at 127.0.0.2, which says the phone is paired too, answering a claim with KTF4QX with "phone-token", the server\'s EndpointId and, as its direct address alone, that socket\'s (S610), '
    'and a phone that keeps nothing, dialing another relay, the one it knows, each of its dials through Anywhere waiting two seconds at most,',
    () {
      late int port;
      late EndpointBehind endpoint;
      late StandInRuddrSh ruddrSh;
      late FakeServer wifiPc;
      late List<String> relays;
      late int? askedAtItsFirst;

      setUp(() async {
        final [wifi] = await freePorts(1);
        port = wifi;
        final behind = (await fakeRuddr(
          0,
          build: 'anywhere',
          pairing: wire.PairingStand.paired,
          secure: testPcSecurity(),
        )).port;
        final relay = await LocalRelay.start(
          await RelayGate.admitting((_) => true),
        );
        endpoint = await EndpointBehind.bind(
          behind: behind,
          relays: [relay.url],
        );
        await endpoint.untilAtItsRelay();
        ruddrSh = await StandInRuddrSh.start();
        ruddrSh.homeRelays[endpointIdHex(endpoint.id)!] = relay.url;
        final silent = await RawDatagramSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(silent.close);
        // How many calls ruddr.sh had taken as the first datagram came.
        askedAtItsFirst = null;
        silent.listen((event) {
          if (event == RawSocketEvent.read && silent.receive() != null) {
            askedAtItsFirst ??= ruddrSh.calls.length;
          }
        });
        wifiPc = await fakeRuddr(
          wifi,
          address: InternetAddress('127.0.0.2'),
          pairing: wire.PairingStand.paired,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) =>
                arguments['code'] == 'KTF4QX'
                ? wire.PairingToken(
                    token: 'phone-token',
                    endpointId: endpoint.id,
                    directs: ['127.0.0.1:${silent.port}'],
                  ).toJson()
                : null,
          },
        );
        final known = await LocalRelay.start(
          await RelayGate.admitting((_) => true),
        );
        relays = [known.url];
      });

      test(
        "when the phone pairs by the QR of 127.0.0.2, its port, KTF4QX, its key, Studio-PC and the server's EndpointId, and hears it's paired, and the Wi-Fi goes, and the phone looks for its PC again and asks for its changes, "
        'then the phone dialled the address the claim named before it asked ruddr.sh, and the PC answers through the relay ruddr.sh named.',
        () async {
          final paired = ReceivePort();
          addTearDown(paired.close);
          final away = _pairsThenAway(
            port: port,
            endpointId: endpoint.id,
            ruddrSh: ruddrSh.address,
            relays: relays,
            dialWithin: const Duration(seconds: 2),
            paired: paired.sendPort,
          );
          final wifiGoes = await paired.first.timeout(_pairsWithin);
          await wifiPc.stop();
          (wifiGoes as SendPort).send(null);
          final (:found, :build) = await away.timeout(_pairsWithin);

          expect(
            [askedAtItsFirst, ruddrSh.calls, found, build],
            [
              0,
              ['anywhere.homeRelay'],
              PhoneWays.anywhere,
              'anywhere',
            ],
          );
        },
      );
    },
  );
}

/// Where a phone that keeps nothing found its PC, and the build its changes
/// named, once it paired on the Wi-Fi by the QR of 127.0.0.2, [port],
/// KTF4QX, its key, Studio-PC and [endpointId], heard it's paired, and
/// told [paired] so with a port that the test answers once the Wi-Fi is
/// gone; then it looked for its PC again, and asked its backend's own client
/// for its changes (mechanics only). It reaches Anywhere through iroh as
/// the app does ([irohAnywhere]), asking ruddr.sh at [ruddrSh] and dialing
/// [relays], each dial waiting [dialWithin] at most. In an isolate of its
/// own, as the phone's app runs in one (on_phone.dart): its pairing's watch
/// takes the PC's pinned https there, which a test's isolate, whose runner
/// opened the first WebSocket, never does.
Future<({Uri found, String build})> _pairsThenAway({
  required int port,
  required String endpointId,
  required String ruddrSh,
  required List<String> relays,
  required Duration dialWithin,
  required SendPort paired,
}) => Isolate.run(() async {
  final [nowhere] = await freePorts(1);
  final keep = MemoryTokens();
  final ways = await PhoneWays.start(
    keep: keep,
    built: Uri.parse('http://127.0.0.1:$nowhere/'),
    anywhere: irohAnywhere(
      keep: keep,
      ruddrSh: ruddrSh,
      relays: relays,
      dialWithin: dialWithin,
    ),
  );
  final api = ClientApi.local(ways.server);
  final backend = ServerBackend(api);
  try {
    await backend.startPairing(
      keep: keep,
      platform: TargetPlatform.android,
      phone: true,
      ways: ways,
    );
    await backend.pairOnWiFi(
      PairingQr(
        addresses: const ['127.0.0.2'],
        port: port,
        code: 'KTF4QX',
        key: testPcKey,
        name: 'Studio-PC',
        endpointId: endpointId,
      ),
    );
    await until(
      () => backend.pairing.value == AppPairing.paired,
      what: 'the phone to hear it is paired',
    );
    final wifiGone = ReceivePort();
    paired.send(wifiGone.sendPort);
    await wifiGone.first.timeout(_pairsWithin);
    wifiGone.close();
    final found = await ways.server.lookAgain();
    final changes = await api.changes();
    return (found: found, build: changes.build);
  } finally {
    await backend.end();
    api.client.close();
  }
});

/// Longer than a phone takes to pair on the Wi-Fi and hear it's paired, and
/// to reach its PC through Anywhere once its Wi-Fi is gone, each dial
/// waiting its longest.
const _pairsWithin = Duration(minutes: 2);

/// Where [keep] keeps Anywhere's server standing once it keeps a direct
/// address of it: at once where it does already, else as it keeps one
/// within [_pathWithin]; none where it keeps none.
Future<AnywhereAt?> _keptWithDirect(MemoryTokens keep) async {
  if (keep.anywhere?.at case final at? when at.directs.isNotEmpty) return at;
  return keep.anywhereKept
      .firstWhere((at) => at.directs.isNotEmpty)
      .then<AnywhereAt?>((at) => at)
      .timeout(_pathWithin, onTimeout: () => null);
}

/// Longer than iroh takes to open a direct path beside a relay's on one
/// machine: at once, in the same report as the relay's (measured, iroh
/// 1.6.0).
const _pathWithin = Duration(seconds: 10);

/// A server's EndpointId no endpoint holds, as a PC that's off.
const _denyingServer = '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo';

/// Longer than iroh takes to stop dialling a relay that denied the
/// phone's key once its endpoint closes: about a second, its redials
/// meanwhile a few tens of milliseconds apart (measured, iroh 1.6.0).
const _pastItsClose = Duration(seconds: 3);

/// Longer than iroh waits between its redials of a relay that denied the
/// phone's key while its endpoint stands, past its first: about 1, 2, 3.5
/// and 6 s, each a call to ruddr.sh (measured, iroh 1.6.0; anywhere.md,
/// *How the two meet*: "Each try they'd make is a call to ruddr.sh, about
/// every 2 s"). A redial between two looks comes within it.
const _pastItsRedials = Duration(seconds: 7);

/// How long a watch waits for what it hears, its connection dialled.
const _watchWithin = Duration(minutes: 1);

/// The phone's changes and its machine's first event, asked at once.
Future<(String, wire.MachineEventKind)> _changesAndWatchAtOnce(
  PhoneWays _,
  ClientApi api,
) async {
  final (changes, event) = await (
    api.changes(),
    api.watchMachine().first.timeout(_watchWithin),
  ).wait;
  return (changes.build, event.kind);
}

/// The first event of a watch of the phone's machine opened again once the
/// one it opened first is lost, as the backend's reconnect opens it: that
/// first one told [heard] once it heard its first reading, for the test to
/// close the connection it came through.
Future<wire.MachineEventKind> Function(PhoneWays ways, ClientApi api)
_watchedAgainOnceLost(SendPort heard) => (_, api) async {
  final first = Completer<void>();
  final lost = Completer<void>();
  void ends([Object? _]) {
    if (!lost.isCompleted) lost.complete();
  }

  final watch = api.watchMachine().listen(
    (_) {
      if (!first.isCompleted) first.complete();
    },
    onError: ends,
    onDone: ends,
  );
  await first.future.timeout(_watchWithin);
  heard.send(null);
  await lost.future.timeout(_watchWithin);
  await watch.cancel();
  return (await api.watchMachine().first.timeout(_watchWithin)).kind;
};

/// Whether the phone found its PC again, once it looked again.
Future<bool> _looksAgain(PhoneWays ways, ClientApi _) async {
  await ways.server.lookAgain();
  return ways.server.found;
}

/// Whether the phone's first look, as it started, found a way in.
Future<bool> _foundAtFirst(PhoneWays ways, ClientApi _) async =>
    ways.server.found;

/// Whether the phone found a way in, once it started and waited past its
/// endpoint's close, waited past iroh's redials, then looked again and
/// waited past the close once more; [said] told at the end of each wait,
/// for the test to count the relay's asks there. iroh's clock is its own,
/// so the test waits it out.
Future<bool> Function(PhoneWays ways, ClientApi api) _looksTwiceDenied(
  SendPort said,
) => (ways, _) async {
  await Future<void>.delayed(_pastItsClose);
  said.send(null);
  await Future<void>.delayed(_pastItsRedials);
  said.send(null);
  await ways.server.lookAgain();
  await Future<void>.delayed(_pastItsClose);
  said.send(null);
  return ways.server.found;
};
