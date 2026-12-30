import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart' show apiBehind;

import '../support/anywhere_ways.dart';
import '../support/fake_api.dart';
import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';
import '../support/phone_network.dart';
import 'server_backend_test.dart' show backendOver;

/// The phone's look for its PC costs no trip that it needn't (A616): the look
/// leaves its connection for what opens next, the way the phone went by last
/// waits for no other, a look for a nearer way never holds the one for a
/// connection just lost, and what the phone asks goes as its PC is found.

/// The Wi-Fi's way in and the tailnet's, on one port.
final wifi = InternetAddress('127.0.0.2');
final tailnet = InternetAddress('127.0.0.1');

/// Studio-PC, its ways in at [addresses] on [port].
PairedPc studioAt(
  int port, {
  List<String> addresses = const ['127.0.0.2', '127.0.0.1'],
  String key = testPcKey,
}) => PairedPc(
  addresses: addresses,
  port: port,
  key: key,
  name: 'Studio-PC',
  endpointId: testServerId,
);

/// So long that no test waits it out: what would wait for it never comes.
const anHour = Duration(hours: 1);

void main() {
  setUp(reachLoopback);

  test('Given a phone at home that keeps Studio-PC, '
      'when it starts, and watches its machine, '
      "then Studio-PC took one connection, the look's own.", () async {
    var connections = 0;
    final pc = await fakeRuddr(
      0,
      secure: testPcSecurity(),
      takes: () async {
        connections++;
        return true;
      },
    );

    await StandingPhone.start(
      MemoryTokens('phone-token', studioAt(pc.port, addresses: ['127.0.0.1'])),
    );

    expect(connections, 1);
  });

  test("Given a phone that keeps Studio-PC, Ruddr's window closed, "
      'when a push has it ask for its changes, '
      "then Studio-PC took one connection, the look's own.", () async {
    var connections = 0;
    final pc = await fakeRuddr(
      0,
      secure: testPcSecurity(),
      takes: () async {
        connections++;
        return true;
      },
    );

    final api = await apiBehind(
      keep: MemoryTokens(
        'phone-token',
        studioAt(pc.port, addresses: ['127.0.0.1']),
      ),
      built: null,
    );
    addTearDown(api.close);
    await api.changes();

    expect(connections, 1);
  });

  test(
    "Given a machine that holds another key than Studio-PC's at its address, "
    'when the phone starts, '
    'then it finds no PC, and nothing was ever sent there.',
    () async {
      final [port] = await freePorts(1);
      final other = await SilentPc.at(tailnet, port);

      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          studioAt(port, addresses: ['127.0.0.1'], key: otherPcKey),
        ),
        built: null,
      );
      addTearDown(ways.end);

      expect((ways.server.found, other.taken.length), (false, 0));
    },
  );

  test(
    'Given a phone whose look waits for Office-PC, which never answers at 127.0.0.1, '
    'when it pairs with Studio-PC at that address, on another port, and looks again, '
    'then it finds Studio-PC there.',
    () async {
      final [officePort, studioPort] = await freePorts(2);
      await SilentPc.at(
        tailnet,
        officePort,
        takes: () => Completer<bool>().future,
      );
      await SilentPc.at(tailnet, studioPort);
      final ways = await PhoneWays.ready(
        keep: MemoryTokens(
          'phone-token',
          studioAt(officePort, addresses: ['127.0.0.1']),
        ),
        built: null,
        within: anHour,
      );
      addTearDown(ways.end);
      unawaited(ways.begin());
      await pumpEventQueue();
      final studio = studioAt(studioPort, addresses: ['127.0.0.1']);

      ways.paired(studio, address: studio.ways.single);
      await ways.server.lookAgain().timeout(const Duration(seconds: 20));

      expect(
        (ways.server.found, ways.server.address),
        (true, studio.ways.single),
      );
    },
  );

  test(
    'Given a phone whose look found Studio-PC, which closed the connection the look left, '
    'when the phone asks for its changes, '
    'then Studio-PC answers, on another.',
    () async {
      final [port] = await freePorts(1);
      final before = await SilentPc.at(tailnet, port);
      final keep = MemoryTokens(
        'phone-token',
        studioAt(port, addresses: ['127.0.0.1']),
      );
      final ways = await PhoneWays.start(
        keep: keep,
        built: null,
        streams: false,
      );
      addTearDown(ways.end);
      final api = ClientApi.local(ways.server);
      addTearDown(api.close);
      await before.stop();
      await until(
        () => !ways.pins.standsAt(keep.pc!.ways.single),
        what: 'the phone to hear its end',
      );
      await fakeRuddr(port, build: 'b2', secure: testPcSecurity());

      final changes = await api.changes();

      expect(changes.build, 'b2');
    },
  );

  group(
    "Given a phone just home that went by its tailnet's way last, 127.0.0.1, where Studio-PC answers, its Wi-Fi's at 127.0.0.2 yet to answer,",
    () {
      late int port;
      late SilentPc onTailnet;
      late Completer<void> wifiAnswers;
      late MemoryTokens keep;

      setUp(() async {
        [port] = await freePorts(1);
        onTailnet = await SilentPc.at(tailnet, port);
        wifiAnswers = Completer();
        await SilentPc.at(wifi, port, takes: () => takenOnce(wifiAnswers));
        keep = MemoryTokens('phone-token', studioAt(port))..way = '127.0.0.1';
      });

      test('when it looks for Studio-PC, '
          "then it goes to the tailnet's, and waits for no other.", () async {
        final ways = await PhoneWays.start(
          keep: keep,
          built: null,
          within: anHour,
        );
        addTearDown(ways.end);

        expect(
          (ways.server.address.host, wifiAnswers.isCompleted),
          ('127.0.0.1', false),
        );
      });

      group("when it went to the tailnet's, and the Wi-Fi's then answers,", () {
        late PhoneWays ways;

        setUp(() async {
          ways = await PhoneWays.start(keep: keep, built: null, within: anHour);
          addTearDown(ways.end);
          final moves = Completer<void>();
          ways.server.moved.addListener(moves.complete);
          wifiAnswers.complete();
          await moves.future.timeout(const Duration(seconds: 20));
        });

        test("then it goes over to the Wi-Fi's.", () {
          expect(ways.server.address.host, '127.0.0.2');
        });

        test(
          "then the connection the look left at the tailnet's is closed, nothing sent on it.",
          () async {
            final left = onTailnet.taken.single;
            await left.ended.timeout(const Duration(seconds: 20));

            expect(left.sent, isEmpty);
          },
        );

        test("then its keychain keeps the Wi-Fi's as the last.", () {
          expect(keep.way, '127.0.0.2');
        });
      });
    },
  );

  test(
    "Given a phone at home, its Wi-Fi's way at 127.0.0.2 and its tailnet's at 127.0.0.1, Studio-PC answering at the Wi-Fi's, "
    "when it went to the Wi-Fi's, and the tailnet's then answers, "
    "then the connection at the tailnet's is closed, nothing sent on it.",
    () async {
      final [port] = await freePorts(1);
      final tailnetAnswers = Completer<void>();
      final onTailnet = await SilentPc.at(
        tailnet,
        port,
        takes: () => takenOnce(tailnetAnswers),
      );
      await SilentPc.at(wifi, port);
      final ways = await PhoneWays.start(
        keep: MemoryTokens('phone-token', studioAt(port)),
        built: null,
        within: anHour,
      );
      addTearDown(ways.end);

      tailnetAnswers.complete();
      await until(
        () => onTailnet.taken.isNotEmpty,
        what: "the tailnet's to answer",
      );
      final late = onTailnet.taken.single;
      await late.ended.timeout(const Duration(seconds: 20));

      expect((ways.server.address.host, late.sent.length), ('127.0.0.2', 0));
    },
  );

  test(
    "Given a phone away from home that went through Anywhere last, its Wi-Fi's way and its tailnet's silent, "
    'when it looks for Studio-PC, '
    'then it goes through Anywhere, and waits out neither.',
    () async {
      final [port] = await freePorts(1);
      Future<bool> never() => Completer<bool>().future;
      await SilentPc.at(wifi, port, takes: never);
      await SilentPc.at(tailnet, port, takes: never);
      final behind = await fakeRuddr(0, secure: testPcSecurity());

      final ways = await PhoneWays.start(
        keep: MemoryTokens('phone-token', studioAt(port))
          ..way = PhoneWays.anywhere.host,
        built: null,
        within: anHour,
        anywhere: StandInAnywhere(behind: behind.port),
        ahead: anHour,
      );
      addTearDown(ways.end);

      expect(ways.server.address, PhoneWays.anywhere);
    },
  );

  test(
    "Given a phone that went to Studio-PC through Anywhere, its Wi-Fi's way yet to answer, "
    "when the Wi-Fi's answers, and no stream opens there, "
    'then it was tried there once, and the phone stays on Anywhere.',
    () async {
      final [port] = await freePorts(1);
      final wifiAnswers = Completer<void>();
      await SilentPc.at(wifi, port, takes: () => takenOnce(wifiAnswers));
      final behind = await fakeRuddr(0, secure: testPcSecurity());
      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          studioAt(port, addresses: [wifi.address]),
        )..way = PhoneWays.anywhere.host,
        built: null,
        within: anHour,
        anywhere: StandInAnywhere(behind: behind.port),
      );
      addTearDown(ways.end);
      final tried = <String>[];
      final fails = Completer<void>();
      ways.server.opensAt = (at) async {
        tried.add(at.host);
        if (!fails.isCompleted) fails.complete();
        return false;
      };

      wifiAnswers.complete();
      await fails.future.timeout(const Duration(seconds: 20));
      await pumpEventQueue();

      expect(
        (tried.join(', '), ways.server.address),
        ('127.0.0.2', PhoneWays.anywhere),
      );
    },
  );

  test(
    "Given a phone on its tailnet's way, watching its machine, its Wi-Fi's silent, "
    'when it comes back to the front, and its connection turns out to have ended meanwhile, '
    "then its watch hears Studio-PC again on the tailnet's, the Wi-Fi's still silent.",
    () async {
      final behind = await fakeRuddr(0, secure: testPcSecurity());
      final network = PhoneNetwork();
      final port = await network.to(behind.port);
      await SilentPc.at(wifi, port, takes: () => Completer<bool>().future);
      final phone = await StandingPhone.start(
        MemoryTokens('phone-token', studioAt(port)),
        within: anHour,
      );

      await phone.networkChanges();
      network
        ..goes()
        ..returns();
      await phone.untilHeard(2).timeout(const Duration(seconds: 30));

      expect((await phone.stands()).host, '127.0.0.1');
    },
  );

  group(
    "Given a phone that holds its token and looks for Studio-PC, its pairing's watch open and unanswered,",
    () {
      late FakeApi api;
      late Completer<void> pcAnswers;
      late PhoneWays ways;
      late ServerBackend backend;

      setUp(() async {
        pcAnswers = Completer();
        final pc = await fakeRuddr(
          0,
          secure: testPcSecurity(),
          takes: () => takenOnce(pcAnswers),
        );
        final keep = MemoryTokens(
          'phone-token',
          studioAt(pc.port, addresses: ['127.0.0.1']),
        );
        ways = await PhoneWays.ready(keep: keep, built: null, within: anHour);
        addTearDown(ways.end);
        api = FakeApi();
        backend = backendOver(api);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
        );
        unawaited(ways.begin());
        await pumpEventQueue();
      });

      /// Studio-PC answers, and the phone's look finds it.
      Future<void> found() async {
        pcAnswers.complete();
        await until(() => ways.server.found, what: 'the look to find it');
        await pumpEventQueue();
      }

      test('when the look is still under way, '
          'then what it asks waits.', () {
        expect(api.paired, isFalse);
      });

      test('when the look finds Studio-PC, '
          'then what it asks goes, the watch still unanswered.', () async {
        await found();

        expect(
          (goes: api.paired, stands: backend.pairing.value),
          (goes: true, stands: AppPairing.unknown),
        );
      });

      test(
        'when the look finds Studio-PC, and the watch says that the phone is paired no more, '
        'then what it asks waits, and it stands unpaired.',
        () async {
          await found();
          api.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.held),
          );
          await pumpEventQueue();

          expect(
            (goes: api.paired, stands: backend.pairing.value),
            (goes: false, stands: AppPairing.unpaired),
          );
        },
      );
    },
  );

  test(
    'Given a phone paired with Studio-PC, which unpaired it meanwhile and refuses what it asks, '
    'when it starts, its list on its way, '
    'then the first stream it opens is the one that says so, and it stands unpaired, its token forgotten.',
    () async {
      final opened = <String>[];
      final streams = StreamController<OpenedStream>(sync: true)
        ..stream.listen(
          (stream) => opened.add("${stream.endpoint}.${stream.method}"),
        );
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        pairing: wire.PairingStand.held,
        refusing: {'chats.watchList', 'projects.watch'},
        taking: 'another-token',
        opened: streams,
      );

      final stands = await standsOnceTold(
        MemoryTokens(
          'phone-token',
          studioAt(pc.port, addresses: ['127.0.0.1']),
        ),
      );

      expect(
        (first: opened.first, stands: stands),
        (
          first: 'pairing.watch',
          stands: (pairing: AppPairing.unpaired, token: null),
        ),
      );
    },
  );
}

/// How a phone that keeps [keep] stands, and the token it keeps then, once
/// its PC said that it's paired no more: its backend started as the app
/// starts it, its list watched. In an isolate of its own, as [onPhone].
Future<({AppPairing pairing, String? token})> standsOnceTold(
  MemoryTokens keep,
) => Isolate.run(() async {
  final ways = await PhoneWays.ready(keep: keep, built: null);
  final backend = ServerBackend(ClientApi.local(ways.server));
  await backend.startPairing(
    keep: keep,
    platform: TargetPlatform.android,
    phone: true,
    ways: ways,
  );
  final list = backend.watchChats().listen((_) {}, onError: (Object _) {});
  unawaited(ways.begin());
  await until(
    () => backend.pairing.value == AppPairing.unpaired,
    what: 'the phone to stand unpaired',
  );
  final stands = (pairing: backend.pairing.value, token: await keep.read());
  await list.cancel();
  await backend.end();
  await ways.end();
  return stands;
});
