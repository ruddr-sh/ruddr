import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Claude's AskUserQuestion call with two questions: "Should the button be
/// red or blue?", headed "Button color", its options with previews, and
/// "Which checks run?", headed "Checks", multiSelect.
final buttonAndChecks = jsonEncode({
  'questions': [
    {
      'question': 'Should the button be red or blue?',
      'header': 'Button color',
      'options': [
        {
          'label': 'Red',
          'description': 'Warm, and it stands out.',
          'preview': '+-----+\n| Red |\n+-----+',
        },
        {
          'label': 'Blue',
          'description': 'Calm, and it reads as trustworthy.',
          'preview': '+------+\n| Blue |\n+------+',
        },
      ],
      'multiSelect': false,
    },
    {
      'question': 'Which checks run?',
      'header': 'Checks',
      'options': [
        {'label': 'Lint', 'description': 'The analyzer, at once.'},
        {'label': 'Tests', 'description': 'The unit\'s tests.'},
      ],
      'multiSelect': true,
    },
  ],
});

/// Claude's AskUserQuestion call with one question, "Where does it go?",
/// headed "Place".
final whereItGoes = jsonEncode({
  'questions': [
    {
      'question': 'Where does it go?',
      'header': 'Place',
      'options': [
        {'label': 'Here', 'description': 'Beside the chat.'},
        {'label': 'There', 'description': 'In a window.'},
      ],
      'multiSelect': false,
    },
  ],
});

