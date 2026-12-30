import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Which next steps start now: options 1, 2 and 3, any of them.
const nextSteps =
    '# Which next steps start now?\n'
    '## 1. Captures and the live view in the app {rec}\n'
    '## 2. The B harness {rec}\n'
    '## 3. A spike before C';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// The app's notes and answers on a decision (decisions.md, One thread,
/// each note pinned; The phone chooses on the option's screen): a note
/// pins to the question, an option or a capture, an answer picks as the
/// decision's kind takes it, and each carries the version you saw; and
/// `decisions.get`'s stream, its snapshot with the thread, then each entry
/// and each change to the captures.
void main() {
  withServerpod(
    'Your notes and answers',
    (sessionBuilder, endpoints) {
      /// Opens [markdown] for [caller] in [topic], waited for.
      Future<void> openIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String markdown, {
        DecisionKind kind = DecisionKind.one,
      }) => world.decisions.open(
        caller.token,
        topic: topic,
        kind: kind,
        waits: true,
        markdown: markdown,
      );

      /// [entry]'s fields, in order: id, kind, pin, version, text, options.
      List<Object?> fieldsOf(DecisionEntry? entry) => [
        entry?.id,
        entry?.kind,
        entry?.pin,
        entry?.version,
        entry?.text,
        entry?.options,
      ];

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, at 14:30, and the app viewing it,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;
          late List<DecisionViewEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            events = await world.viewing(decisionId);
          });

          group(
            'when you note "Pop-out or the expand button that we have already added" on A at v1,',
            () {
              late DecisionEntry entry;
              late List<Object?> thread;

              setUpAll(() async {
                entry = await endpoints.decisions.note(
                  asOwner(sessionBuilder),
                  decisionId,
                  1,
                  'A',
                  'Pop-out or the expand button that we have already added',
                );
                thread = world.threadOf(coordinator, 'shell', 'p1');
                await until(() => events.length > 1);
              });

              test('then it is n1, a note on A at v1, at 14:30.', () {
                expect(
                  [...fieldsOf(entry), entry.at],
                  [
                    'n1',
                    DecisionEntryKind.note,
                    'A',
                    1,
                    'Pop-out or the expand button that we have already added',
                    null,
                    DateTime.utc(2026, 11, 9, 14, 30),
                  ],
                );
              });

              test('then its thread holds it.', () {
                expect(thread, [
                  {
                    'kind': 'note',
                    'at': '2026-11-09T14:30:00.000Z',
                    'id': 'n1',
                    'pin': 'A',
                    'version': 1,
                    'text':
                        'Pop-out or the expand button that we have already added',
                  },
                ]);
              });

              test(
                'then, after its snapshot, the app viewing it is told n1.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        [event.kind, event.entry?.id, event.entry?.kind],
                    ],
                    [
                      [
                        DecisionViewEventKind.entry,
                        'n1',
                        DecisionEntryKind.note,
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" and shell/p2 "Which next steps start now?" in the project "app", waiting, '
        'and the app viewing shell/p1,',
        () {
          late DecisionWorld world;
          late Decision first;
          late Decision second;
          late List<DecisionViewEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await openIn(
              world,
              coordinator,
              'shell',
              nextSteps,
              kind: DecisionKind.several,
            );
            [first, second] = await world.rowsOf(coordinator);
            events = await world.viewing(first.id!);
          });

          test(
            'when you note "Start with the captures" on shell/p2\'s 1, and "Too small" on shell/p1\'s A after it, '
            'then the app viewing shell/p1 is told shell/p1\'s note alone.',
            () async {
              await world.decisions.note(
                second.id!,
                version: 1,
                pin: '1',
                text: 'Start with the captures',
              );
              await world.decisions.note(
                first.id!,
                version: 1,
                pin: 'A',
                text: 'Too small',
              );
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.entry?.text],
                ],
                [
                  [DecisionViewEventKind.entry, 'Too small'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, with the capture a.desktop.2560.light.png, and C appended as v2,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
              await pngNamed('a.desktop.2560.light.png'),
            ]);
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'C',
              '## C. Docked, without Pop out',
            );
          });

          test(
            'when you note "Too small" on the question at v2, '
            'then it is a note pinned to q.',
            () async {
              final entry = await world.decisions.note(
                decisionId,
                version: 2,
                pin: 'q',
                text: 'Too small',
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.note,
                'q',
                2,
                'Too small',
                null,
              ]);
            },
          );

          test(
            'when you note "Too small" on the capture a.desktop.2560.light.png at v2, '
            'then it is a note pinned to that capture.',
            () async {
              final entry = await world.decisions.note(
                decisionId,
                version: 2,
                pin: 'a.desktop.2560.light.png',
                text: 'Too small',
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.note,
                'a.desktop.2560.light.png',
                2,
                'Too small',
                null,
              ]);
            },
          );

          test(
            'when you note "Too small" on A, and answer A after it, '
            'then they are n1 and n2.',
            () async {
              final note = await world.decisions.note(
                decisionId,
                version: 2,
                pin: 'A',
                text: 'Too small',
              );
              final answer = await world.decisions.answer(
                decisionId,
                version: 2,
                options: ['A'],
              );

              expect([note.id, answer.id], ['n1', 'n2']);
            },
          );

          test(
            'when you note "Too small" on A at v1, '
            'then it is a note on A at v1, the version you saw.',
            () async {
              final entry = await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Too small',
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.note,
                'A',
                1,
                'Too small',
                null,
              ]);
            },
          );

          test(
            'when you answer A at v1, '
            'then it is an answer of A at v1, the version you saw.',
            () async {
              final entry = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.answer,
                null,
                1,
                null,
                ['A'],
              ]);
            },
          );

          test(
            'when you note "Too small" on C at v1, '
            'then it is refused as invalid: v1 has no C.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'C',
                  text: 'Too small',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  '"C" is no pin of shell/p1 v1: a note pins to q, an option '
                  'or a capture',
                ),
              );
            },
          );

          test(
            'when you note "Too small" on ctx at v2, '
            'then it is refused as invalid: a note pins to q, an option or a capture.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 2,
                  pin: 'ctx',
                  text: 'Too small',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  '"ctx" is no pin of shell/p1 v2: a note pins to q, an option '
                  'or a capture',
                ),
              );
            },
          );

          test(
            'when you note "Too small" on A at v3, '
            'then it is refused as not found: shell/p1 has no v3.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 3,
                  pin: 'A',
                  text: 'Too small',
                ),
              );

              expect(
                refusal,
                agentError(AgentErrorKind.notFound, 'shell/p1 has no v3'),
              );
            },
          );

          test(
            'when you note a blank on A at v2, '
            'then it is refused as invalid: a note needs its text.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 2,
                  pin: 'A',
                  text: '  ',
                ),
              );

              expect(
                refusal,
                agentError(AgentErrorKind.invalid, 'a note needs its text'),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          group('when you answer A at v1 with the note "Docked.",', () {
            late DecisionEntry entry;
            late List<Object?> thread;

            setUpAll(() async {
              entry = await endpoints.decisions.answer(
                asOwner(sessionBuilder),
                decisionId,
                1,
                ['A'],
                'Docked.',
              );
              thread = world.threadOf(coordinator, 'shell', 'p1');
            });

            test('then it is n1, an answer of A at v1, with "Docked.".', () {
              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.answer,
                null,
                1,
                'Docked.',
                ['A'],
              ]);
            });

            test('then its thread holds it, at 14:30.', () {
              expect(thread, [
                {
                  'kind': 'answer',
                  'at': '2026-11-09T14:30:00.000Z',
                  'id': 'n1',
                  'version': 1,
                  'options': ['A'],
                  'text': 'Docked.',
                },
              ]);
            });
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, with options A and B,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer a, in lowercase, '
            'then it is an answer of A.',
            () async {
              final entry = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['a'],
              );

              expect(entry.options, ['A']);
            },
          );

          test(
            'when you answer A with a blank note, '
            'then it is an answer of A with no note.',
            () async {
              final entry = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
                note: '  ',
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.answer,
                null,
                1,
                null,
                ['A'],
              ]);
            },
          );

          test(
            'when you answer A, its coordinator replies to it, and you answer B after it, '
            'then its thread holds all three, B last.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                'n1',
                'Docked loses the real size. Still A?',
              );
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['B'],
              );

              expect(
                [
                  for (final line in world.threadOf(coordinator, 'shell', 'p1'))
                    [(line as Map)['id'], line['kind'], line['options']],
                ],
                [
                  [
                    'n1',
                    'answer',
                    ['A'],
                  ],
                  ['n2', 'reply', null],
                  [
                    'n3',
                    'answer',
                    ['B'],
                  ],
                ],
              );
            },
          );

          test(
            'when you answer A and B, '
            'then it is refused as invalid: it is answered with one option.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['A', 'B'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 is answered with one option',
                ),
              );
            },
          );

          test(
            'when you answer with no option, '
            'then it is refused as invalid: it is answered with one option.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: [],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 is answered with one option',
                ),
              );
            },
          );

          test(
            'when you answer C, '
            'then it is refused as invalid: it has no option C.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['C'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 has no option "C"',
                ),
              );
            },
          );
        },
      );

      group(
        'Given prototypes/p1 "Which next steps start now?" in the project "app", for several choices,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'prototypes',
              nextSteps,
              kind: DecisionKind.several,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer 1 and 3, '
            'then it is an answer of 1 and 3.',
            () async {
              final entry = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['1', '3'],
              );

              expect(entry.options, ['1', '3']);
            },
          );

          test(
            'when you answer with no option, '
            'then it is an answer of none.',
            () async {
              final entry = await world.decisions.answer(
                decisionId,
                version: 1,
                options: [],
              );

              expect(entry.options, isEmpty);
            },
          );
        },
      );

      group(
        'Given the check round2/c1 "Close Ruddr on Windows" in the project "app", waiting,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'round2',
              closeRuddr,
              kind: DecisionKind.check,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer with no option, as Done, '
            'then it is an answer of none.',
            () async {
              final entry = await world.decisions.answer(
                decisionId,
                version: 1,
                options: [],
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.answer,
                null,
                1,
                null,
                <String>[],
              ]);
            },
          );

          test(
            'when you answer A, '
            'then it is refused as invalid: a check\'s one answer is Done.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['A'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'a check is answered with no option: its one answer is Done',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", settled on A,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you note "Ship it" on A, '
            'then it is n1, a note on A.',
            () async {
              final entry = await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Ship it',
              );

              expect(fieldsOf(entry), [
                'n1',
                DecisionEntryKind.note,
                'A',
                1,
                'Ship it',
                null,
              ]);
            },
          );

          test(
            'when you answer B, '
            'then it is refused as invalid: it takes only notes, replies and links.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['B'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 is settled: it takes only notes, replies and links',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with your note n1 on A and block A patched as v2,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Pop-out or the expand button',
            );
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'A',
              '## A. Docked, with Expand {rec}',
            );
          });

          group('when the app gets shell/p1,', () {
            late DecisionViewEvent snapshot;

            setUpAll(() async {
              snapshot = await untilDone(
                endpoints.decisions
                    .get(asOwner(sessionBuilder), decisionId, null)
                    .first,
                'the read of shell/p1',
              );
            });

            test('then its snapshot is of v2.', () {
              expect(
                [snapshot.kind, snapshot.version?.version],
                [DecisionViewEventKind.snapshot, 2],
              );
            });

            test(
              'then its snapshot holds the thread: n1, and the patch after it.',
              () {
                expect(
                  [
                    for (final entry in snapshot.thread!)
                      [
                        entry.id,
                        entry.kind,
                        entry.pin,
                        entry.block,
                        entry.version,
                      ],
                  ],
                  [
                    ['n1', DecisionEntryKind.note, 'A', null, 1],
                    [null, DecisionEntryKind.patch, null, 'A', 2],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, with the capture b.desktop.2560.light.png, and the app viewing it,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionViewEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
              await pngNamed('b.desktop.2560.light.png'),
            ]);
            final decisionId = (await world.rowsOf(coordinator)).single.id!;
            events = await world.viewing(decisionId);
          });

          test(
            'when its coordinator captures a.desktop.2560.light.png, '
            'then the app is told the captures\' names, both.',
            () async {
              await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
                await pngNamed('a.desktop.2560.light.png'),
              ]);
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.captures],
                ],
                [
                  [
                    DecisionViewEventKind.captures,
                    ['a.desktop.2560.light.png', 'b.desktop.2560.light.png'],
                  ],
                ],
              );
            },
          );

          test(
            'when its coordinator captures b.desktop.2560.light.png again, '
            'then the app is told the captures\' names, as they were.',
            () async {
              await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
                await pngNamed('b.desktop.2560.light.png', body: 'redrawn'),
              ]);
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.captures],
                ],
                [
                  [
                    DecisionViewEventKind.captures,
                    ['b.desktop.2560.light.png'],
                  ],
                ],
              );
            },
          );

          test(
            'when its coordinator settles it on A, '
            'then the app is told the settle, and after it the captures\' names, none.',
            () async {
              await world.decisions.settle(coordinator.token, 'shell/p1', [
                'A',
              ]);
              await until(() => events.length > 2);

              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.entry?.kind, event.captures],
                ],
                [
                  [DecisionViewEventKind.entry, DecisionEntryKind.settle, null],
                  [DecisionViewEventKind.captures, null, <String>[]],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A, a commit "Dock the window" on main, and the app viewing it,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String docked;
          late List<DecisionViewEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'main',
            );
            final decisionId = (await world.rowsOf(coordinator)).single.id!;
            events = await world.viewing(decisionId);
          });

          group('when its coordinator links that commit,', () {
            setUpAll(() async {
              await world.decisions.link(coordinator.token, 'shell/p1', [
                docked,
              ]);
              await until(() => events.length > 1);
            });

            test('then the app is told the link.', () {
              expect(
                [
                  // The commits it tells after the link have a test of
                  // their own (decision_commits_test.dart).
                  for (final event in events.skip(1))
                    if (event.kind != DecisionViewEventKind.commits)
                      [event.kind, event.entry?.kind, event.entry?.commits],
                ],
                [
                  [
                    DecisionViewEventKind.entry,
                    DecisionEntryKind.link,
                    [docked],
                  ],
                ],
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
