@Tags(['here'])
@Timeout(Duration(minutes: 6))
library;

import 'dart:async';

import 'package:iroh_quic/iroh_quic.dart' show EndpointAddr;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/pairing/endpoint_key.dart';
import 'package:test/test.dart';

import '../account/support/stand_in_cloud.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import 'support/anywhere_phones.dart';
import 'support/wifi_clients.dart';

/// Anywhere's endpoint on the server (S479; anywhere.md, How the two meet;
/// anywhere/p1 A), on this machine's iroh library: the compiled server,
/// signed in with a pass the test's own key signed, as a development run
/// takes one (CloudAccount.passKeysVariable), its Wi-Fi listener on a free
/// port behind its endpoint, and
/// phones of the test's own, each an iroh endpoint dialling it directly on
/// loopback, with no relay. A test's client calls through a phone's
/// connection as through the Wi-Fi listener, pinning the key a code's QR
/// carries: each of its TCP connections a stream of that connection.
void main() {
  /// A client of [server]'s API port, with [token], a paired app's.
  Client apiOf(StartedServer server, String token) {
    final client = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(client.close);
    return client;
  }

  /// [call] through [connection], the Wi-Fi listener's certificate pinned
  /// by [key], with [token], a paired app's, or none.
  Future<T> through<T>(
    PhoneConnection connection,
    String key,
    String? token,
    Future<T> Function(Client client) call,
  ) async {
    final client = wifiClient(connection.port, key, token: token);
    try {
      return await call(client);
    } finally {
      client.close();
    }
  }

  /// The failure of [call], or null when it went through.
  Future<Object?> failureOf(Future<Object?> Function() call) =>
      call().then<Object?>((_) => null, onError: (Object error) => error);

  /// What [call] answered, or its failure, for a then to read.
  Future<Object?> outcomeOf(Future<Object?> Function() call) => call()
      .then<Object?>((answer) => answer, onError: (Object error) => error);

  group(
    'Given the compiled server signed in with a pass that holds Anywhere, with its Wi-Fi listener on a free port, and a phone that paired on the Wi-Fi with the code your app made, naming its EndpointId,',
    () {
      late StartedServer server;
      late EndpointAddr at;
      late String key;
      late AnywherePhone phone;
      late String token;

      setUpAll(() async {
        server = await StartedServer.start(
          listeners: 2,
          files: await signedInWithAnywhere(),
          environment: await anywhereEnvironment(),
        );
        addTearDown(server.stop);
        at = await anywhereAt(server);
        final qr = await apiOf(server, await server.appToken).pairing.code();
        key = qr.key!;
        phone = await AnywherePhone.make();
        final wifi = wifiClient(server.wifiPort!, key);
        addTearDown(wifi.close);
        token = (await wifi.pairing.claimWithKeys(
          DevicePlatform.android,
          qr.code,
          endpointId: phone.endpointId,
        )).token;
      });

      group(
        'when it dials Anywhere, and calls changes.list with its token through a stream,',
        () {
          late Object? answered;
          late ServerChanges onApi;

          setUpAll(() async {
            final connection = await phone.dial(at);
            answered = await outcomeOf(
              () => through(
                connection,
                key,
                token,
                (client) => client.changes.list(),
              ),
            );
            onApi = await apiOf(server, token).changes.list();
          });

          test(
            'then it is answered with the server\'s changes, as the API\'s port gives them.',
            () {
              expect(
                answered,
                isA<ServerChanges>().having(
                  (changes) => changes.toJson(),
                  'its JSON',
                  onApi.toJson(),
                ),
              );
            },
          );
        },
      );

      group(
        'when it dials Anywhere, and calls changes.list through a stream with no token,',
        () {
          late Object? failure;

          setUpAll(() async {
            final connection = await phone.dial(at);
            failure = await failureOf(
              () => through(
                connection,
                key,
                null,
                (client) => client.changes.list(),
              ),
            );
          });

          test(
            'then it is refused as unauthenticated, as on your Wi-Fi.',
            () {
              expect(failure, isA<ServerpodClientUnauthorized>());
            },
          );
        },
      );

      group(
        'when it dials Anywhere, and makes the open claim through a stream,',
        () {
          late Object? failure;

          setUpAll(() async {
            final connection = await phone.dial(at);
            failure = await failureOf(
              () => through(
                connection,
                key,
                null,
                (client) => client.pairing.claim(DevicePlatform.windows, null),
              ),
            );
          });

          test(
            'then it is refused as never taken there: the stream reached the Wi-Fi listener, never the API\'s port (S446).',
            () {
              expect(failure, isA<ServerpodClientForbidden>());
            },
          );
        },
      );

      group(
        'when it dials Anywhere, opens machine.watch through a stream and, while the watch is open, calls changes.list through another of the same connection,',
        () {
          late List<MachineEvent> events;
          late bool ended;
          late Object? answered;
          late bool endedAtAnswer;

          setUpAll(() async {
            final connection = await phone.dial(at);
            pinStreams(connection.port, key);
            final client = wifiClient(connection.port, key, token: token);
            addTearDown(client.close);
            events = [];
            ended = false;
            final watching = client.machine.watch().listen(
              events.add,
              onError: (Object _) => ended = true,
              onDone: () => ended = true,
            );
            addTearDown(watching.cancel);
            await until(
              () => events.isNotEmpty || ended,
              what: 'the watch\'s first reading',
            );
            answered = await outcomeOf(() => client.changes.list());
            endedAtAnswer = ended;
          });

          test('then the watch gives the machine as it reads now.', () {
            expect(events.firstOrNull?.kind, MachineEventKind.reading);
          });

          test('then the call is answered while the watch stays open.', () {
            expect(
              [answered, endedAtAnswer],
              [isA<ServerChanges>(), isFalse],
            );
          });
        },
      );

      group(
        'when an endpoint no claim named dials Anywhere, and opens no stream,',
        () {
          late String closed;

          setUpAll(() async {
            final connection = await (await AnywherePhone.make()).dial(at);
            closed = await untilDone(
              connection.closed,
              'the stranger\'s connection to close',
            );
          });

          test('then the server closes its connection as not admitted.', () {
            expect(closed, contains('not admitted'));
          });
        },
      );
    },
  );

  group(
    'Given the compiled server signed in with a pass that holds Anywhere, with its Wi-Fi listener on a free port, and your app\'s Pair a phone panel open, showing a code,',
    () {
      late StartedServer server;
      late EndpointAddr at;
      late PairingQr offer;
      late List<PhonePairingEvent> panel;

      setUpAll(() async {
        server = await StartedServer.start(
          listeners: 2,
          files: await signedInWithAnywhere(),
          environment: await anywhereEnvironment(),
        );
        addTearDown(server.stop);
        at = await anywhereAt(server);
        final app = apiOf(server, await server.appToken);
        panel = [];
        final showing = app.pairing.pairPhone().listen(panel.add);
        addTearDown(showing.cancel);
        await until(() => panel.isNotEmpty, what: 'the panel\'s code');
        offer = panel.first.code!;
      });

      group(
        'when an endpoint no claim named dials Anywhere, and calls ruddr.identify through a stream,',
        () {
          late PhoneConnection first;
          late Object? identified;

          setUpAll(() async {
            first = await (await AnywherePhone.make()).dial(at);
            identified = await outcomeOf(
              () => through(
                first,
                offer.key!,
                null,
                (client) => client.ruddr.identify(),
              ),
            );
          });

          test('then it is answered as Ruddr, the code live.', () {
            expect(identified, 'ruddr');
          });

          group(
            'and a phone no claim named dials Anywhere, and claims with the code through a stream, naming its EndpointId,',
            () {
              late AnywherePhone phone;
              late Object? answer;

              setUpAll(() async {
                phone = await AnywherePhone.make();
                final connection = await phone.dial(at);
                answer = await outcomeOf(
                  () => through(
                    connection,
                    offer.key!,
                    null,
                    (client) => client.pairing.claimWithKeys(
                      DevicePlatform.android,
                      offer.code,
                      endpointId: phone.endpointId,
                    ),
                  ),
                );
                // The panel tells a claim that went through.
                if (answer is PairingToken) {
                  await until(
                    () => panel.length > 1,
                    what: 'the panel to tell the phone paired',
                  );
                }
              });

              test(
                'then it is answered its token, with the server\'s EndpointId.',
                () {
                  expect(
                    answer,
                    isA<PairingToken>()
                        .having((token) => token.token, 'token', isNotEmpty)
                        .having(
                          (token) => token.endpointId,
                          'endpointId',
                          endpointIdAt(at),
                        ),
                  );
                },
              );

              test('then the panel tells an Android phone paired.', () {
                expect(
                  (panel.last.kind, panel.last.platform),
                  (PhonePairingEventKind.paired, DevicePlatform.android),
                );
              });

              group(
                'and the first endpoint calls ruddr.identify again, through a new stream, the code ended,',
                () {
                  late Object? failure;
                  late String closed;

                  setUpAll(() async {
                    failure = await failureOf(
                      () => through(
                        first,
                        offer.key!,
                        null,
                        (client) => client.ruddr.identify(),
                      ),
                    );
                    closed = await untilDone(
                      first.closed,
                      'the first endpoint\'s connection to close',
                    );
                  });

                  test(
                    'then the call is never answered, and the server closed its connection as not admitted.',
                    () {
                      expect(
                        [failure, closed],
                        [isNotNull, contains('not admitted')],
                      );
                    },
                  );
                },
              );

              group(
                'and another endpoint no claim named dials Anywhere then, and opens no stream,',
                () {
                  late String closed;

                  setUpAll(() async {
                    final connection = await (await AnywherePhone.make()).dial(
                      at,
                    );
                    closed = await untilDone(
                      connection.closed,
                      'the other endpoint\'s connection to close',
                    );
                  });

                  test(
                    'then the server closes its connection as not admitted.',
                    () {
                      expect(closed, contains('not admitted'));
                    },
                  );
                },
              );

              group(
                'and the phone that claimed dials Anywhere again, and calls changes.list with its token through a stream,',
                () {
                  late Object? answered;

                  setUpAll(() async {
                    final connection = await phone.dial(at);
                    answered = await outcomeOf(
                      () => through(
                        connection,
                        offer.key!,
                        (answer! as PairingToken).token,
                        (client) => client.changes.list(),
                      ),
                    );
                  });

                  test('then it is answered, paired now.', () {
                    expect(answered, isA<ServerChanges>());
                  });
                },
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the compiled server signed in with a pass that holds Anywhere, with its Wi-Fi listener on a free port, and a phone paired on the Wi-Fi with its EndpointId, its call through Anywhere answered,',
    () {
      late StartedServer server;
      late String appToken;
      late PhoneConnection connection;

      setUpAll(() async {
        server = await StartedServer.start(
          listeners: 2,
          files: await signedInWithAnywhere(),
          environment: await anywhereEnvironment(),
        );
        addTearDown(server.stop);
        final at = await anywhereAt(server);
        appToken = await server.appToken;
        final qr = await apiOf(server, appToken).pairing.code();
        final phone = await AnywherePhone.make();
        final wifi = wifiClient(server.wifiPort!, qr.key!);
        addTearDown(wifi.close);
        final token = (await wifi.pairing.claimWithKeys(
          DevicePlatform.android,
          qr.code,
          endpointId: phone.endpointId,
        )).token;
        connection = await phone.dial(at);
        await through(
          connection,
          qr.key!,
          token,
          (client) => client.changes.list(),
        );
      });

      group('when your app signs the machine out,', () {
        late String closed;

        setUpAll(() async {
          await apiOf(server, appToken).account.signOut();
          closed = await untilDone(
            connection.closed,
            'the phone\'s connection to close',
          );
          await server.untilSaid('anywhere: Anywhere\'s endpoint closed');
        });

        test(
          'then the phone\'s connection closes, the endpoint closed as the machine keeps no pass.',
          () {
            expect(
              [closed, server.output],
              [
                isNotEmpty,
                contains(
                  'anywhere: Anywhere\'s endpoint closed: this machine keeps no pass with Anywhere',
                ),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given the compiled server signed in with a pass that holds Anywhere, with its Wi-Fi listener on a free port, Ruddr\'s cloud answering each call with a failure, '
    'and a phone that paired on the Wi-Fi with the code your app made, naming its EndpointId, the keys failing to reach ruddr.sh as the server started and at the claim,',
    () {
      late StartedServer server;
      late EndpointAddr at;
      late String key;
      late AnywherePhone phone;
      late String token;

      setUpAll(() async {
        final cloud = await StandInCloud.start(
          now: DateTime.now,
          key: testPassKey,
        );
        cloud.failure = (status: 503, body: '');
        server = await StartedServer.start(
          listeners: 2,
          files: await signedInWithAnywhere(),
          environment: {
            ...await anywhereEnvironment(),
            'RUDDR_CLOUD': cloud.address,
          },
        );
        addTearDown(server.stop);
        at = await anywhereAt(server);
        await until(
          () => cloud.keysAsked.isNotEmpty,
          what: 'ruddr.sh to be asked for the keys as the server started',
        );
        final qr = await apiOf(server, await server.appToken).pairing.code();
        key = qr.key!;
        phone = await AnywherePhone.make();
        final wifi = wifiClient(server.wifiPort!, key);
        addTearDown(wifi.close);
        token = (await wifi.pairing.claimWithKeys(
          DevicePlatform.android,
          qr.code,
          endpointId: phone.endpointId,
        )).token;
        final phoneKey = EndpointKey.hexOf(phone.endpointId)!;
        await until(
          () => cloud.keysAsked.any((asked) => asked.phones.contains(phoneKey)),
          what: 'ruddr.sh to be asked for the keys with the phone\'s',
        );
      });

      group(
        'when it dials Anywhere and calls changes.list with its token through a stream, and calls it on the Wi-Fi too,',
        () {
          late Object? throughAnywhere;
          late Object? onWifi;

          setUpAll(() async {
            final connection = await phone.dial(at);
            throughAnywhere = await outcomeOf(
              () => through(
                connection,
                key,
                token,
                (client) => client.changes.list(),
              ),
            );
            final wifi = wifiClient(server.wifiPort!, key, token: token);
            addTearDown(wifi.close);
            onWifi = await outcomeOf(() => wifi.changes.list());
          });

          test('then both are answered with the server\'s changes.', () {
            expect(
              [throughAnywhere, onWifi],
              [isA<ServerChanges>(), isA<ServerChanges>()],
            );
          });
        },
      );
    },
  );
}