/// Claude's AskUserQuestion call through its PreToolUse hook, as `ruddr
/// hook ask` sends it (S66, S268; quiet.md, Nothing in the state calls you):
/// a decision for each question, waiting for your answer, and the words
/// the hook denies the call with; a refusal logged, so the hook lets
/// Claude's dialog through.
void main() {
  withServerpod(
    'Claude\'s AskUserQuestion as decisions',
    (sessionBuilder, _) {
      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        group(
          'when its Claude asks "Should the button be red or blue?", headed "Button color", '
          'and "Which checks run?", headed "Checks", multiSelect,',
          () {
            late String reason;
            late List<Decision> rows;
            late List<String> versions;

            setUpAll(() async {
              reason = await world.decisions.ask(
                coordinator.token,
                buttonAndChecks,
              );
              rows = await world.rowsOf(coordinator);
              versions = [
                for (final (topic, code) in [
                  ('button-color', 'p1'),
                  ('checks', 'p1'),
                ])
                  await File(
                    '${world.folderOf(coordinator, topic, code)}/v1.md',
                  ).readAsString(),
              ];
            });

            test(
              'then it opens button-color/p1, for one option, and checks/p1, for any of several, '
              'both waiting for your answer, from the coordinator\'s chat.',
              () {
                expect(
                  [
                    for (final row in rows)
                      [row.topic, row.code, row.kind, row.state, row.chatId],
                  ],
                  [
                    [
                      'button-color',
                      'p1',
                      DecisionKind.one,
                      DecisionState.waiting,
                      coordinator.chatId,
                    ],
                    [
                      'checks',
                      'p1',
                      DecisionKind.several,
                      DecisionState.waiting,
                      coordinator.chatId,
                    ],
                  ],
                );
              },
            );

            test(
              'then each one\'s v1 is its question, its options with their descriptions, '
              'and the button\'s previews as code blocks.',
              () {
                expect(versions, [
                  '# Should the button be red or blue?\n'
                      '## A. Red\n'
                      'Warm, and it stands out.\n'
                      '\n'
                      '```\n'
                      '+-----+\n'
                      '| Red |\n'
                      '+-----+\n'
                      '```\n'
                      '## B. Blue\n'
                      'Calm, and it reads as trustworthy.\n'
                      '\n'
                      '```\n'
                      '+------+\n'
                      '| Blue |\n'
                      '+------+\n'
                      '```',
                  '# Which checks run?\n'
                      '## 1. Lint\n'
                      'The analyzer, at once.\n'
                      '## 2. Tests\n'
                      'The unit\'s tests.',
                ]);
              },
            );

            test(
              'then the hook\'s words name both, say their answers come typed into its chat, '
              'and that the agent asks nothing again.',
              () {
                expect(
                  reason,
                  'The owner answers in Ruddr: your questions are the decisions '
                  'button-color/p1 and checks/p1, waiting in Needs you. Their '
                  'answers come typed into your chat, as lines of a '
                  '`<ruddr-watch>` message. Ask nothing again, neither in prose '
                  'nor with AskUserQuestion.',
                );
              },
            );
          },
        );
      });

      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        test(
          'when its Claude asks "Where does it go?", headed "Place", '
          'then the hook\'s words name its one decision, place/p1.',
          () async {
            final reason = await world.decisions.ask(
              coordinator.token,
              whereItGoes,
            );

            expect(
              reason,
              'The owner answers in Ruddr: your question is the decision '
              'place/p1, waiting in Needs you. Its answer comes typed into '
              'your chat, a line of a `<ruddr-watch>` message. Ask nothing '
              'again, neither in prose nor with AskUserQuestion.',
            );
          },
        );
      });

      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        group(
          'when its Claude asks "Which library?" with its options and then "Which checks run?" with none,',
          () {
            late Object? refusal;
            late List<Decision> rows;

            setUpAll(() async {
              refusal = await failureOf(
                () => world.decisions.ask(
                  coordinator.token,
                  jsonEncode({
                    'questions': [
                      {
                        'question': 'Which library?',
                        'header': 'Library',
                        'options': [
                          {'label': 'textf', 'description': 'Its own reading.'},
                          {'label': 'markdown', 'description': 'Our own.'},
                        ],
                        'multiSelect': false,
                      },
                      {
                        'question': 'Which checks run?',
                        'header': 'Checks',
                        'options': <Object>[],
                        'multiSelect': true,
                      },
                    ],
                  }),
                ),
              );
              rows = await world.rowsOf(coordinator);
            });

            test(
              'then it is refused as invalid, as a decision of none is.',
              () {
                expect(
                  refusal,
                  agentError(
                    AgentErrorKind.invalid,
                    'a decision needs its options, "## 1. <title>" and on; one '
                    'with none is a check (--check)',
                  ),
                );
              },
            );

            test('then no decision opens, not even the first question\'s.', () {
              expect(rows, isEmpty);
            });

            test('then the server logs that its dialog asks it.', () {
              expect(
                world.logLines,
                contains(
                  'an AskUserQuestion left to its dialog, no decision opened: '
                  'a decision needs its options, "## 1. <title>" and on; '
                  'one with none is a check (--check)',
                ),
              );
            });
          },
        );
      });

      group('Given a coordinator\'s member "implementer",', () {
        late DecisionWorld world;
        late Teammate member;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          final coordinator = await world.coordinatorOf('app');
          member = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
        });

        group('when its Claude asks "Where does it go?",', () {
          late Object? refusal;
          late List<Decision> rows;

          setUpAll(() async {
            refusal = await failureOf(
              () => world.decisions.ask(member.token, whereItGoes),
            );
            rows = await world.rowsOf(member);
          });

          test(
            'then it is refused, as a member opens no decisions: its dialog goes to its coordinator as its stop.',
            () {
              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'a member opens no decisions: ask your coordinator '
                  '(ruddr agent send coordinator)',
                ),
              );
            },
          );

          test('then no decision opens.', () {
            expect(rows, isEmpty);
          });

          test('then the server logs that its dialog asks it.', () {
            expect(
              world.logLines,
              contains(
                'an AskUserQuestion left to its dialog, no decision opened: '
                'a member opens no decisions: ask your coordinator '
                '(ruddr agent send coordinator)',
              ),
            );
          });
        });
      });

      group('Given the decisions and a token of no chat,', () {
        late DecisionWorld world;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
        });

        group('when an AskUserQuestion comes with that token,', () {
          late Object? refusal;

          setUpAll(() async {
            refusal = await failureOf(
              () => world.decisions.ask('no-such-token', whereItGoes),
            );
          });

          test('then it is refused as unauthorized.', () {
            expect(
              refusal,
              agentError(
                AgentErrorKind.unauthorized,
                'this call carries no token of a live chat: only an agent the '
                'app started can call',
              ),
            );
          });

          test('then the server logs that its dialog asks it.', () {
            expect(
              world.logLines,
              contains(
                'an AskUserQuestion left to its dialog, no decision opened: this '
                'call carries no token of a live chat: only an agent the app '
                'started can call',
              ),
            );
          });
        });
      });

      group('Given a coordinator in the project "docs",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('docs');
        });

        test(
          'when its Claude asks "Which heading syntax?", its options labelled "Explicit heading {#overview}" and "Show {#overview} {rec} {#details}", '
          'then its decision keeps each label as its title, as written, neither recommended nor naming a state.',
          () async {
            await world.decisions.ask(
              coordinator.token,
              jsonEncode({
                'questions': [
                  {
                    'question': 'Which heading syntax?',
                    'header': 'Docs',
                    'options': [
                      {'label': 'Explicit heading {#overview}'},
                      {'label': 'Show {#overview} {rec} {#details}'},
                    ],
                    'multiSelect': false,
                  },
                ],
              }),
            );
            final asked = (await world.rowsOf(coordinator)).single;
            final view = (await world.viewing(asked.id!)).first;

            expect(
              [
                for (final block in view.version!.blocks.skip(2))
                  (block.title, block.recommended, block.address),
              ],
              [
                ('Explicit heading {#overview}', false, null),
                ('Show {#overview} {rec} {#details}', false, null),
              ],
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
