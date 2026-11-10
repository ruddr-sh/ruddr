import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// What the inbox's badge counts: options A, the recommendation, and B.
const badge =
    "# What does the inbox's badge count?\n"
    'Of your 25 unread notifications, one is new and needs your move.\n'
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// Which panels stay open: options 1 and 3 recommended, of three.
const panels =
    '# Which panels stay open?\n'
    '## 1. The chat {rec}\n'
    '## 2. The notes\n'
    '## 3. The decisions {rec}';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// A decision's row carries what a row of the Decisions view shows (S46;
/// decisions.md, S46's answers), read from its folder each time it is
/// sent: its latest version's question, the options it recommends and the
/// title of the one it goes on with; and once settled, the options chosen
/// and when, and its commits' count and when it last got some.
void main() {
  withServerpod(
    'The rows of the Decisions view',
    (sessionBuilder, _) {
      /// Opens [markdown] for [caller] in [topic], waited for unless it
      /// goes on with [goesOnWith].
      Future<void> openIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String markdown, {
        DecisionKind kind = DecisionKind.one,
        String? goesOnWith,
      }) => world.decisions.open(
        caller.token,
        topic: topic,
        kind: kind,
        waits: goesOnWith == null,
        goesOnWith: goesOnWith,
        markdown: markdown,
      );

      /// [options], each as its id and title.
      List<List<String>>? named(List<TitledOption>? options) => options == null
          ? null
          : [
              for (final option in options) [option.id, option.title],
            ];

      /// The rows of [caller]'s project in [snapshot], in its order.
      List<Decision> rowsOf(
        DecisionEvent snapshot,
        DecisionWorld world,
        Teammate caller,
      ) => [
        for (final row in snapshot.decisions!)
          if (row.projectId == world.projectOf(caller)) row,
      ];

      /// What the app watching [world]'s decisions gets, as it comes, its
      /// snapshot waited for. Followed until the test or group ends.
      Future<List<DecisionEvent>> watching(DecisionWorld world) async {
        final events = <DecisionEvent>[];
        final subscription = world.decisions.watch().listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
        return events;
      }

      group(
        'Given, in the project "app", shell/p1 "Where does the live app\'s window go?" waiting, recommending A "Docked, with Pop out", and shell/p2 "What does the inbox\'s badge count?" going on with B "Every unread notification",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await openIn(world, coordinator, 'shell', badge, goesOnWith: 'B');
          });

          group('when the app watches the decisions,', () {
            late List<Decision> rows;

            setUpAll(() async {
              rows = rowsOf((await watching(world)).first, world, coordinator);
            });

            test(
              'then shell/p1\'s row carries its question and its recommendation, A, '
              'with no option gone on with, none chosen, no commits and no times.',
              () {
                final row = rows.singleWhere((row) => row.code == 'p1');
                expect(
                  [
                    row.question,
                    named(row.recommended),
                    row.goesOnTitle,
                    named(row.chosen),
                    row.commits,
                    row.settledAt,
                    row.linkedAt,
                  ],
                  [
                    "Where does the live app's window go?",
                    [
                      ['A', 'Docked, with Pop out'],
                    ],
                    null,
                    <List<String>>[],
                    0,
                    null,
                    null,
                  ],
                );
              },
            );

            test(
              'then shell/p2\'s row carries the title of the option it goes on with, B\'s.',
              () {
                final row = rows.singleWhere((row) => row.code == 'p2');
                expect(
                  [row.goesOnWith, row.goesOnTitle],
                  ['B', 'Every unread notification'],
                );
              },
            );
          });
        },
      );

      group(
        'Given layout/p1 "Which panels stay open?" in the project "app", with several choices, recommending 1 "The chat" and 3 "The decisions",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'layout',
              panels,
              kind: DecisionKind.several,
            );
          });

          test(
            'when the app watches the decisions, '
            'then its row recommends 1 "The chat" and 3 "The decisions", in order.',
            () async {
              final [row] = rowsOf(
                (await watching(world)).first,
                world,
                coordinator,
              );

              expect(named(row.recommended), [
                ['1', 'The chat'],
                ['3', 'The decisions'],
              ]);
            },
          );
        },
      );

      group(
        'Given shell/p1 "What does the inbox\'s badge count?" in the project "app", going on with B "Every unread notification", and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', badge, goesOnWith: 'B');
            events = await watching(world);
          });

          test(
            'when its coordinator waits for it, '
            'then the app is told its row waiting, with no option\'s title gone on with.',
            () async {
              await world.decisions.wait(coordinator.token, 'shell/p1');
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [event.decision?.state, event.decision?.goesOnTitle],
                ],
                [
                  [DecisionState.waiting, null],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", recommending A, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            events = await watching(world);
          });

          test(
            'when its coordinator patches its question to "Where does the app\'s window go?", and B to "Its own window", recommended, '
            'then the app is told its row at each patch: with the new question, and recommending A and B.',
            () async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'q',
                "# Where does the app's window go?",
              );
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'B',
                '## B. Its own window {rec}',
              );
              await until(() => events.length > 2);

              expect(
                [
                  for (final event in events.skip(1))
                    [
                      event.decision?.question,
                      named(event.decision?.recommended),
                    ],
                ],
                [
                  [
                    "Where does the app's window go?",
                    [
                      ['A', 'Docked, with Pop out'],
                    ],
                  ],
                  [
                    "Where does the app's window go?",
                    [
                      ['A', 'Docked, with Pop out'],
                      ['B', 'Its own window'],
                    ],
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, at 14:30, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            events = await watching(world);
          });

          test(
            'when its coordinator settles it on A, '
            'then the app is told its row settled on A "Docked, with Pop out" at 14:30, with no commits.',
            () async {
              await world.decisions.settle(coordinator.token, 'shell/p1', [
                'A',
              ]);
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [
                      event.decision?.state,
                      named(event.decision?.chosen),
                      event.decision?.settledAt,
                      event.decision?.commits,
                      event.decision?.linkedAt,
                    ],
                ],
                [
                  [
                    DecisionState.settled,
                    [
                      ['A', 'Docked, with Pop out'],
                    ],
                    DateTime.utc(2026, 11, 9, 14, 30),
                    0,
                    null,
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the check round2/c1 "Close Ruddr on Windows" in the project "app", at 14:30, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'round2',
              closeRuddr,
              kind: DecisionKind.check,
            );
            events = await watching(world);
          });

          test(
            'when its coordinator settles it, Done, '
            'then the app is told its row settled at 14:30, with no option chosen.',
            () async {
              await world.decisions.settle(coordinator.token, 'round2/c1', []);
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [
                      event.decision?.state,
                      named(event.decision?.chosen),
                      event.decision?.settledAt,
                    ],
                ],
                [
                  [
                    DecisionState.settled,
                    <List<String>>[],
                    DateTime.utc(2026, 11, 9, 14, 30),
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A at 14:30, the commits "Dock the window" and "Snap it beside" on the branch "dock", not on main, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String docked;
          late String snapped;
          late List<DecisionEvent> events;
          var clock = DateTime.utc(2026, 11, 9, 14, 30);

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            snapped = await commitIn(
              repository,
              'Snap it beside',
              branch: 'dock',
            );
            events = await watching(world);
          });

          group(
            'when its coordinator links "Dock the window" and "Snap it beside" at 15:10, and "Dock the window" again at 15:20,',
            () {
              setUpAll(() async {
                clock = DateTime.utc(2026, 11, 9, 15, 10);
                await world.decisions.link(coordinator.token, 'shell/p1', [
                  docked,
                  snapped,
                ]);
                clock = DateTime.utc(2026, 11, 9, 15, 20);
                await world.decisions.link(coordinator.token, 'shell/p1', [
                  docked,
                ]);
                await until(() => events.length > 2);
              });

              test(
                'then the app is told its row at each link, settled: 2 commits at 15:10, and still 2, each once, at 15:20.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        [
                          event.decision?.state,
                          event.decision?.commits,
                          event.decision?.linkedAt,
                        ],
                    ],
                    [
                      [
                        DecisionState.settled,
                        2,
                        DateTime.utc(2026, 11, 9, 15, 10),
                      ],
                      [
                        DecisionState.settled,
                        2,
                        DateTime.utc(2026, 11, 9, 15, 20),
                      ],
                    ],
                  );
                },
              );

              test(
                'then each row it is told keeps A chosen at 14:30.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        [
                          named(event.decision?.chosen),
                          event.decision?.settledAt,
                        ],
                    ],
                    [
                      [
                        [
                          ['A', 'Docked, with Pop out'],
                        ],
                        DateTime.utc(2026, 11, 9, 14, 30),
                      ],
                      [
                        [
                          ['A', 'Docked, with Pop out'],
                        ],
                        DateTime.utc(2026, 11, 9, 14, 30),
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
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A at 14:30, a commit "Dock the window" on main, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String docked;
          late List<DecisionEvent> events;
          var clock = DateTime.utc(2026, 11, 9, 14, 30);

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'main',
            );
            events = await watching(world);
          });

          test(
            'when its coordinator links that commit at 15:10, '
            'then the app is told its row once, built, on A, with 1 commit at 15:10.',
            () async {
              clock = DateTime.utc(2026, 11, 9, 15, 10);
              await world.decisions.link(coordinator.token, 'shell/p1', [
                docked,
              ]);
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [
                      event.decision?.state,
                      named(event.decision?.chosen),
                      event.decision?.commits,
                      event.decision?.linkedAt,
                    ],
                ],
                [
                  [
                    DecisionState.built,
                    [
                      ['A', 'Docked, with Pop out'],
                    ],
                    1,
                    DateTime.utc(2026, 11, 9, 15, 10),
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A at 14:30 and linked at 15:10 to a commit "Dock the window" on the branch "dock", on a server that restarted,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            var clock = DateTime.utc(2026, 11, 9, 14, 30);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            clock = DateTime.utc(2026, 11, 9, 15, 10);
            await world.decisions.link(coordinator.token, 'shell/p1', [docked]);
            await world.restart();
          });

          test(
            'when the app watches the decisions, '
            'then its row carries its question, A chosen at 14:30, and 1 commit at 15:10.',
            () async {
              final [row] = rowsOf(
                (await watching(world)).first,
                world,
                coordinator,
              );

              expect(
                [
                  row.question,
                  named(row.chosen),
                  row.settledAt,
                  row.commits,
                  row.linkedAt,
                ],
                [
                  "Where does the live app's window go?",
                  [
                    ['A', 'Docked, with Pop out'],
                  ],
                  DateTime.utc(2026, 11, 9, 14, 30),
                  1,
                  DateTime.utc(2026, 11, 9, 15, 10),
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
