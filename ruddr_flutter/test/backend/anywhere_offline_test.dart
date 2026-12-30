@Tags(['server'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:iroh_flutter/iroh_flutter.dart' show SecretKey;
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart' show PassSide;
import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/backend/phone_key.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/direct_server.dart';
import '../support/iroh.dart';
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';
import '../support/phone_network.dart';
import '../support/relayed_server.dart';
import '../support/served_endpoint.dart';

/// A phone away from home that loses its network for a while, as in a lift
/// or on the metro (A566; anywhere.md, *How the two meet*): within 5 s of
/// the network's return it's through to its PC again, on the one connection
/// to it. iroh, its relays and its endpoints are this machine's, and all the
/// phone reaches goes through a network the test takes away.
void main() {
  group(
    'Given a phone away from home, its network gone since it watched Studio-PC through a relay, and the PC lost,',
    () {
      late _Away away;

      setUpAll(() async {
        reachLoopback();
        away = await _Away.watches();
        away.network.goes();
        await away.untilLost();
      });

      group('when the network is back, and the phone is told,', () {
        late Duration took;
        late int asked;
        late int homeRelays;

        setUpAll(() async {
          final before = away.asksOfThePhone();
          final homesBefore = away.asksOfTheHomeRelay();
          final waiting = Stopwatch()..start();
          away.network.returns();
          await away.phone.networkChanges();
          await away.untilHeardAgain();
          took = waiting.elapsed;
          asked = away.asksOfThePhone() - before;
          homeRelays = away.asksOfTheHomeRelay() - homesBefore;
        });

        test('then it hears the PC again within 5 s.', () {
          expect(took, lessThan(_backWithin));
        });

        test('then the relay asked ruddr.sh about it once.', () {
          expect(asked, 1);
        });

        test('then it asked ruddr.sh for no home relay.', () {
          expect(homeRelays, 0);
        });
      });
    },
  );

  group(
    'Given a phone away from home, its signal gone since it watched Studio-PC through a relay, nothing it sends passing, and the PC lost,',
    () {
      late _Away away;

      setUp(() async {
        reachLoopback();
        away = await _Away.watches();
        away.network.goesSilent();
        await away.untilLost();
      });

      test('when the signal is back, and the phone is told, '
          'then it hears the PC again within 5 s.', () async {
        final waiting = Stopwatch()..start();
        away.network.returns();
        await away.phone.networkChanges();
        await away.untilHeardAgain();
        final took = waiting.elapsed;

        expect(took, lessThan(_backWithin));
      });
    },
  );

  group(
    'Given a phone away from home that watches Studio-PC through a relay, in front of you,',
    () {
      late _Away away;

      setUpAll(() async {
        reachLoopback();
        away = await _Away.watches();
      });

      group(
        'when its signal goes, nothing it sends passing, and is back, the phone told, as soon as it says that the PC is out of reach,',
        () {
          late Duration said;
          late Duration took;

          setUpAll(() async {
            final silence = Stopwatch()..start();
            away.network.goesSilent();
            await away.untilLost();
            said = silence.elapsed;

            final waiting = Stopwatch()..start();
            away.network.returns();
            await away.phone.networkChanges();
            await away.untilHeardAgain();
            took = waiting.elapsed;
          });

          test('then it waited its ten seconds to say so (A597).', () {
            expect(
              said,
              allOf(
                greaterThan(Reach.askAfter),
                lessThan(Reach.lostAfter * 1.5),
              ),
            );
          });

          test('then it hears the PC again within 5 s (A566).', () {
            expect(took, lessThan(_backWithin));
          });
        },
      );
    },
  );

  group(
    'Given a phone away from home that watches Studio-PC through a relay, no direct path between them,',
    () {
      late _Away away;

      setUp(() async {
        reachLoopback();
        away = await _Away.watches();
      });

      test('when its signal goes, nothing it sends passing, '
          'then its PC is out of reach within seconds.', () async {
        final silence = Stopwatch()..start();
        away.network.goesSilent();
        await away.untilLost();
        final said = silence.elapsed;

        expect(said, lessThan(Reach.lostAfter * 1.5));
      });

      test(
        'when it changes to another network, where nothing it opened before passes, and is told, '
        'then it hears the PC again before it would find their connection silent by itself.',
        () async {
          final waiting = Stopwatch()..start();
          away.network.changes();
          await away.phone.networkChanges();
          await away.untilHeardAgain();
          final took = waiting.elapsed;

          expect(took, lessThan(IrohAnywhere.silentWithin));
        },
      );

      test(
        'when you come back to Ruddr, and their connection stands at rest until its next ping, '
        'then the phone is on the one connection still, nothing asked of ruddr.sh.',
        () async {
          final before = away.asksOfThePhone();
          final pings = away.server.pings;
          await away.phone.networkChanges();
          await until(
            () => away.server.pings > pings,
            what: 'the server to hear a ping',
          );
          final stands = await away.phone.stands();

          expect(
            (
              openings: stands.openings,
              taken: away.server.taken,
              standing: away.server.standing,
              asked: away.asksOfThePhone() - before,
            ),
            (openings: 1, taken: 1, standing: 1, asked: 0),
          );
        },
      );
    },
  );

  group("Given a phone away from home and Studio-PC's one relay,", () {
    late SecretKey key;
    late RelayGate gate;
    late LocalRelay relay;
    late StandInRuddrSh ruddrSh;
    late PairedPc studio;
    late PhoneKey phoneKey;

    /// How far ahead of the machine's time the phone's is.
    late Duration ahead;

    /// The phone's way through Anywhere, each of its dials waiting
    /// [dialWithin].
    late IrohAnywhere Function({required Duration dialWithin}) phone;

    setUp(() async {
      reachLoopback();
      await loadIroh();
      key = SecretKey.generate();
      final id = endpointIdOf(key.publicKey.asBytes());
      gate = await RelayGate.admitting((_) => true);
      relay = await LocalRelay.start(gate);
      ruddrSh = await StandInRuddrSh.start();
      phoneKey = await PhoneKey.make();
      ahead = Duration.zero;
      final [port] = await freePorts(1);
      studio = _studio(port: port, endpointId: id);
      phone = ({required dialWithin}) {
        final anywhere = irohAnywhere(
          keep: MemoryTokens('phone-token', studio, phoneKey)
            ..anywhere = (
              server: id,
              at: (relays: [relay.url], directs: const []),
            ),
          ruddrSh: ruddrSh.address,
          relays: [relay.url],
          dialWithin: dialWithin,
          now: () => DateTime.now().add(ahead),
        );
        addTearDown(anywhere.close);
        return anywhere;
      };
    });

    /// Studio-PC's server, once it's at the relay.
    Future<ServedEndpoint> comes() async {
      final endpoint = await ServedEndpoint.binds(
        relays: [relay.url],
        key: key,
      );
      addTearDown(endpoint.close);
      final server = ServedEndpoint(endpoint, behind: studio.port);
      await server.untilAtItsRelay();
      return server;
    }

    test(
      'and the server not there yet as the phone dialled it, its dial out of time, '
      'when the server is there, the phone dials it again, and both dials come through, '
      'then one connection stands.',
      () async {
        // Long enough for the second dial, with the server there.
        final anywhere = phone(dialWithin: const Duration(seconds: 3));
        await anywhere.reach(studio);

        final server = await comes();
        final reached = await anywhere.reach(studio);
        await until(() => server.taken > 1, what: 'both dials');
        await server
            .untilStanding(1)
            .timeout(const Duration(seconds: 5), onTimeout: () {});

        expect(
          (reached: reached, taken: server.taken, standing: server.standing),
          (reached: true, taken: 2, standing: 1),
        );
      },
    );

    test(
      'the server not there yet as the phone dials it, '
      "when the server is there and the phone's network changes, "
      'then the phone reaches it, and the try it left behind asks ruddr.sh for no home relay.',
      () async {
        final anywhere = phone(dialWithin: IrohAnywhere.dialsWithin);
        final reaching = anywhere.reach(studio);
        await until(
          () => gate.asksAbout(phoneKey.endpointId) > 0,
          what: 'the phone to come to the relay',
        );
        await comes();

        ahead = IrohAnywhere.newFor;
        anywhere.networkChanged();
        final reached = await reaching;
        // Longer than an endpoint takes to close with a dial under way.
        await ruddrSh.called.timeout(
          const Duration(seconds: 5),
          onTimeout: () {},
        );

        expect(
          (reached: reached, asks: ruddrSh.calls.length),
          (reached: true, asks: 0),
        );
      },
    );

    test('the server there, '
        "when the phone's way closes as its dial begins, "
        'then the dial reaches nothing, and no connection stands.', () async {
      final server = await comes();
      final anywhere = phone(dialWithin: IrohAnywhere.dialsWithin);

      final reaching = anywhere.reach(studio);
      await anywhere.close();
      final reached = await reaching;

      expect(
        (reached: reached, taken: server.taken),
        (reached: false, taken: 0),
      );
    });

    test(
      'the relay out of reach for two dials, as on a Wi-Fi whose router lost the internet, '
      'when the relay is back, nothing telling the phone, and it dials again, '
      'then it reaches the server within 5 s.',
      () async {
        final anywhere = phone(dialWithin: IrohAnywhere.dialsWithin);
        await relay.goes();
        await anywhere.reach(studio);
        await anywhere.reach(studio);

        await relay.serves();
        await comes();
        final waiting = Stopwatch()..start();
        final reached = await anywhere.reach(studio);
        final took = waiting.elapsed;

        expect(reached, isTrue);
        expect(took, lessThan(_backWithin));
      },
    );
  });

  group(
    "Given a phone away from home on the one connection to Studio-PC's server, a direct path and no relay between them,",
    () {
      late DirectServer server;
      late PassSide stream;

      setUp(() async {
        reachLoopback();
        server = await DirectServer.start();
        final [port] = await freePorts(1);
        final studio = _studio(port: port, endpointId: server.id);
        final anywhere = irohAnywhere(
          keep: MemoryTokens('phone-token', studio)
            ..anywhere = (
              server: server.id,
              at: (relays: const [], directs: [server.at]),
            ),
          ruddrSh: (await StandInRuddrSh.start()).address,
        );
        addTearDown(anywhere.close);
        await anywhere.reach(studio);
        stream = await anywhere.open(studio);
      });

      test(
        'when the server falls silent, '
        "then the connection stands past a relayed one's 10 s, for iroh to give up.",
        () async {
          final silence = Stopwatch()..start();
          server.fallsSilent();
          await stream.sends
              .drain<void>()
              .then((_) {}, onError: (Object _) {})
              .timeout(const Duration(minutes: 1));
          final stood = silence.elapsed;

          expect(stood, greaterThan(IrohAnywhere.silentWithin * 2));
        },
      );
    },
  );
}

/// The rule (A566): within it of the network's return, the phone is through
/// to its PC or dials it anew.
const _backWithin = Duration(seconds: 5);

/// The PC the phone keeps, its ways in at [port] answering nothing.
PairedPc _studio({required int port, required String endpointId}) => PairedPc(
  addresses: const ['127.0.0.2', '127.0.0.1'],
  port: port,
  key: testPcKey,
  name: 'Studio-PC',
  endpointId: endpointId,
);

/// A phone away from home and what it reaches its PC through, mechanics only:
/// its own network, Ruddr's one relay and ruddr.sh over it, and Studio-PC's
/// server at that relay, no direct path to it.
final class _Away {
  _Away._(
    this.network,
    this._gate,
    this._ruddrSh,
    this._key,
    this.server,
    this.phone,
  );

  final PhoneNetwork network;
  final RelayGate _gate;
  final StandInRuddrSh _ruddrSh;
  final PhoneKey _key;
  final RelayedServer server;
  final StandingPhone phone;

  /// One whose phone heard its PC.
  static Future<_Away> watches() async {
    final network = PhoneNetwork();
    final [port, behind] = await freePorts(2);
    await fakeRuddr(behind, build: 'anywhere', secure: testPcSecurity());
    final gate = await RelayGate.admitting((_) => true);
    final relay = await LocalRelay.start(gate, over: network);
    final server = await RelayedServer.start(behind: behind, relay: relay);
    final ruddrSh = await StandInRuddrSh.start();
    ruddrSh.homeRelays[endpointIdHex(server.id)!] = relay.phonesUrl;
    final key = await PhoneKey.make();
    final phone = await StandingPhone.start(
      MemoryTokens(
          'phone-token',
          _studio(port: port, endpointId: server.id),
          key,
        )
        ..anywhere = (
          server: server.id,
          at: (relays: [relay.phonesUrl], directs: const []),
        ),
      anywhere: throughIroh(
        ruddrSh: await network.urlOf(ruddrSh.address),
        relays: [relay.phonesUrl],
      ),
    );
    return _Away._(network, gate, ruddrSh, key, server, phone);
  }

  /// How many times the relay asked ruddr.sh about the phone until now.
  int asksOfThePhone() => _gate.asksAbout(_key.endpointId);

  /// How many times the phone asked ruddr.sh for its PC's home relay until
  /// now.
  int asksOfTheHomeRelay() =>
      _ruddrSh.calls.where((call) => call == 'anywhere.homeRelay').length;

  /// Until the phone reads its PC as out of reach.
  Future<void> untilLost() => until(
    () async => (await phone.stands()).everLost,
    what: 'the phone to lose its PC',
  );

  /// Until the phone's watch hears its PC for the second time.
  Future<void> untilHeardAgain() =>
      phone.untilHeard(2).timeout(const Duration(minutes: 2));
}
