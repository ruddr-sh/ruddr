import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    as rc
    show AnswerReport;
import 'package:test/test.dart';

import '../account/support/stand_in_cloud.dart';
import '../pairing/support/wifi_clients.dart';
import '../server_start_test.dart' show StartedServer;

/// An agent's answer you report to Ruddr's makers (S581; feedback.md, An
/// agent's answer and How it travels; stores/p1 A): the compiled server
/// takes it from your desktop's app or a paired phone's, adds Ruddr's
/// version and the agent's own name, and sends it to ruddr.sh, here a
/// stand-in on a free port, with no credential, signed in or not. It
/// answers what came of it, keeps nothing, tries nothing again, and logs
/// neither the quote nor your words.
void main() {
  /// A client of [server]'s API port with [token], a paired app's, as your
  /// desktop's app calls it.
  Client appOn(StartedServer server, String token) {
    final client = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(client.close);
    return client;
  }

  /// What [call] answered, or its failure, for a then to read.
  Future<Object?> outcomeOf(Future<Object?> Function() call) => call()
      .then<Object?>((answer) => answer, onError: (Object error) => error);

  /// The baked `config/changes.json` of a build whose changes are in
  /// [versions], each one change, null for one in no version yet
  /// (mechanics only).
  String changesIn(List<String?> versions) => jsonEncode({
    'build': '0000000000000000000000000000000000000581',
    'buildNumber': 581,
    'changes': [
      for (final (index, version) in versions.indexed)
        {
          'file': '20261222000000-S$index.md',
          'unit': 'S$index',
          'type': 'feat',
          'text': 'A change.',
          'commit': null,
          'at': null,
          'only': null,
          'version': version,
        },
    ],
  });

  /// The quotes of the reports ruddr.sh was asked, in order.
  List<String> quotesAsked(StandInCloud cloud) => [
    for (final (headers: _, :arguments) in cloud.answersAsked)
      (arguments['report'] as Map)['quote'] as String,
  ];

  group(
    'Given the compiled server signed out, Ruddr\'s cloud a stand-in, and its build\'s changes in the versions 0.40.0 and 0.319.2, and one in no version yet,',
    () {
      late StandInCloud cloud;
      late StartedServer server;
      late Client app;

      setUpAll(() async {
        cloud = await StandInCloud.start(now: DateTime.now);
        server = await StartedServer.start(
          environment: {'RUDDR_CLOUD': cloud.address},
          files: {
            'config/changes.json': changesIn([null, '0.40.0', '0.319.2']),
          },
        );
        addTearDown(server.stop);
        app = appOn(server, await server.appToken);
      });

      group(
        'when your app reports Claude\'s answer "The build passed.", with your words "It never ran.", on claude-opus-5-6,',
        () {
          late Object? outcome;
          late List<rc.AnswerReport> took;
          late List<
            ({
              Map<String, List<String>> headers,
              Map<String, dynamic> arguments,
            })
          >
          asked;

          setUpAll(() async {
            outcome = await outcomeOf(
              () => app.feedback.answer(
                AnsweredWrong(
                  quote: 'The build passed.',
                  words: 'It never ran.',
                  agent: AgentKind.claude,
                  model: 'claude-opus-5-6',
                ),
              ),
            );
            took = List.of(cloud.answers);
            asked = List.of(cloud.answersAsked);
          });

          test('then it answers sent.', () {
            expect(outcome, AnswerReportOutcome.sent);
          });

          test(
            'then ruddr.sh took one report: the quote, your words, Claude Code, claude-opus-5-6 and 0.319.2, the newest version of its build.',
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
                    'The build passed.',
                    'It never ran.',
                    'Claude Code',
                    'claude-opus-5-6',
                    '0.319.2',
                  ],
                ],
              );
            },
          );

          test(
            'then its request carried no credential: no authorization header, and the report alone as its arguments (stores/p1 A).',
            () {
              expect(
                [
                  for (final (:headers, :arguments) in asked)
                    [
                      headers.containsKey(HttpHeaders.authorizationHeader),
                      ...arguments.keys,
                    ],
                ],
                [
                  [false, 'report'],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the compiled server signed out, and Ruddr\'s cloud a stand-in,',
    () {
      late StandInCloud cloud;
      late Client app;

      setUpAll(() async {
        cloud = await StandInCloud.start(now: DateTime.now);
        final server = await StartedServer.start(
          environment: {'RUDDR_CLOUD': cloud.address},
        );
        addTearDown(server.stop);
        app = appOn(server, await server.appToken);
      });

      group(
        'when your app reports an answer of 16,001 characters, then one with 4,001 characters of your words,',
        () {
          late List<Object?> outcomes;
          late int askedBefore;
          late int askedAfter;

          setUpAll(() async {
            askedBefore = cloud.answersAsked.length;
            outcomes = [
              await outcomeOf(
                () => app.feedback.answer(
                  AnsweredWrong(
                    quote: 'a' * 16001,
                    words: '',
                    agent: AgentKind.claude,
                  ),
                ),
              ),
              await outcomeOf(
                () => app.feedback.answer(
                  AnsweredWrong(
                    quote: 'An answer.',
                    words: 'w' * 4001,
                    agent: AgentKind.claude,
                  ),
                ),
              ),
            ];
            askedAfter = cloud.answersAsked.length;
          });

          test(
            'then each is refused as invalid, saying how long a report may be.',
            () {
              expect(
                [
                  for (final outcome in outcomes)
                    switch (outcome) {
                      AgentException(:final kind, :final message) => (
                        kind,
                        message,
                      ),
                      final other => other,
                    },
                ],
                [
                  for (var i = 0; i < 2; i++)
                    (
                      AgentErrorKind.invalid,
                      'that\'s more than a report takes: an answer of 16,000 '
                          'characters at most, and 4,000 of your words',
                    ),
                ],
              );
            },
          );

          test('then ruddr.sh was asked nothing.', () {
            expect(askedAfter, askedBefore);
          });
        },
      );
    },
  );

  group(
    'Given the compiled server signed out, and Ruddr\'s cloud a stand-in,',
    () {
      late StandInCloud cloud;
      late Client app;

      setUpAll(() async {
        cloud = await StandInCloud.start(now: DateTime.now);
        final server = await StartedServer.start(
          environment: {'RUDDR_CLOUD': cloud.address},
        );
        addTearDown(server.stop);
        app = appOn(server, await server.appToken);
      });

      group(
        'when your app reports an answer of 16,000 characters with 4,000 characters of your words, on Codex,',
        () {
          late Object? outcome;
          late List<rc.AnswerReport> took;

          setUpAll(() async {
            outcome = await outcomeOf(
              () => app.feedback.answer(
                AnsweredWrong(
                  quote: 'q' * 16000,
                  words: 'w' * 4000,
                  agent: AgentKind.codex,
                ),
              ),
            );
            took = List.of(cloud.answers);
          });

          test('then it answers sent.', () {
            expect(outcome, AnswerReportOutcome.sent);
          });

          test(
            'then ruddr.sh took it alone, whole, from Codex, with no model.',
            () {
              expect(
                [
                  for (final report in took)
                    [
                      report.quote.length,
                      report.words.length,
                      report.agent,
                      report.model,
                    ],
                ],
                [
                  [16000, 4000, 'Codex', null],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the compiled server signed out, and Ruddr\'s cloud a stand-in that took no answer yet,',
    () {
      late StandInCloud cloud;
      late StartedServer server;
      late String token;

      /// Claude's answer "The build passed." as your app reports it to
      /// [server] with [sendId].
      Future<Object?> report(String sendId) => outcomeOf(
        () => appOn(server, token).feedback.answer(
          AnsweredWrong(
            quote: 'The build passed.',
            words: 'It never ran.',
            agent: AgentKind.claude,
          ),
          sendId: sendId,
        ),
      );

      setUp(() async {
        cloud = await StandInCloud.start(now: DateTime.now);
        server = await StartedServer.start(
          environment: {'RUDDR_CLOUD': cloud.address},
        );
        // The server the test holds at its end: one restarts it.
        addTearDown(() => server.stop());
        token = await server.appToken;
      });

      group(
        'when your app reports an answer under one id, and again under it once the server restarted,',
        () {
          late List<Object?> outcomes;

          setUp(() async {
            final first = await report('report-1');
            server = await server.restarted();
            outcomes = [first, await report('report-1')];
          });

          test('then each answers sent.', () {
            expect(outcomes, [
              AnswerReportOutcome.sent,
              AnswerReportOutcome.sent,
            ]);
          });

          test('then ruddr.sh was asked it once.', () {
            expect(quotesAsked(cloud), ['The build passed.']);
          });
        },
      );

      test(
        'when ruddr.sh is out of reach as your app reports an answer under one id, and back as it goes again under it, '
        'then ruddr.sh takes it.',
        () async {
          cloud.reachable = false;
          final lost = await report('report-1');
          cloud.reachable = true;
          final again = await report('report-1');

          expect(
            (lost, again, cloud.answers.length),
            (AnswerReportOutcome.unreachable, AnswerReportOutcome.sent, 1),
          );
        },
      );

      test(
        'when your app reports an answer under one id, then the same under another, '
        'then ruddr.sh takes both.',
        () async {
          await report('report-1');
          await report('report-2');

          expect(cloud.answers, hasLength(2));
        },
      );
    },
  );

  group(
    'Given the compiled server signed out, and Ruddr\'s cloud a stand-in that took 10 answers from it today, as your app reported them,',
    () {
      late StandInCloud cloud;
      late StartedServer server;
      late String token;

      setUpAll(() async {
        final today = DateTime.utc(2026, 12, 22, 12);
        cloud = await StandInCloud.start(now: () => today);
        server = await StartedServer.start(
          environment: {'RUDDR_CLOUD': cloud.address},
        );
        // The server the group holds at its end: its when restarts it.
        addTearDown(() => server.stop());
        token = await server.appToken;
        final app = appOn(server, token);
        for (var at = 1; at <= 10; at++) {
          await app.feedback.answer(
            AnsweredWrong(
              quote: 'Answer $at of the day.',
              words: 'Words of $at.',
              agent: AgentKind.claude,
            ),
          );
        }
      });

      group(
        'when your app reports an 11th, then a 12th with ruddr.sh out of reach, then the server restarts with ruddr.sh back, and your app reports a 13th,',
        () {
          late List<Object?> outcomes;
          late List<String> asked;
          late List<String> took;
          late String said;

          setUpAll(() async {
            Future<Object?> report(Client app, int at) => outcomeOf(
              () => app.feedback.answer(
                AnsweredWrong(
                  quote: 'Answer $at of the day.',
                  words: 'Words of $at.',
                  agent: AgentKind.claude,
                ),
              ),
            );
            final before = appOn(server, token);
            final eleventh = await report(before, 11);
            cloud.reachable = false;
            final twelfth = await report(before, 12);
            cloud.reachable = true;
            final first = server;
            server = await server.restarted();
            final thirteenth = await report(appOn(server, token), 13);
            outcomes = [eleventh, twelfth, thirteenth];
            asked = quotesAsked(cloud);
            took = [for (final report in cloud.answers) report.quote];
            said = '${first.output}${server.output}';
          });

          test(
            'then the 11th answers past the day\'s 10, the 12th out of reach, and the 13th past the day\'s 10.',
            () {
              expect(outcomes, [
                AnswerReportOutcome.tooMany,
                AnswerReportOutcome.unreachable,
                AnswerReportOutcome.tooMany,
              ]);
            },
          );

          test(
            'then ruddr.sh was asked each of the 13 once, in the order you reported them, the 12th never again.',
            () {
              expect(asked, [
                for (var at = 1; at <= 13; at++) 'Answer $at of the day.',
              ]);
            },
          );

          test('then ruddr.sh took the first 10 alone.', () {
            expect(took, [
              for (var at = 1; at <= 10; at++) 'Answer $at of the day.',
            ]);
          });

          test(
            'then neither run of the server logged a quote or words of any of them.',
            () {
              expect(
                [
                  for (var at = 1; at <= 13; at++)
                    for (final text in [
                      'Answer $at of the day.',
                      'Words of $at.',
                    ])
                      if (said.contains(text)) text,
                ],
                isEmpty,
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the compiled server signed in to account 5810c0de-0000-4000-8000-000000000581 with the credential credential-of-s581, the account holding nothing, its build\'s changes in the version 0.319.2, '
    'and Ruddr\'s cloud a stand-in that knows that credential, its Wi-Fi listener on a free port, and a phone paired with it on the Wi-Fi,',
    () {
      late StandInCloud cloud;
      late StartedServer server;
      late String desk;
      late String key;
      late String phone;

      setUpAll(() async {
        cloud = await StandInCloud.start(now: DateTime.now);
        cloud.knows(
          credential: 'credential-of-s581',
          account: UuidValue.fromString(
            '5810c0de-0000-4000-8000-000000000581',
          ),
        );
        server = await StartedServer.start(
          listeners: 2,
          environment: {'RUDDR_CLOUD': cloud.address, 'RUDDR_WIFI_PORT': '0'},
          files: {
            'config/changes.json': changesIn(['0.319.2']),
            'account/account.json': jsonEncode({
              'credential': 'credential-of-s581',
              'account': '5810c0de-0000-4000-8000-000000000581',
              'renewAt': '2099-01-01T00:00:00.000Z',
            }),
          },
        );
        addTearDown(server.stop);
        desk = await server.appToken;
        final qr = await shownQr(server, desk);
        key = qr.key!;
        final claiming = await wifiClient(server.wifiPort!, key);
        addTearDown(claiming.close);
        phone = (await claiming.pairing.claimWithKeys(
          DevicePlatform.android,
          qr.code,
        )).token;
      });

      group(
        'when your app reports Claude\'s answer "Desk answer.", with your words "It never ran.", on claude-opus-5-6, '
        'and the phone reports Codex\'s "Phone answer.", with your words "Not so.", on gpt-6.3-astra, on the Wi-Fi,',
        () {
          late List<Object?> outcomes;
          late List<rc.AnswerReport> took;
          late List<
            ({
              Map<String, List<String>> headers,
              Map<String, dynamic> arguments,
            })
          >
          asked;

          setUpAll(() async {
            final onPhone = await wifiClient(
              server.wifiPort!,
              key,
              token: phone,
            );
            addTearDown(onPhone.close);
            outcomes = [
              await outcomeOf(
                () => appOn(server, desk).feedback.answer(
                  AnsweredWrong(
                    quote: 'Desk answer.',
                    words: 'It never ran.',
                    agent: AgentKind.claude,
                    model: 'claude-opus-5-6',
                  ),
                ),
              ),
              await outcomeOf(
                () => onPhone.feedback.answer(
                  AnsweredWrong(
                    quote: 'Phone answer.',
                    words: 'Not so.',
                    agent: AgentKind.codex,
                    model: 'gpt-6.3-astra',
                  ),
                ),
              ),
            ];
            took = List.of(cloud.answers);
            asked = List.of(cloud.answersAsked);
          });

          test('then both answer sent.', () {
            expect(outcomes, [
              AnswerReportOutcome.sent,
              AnswerReportOutcome.sent,
            ]);
          });

          test(
            'then ruddr.sh took both whole, the desk\'s first: each quote, your words, the agent\'s own name, its model and 0.319.2, as signed out.',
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
                    'Desk answer.',
                    'It never ran.',
                    'Claude Code',
                    'claude-opus-5-6',
                    '0.319.2',
                  ],
                  [
                    'Phone answer.',
                    'Not so.',
                    'Codex',
                    'gpt-6.3-astra',
                    '0.319.2',
                  ],
                ],
              );
            },
          );

          test(
            'then neither request, its headers included, holds the credential, the account\'s id or this machine\'s name (stores/p1 A).',
            () {
              final named = [
                'credential-of-s581',
                '5810c0de-0000-4000-8000-000000000581',
                Platform.localHostname,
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
