@Tags(['here'])
@Timeout(Duration(minutes: 6))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/pairing/anywhere_endpoint.dart';
import 'package:test/test.dart';

import '../account/support/stand_in_cloud.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import 'support/anywhere_phones.dart';
import 'support/iroh_relays.dart';
import 'support/wifi_clients.dart';

/// Where a claim's answer says Anywhere's endpoint stands (S610;
/// anywhere.md, What ruddr.sh does: "The phone keeps your server's last
/// address, from its last connection or from the claim's answer"), against
/// the compiled server signed in to an account that holds Anywhere, on this
/// machine's iroh library: its home relay once it took one, and its direct
/// addresses once it's bound. An app from before reads the token and the
/// EndpointId alone, as it did.
void main() {
  /// A client of [server]'s API port, with [token], a paired app's.
  Client apiOf(StartedServer server, String token) {
    final client = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(client.close);
    return client;
  }

  /// A code your app made on [server], with what its QR carries.
  Future<PairingQr> codeOf(StartedServer server) async =>
      apiOf(server, await server.appToken).pairing.code();

  /// The answer of a phone's claim with keys on [server]'s Wi-Fi listener
  /// with [qr]'s code, pinning its key, naming an EndpointId of its own.
  Future<PairingToken> claimedOnWifi(StartedServer server, PairingQr qr) async {
    final phone = await wifiClient(server.wifiPort!, qr.key!);
    addTearDown(phone.close);
    return phone.pairing.claimWithKeys(
      DevicePlatform.android,
      qr.code,
      endpointId: '8QPBDFRjaMNwdjxSjjO4q3q37nyfRMw8khZYsDepedo',
    );
  }

  group(
    "Given the compiled server signed in to an account that holds Anywhere, with its Wi-Fi listener on a free port, and Ruddr's cloud answering each call with a failure, "
    'and its endpoint running direct alone, as ruddr.sh never took its keys,',
    () {
      late StartedServer server;

      setUpAll(() async {
        final cloud = await StandInCloud.start(now: DateTime.now);
        cloud.failure = (status: 503, body: '');
        server = await StartedServer.start(
          listeners: 2,
          files: signedInWithAnywhere(),
          environment: {
            ...await anywhereEnvironment(),
            'RUDDR_CLOUD': cloud.address,
          },
        );
        addTearDown(server.stop);
        await server.untilSaid('anywhere: $anywhereBound');
      });

      group(
        'when a phone claims with keys on the Wi-Fi with a code your app made,',
        () {
          late PairingToken answer;

          setUpAll(() async {
            answer = await claimedOnWifi(server, await codeOf(server));
          });

          test(
            "then the answer names the endpoint's direct addresses, each at a port it's bound on.",
            () {
              expect(
                answer.directs,
                allOf(isNotEmpty, everyElement(atAPortOf(server.output))),
              );
            },
          );

          test('then the answer names no home relay.', () {
            expect(answer.homeRelay, isNull);
          });
        },
      );
    },
  );

  group(
    'Given a relay that admits every key, and the compiled server signed in to an account that holds Anywhere, with its Wi-Fi listener on a free port, '
    "and its endpoint dialing that relay, Ruddr's cloud taking its keys and that relay as its home,",
    () {
      late LocalRelay relay;
      late StartedServer server;

      setUpAll(() async {
        relay = await LocalRelay.start(await RelayGate.start(admits: true));
        final cloud = await StandInCloud.start(now: DateTime.now)
          ..holding = MachinePlanName.anywhere
          ..relays.add(relay.url)
          ..knows(
            credential: 'a-test-credential',
            account: UuidValue.fromString(
              '00000000-0000-4000-8000-000000000001',
            ),
          );
        server = await StartedServer.start(
          listeners: 2,
          files: signedInWithAnywhere(),
          environment: {
            ...await anywhereEnvironment(),
            'RUDDR_CLOUD': cloud.address,
            AnywhereEndpoint.relaysVariable: relay.url,
          },
        );
        addTearDown(server.stop);
        await until(
          () => cloud.homeRelays.isNotEmpty,
          what: 'ruddr.sh to take the endpoint\'s home relay',
        );
      });

      group(
        'when a phone claims with keys on the Wi-Fi with a code your app made,',
        () {
          late PairingToken answer;

          setUpAll(() async {
            answer = await claimedOnWifi(server, await codeOf(server));
          });

          test('then the answer names that relay as its home relay.', () {
            expect(answer.homeRelay, relay.url);
          });

          test(
            "then the answer names the endpoint's direct addresses, each at a port it's bound on.",
            () {
              expect(
                answer.directs,
                allOf(isNotEmpty, everyElement(atAPortOf(server.output))),
              );
            },
          );
        },
      );

      group(
        'when a phone whose app is from before S610 claims with keys with a code your app made, its client reading the token and the EndpointId alone, as its PairingToken from before read them, '
        'and calls in your voice with that token,',
        () {
          late PairingQr qr;
          late String? endpointId;
          late PairingQr made;

          setUpAll(() async {
            qr = await codeOf(server);
            final answer = await answerAsJson(
              server,
              'pairing/claimWithKeys',
              {
                'platform': DevicePlatform.android,
                'code': qr.code,
                'endpointId': '8QPBDFRjaMNwdjxSjjO4q3q37nyfRMw8khZYsDepedo',
              },
            );
            endpointId = answer['endpointId'] as String?;
            made = await apiOf(
              server,
              answer['token'] as String,
            ).pairing.code();
          });

          test(
            "then the call is answered, and the EndpointId it read is the server's.",
            () {
              expect([made.code, endpointId], [isNotEmpty, qr.endpointId]);
            },
          );
        },
      );
    },
  );
}

/// Whether an address, `host:port`, is at a port of a socket the last bind
/// of Anywhere's endpoint [said] it's bound at, its log being
/// `…directly at 0.0.0.0:41641 and [::]:41642…`.
Matcher atAPortOf(String said) {
  final bound = RegExp(
    '$anywhereBound [\\w-]+, directly at ([^,\\n]+)',
  ).allMatches(said).last[1]!;
  final ports = {
    for (final socket in bound.split(' and ')) socket.split(':').last,
  };
  return predicate<String>(
    (address) => ports.contains(address.split(':').last),
    'at a port of ${ports.join(' or ')}',
  );
}

/// What [server]'s API answers [call], `<endpoint>/<method>`, with
/// [arguments], as JSON, read by no client's models.
Future<Map<String, dynamic>> answerAsJson(
  StartedServer server,
  String call,
  Map<String, Object?> arguments,
) async {
  final http = HttpClient();
  try {
    final request = await http.post('127.0.0.1', server.port, '/$call');
    request.headers.contentType = ContentType.json;
    request.write(SerializationManager.encode(arguments));
    final response = await request.close();
    return jsonDecode(await utf8.decodeStream(response))
        as Map<String, dynamic>;
  } finally {
    http.close();
  }
}
