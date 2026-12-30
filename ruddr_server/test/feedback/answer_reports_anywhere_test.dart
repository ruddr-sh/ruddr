@Tags(['here'])
@Timeout(Duration(minutes: 6))
library;

import 'dart:convert';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    as rc
    show AnswerReport, MachinePlanName;
import 'package:test/test.dart';

import '../account/support/stand_in_cloud.dart';
import '../pairing/support/anywhere_phones.dart';
import '../pairing/support/wifi_clients.dart';
import '../server_start_test.dart' show StartedServer;

/// An agent's answer a phone reports through Anywhere (S581; feedback.md,
/// How it travels; anywhere.md, How the two meet): the compiled server,
/// signed in to an account that holds Anywhere, takes it from the phone's
/// stream as from your Wi-Fi, and sends it to ruddr.sh, here a stand-in on
/// a free port, with no credential, no account and no email. On this
/// machine's iroh library, its phone an iroh endpoint of the test's own
/// dialling the server directly on loopback.
void main() {
  group(
    'Given the compiled server signed in to an account that holds Anywhere, with the email you@example.com, Ruddr\'s cloud a stand-in that knows its credential, '
    'and its Wi-Fi listener on a free port, and a phone that paired on the Wi-Fi with the code your app made, naming its EndpointId,',
    () {
      late StandInCloud cloud;
      late StartedServer server;
      late String key;
      late AnywherePhone phone;
      late String token;

      setUpAll(() async {
        cloud = await StandInCloud.start(now: DateTime.now);
        cloud.knows(
          credential: 'a-test-credential',
          account: UuidValue.fromString('00000000-0000-4000-8000-000000000001'),
        );
        cloud
          ..holding = rc.MachinePlanName.anywhere
          ..email = 'you@example.com';
        server = await StartedServer.start(
          listeners: 2,
          files: signedInWithAnywhere(),
          environment: {
            ...await anywhereEnvironment(),
            'RUDDR_CLOUD': cloud.address,
          },
        );
        addTearDown(server.stop);
        await anywhereAt(server);
        final app = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(app.close);
        final qr = await shownQr(server, await server.appToken);
        key = qr.key!;
        phone = await AnywherePhone.make();
        final wifi = await wifiClient(server.wifiPort!, key);
        addTearDown(wifi.close);
        token = (await wifi.pairing.claimWithKeys(
          DevicePlatform.android,
          qr.code,
          endpointId: phone.endpointId,
        )).token;
      });

      group(
        'when it dials Anywhere, and reports Grok\'s answer "Through Anywhere.", with your words "From the phone.", on grok-4.7, with its token through a stream,',
        () {
          late AnswerReportOutcome outcome;
          late List<rc.AnswerReport> took;
          late List<
            ({
              Map<String, List<String>> headers,
              Map<String, dynamic> arguments,
            })
          >
          asked;

          setUpAll(() async {
            final connection = await phone.dial(await anywhereAt(server));
            final client = await wifiClient(connection.port, key, token: token);
            try {
              outcome = await client.feedback.answer(
                AnsweredWrong(
                  quote: 'Through Anywhere.',
                  words: 'From the phone.',
                  agent: AgentKind.grok,
                  model: 'grok-4.7',
                ),
              );
            } finally {
              client.close();
            }
            took = List.of(cloud.answers);
            asked = List.of(cloud.answersAsked);
          });

          test('then it answers sent.', () {
            expect(outcome, AnswerReportOutcome.sent);
          });

          test(
            'then ruddr.sh took it whole: the quote, your words, Grok Build, grok-4.7, and no version, as its build names none.',
            () {
              expect(
                [
                  for (final report in took)
                    [
                      report.quote,
                      report.words,
                      report.agent,
                      report.model,
                      report.version,
                    ],
                ],
                [
                  [
                    'Through Anywhere.',
                    'From the phone.',
                    'Grok Build',
                    'grok-4.7',
                    '',
                  ],
                ],
              );
            },
          );

          test(
            'then its request, its headers included, holds neither the credential, the account\'s id nor its email (stores/p1 A).',
            () {
              final named = [
                'a-test-credential',
                '00000000-0000-4000-8000-000000000001',
                'you@example.com',
              ];
              expect(
                [
                  for (final (:headers, :arguments) in asked)
                    for (final word in named)
                      if ('${jsonEncode(headers)} ${jsonEncode(arguments)}'
                          .contains(word))
                        word,
                ],
                isEmpty,
              );
            },
          );
        },
      );
    },
  );
}
