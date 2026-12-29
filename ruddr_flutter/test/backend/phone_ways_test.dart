import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import '../support/anywhere_ways.dart';
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import '../support/fake_api.dart';
import '../support/iroh.dart' show until;
import '../support/keychains.dart';
import 'review_code_off_thread_test.dart' show pickerCode;
import 'server_backend_test.dart' show backendOver;

/// The phone's ways to its PC (A309; phone.md, *On your own Wi-Fi*): the
/// ways in, key and name it paired with on the Wi-Fi, kept with its token;
/// the first way in that answers, the Wi-Fi's then the tailnet's; and an
/// https that takes its PC's key alone. Each PC is a server on scratch
/// loopback ports, over https with a certificate made for these tests.
void main() {
  // PhoneWays makes its https the app's own: each test puts back the one
  // before.
  setUp(reachLoopback);

  group(
    'Given the test PC over https at 127.0.0.1, and the phone keeping it with its key,',
    () {
      late PairedPc kept;

      setUp(() async {
        final port = (await fakeRuddr(
          0,
          build: 'b1',
          secure: testPcSecurity(),
        )).port;
        kept = PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        );
      });

      test('when the phone asks for its changes, '
          'then the PC answers with its build b1.', () async {
        final build = await onPhone(
          kept,
          (api) async => (await api.changes()).build,
          token: 'phone-token',
        );

        expect(build, 'b1');
      });

      test('when the phone watches the machine, '
          'then it hears its reading.', () async {
        final kind = await onPhone(
          kept,
          (api) async => (await api.watchMachine().first).kind,
          token: 'phone-token',
        );

        expect(kind, wire.MachineEventKind.reading);
      });
    },
  );

  group(
    'Given the test PC over https at 127.0.0.1, and the phone keeping it with another key,',
    () {
      late PairedPc kept;

      setUp(() async {
        final port = (await fakeRuddr(
          0,
          build: 'b1',
          secure: testPcSecurity(),
        )).port;
        kept = PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: otherPcKey,
          name: 'Studio-PC',
        );
      });

      test('when the phone asks for its changes, '
          'then the call fails.', () async {
        final asked = onPhone(
          kept,
          (api) async => (await api.changes()).build,
          token: 'phone-token',
        );

        await expectLater(asked, throwsA(anything));
      });

      test('when the phone watches the machine, '
          'then the watch fails.', () async {
        final watched = onPhone(
          kept,
          (api) async => (await api.watchMachine().first).kind,
          token: 'phone-token',
        );

        await expectLater(watched, throwsA(anything));
      });
    },
  );

  group(
    "Given the test PC over https at 127.0.0.1, which holds review 42's lib/picker.dart and answers only calls with the token \"phone-token\", and the phone keeping it with its key and that token,",
    () {
      late PairedPc kept;

      setUp(() async {
        final port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          taking: 'phone-token',
          calls: {'/reviews/code': (_) => pickerCode.toJson()},
        )).port;
        kept = PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        );
      });

      test(
        "when the phone asks for its code, which it reads on a thread of its own, "
        'then the PC answers with that code, decoded (A327).',
        () async {
          final code = await onPhone(
            kept,
            (api) async =>
                (await api.reviewCode(42, 'lib/picker.dart'))?.toJson(),
            token: 'phone-token',
          );

          expect(code, pickerCode.toJson());
        },
      );
    },
  );

  test(
    "Given the test PC over https at 127.0.0.1, which holds review 42's lib/picker.dart and answers only calls with the token \"phone-token\", and the phone keeping it with another key and that token, "
    "when the phone asks for its code, which it reads on a thread of its own, "
    "then the read fails, as the phone's calls on its own thread do (A327).",
    () async {
      final port = (await fakeRuddr(
        0,
        secure: testPcSecurity(),
        taking: 'phone-token',
        calls: {'/reviews/code': (_) => pickerCode.toJson()},
      )).port;
      final kept = PairedPc(
        addresses: const ['127.0.0.1'],
        port: port,
        key: otherPcKey,
        name: 'Studio-PC',
      );

      final asked = onPhone(
        kept,
        (api) async => (await api.reviewCode(42, 'lib/picker.dart'))?.path,
        token: 'phone-token',
      );

      await expectLater(asked, throwsA(anything));
    },
  );

  test(
    "Given the test PC over https at 127.0.0.1, whose certificate a client's own roots trust, and the phone keeping it with another key, "
    'when the phone asks it to identify itself through that client, '
    'then the call fails.',
    () async {
      final [nowhere] = await freePorts(1);
      final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
      await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: otherPcKey,
            name: 'Studio-PC',
          ),
        ),
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );
      final trusting = wire.Client(
        'https://127.0.0.1:$port/',
        securityContext: SecurityContext(withTrustedRoots: false)
          ..setTrustedCertificates(testPcCertificate),
      );
      addTearDown(trusting.close);

      final identified = trusting.ruddr.identify();

      await expectLater(identified, throwsA(anything));
    },
  );

  test(
    "Given the phone keeping the PC Studio-PC, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, and the PC answering at both, "
    'when the phone asks for its changes as it starts, '
    "then the Wi-Fi's answers.",
    () async {
      final [port, nowhere] = await freePorts(2);
      await fakeRuddr(
        port,
        build: 'wifi',
        address: InternetAddress('127.0.0.2'),
        secure: testPcSecurity(),
      );
      await fakeRuddr(port, build: 'tailnet', secure: testPcSecurity());
      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        ),
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );
      final api = ClientApi.local(ways.server);
      addTearDown(() => api.client.close());

      final changes = await api.changes();

      expect(changes.build, 'wifi');
    },
  );

  test(
    "Given the phone keeping the PC Studio-PC, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, and the PC answering at the tailnet's alone, "
    'when the phone asks for its changes as it starts, before any stream, '
    "then the tailnet's answers.",
    () async {
      final [port, nowhere] = await freePorts(2);
      await fakeRuddr(port, build: 'tailnet', secure: testPcSecurity());
      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        ),
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );
      final api = ClientApi.local(ways.server);
      addTearDown(() => api.client.close());

      final changes = await api.changes();

      expect(changes.build, 'tailnet');
    },
  );

  test(
    "Given the phone keeping the PC Studio-PC, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, and the PC answering at both, "
    "when the Wi-Fi's goes away as the phone watches the machine there, "
    "then the watch opened again and the next call reach the tailnet's.",
    () async {
      final [port] = await freePorts(1);
      final wifi = await fakeRuddr(
        port,
        build: 'wifi',
        address: InternetAddress('127.0.0.2'),
        secure: testPcSecurity(),
      );
      await fakeRuddr(port, build: 'tailnet', secure: testPcSecurity());
      final heard = ReceivePort();
      addTearDown(heard.close);
      heard.listen((_) => wifi.stop());

      final build = await afterItsWatchIsLost(
        PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
        heard: heard.sendPort,
      );

      expect(build, 'tailnet');
    },
  );

  test(
    "Given the phone keeping the PC Studio-PC, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, and the PC answering at neither, "
    'when the phone starts, '
    "then it finds none, and waits at the Wi-Fi's.",
    () async {
      final [port, nowhere] = await freePorts(2);

      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        ),
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );

      expect(
        (ways.server.found, ways.server.address),
        (false, Uri.parse('https://127.0.0.2:$port/')),
      );
    },
  );

  test(
    "Given a phone away from home whose connection to Studio-PC through Anywhere closes as soon as it's reached, "
    'when the phone starts, '
    'then its look finds none, and the failure is told to nobody else.',
    () async {
      final [port] = await freePorts(1);

      // A failure nobody caught would fail the test by itself.
      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
            endpointId: testServerId,
          ),
        ),
        built: null,
        anywhere: StandInAnywhere(behind: 1, opens: false),
      );

      expect(ways.server.found, isFalse);
    },
  );

  test('Given a phone whose stream lost its PC and waits 4 s to try again, '
      'when the phone comes back in sight, '
      'then the stream tries at once.', () async {
    final ways = await PhoneWays.start(
      keep: MemoryTokens('phone-token', null),
      built: null,
    );
    final moves = StreamController<PhoneMove>(sync: true);
    final reach = Reach();
    ways.hear(moves.stream, reach);
    addTearDown(ways.end);
    var tried = 0;
    reach.waits(
      'the stream',
      after: const Duration(seconds: 4),
      gone: true,
      now: () => tried++,
    );

    moves.add(PhoneMove.front);

    expect(tried, 1);
  });

  group(
    'Given a phone that keeps Studio-PC, which answers at none of its ways in, listening to its runner,',
    () {
      late StreamController<PhoneMove> moves;
      late PhoneWays ways;

      setUp(() async {
        final [port] = await freePorts(1);
        ways = await PhoneWays.start(
          keep: MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
            ),
          ),
          built: null,
        );
        addTearDown(ways.end);
        moves = StreamController(sync: true);
        addTearDown(moves.close);
        ways.hear(moves.stream, Reach());
      });

      test("when it has a network and looks for its PC, "
          "then it says the PC isn't there.", () async {
        await ways.server.lookAgain();

        expect(ways.answers.value, isFalse);
      });

      test('when it hears it has no network, as it starts on a plane, '
          "then it no longer says the PC isn't there.", () {
        moves.add(PhoneMove.offline);

        expect(ways.answers.value, isTrue);
      });

      test('when it has no network, comes to the front and looks again, '
          "then it still doesn't say the PC isn't there.", () async {
        moves
          ..add(PhoneMove.offline)
          ..add(PhoneMove.front);
        await ways.server.lookAgain();

        expect(ways.answers.value, isTrue);
      });

      test(
        'when its network comes back after it had none, before it looked over it, '
        "then it doesn't say the PC isn't there yet.",
        () {
          moves
            ..add(PhoneMove.offline)
            ..add(PhoneMove.network);

          expect(ways.answers.value, isTrue);
        },
      );

      test(
        'when a Wi-Fi comes after it had no network, and it looks for its PC there, '
        "then it says the PC isn't there.",
        () async {
          moves
            ..add(PhoneMove.offline)
            ..add(PhoneMove.network);
          await ways.server.lookAgain();

          expect(ways.answers.value, isFalse);
        },
      );
    },
  );

  group(
    "Given the phone keeping the PC Studio-PC, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, the PC answering at the tailnet's, "
    "and the Wi-Fi's holding its answer for as long as the phone waits, a minute, as one away from home,",
    () {
      late int port;
      late Completer<void> wifiAnswers;
      late PhoneWays ways;

      setUp(() async {
        [port] = await freePorts(1);
        wifiAnswers = Completer<void>();
        await fakeRuddr(
          port,
          address: InternetAddress('127.0.0.2'),
          secure: testPcSecurity(),
          calls: {
            '/ruddr/identify': (_) async {
              await wifiAnswers.future;
              return 'ruddr';
            },
          },
        );
        await fakeRuddr(port, secure: testPcSecurity());
      });

      group('when the phone starts,', () {
        setUp(() async {
          ways = await PhoneWays.start(
            keep: MemoryTokens(
              'phone-token',
              PairedPc(
                addresses: const ['127.0.0.2', '127.0.0.1'],
                port: port,
                key: testPcKey,
                name: 'Studio-PC',
              ),
            ),
            built: null,
            within: const Duration(minutes: 1),
          );
        });

        test(
          "then it takes the tailnet's shortly after its answer, the Wi-Fi's still unanswered.",
          () {
            expect(
              (ways.server.found, ways.server.address, wifiAnswers.isCompleted),
              (true, Uri.parse('https://127.0.0.1:$port/'), false),
            );
          },
        );
      });

      group("and the phone started at the tailnet's,", () {
        setUp(() async {
          ways = await PhoneWays.start(
            keep: MemoryTokens(
              'phone-token',
              PairedPc(
                addresses: const ['127.0.0.2', '127.0.0.1'],
                port: port,
                key: testPcKey,
                name: 'Studio-PC',
              ),
            ),
            built: null,
            within: const Duration(minutes: 1),
          );
        });

        test('when the Wi-Fi\'s answers again and the phone looks again, '
            "then it goes back to the Wi-Fi's.", () async {
          wifiAnswers.complete();
          final address = await ways.server.lookAgain();

          expect(address, Uri.parse('https://127.0.0.2:$port/'));
        });
      });
    },
  );

  test(
    'Given a build that names no server, and the phone keeping the test PC at 127.0.0.1, '
    'when the phone asks for its changes, '
    'then the PC answers with its build b1.',
    () async {
      final port = (await fakeRuddr(
        0,
        build: 'b1',
        secure: testPcSecurity(),
      )).port;
      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        ),
        built: null,
      );
      final api = ClientApi.local(ways.server);
      addTearDown(() => api.client.close());

      final changes = await api.changes();

      expect(changes.build, 'b1');
    },
  );

  test('Given a build that names no server, and a phone that keeps nothing, '
      'when the phone asks for its changes, '
      'then the call fails.', () async {
    final ways = await PhoneWays.start(keep: MemoryTokens(), built: null);
    final api = ClientApi.local(ways.server);
    addTearDown(() => api.client.close());

    final asked = api.changes();

    await expectLater(asked, throwsA(anything));
  });

  test(
    "Given the phone keeping the token \"phone-token\" and no PC, as one paired before A309, and Ruddr's server at its build's address, "
    'when the phone asks for its changes, '
    "then its build's address answers.",
    () async {
      final built = (await fakeRuddr(0, build: 'b1')).port;
      final ways = await PhoneWays.start(
        keep: MemoryTokens('phone-token'),
        built: Uri.parse('http://127.0.0.1:$built/'),
      );
      final api = ClientApi.local(ways.server);
      addTearDown(() => api.client.close());

      final changes = await api.changes();

      expect(changes.build, 'b1');
    },
  );

  group('Given the phone keeping the PC Studio-PC,', () {
    late MemoryTokens keep;
    late PhoneWays ways;

    setUp(() async {
      keep = MemoryTokens(
        'phone-token',
        const PairedPc(
          addresses: ['192.168.1.23', '100.101.102.103'],
          port: 8744,
          key: testPcKey,
          name: 'Studio-PC',
        ),
      );
      ways = await PhoneWays.start(
        keep: keep,
        built: Uri.parse('http://127.0.0.1:9/'),
      );
    });

    test(
      'when the machine\'s info names it Office-PC, '
      'then the keychain keeps it as Office-PC, at its ways in, with its key.',
      () async {
        await ways.named('Office-PC');

        expect(
          keep.pc,
          const PairedPc(
            addresses: ['192.168.1.23', '100.101.102.103'],
            port: 8744,
            key: testPcKey,
            name: 'Office-PC',
          ),
        );
      },
    );

    test('when the machine\'s info names none, '
        'then the keychain keeps it as Studio-PC.', () async {
      await ways.named(null);

      expect(keep.pc?.name, 'Studio-PC');
    });
  });

  test(
    "Given the phone keeping the PC Studio-PC, its server's EndpointId 11qYAYKx… with it, "
    "when the machine's info names it Office-PC, "
    'then the keychain keeps Office-PC with that EndpointId.',
    () async {
      final keep = MemoryTokens(
        'phone-token',
        const PairedPc(
          addresses: ['192.168.1.23', '100.101.102.103'],
          port: 8744,
          key: testPcKey,
          name: 'Studio-PC',
          endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
        ),
      );
      final ways = await PhoneWays.start(
        keep: keep,
        built: Uri.parse('http://127.0.0.1:9/'),
      );

      await ways.named('Office-PC');

      expect(
        (keep.pc?.name, keep.pc?.endpointId),
        ('Office-PC', '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo'),
      );
    },
  );

  group(
    'Given the test PC over https at 127.0.0.1, which gives the token "phone-token" for the code KTF4QX, and a Pixel 9 that keeps nothing,',
    () {
      late int port;
      late List<Object?> codes;
      late List<Object?> models;
      late MemoryTokens keep;
      late ServerBackend backend;

      setUp(() async {
        final [nowhere] = await freePorts(1);
        codes = [];
        models = [];
        port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) {
              codes.add(arguments['code']);
              models.add(arguments['model']);
              return arguments['code'] == 'KTF4QX'
                  ? wire.PairingToken(token: 'phone-token').toJson()
                  : null;
            },
          },
        )).port;
        keep = MemoryTokens();
        final ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
        );
        final api = ClientApi.local(ways.server);
        addTearDown(() => api.client.close());
        backend = ServerBackend(api);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
          model: () async => 'Pixel 9',
        );
      });

      group(
        'when the phone pairs on the Wi-Fi by the QR of 127.0.0.1, its port, KTF4QX, its key and Studio-PC,',
        () {
          setUp(() async {
            await backend.pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.1'],
                port: port,
                code: 'KTF4QX',
                key: testPcKey,
                name: 'Studio-PC',
              ),
            );
          });

          test('then it claimed with KTF4QX.', () {
            expect(codes, ['KTF4QX']);
          });

          test('then it claimed as a Pixel 9 (S574).', () {
            expect(models, ['Pixel 9']);
          });

          test('then the keychain keeps "phone-token".', () async {
            expect(await keep.read(), 'phone-token');
          });

          test(
            'then the keychain keeps the PC at 127.0.0.1, its port, with its key, as Studio-PC.',
            () {
              expect(
                keep.pc,
                PairedPc(
                  addresses: const ['127.0.0.1'],
                  port: port,
                  key: testPcKey,
                  name: 'Studio-PC',
                ),
              );
            },
          );
        },
      );

      group(
        'when the phone pairs on the Wi-Fi by a QR of 127.0.0.1, its port and KTF4QX, with another key,',
        () {
          late Object? failure;

          setUp(() async {
            failure = null;
            try {
              await backend.pairOnWiFi(
                PairingQr(
                  addresses: const ['127.0.0.1'],
                  port: port,
                  code: 'KTF4QX',
                  key: otherPcKey,
                  name: 'Studio-PC',
                ),
              );
            } catch (error) {
              failure = error;
            }
          });

          test('then another key answers (A315).', () {
            expect(failure, isA<KeyChanged>());
          });

          test('then nothing was claimed.', () {
            expect(codes, isEmpty);
          });

          test('then the keychain keeps no token and no PC.', () async {
            expect((await keep.read(), keep.pc), (null, null));
          });
        },
      );
    },
  );

  group(
    "Given the test PC over https at 127.0.0.1, its server's EndpointId 11qYAYKx…, which gives the token \"phone-token\" for the code KTF4QX and names 127.0.0.1:9 as Anywhere's direct address (S610), "
    "and a phone that keeps nothing, whose keychain can't keep where Anywhere's server stands,",
    () {
      late int port;
      late SlowKeychain keep;
      late ServerBackend backend;

      setUp(() async {
        final [nowhere] = await freePorts(1);
        port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) =>
                arguments['code'] == 'KTF4QX'
                ? wire.PairingToken(
                    token: 'phone-token',
                    endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
                    directs: ['127.0.0.1:9'],
                  ).toJson()
                : null,
          },
        )).port;
        keep = SlowKeychain()..failsAnywhereKeeps = true;
        final ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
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
        "when the phone pairs on the Wi-Fi by the QR of 127.0.0.1, its port, KTF4QX, its key, Studio-PC and the server's EndpointId, "
        'then it pairs, and the keychain keeps "phone-token", as that address only spares a lookup.',
        () async {
          Object? failure;
          try {
            await backend.pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.1'],
                port: port,
                code: 'KTF4QX',
                key: testPcKey,
                name: 'Studio-PC',
                endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
              ),
            );
          } catch (error) {
            failure = error;
          }

          expect((failure, await keep.read()), (null, 'phone-token'));
        },
      );
    },
  );

  group(
    "Given the test PC over https at 127.0.0.1, its server's EndpointId 11qYAYKx…, which gives the token \"phone-token\" for the code KTF4QX, "
    "and a phone that keeps nothing but its key, RFC 8032's second, whose EndpointId is PUAXw-hD…,",
    () {
      late int port;
      late List<(Object?, Object?)> claims;
      late MemoryTokens keep;
      late ServerBackend backend;

      setUp(() async {
        final [nowhere] = await freePorts(1);
        claims = [];
        port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) {
              claims.add((arguments['code'], arguments['endpointId']));
              return arguments['code'] == 'KTF4QX'
                  ? wire.PairingToken(
                      token: 'phone-token',
                      endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
                    ).toJson()
                  : null;
            },
          },
        )).port;
        keep = MemoryTokens(
          null,
          null,
          await phoneKeyOf(
            '4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb',
          ),
        );
        final ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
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

      group(
        "when the phone scans the PC's QR, of 127.0.0.1, its port, KTF4QX, its key, Studio-PC and the EndpointId 11qYAYKx…,",
        () {
          setUp(() async {
            await backend.pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.1'],
                port: port,
                code: 'KTF4QX',
                key: testPcKey,
                name: 'Studio-PC',
                endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
              ),
            );
          });

          test("then its claim names the phone's EndpointId, PUAXw-hD….", () {
            expect(claims, [
              ('KTF4QX', 'PUAXw-hDiVqStwqnTRt-vJyYLM8uxJaMwM1V8Sr0Zgw'),
            ]);
          });

          test(
            'then the keychain keeps "phone-token" with Studio-PC, its server\'s EndpointId 11qYAYKx… with it.',
            () async {
              expect(
                (await keep.read(), keep.pc),
                (
                  'phone-token',
                  PairedPc(
                    addresses: const ['127.0.0.1'],
                    port: port,
                    key: testPcKey,
                    name: 'Studio-PC',
                    endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        'when the phone scans a QR of 127.0.0.1, its port, KTF4QX, its key and Studio-PC that names another EndpointId, _FHNjmIY…,',
        () {
          late Object? failure;

          setUp(() async {
            failure = null;
            try {
              await backend.pairOnWiFi(
                PairingQr(
                  addresses: const ['127.0.0.1'],
                  port: port,
                  code: 'KTF4QX',
                  key: testPcKey,
                  name: 'Studio-PC',
                  endpointId: '_FHNjmIYoaONpH7QAjDwWAgW7RO6MwOsXeuRFUiQgCU',
                ),
              );
            } catch (error) {
              failure = error;
            }
          });

          test(
            "then it's refused as a code that didn't come from this PC.",
            () {
              expect(failure, isA<NotFromThisPc>());
            },
          );

          test('then the keychain keeps no token and no PC.', () async {
            expect((await keep.read(), keep.pc), (null, null));
          });

          test('then its calls carry no token.', () {
            expect(backend.pairedToken, isNull);
          });
        },
      );

      group(
        'when the phone pairs by what Type it reads, 127.0.0.1, its port, KTF4QX and its key, which name no EndpointId,',
        () {
          setUp(() async {
            await backend.pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.1'],
                port: port,
                code: 'KTF4QX',
                key: testPcKey,
                name: '',
              ),
            );
          });

          test(
            "then the keychain keeps the PC with the EndpointId the claim's answer named, 11qYAYKx….",
            () {
              expect(
                keep.pc?.endpointId,
                '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
              );
            },
          );
        },
      );

      group('when the phone scans an older QR, which names no EndpointId,', () {
        setUp(() async {
          await backend.pairOnWiFi(
            PairingQr(
              addresses: const ['127.0.0.1'],
              port: port,
              code: 'KTF4QX',
              key: testPcKey,
              name: 'Studio-PC',
            ),
          );
        });

        test(
          'then it keeps "phone-token" and the answer\'s EndpointId (A331).',
          () async {
            expect(
              (await keep.read(), keep.pc?.endpointId),
              ('phone-token', '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo'),
            );
          },
        );
      });
    },
  );

  group(
    'Given the phone paired with PC A at 127.0.0.2 by the token "old-token", and PC B at 127.0.0.1, which gives "new-token" for the code KTF4QX,',
    () {
      late int b;
      late PairedPc studio;
      late Future<void> aIdentifies;
      late List<MadeCall> madeAtB;
      late MemoryTokens keep;
      late PhoneWays ways;
      late ServerBackend backend;

      PairingQr qrOfB() => PairingQr(
        addresses: const ['127.0.0.1'],
        port: b,
        code: 'KTF4QX',
        key: testPcKey,
        name: 'Office-PC',
      );

      setUp(() async {
        final [nowhere] = await freePorts(1);
        aIdentifies = Future.value();
        final a = (await fakeRuddr(
          0,
          address: InternetAddress('127.0.0.2'),
          secure: testPcSecurity(),
          calls: {
            '/ruddr/identify': (_) async {
              await aIdentifies;
              return 'ruddr';
            },
          },
        )).port;
        madeAtB = [];
        final made = StreamController<MadeCall>(sync: true);
        made.stream.listen(madeAtB.add);
        addTearDown(made.close);
        b = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          made: made.sink,
          calls: {
            '/pairing/claimWithKeys': (arguments) =>
                arguments['code'] == 'KTF4QX'
                ? wire.PairingToken(token: 'new-token').toJson()
                : null,
          },
        )).port;
        studio = PairedPc(
          addresses: const ['127.0.0.2'],
          port: a,
          key: testPcKey,
          name: 'Studio-PC',
        );
        keep = MemoryTokens('old-token', studio);
        ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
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

      group("when the phone pairs on the Wi-Fi by B's QR,", () {
        setUp(() async {
          await backend.pairOnWiFi(qrOfB());
        });

        test("then B's claim carried no token.", () {
          expect(
            [
              for (final call in madeAtB)
                if (call.path == '/pairing/claimWithKeys') call.key,
            ],
            [null],
          );
        });

        test(
          'then the keychain keeps "new-token" with PC B, as Office-PC.',
          () async {
            expect(
              (await keep.read(), keep.pc),
              (
                'new-token',
                PairedPc(
                  addresses: const ['127.0.0.1'],
                  port: b,
                  key: testPcKey,
                  name: 'Office-PC',
                ),
              ),
            );
          },
        );

        test('then its calls go to B, carrying "new-token".', () {
          expect(
            (ways.server.address, backend.pairedToken),
            (Uri.parse('https://127.0.0.1:$b/'), 'new-token'),
          );
        });
      });

      group(
        "when B's scanned QR names an EndpointId and B's claim answer names none,",
        () {
          late Object? failure;
          late String? keptToken;
          late PairedPc? keptPc;

          setUp(() async {
            final qr = PairingQr(
              addresses: const ['127.0.0.1'],
              port: b,
              code: 'KTF4QX',
              key: testPcKey,
              name: 'Office-PC',
              endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
            );
            failure = await backend
                .pairOnWiFi(qr)
                .then<Object?>((_) => null, onError: (Object error) => error);
            keptToken = await keep.read();
            keptPc = await keep.readPc();
          });

          test("then the phone refuses B's code.", () {
            expect(failure, isA<NotFromThisPc>());
          });

          test('then the phone still keeps PC A and "old-token".', () {
            expect((keptPc, keptToken), (studio, 'old-token'));
          });

          test('then its calls still go to A with "old-token".', () {
            expect(
              (ways.server.address, backend.pairedToken),
              (studio.ways.single, 'old-token'),
            );
          });
        },
      );

      group(
        'when a look for PC A is under way as the phone pairs with B, and ends after,',
        () {
          setUp(() async {
            final held = Completer<void>();
            aIdentifies = held.future;
            final aLook = ways.server.lookAgain();
            await backend.pairOnWiFi(qrOfB());
            held.complete();
            await aLook;
          });

          test("then B's claim was made.", () {
            expect(
              [
                for (final call in madeAtB)
                  if (call.path == '/pairing/claimWithKeys') call.path,
              ],
              ['/pairing/claimWithKeys'],
            );
          });

          test("then once A's look ends, its calls go to B.", () {
            expect(ways.server.address, Uri.parse('https://127.0.0.1:$b/'));
          });
        },
      );
    },
  );

  group(
    'Given the phone paired with Studio-PC at 127.0.0.1 by the token "old-token" and its old key, and Studio-PC reinstalled with a new certificate, the test PC\'s, which gives "new-token" for the code KTF4QX,',
    () {
      late int port;
      late Completer<void> claimReached;
      late Completer<void> claimAnswers;
      late List<MadeCall> made;
      late ClientApi api;
      late ServerBackend backend;

      setUp(() async {
        claimReached = Completer();
        claimAnswers = Completer();
        made = [];
        final calls = StreamController<MadeCall>(sync: true);
        calls.stream.listen(made.add);
        addTearDown(calls.close);
        port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          made: calls.sink,
          calls: {
            '/pairing/claimWithKeys': (arguments) async {
              claimReached.complete();
              await claimAnswers.future;
              return arguments['code'] == 'KTF4QX'
                  ? wire.PairingToken(token: 'new-token').toJson()
                  : null;
            },
          },
        )).port;
        final keep = MemoryTokens(
          'old-token',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: otherPcKey,
            name: 'Studio-PC',
          ),
        );
        final ways = await PhoneWays.start(keep: keep, built: null);
        api = ClientApi.local(ways.server);
        addTearDown(() => api.client.close());
        backend = ServerBackend(api);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
        );
      });

      group(
        'when the phone pairs by the QR of its new key, and asks for its changes as its claim is answered,',
        () {
          setUp(() async {
            final pairing = backend.pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.1'],
                port: port,
                code: 'KTF4QX',
                key: testPcKey,
                name: 'Studio-PC',
              ),
            );
            await claimReached.future.timeout(const Duration(seconds: 10));
            // Asked for during the claim, it waits till the app is paired
            // (S446), which no watch says here: what reached the PC is read
            // once the claim is answered.
            unawaited(api.changes().then<void>((_) {}, onError: (Object _) {}));
            claimAnswers.complete();
            await pairing;
          });

          test('then no call reached it carrying "old-token".', () {
            expect([
              for (final call in made)
                if (call.key == 'Bearer old-token') call.path,
            ], isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given the phone paired with Studio-PC at 127.0.0.1 by the test PC\'s key, which gives "new-token" for the code KTF4QX,',
    () {
      late int port;
      late List<Object?> codes;
      late ServerBackend backend;

      setUp(() async {
        codes = [];
        port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) {
              codes.add(arguments['code']);
              return wire.PairingToken(token: 'new-token').toJson();
            },
          },
        )).port;
        final keep = MemoryTokens(
          'old-token',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        );
        final ways = await PhoneWays.start(keep: keep, built: null);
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

      test('when the phone pairs by a QR of the same way in with another key, '
          'then nothing was claimed.', () async {
        await backend
            .pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.1'],
                port: port,
                code: 'KTF4QX',
                key: otherPcKey,
                name: 'Studio-PC',
              ),
            )
            .then<void>((_) {}, onError: (Object _) {});

        expect(codes, isEmpty);
      });
    },
  );

  test(
    'Given the test PC over https at 127.0.0.1, and a phone that keeps nothing, '
    'when the phone reads the key at its address, '
    "then it's the test PC's.",
    () async {
      final [nowhere] = await freePorts(1);
      final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
      final ways = await PhoneWays.start(
        keep: MemoryTokens(),
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );

      final key = await ways.keyAt('127.0.0.1', port);

      expect(key, testPcKey);
    },
  );

  test('Given nothing at a loopback port, and a phone that keeps nothing, '
      'when the phone reads the key at that port, '
      'then it reads none.', () async {
    final [port, nowhere] = await freePorts(2);
    final ways = await PhoneWays.start(
      keep: MemoryTokens(),
      built: Uri.parse('http://127.0.0.1:$nowhere/'),
    );

    final key = await ways.keyAt('127.0.0.1', port);

    expect(key, isNull);
  });

  group('Given a phone that keeps nothing,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      final keep = MemoryTokens();
      final ways = await PhoneWays.start(
        keep: keep,
        built: Uri.parse('http://127.0.0.1:1/'),
      );
      await backend.startPairing(
        keep: keep,
        platform: TargetPlatform.android,
        phone: true,
        ways: ways,
      );
      await pumpEventQueue();
    });

    test('when its pairing starts, its server unheard, '
        'then it stands unpaired, for Pair with your PC.', () {
      expect(backend.pairing.value, AppPairing.unpaired);
    });

    test('when its server says the open claim is free, '
        'then it stands unpaired.', () async {
      api.pairingWatches.last.states.add(
        wire.PairingState(stand: wire.PairingStand.open),
      );
      await pumpEventQueue();

      expect(backend.pairing.value, AppPairing.unpaired);
    });
  });

  test(
    'Given a phone keeping the token "phone-token" alone, as one paired at its build\'s address, '
    'when its pairing starts, '
    'then it stands unknown until its server says, not unpaired.',
    () async {
      final backend = backendOver(FakeApi());
      final keep = MemoryTokens('phone-token');
      final ways = await PhoneWays.start(
        keep: keep,
        built: Uri.parse('http://127.0.0.1:1/'),
      );

      await backend.startPairing(
        keep: keep,
        platform: TargetPlatform.android,
        phone: true,
        ways: ways,
      );
      await pumpEventQueue();

      expect(backend.pairing.value, AppPairing.unknown);
    },
  );

  group(
    'Given a phone keeping Studio-PC with the token "phone-token", nothing answering at its way in,',
    () {
      late FakeApi api;
      late ServerBackend backend;

      setUp(() async {
        final [port] = await freePorts(1);
        api = FakeApi();
        backend = backendOver(api);
        final keep = MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        );
        final ways = await PhoneWays.start(keep: keep, built: null);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
        );
        await pumpEventQueue();
      });

      test('when its pairing starts, '
          'then the PC it keeps is Studio-PC.', () {
        expect(backend.pairedPc.value?.name, 'Studio-PC');
      });

      test(
        'when its server says the open claim is free, as after a reset, '
        'then it stands unpaired, for Pair with your PC, still keeping Studio-PC.',
        () async {
          api.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.open),
          );
          await pumpEventQueue();

          expect(
            (backend.pairing.value, backend.pairedPc.value?.name),
            (AppPairing.unpaired, 'Studio-PC'),
          );
        },
      );
    },
  );

  test(
    'Given a phone keeping Studio-PC with no token, as after its PC reset its pairing, nothing answering at its way in, '
    'when its pairing starts, '
    'then it stands unpaired, for Pair with your PC, still keeping Studio-PC (A315).',
    () async {
      final [port] = await freePorts(1);
      final backend = backendOver(FakeApi());
      final keep = MemoryTokens(
        null,
        PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
      );
      final ways = await PhoneWays.start(keep: keep, built: null);

      await backend.startPairing(
        keep: keep,
        platform: TargetPlatform.android,
        phone: true,
        ways: ways,
      );
      await pumpEventQueue();

      expect(
        (backend.pairing.value, backend.pairedPc.value?.name),
        (AppPairing.unpaired, 'Studio-PC'),
      );
    },
  );

  group(
    'Given a new phone whose keychain answers its read only once the test lets it, and FCM, which gives it new push targets, its pairing started,',
    () {
      late SlowKeychain keep;
      late StreamController<String> targets;
      late ServerBackend backend;
      late Future<void> starting;

      setUp(() async {
        keep = SlowKeychain()..holdingReads = true;
        final ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:1/'),
        );
        targets = StreamController<String>();
        // Closed unheard while its read never ends.
        addTearDown(() => unawaited(targets.close()));
        backend = backendOver(FakeApi());
        starting = backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          pushTarget: () async => 'fcm-2',
          pushTargets: targets.stream,
          ways: ways,
        );
        await pumpEventQueue();
      });

      test(
        'when its read has yet to end, '
        'then it stands reading, for neither Home nor Pair with your PC (A315).',
        () {
          expect(backend.pairing.value, AppPairing.reading);
        },
      );

      test(
        'when FCM gives it a new push target during the read, and the read ends, '
        'then it stands unpaired, for Pair with your PC (A315).',
        () async {
          targets.add('fcm-2');
          await pumpEventQueue();
          keep.heldReads.single.complete();
          await starting;
          await pumpEventQueue();

          expect(backend.pairing.value, AppPairing.unpaired);
        },
      );
    },
  );

  group(
    'Given a phone that keeps nothing, Office-PC at 127.0.0.1, whose claim gives "office-token" only once the test lets it, and Home-PC at 127.0.0.3, which gives "home-token",',
    () {
      late int office;
      late int home;
      late Completer<void> officeClaimed;
      late Completer<void> officeAnswers;
      late MemoryTokens keep;
      late PhoneWays ways;
      late ServerBackend backend;

      PairingQr qrOf(String address, int port, String name) => PairingQr(
        addresses: [address],
        port: port,
        code: 'KTF4QX',
        key: testPcKey,
        name: name,
      );

      setUp(() async {
        final [nowhere] = await freePorts(1);
        officeClaimed = Completer();
        officeAnswers = Completer();
        addTearDown(() {
          if (!officeAnswers.isCompleted) officeAnswers.complete();
        });
        office = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (_) async {
              officeClaimed.complete();
              await officeAnswers.future;
              return wire.PairingToken(token: 'office-token').toJson();
            },
          },
        )).port;
        home = (await fakeRuddr(
          0,
          address: InternetAddress('127.0.0.3'),
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (_) =>
                wire.PairingToken(token: 'home-token').toJson(),
          },
        )).port;
        keep = MemoryTokens();
        ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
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

      group(
        "when the phone pairs by Office-PC's QR, then by Home-PC's while Office-PC's claim waits, and Office-PC's claim ends last,",
        () {
          setUp(() async {
            final first = backend.pairOnWiFi(
              qrOf('127.0.0.1', office, 'Office-PC'),
            );
            await officeClaimed.future;
            await backend.pairOnWiFi(qrOf('127.0.0.3', home, 'Home-PC'));
            officeAnswers.complete();
            await first;
          });

          test(
            'then the keychain keeps "home-token" with Home-PC, the newest claim\'s.',
            () async {
              expect(
                (await keep.read(), keep.pc?.name),
                ('home-token', 'Home-PC'),
              );
            },
          );

          test('then its calls go to Home-PC, carrying "home-token".', () {
            expect(
              (ways.server.address, backend.pairedToken),
              (Uri.parse('https://127.0.0.3:$home/'), 'home-token'),
            );
          });
        },
      );
    },
  );

  // Anywhere, the third way in (A332; phone.md, *On your own Wi-Fi*: "The
  // phone tries its ways in in order: the Wi-Fi, then the tailnet, then
  // Anywhere. Its foot speaks only when none answers."), through a
  // stand-in of its way whose streams reach a test PC behind it.
  group("Given the phone keeping the PC Studio-PC with its server's EndpointId, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, "
      'and Anywhere reaching the test PC behind it, which answers with its build anywhere,', () {
    late int port;
    late StandInAnywhere anywhere;
    late PairedPc kept;

    setUp(() async {
      final [ways] = await freePorts(1);
      port = ways;
      final behind = (await fakeRuddr(
        0,
        build: 'anywhere',
        secure: testPcSecurity(),
      )).port;
      anywhere = StandInAnywhere(behind: behind);
      kept = PairedPc(
        addresses: const ['127.0.0.2', '127.0.0.1'],
        port: port,
        key: testPcKey,
        name: 'Studio-PC',
        endpointId: testServerId,
      );
    });

    group("and the PC answering at the Wi-Fi's too,", () {
      setUp(() async {
        await fakeRuddr(
          port,
          build: 'wifi',
          address: InternetAddress('127.0.0.2'),
          secure: testPcSecurity(),
        );
      });

      test('when the phone starts, '
          "then it never dials Anywhere, and goes to the Wi-Fi's.", () async {
        final ways = await PhoneWays.start(
          keep: MemoryTokens('phone-token', kept),
          built: null,
          anywhere: anywhere,
        );

        expect(
          (anywhere.reached.length, ways.server.address),
          (0, Uri.parse('https://127.0.0.2:$port/')),
        );
      });
    });

    group("and the PC answering at the tailnet's alone,", () {
      setUp(() async {
        await fakeRuddr(port, build: 'tailnet', secure: testPcSecurity());
      });

      test('when the phone starts, '
          "then it never dials Anywhere, and goes to the tailnet's.", () async {
        final ways = await PhoneWays.start(
          keep: MemoryTokens('phone-token', kept),
          built: null,
          anywhere: anywhere,
        );

        expect(
          (anywhere.reached.length, ways.server.address),
          (0, Uri.parse('https://127.0.0.1:$port/')),
        );
      });
    });

    group('and the PC answering at neither of its ways in,', () {
      test(
        'when the phone starts, '
        'then it dials Anywhere once, and goes there, its foot saying nothing.',
        () async {
          final ways = await PhoneWays.start(
            keep: MemoryTokens('phone-token', kept),
            built: null,
            anywhere: anywhere,
          );

          expect(
            (anywhere.reached.length, ways.server.address, ways.server.found),
            (1, PhoneWays.anywhere, true),
          );
        },
      );

      test(
        'when the phone asks for its changes, '
        'then the PC behind Anywhere answers with its build anywhere.',
        () async {
          final behind = anywhere.behind;

          final build = await onPhone(
            kept,
            (api) async => (await api.changes()).build,
            token: 'phone-token',
            anywhere: (_) => StandInAnywhere(behind: behind),
          );

          expect(build, 'anywhere');
        },
      );

      test('when the phone watches the machine, '
          'then it hears its reading through Anywhere.', () async {
        final behind = anywhere.behind;

        final kind = await onPhone(
          kept,
          (api) async => (await api.watchMachine().first.timeout(
            const Duration(minutes: 1),
          )).kind,
          token: 'phone-token',
          anywhere: (_) => StandInAnywhere(behind: behind),
        );

        expect(kind, wire.MachineEventKind.reading);
      });

      group(
        "and Anywhere's dial answering only once the test lets it, each try through it taking a minute at most,",
        () {
          late Completer<void> lets;

          setUp(() {
            lets = Completer<void>();
            anywhere = StandInAnywhere(
              behind: anywhere.behind,
              answering: lets.future,
            );
          });

          test(
            'when the phone looks for its PC as the app starts, and Anywhere answers after, '
            'then the look it started with ends there, and the PC behind Anywhere answers its changes.',
            () async {
              final ways = await PhoneWays.ready(
                keep: MemoryTokens('phone-token', kept),
                built: null,
                anywhere: anywhere,
                anywhereWithin: const Duration(minutes: 1),
              );
              final firstLook = ways.begin();
              await until(
                () => anywhere.reached.isNotEmpty,
                what: 'the dial through Anywhere',
              );
              lets.complete();
              await firstLook;
              final api = ClientApi.local(ways.server);
              addTearDown(() => api.client.close());
              final build = (await api.changes()).build;

              expect(
                (anywhere.reached.length, ways.server.address, build),
                (1, PhoneWays.anywhere, 'anywhere'),
              );
            },
          );
        },
      );

      group("and Anywhere's dial never answering,", () {
        setUp(() {
          anywhere = StandInAnywhere(
            behind: anywhere.behind,
            answering: Completer<void>().future,
          );
        });

        test(
          'when the phone starts, each try through Anywhere taking a tenth of a second at most, '
          'then it starts, having dialled Anywhere once, its foot saying it found none.',
          () async {
            final ways = await PhoneWays.start(
              keep: MemoryTokens('phone-token', kept),
              built: null,
              anywhere: anywhere,
              anywhereWithin: const Duration(milliseconds: 100),
            );

            expect((anywhere.reached.length, ways.server.found), (1, false));
          },
        );
      });
    });
  });

  group("Given the phone keeping the PC Studio-PC with its server's EndpointId, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, each holding its answer, for a minute at most, until the test lets it, "
      'and Anywhere reaching the test PC behind it, which answers with its build anywhere (A615),', () {
    late PairedPc kept;
    late Completer<void> wifiAnswers;
    late Completer<void> tailnetAnswers;
    late List<MadeCall> throughAnywhere;
    late int behind;

    /// How many times the Wi-Fi's way in was asked.
    var wifiAsks = 0;

    Future<Object?> Function(Map<String, Object?>) holding(
      Completer<void> Function() answers,
    ) => (_) async {
      await answers().future.timeout(
        const Duration(minutes: 1),
        onTimeout: () {},
      );
      return 'ruddr';
    };

    setUp(() async {
      final [port] = await freePorts(1);
      wifiAnswers = Completer<void>();
      tailnetAnswers = Completer<void>();
      wifiAsks = 0;
      await fakeRuddr(
        port,
        build: 'wifi',
        address: InternetAddress('127.0.0.2'),
        secure: testPcSecurity(),
        calls: {
          '/ruddr/identify': (arguments) {
            wifiAsks++;
            return holding(() => wifiAnswers)(arguments);
          },
        },
      );
      await fakeRuddr(
        port,
        build: 'tailnet',
        secure: testPcSecurity(),
        calls: {'/ruddr/identify': holding(() => tailnetAnswers)},
      );
      final hears = StreamController<MadeCall>(sync: true);
      hears.stream.listen((throughAnywhere = []).add);
      behind = (await fakeRuddr(
        0,
        build: 'anywhere',
        secure: testPcSecurity(),
        made: hears,
      )).port;
      kept = PairedPc(
        addresses: const ['127.0.0.2', '127.0.0.1'],
        port: port,
        key: testPcKey,
        name: 'Studio-PC',
        endpointId: testServerId,
      );
    });

    /// The phone's ways, each of its PC's asked for a minute, and Anywhere
    /// dialled once they were silent for [ahead].
    Future<PhoneWays> ready(
      StandInAnywhere anywhere, {
      required Duration ahead,
    }) => PhoneWays.ready(
      keep: MemoryTokens('phone-token', kept),
      built: null,
      within: const Duration(minutes: 1),
      anywhere: anywhere,
      ahead: ahead,
    );

    test(
      'when the phone looks for its PC, its ways in silent for longer than they may, '
      'then it goes through Anywhere, waiting out neither.',
      () async {
        final anywhere = StandInAnywhere(behind: behind);
        final ways = await ready(
          anywhere,
          ahead: const Duration(milliseconds: 10),
        );

        await ways.begin();
        await until(() => wifiAsks > 0, what: "the Wi-Fi's first ask");

        expect(
          (ways.server.address, anywhere.reached.length, wifiAsks),
          (PhoneWays.anywhere, 1, 1),
        );
      },
    );

    test(
      "when the phone looks for its PC, and the tailnet's answers before they were silent for as long as they may, "
      "then it goes to the tailnet's, and never dials Anywhere.",
      () async {
        final anywhere = StandInAnywhere(behind: behind);
        final ways = await ready(anywhere, ahead: const Duration(minutes: 1));

        final look = ways.begin();
        tailnetAnswers.complete();
        await look;

        expect(
          (ways.server.address.host, anywhere.reached.length),
          ('127.0.0.1', 0),
        );
      },
    );

    test(
      "when the phone went through Anywhere, and the Wi-Fi's answers after, "
      "then it moves to the Wi-Fi's by itself, asking it no second time, and leaves Anywhere.",
      () async {
        final anywhere = StandInAnywhere(behind: behind);
        final ways = await ready(
          anywhere,
          ahead: const Duration(milliseconds: 10),
        );
        await ways.begin();
        final first = ways.server.address;

        final moves = Completer<void>();
        ways.server.moved.addListener(moves.complete);
        tailnetAnswers.complete();
        wifiAnswers.complete();
        await moves.future.timeout(const Duration(seconds: 20));

        expect(
          (first, ways.server.address.host, anywhere.left, wifiAsks),
          (PhoneWays.anywhere, '127.0.0.2', 1, 1),
        );
      },
    );

    group(
      "when the phone dials Anywhere, the Wi-Fi's answers meanwhile, and the dial then ends,",
      () {
        late StandInAnywhere anywhere;
        late PhoneWays ways;

        setUp(() async {
          final dialled = Completer<void>();
          anywhere = StandInAnywhere(behind: behind, answering: dialled.future);
          ways = await ready(anywhere, ahead: const Duration(milliseconds: 10));
          final look = ways.begin();
          await until(
            () => anywhere.reached.isNotEmpty,
            what: 'the dial through Anywhere',
          );
          wifiAnswers.complete();
          await look;
          dialled.complete();
          await pumpEventQueue();
        });

        test("then it goes to the Wi-Fi's, and lets the dial go.", () {
          expect((ways.server.address.host, anywhere.left), ('127.0.0.2', 1));
        });

        test('then nothing is asked through Anywhere.', () {
          expect(throughAnywhere, isEmpty);
        });
      },
    );

    test(
      "when the phone's network changes while it dials Anywhere, its Wi-Fi's way answering from then on, "
      "then it goes to the Wi-Fi's, asked again, though its first ask never ends (A566).",
      () async {
        final anywhere = StandInAnywhere(
          behind: behind,
          answering: Completer<void>().future,
        );
        final changes = StreamController<PhoneMove>();
        addTearDown(changes.close);
        final ways = await ready(
          anywhere,
          ahead: const Duration(milliseconds: 10),
        );
        addTearDown(ways.end);
        ways.hear(changes.stream, Reach());
        final look = ways.begin();
        await until(
          () => anywhere.reached.isNotEmpty && wifiAsks > 0,
          what: "the dial through Anywhere, and the Wi-Fi's first ask",
        );

        wifiAnswers = Completer<void>()..complete();
        changes.add(PhoneMove.network);
        await look;

        expect((ways.server.address.host, wifiAsks), ('127.0.0.2', 2));
      },
    );

    test(
      "when a relay refuses the phone's dial, and its network then changes to one where Anywhere alone answers, "
      'then it goes through Anywhere, dialled again, waiting out neither of its ways in.',
      () async {
        final anywhere = StandInAnywhere(behind: behind, reaches: false);
        final changes = StreamController<PhoneMove>();
        addTearDown(changes.close);
        final ways = await ready(
          anywhere,
          ahead: const Duration(milliseconds: 10),
        );
        addTearDown(ways.end);
        ways.hear(changes.stream, Reach());
        final look = ways.begin();
        await until(
          () => anywhere.reached.isNotEmpty,
          what: 'the dial that the relay refuses',
        );
        await pumpEventQueue();

        anywhere.reaches = true;
        changes.add(PhoneMove.network);
        await look;

        expect(
          (ways.server.address, anywhere.reached.length),
          (PhoneWays.anywhere, 2),
        );
      },
    );
  });

  test(
    "Given the phone keeping the PC Studio-PC with its server's EndpointId and another key than the test PC's, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, answering at neither, "
    'and Anywhere reaching the test PC behind it, '
    'when the phone starts, '
    'then it finds none, its foot saying so, as the certificate inside refuses.',
    () async {
      final [port] = await freePorts(1);
      final behind = (await fakeRuddr(0, secure: testPcSecurity())).port;
      final anywhere = StandInAnywhere(behind: behind);

      final ways = await PhoneWays.start(
        keep: MemoryTokens(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.2', '127.0.0.1'],
            port: port,
            key: otherPcKey,
            name: 'Studio-PC',
            endpointId: testServerId,
          ),
        ),
        built: null,
        anywhere: anywhere,
      );

      expect((anywhere.reached.length, ways.server.found), (1, false));
    },
  );

  group(
    "Given the phone keeping the PC Studio-PC with its server's EndpointId, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1 on one port, answering at neither, "
    "and a relay denying the phone's key, so Anywhere reaches nothing,",
    () {
      late StandInAnywhere anywhere;
      late PhoneWays ways;

      setUp(() async {
        final [port, behind] = await freePorts(2);
        anywhere = StandInAnywhere(behind: behind, reaches: false);
        ways = await PhoneWays.start(
          keep: MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: testServerId,
            ),
          ),
          built: null,
          anywhere: anywhere,
        );
      });

      test(
        'when the phone looks again once after it started, '
        'then it dialled Anywhere once at each look, and its foot says it found none.',
        () async {
          await ways.server.lookAgain();

          expect((anywhere.reached.length, ways.server.found), (2, false));
        },
      );
    },
  );

  group(
    "Given the test PC behind Anywhere, its server's EndpointId 11qYAYKx…, which gives the token \"phone-token\" for the code KTF4QX, "
    "and a phone that keeps nothing, the PC's Wi-Fi's way in at 127.0.0.2 answering nothing,",
    () {
      late int port;
      late List<Object?> codes;
      late StandInAnywhere anywhere;
      late MemoryTokens keep;
      late PhoneWays ways;
      late ServerBackend backend;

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
                      endpointId: testServerId,
                    ).toJson()
                  : null;
            },
          },
        )).port;
        anywhere = StandInAnywhere(behind: behind);
        keep = MemoryTokens();
        ways = await PhoneWays.start(
          keep: keep,
          built: Uri.parse('http://127.0.0.1:$nowhere/'),
          anywhere: anywhere,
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

      group(
        "when the phone pairs by the QR of 127.0.0.2, its port, KTF4QX, its key, Studio-PC, the server's EndpointId and the pairing ticket 8tWqf3vZ…,",
        () {
          setUp(() async {
            await backend.pairOnWiFi(
              PairingQr(
                addresses: const ['127.0.0.2'],
                port: port,
                code: 'KTF4QX',
                key: testPcKey,
                name: 'Studio-PC',
                endpointId: testServerId,
                ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
              ),
            );
          });

          test('then ruddr.sh was asked to let it through by that ticket.', () {
            expect(anywhere.admitted, ['8tWqf3vZ0kQx1RmE7yH2Lg']);
          });

          test('then it claimed with KTF4QX through Anywhere.', () {
            expect(codes, ['KTF4QX']);
          });

          test(
            'then the keychain keeps "phone-token", and its calls go through Anywhere.',
            () async {
              expect(
                (await keep.read(), ways.server.address),
                ('phone-token', PhoneWays.anywhere),
              );
            },
          );
        },
      );

      group(
        "when the phone pairs by the QR of 127.0.0.2, its port, KTF4QX, its key, Studio-PC and the server's EndpointId, with no ticket,",
        () {
          late Object? failure;

          setUp(() async {
            failure = null;
            try {
              await backend.pairOnWiFi(
                PairingQr(
                  addresses: const ['127.0.0.2'],
                  port: port,
                  code: 'KTF4QX',
                  key: testPcKey,
                  name: 'Studio-PC',
                  endpointId: testServerId,
                ),
              );
            } catch (error) {
              failure = error;
            }
          });

          test('then no way in answers.', () {
            expect(failure, isA<NoWayIn>());
          });

          test('then it never dialled Anywhere, nor claimed.', () {
            expect(
              [anywhere.admitted, anywhere.reached, codes],
              [isEmpty, isEmpty, isEmpty],
            );
          });
        },
      );
    },
  );
}

/// The build its next call reaches, on a phone that keeps the PC [kept],
/// once the watch of its machine it opened at the first way in that
/// answers is lost, and opened again, as the backend's reconnect opens it:
/// the watch told [heard] once it heard its first reading, for the test to
/// take that way in away. In an isolate of its own, as [onPhone].
Future<String> afterItsWatchIsLost(PairedPc kept, {required SendPort heard}) =>
    Isolate.run(() async {
      final ways = await PhoneWays.start(
        keep: MemoryTokens('phone-token', kept),
        built: Uri.parse('http://127.0.0.1:1/'),
      );
      final api = ClientApi.local(ways.server);
      try {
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
        await first.future;
        heard.send(null);
        await lost.future;
        await watch.cancel();
        await api.watchMachine().first;
        return (await api.changes()).build;
      } finally {
        api.client.close();
      }
    });
