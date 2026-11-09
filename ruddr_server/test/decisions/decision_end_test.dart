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

/// `ruddr decision wait`, `settle` and `link` (decisions.md, The CLI): a
/// decision not blocking moves to Needs you; settling keeps the chosen
/// options' captures and deletes the rest, after which it takes only notes,
/// replies and links; and it is built once a commit linked to it is on
/// main.
void main() {
  withServerpod(
    'The end of a decision',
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

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", going on with A, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window, goesOnWith: 'A');
            events = [];
            final subscription = world.decisions.watch().listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when its coordinator waits for it,', () {
            late String line;
            late List<Decision> rows;

            setUpAll(() async {
              line = await world.decisions.wait(coordinator.token, 'shell/p1');
              rows = await world.rowsOf(coordinator);
              await until(() => events.length > 1);
            });

            test('then it prints "shell/p1 · waiting · in Needs you".', () {
              expect(line, 'shell/p1 · waiting · in Needs you');
            });

            test('then its row is waiting, going on with no option.', () {
              expect(
                [
                  for (final row in rows) [row.state, row.goesOnWith],
                ],
                [
                  [DecisionState.waiting, null],
                ],
              );
            });

            test('then the app is told its row, waiting.', () {
              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.decision?.code, event.decision?.state],
                ],
                [
                  [DecisionEventKind.changed, 'p1', DecisionState.waiting],
                ],
              );
            });
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          test(
            'when its coordinator waits for it, '
            'then it prints "shell/p1 · waiting · in Needs you" again.',
            () async {
              final line = await world.decisions.wait(
                coordinator.token,
                'shell/p1',
              );

              expect(line, 'shell/p1 · waiting · in Needs you');
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with captures a.desktop.2560.light.png, a.phone.412.light.png, b.desktop.2560.light.png and b.phone.412.light.png, at 14:30, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;
          late List<List<String>> heldWhenTold;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
              for (final name in [
                'a.desktop.2560.light.png',
                'a.phone.412.light.png',
                'b.desktop.2560.light.png',
                'b.phone.412.light.png',
              ])
                await pngNamed(name),
            ]);
            events = [];
            heldWhenTold = [];
            final subscription = world.decisions.watch().listen((event) {
              events.add(event);
              heldWhenTold.add(world.capturesIn(coordinator, 'shell', 'p1'));
            });
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when its coordinator settles it on A,', () {
            late String line;
            late List<String> held;
            late List<Decision> rows;
            late List<Object?> thread;
            late String shown;
            late String listed;

            setUpAll(() async {
              line = await world.decisions.settle(
                coordinator.token,
                'shell/p1',
                ['A'],
              );
              held = world.capturesIn(coordinator, 'shell', 'p1');
              rows = await world.rowsOf(coordinator);
              thread = world.threadOf(coordinator, 'shell', 'p1');
              shown = await world.decisions.show(coordinator.token, 'shell/p1');
              listed = await world.decisions.listOpen(coordinator.token);
              await until(() => events.length > 1);
            });

            test(
              'then it prints "shell/p1 · settled on A · 2 captures kept, 2 deleted".',
              () {
                expect(
                  line,
                  'shell/p1 · settled on A · 2 captures kept, 2 deleted',
                );
              },
            );

            test('then only A\'s captures are left.', () {
              expect(held, [
                'a.desktop.2560.light.png',
                'a.phone.412.light.png',
              ]);
            });

            test('then its row is settled.', () {
              expect(
                [for (final row in rows) row.state],
                [
                  DecisionState.settled,
                ],
              );
            });

            test('then its thread holds the settle on A, at 14:30.', () {
              expect(thread, [
                {
                  'kind': 'settle',
                  'at': '2026-11-09T14:30:00.000Z',
                  'options': ['A'],
                },
              ]);
            });

            test('then show prints it settled on A.', () {
              expect(shown, 'shell/p1 · settled on A · v1\n$window');
            });

            test('then the open decisions leave it out.', () {
              expect(listed, 'no open decisions');
            });

            test('then the app is told its row, settled.', () {
              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.decision?.code, event.decision?.state],
                ],
                [
                  [DecisionEventKind.changed, 'p1', DecisionState.settled],
                ],
              );
            });

            test(
              'then only A\'s captures were left when the app was told.',
              () {
                expect(heldWhenTold.skip(1), [
                  ['a.desktop.2560.light.png', 'a.phone.412.light.png'],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given prototypes/p1 "Which next steps start now?" in the project "app", for several choices, with captures 1.app.1280.light.png, 2.app.1280.light.png and 3.app.1280.light.png,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'prototypes',
              nextSteps,
              kind: DecisionKind.several,
            );
            await world.decisions.addCaptures(
              coordinator.token,
              'prototypes/p1',
              [
                for (final name in [
                  '1.app.1280.light.png',
                  '2.app.1280.light.png',
                  '3.app.1280.light.png',
                ])
                  await pngNamed(name),
              ],
            );
          });

          test(
            'when its coordinator settles it on 1 and 3, '
            'then it prints "prototypes/p1 · settled on 1, 3 · 2 captures kept, 1 deleted".',
            () async {
              final line = await world.decisions.settle(
                coordinator.token,
                'prototypes/p1',
                ['1', '3'],
              );

              expect(
                line,
                'prototypes/p1 · settled on 1, 3 · 2 captures kept, 1 deleted',
              );
            },
          );

          test(
            'when its coordinator settles it on none, '
            'then it prints "prototypes/p1 · settled on none · 0 captures kept, 3 deleted".',
            () async {
              final line = await world.decisions.settle(
                coordinator.token,
                'prototypes/p1',
                [],
              );

              expect(
                line,
                'prototypes/p1 · settled on none · 0 captures kept, 3 deleted',
              );
            },
          );
        },
      );

      group(
        'Given the check round2/c1 "Close Ruddr on Windows" in the project "app", not blocking,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'round2',
              kind: DecisionKind.check,
              waits: false,
              markdown: closeRuddr,
            );
          });

          test(
            'when its coordinator settles it with no option, as Done, '
            'then it prints "round2/c1 · done".',
            () async {
              final line = await world.decisions.settle(
                coordinator.token,
                'round2/c1',
                [],
              );

              expect(line, 'round2/c1 · done');
            },
          );

          test(
            'when its coordinator settles it on A, '
            'then it is refused as invalid: a check\'s one answer is Done.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.settle(coordinator.token, 'round2/c1', [
                  'A',
                ]),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'a check settles on no option: its one answer is Done',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, with options A and B,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          test(
            'when its coordinator settles it on A and B, '
            'then it is refused as invalid: it settles on one option.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.settle(coordinator.token, 'shell/p1', [
                  'A',
                  'B',
                ]),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 settles on one option',
                ),
              );
            },
          );

          test(
            'when its coordinator settles it on none, '
            'then it is refused as invalid: it settles on one option.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.settle(coordinator.token, 'shell/p1', []),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 settles on one option',
                ),
              );
            },
          );

          test(
            'when its coordinator settles it on C, '
            'then it is refused as invalid: it has no option C.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.settle(coordinator.token, 'shell/p1', [
                  'C',
                ]),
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
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, with options A and B,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          test(
            'when its coordinator settles it on a, in lower case, '
            'then it prints "shell/p1 · settled on A · 0 captures kept, 0 deleted".',
            () async {
              final line = await world.decisions.settle(
                coordinator.token,
                'shell/p1',
                ['a'],
              );

              expect(
                line,
                'shell/p1 · settled on A · 0 captures kept, 0 deleted',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", settled on A,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
          });

          test(
            'when its coordinator patches block B, '
            'then it is refused as invalid: it takes only notes, replies and links.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'B',
                  '## B. Its own window, snapped',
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

          test(
            'when its coordinator captures a.desktop.2560.light.png, '
            'then it is refused as invalid: it takes only notes, replies and links.',
            () async {
              final refusal = await failureOf(
                () async => world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [await pngNamed('a.desktop.2560.light.png')],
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

          test(
            'when its coordinator waits for it, '
            'then it is refused as invalid: it takes only notes, replies and links.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.wait(coordinator.token, 'shell/p1'),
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

          test(
            'when its coordinator settles it on B, '
            'then it is refused as invalid: it takes only notes, replies and links.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.settle(coordinator.token, 'shell/p1', [
                  'B',
                ]),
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

          test(
            'when its coordinator links the commit "abc1234", '
            'then it is refused as invalid: its project has no git repository.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.link(coordinator.token, 'shell/p1', [
                  'abc1234',
                ]),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'your project has no git repository',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A, a commit "Dock the window" on main, and the app watching the decisions, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String docked;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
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
            events = [];
            final subscription = world.decisions.watch().listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when its coordinator links that commit,', () {
            late String line;
            late List<Decision> rows;
            late List<Object?> thread;

            setUpAll(() async {
              line = await world.decisions.link(coordinator.token, 'shell/p1', [
                docked,
              ]);
              rows = await world.rowsOf(coordinator);
              thread = world.threadOf(coordinator, 'shell', 'p1');
              await until(() => events.length > 1);
            });

            test('then it prints "shell/p1 · built · 1 commit".', () {
              expect(line, 'shell/p1 · built · 1 commit');
            });

            test('then its row is built.', () {
              expect(
                [for (final row in rows) row.state],
                [
                  DecisionState.built,
                ],
              );
            });

            test('then its thread holds the link after the settle.', () {
              expect(thread.last, {
                'kind': 'link',
                'at': '2026-11-09T14:30:00.000Z',
                'commits': [docked],
              });
            });

            test('then the app is told its row, built.', () {
              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.decision?.code, event.decision?.state],
                ],
                [
                  [DecisionEventKind.changed, 'p1', DecisionState.built],
                ],
              );
            });
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A, and a commit "Dock the window" on the branch "dock", not on main,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String repository;
          late String docked;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
          });

          test(
            'when its coordinator links that commit, '
            'then it prints "shell/p1 · settled on A · 1 commit, none on main yet".',
            () async {
              final line = await world.decisions.link(
                coordinator.token,
                'shell/p1',
                [docked],
              );

              expect(
                line,
                'shell/p1 · settled on A · 1 commit, none on main yet',
              );
            },
          );

          test(
            'when its coordinator links that commit, "dock" lands on main, and it links the commit again, '
            'then it prints "shell/p1 · built · 1 commit".',
            () async {
              await world.decisions.link(coordinator.token, 'shell/p1', [
                docked,
              ]);
              await landIn(repository, 'dock');

              final line = await world.decisions.link(
                coordinator.token,
                'shell/p1',
                [docked],
              );

              expect(line, 'shell/p1 · built · 1 commit');
            },
          );

          test(
            'when its coordinator links that commit, "dock" lands on main, and it links a commit on the branch "presets", not on main, '
            'then it prints "shell/p1 · built · 2 commits".',
            () async {
              await world.decisions.link(coordinator.token, 'shell/p1', [
                docked,
              ]);
              await landIn(repository, 'dock');
              final presets = await commitIn(
                repository,
                'Add the size presets',
                branch: 'presets',
              );

              final line = await world.decisions.link(
                coordinator.token,
                'shell/p1',
                [presets],
              );

              expect(line, 'shell/p1 · built · 2 commits');
            },
          );

          test(
            'when its coordinator links "deadbee", no commit of the repository, '
            'then it is refused as invalid.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.link(coordinator.token, 'shell/p1', [
                  'deadbee',
                ]),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'no commit deadbee in the project\'s repository',
                ),
              );
            },
          );

          test(
            'when its coordinator links "main", '
            'then it is refused as invalid: a commit is 7 to 40 hex digits.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.link(coordinator.token, 'shell/p1', [
                  'main',
                ]),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  '"main" is no commit: one is 7 to 40 hex digits',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A and linked to a commit "Dock the window" on the branch "dock", not on main, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String repository;
          late List<DecisionEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = [];
            final subscription = world.decisions.watch().listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          test(
            'when "dock" lands on main and its coordinator shows shell/p1, '
            'then it prints it built.',
            () async {
              await landIn(repository, 'dock');

              final shown = await world.decisions.show(
                coordinator.token,
                'shell/p1',
              );

              expect(shown, 'shell/p1 · built · v1\n$window');
            },
          );

          test(
            'when "dock" lands on main and the app gets shell/p1, '
            'then the app is told its row, built.',
            () async {
              await landIn(repository, 'dock');
              final row = (await world.rowsOf(coordinator)).single;

              await world.decisions.get(row.id!).first;
              await until(() => events.length > 1);

              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.decision?.code, event.decision?.state],
                ],
                [
                  [DecisionEventKind.changed, 'p1', DecisionState.built],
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
