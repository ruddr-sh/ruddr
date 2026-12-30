import 'dart:async';
import 'dart:io';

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

/// What the inbox's badge counts: options A and B.
const badge =
    "# What does the inbox's badge count?\n"
    'Of your 25 unread notifications, one is new and needs your move.\n'
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// Which next steps start now: options 1 and 2, any of them.
const nextSteps =
    '# Which next steps start now?\n'
    '## 1. Captures and the live view in the app {rec}\n'
    '## 2. The B harness {rec}';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// `ruddr decision open` (decisions.md, The CLI; quiet.md, A check): a
/// decision is its folder, then its pointer row, under the topic's next
/// code, never given twice, and the app is told once both are written.
void main() {
  withServerpod(
    'Opening a decision',
    (sessionBuilder, endpoints) {
      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        group(
          'when it opens "Where does the live app\'s window go?" in topic shell, waiting for your answer,',
          () {
            late String line;
            late String stored;
            late List<Decision> rows;

            setUpAll(() async {
              line = await world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              );
              stored = await File(
                '${world.folderOf(coordinator, 'shell', 'p1')}/v1.md',
              ).readAsString();
              rows = await world.rowsOf(coordinator);
            });

            test('then it prints "shell/p1 · waiting · v1".', () {
              expect(line, 'shell/p1 · waiting · v1');
            });

            test(
              'then its folder holds the Markdown as sent, as v1.md.',
              () {
                expect(stored, window);
              },
            );

            test(
              'then its one row points at that folder: waiting, for one option, at v1, from the coordinator\'s chat.',
              () {
                expect(
                  [
                    for (final row in rows)
                      [
                        row.topic,
                        row.code,
                        row.state,
                        row.kind,
                        row.latestVersion,
                        row.goesOnWith,
                        row.chatId,
                        row.folder,
                      ],
                  ],
                  [
                    [
                      'shell',
                      'p1',
                      DecisionState.waiting,
                      DecisionKind.one,
                      1,
                      null,
                      coordinator.chatId,
                      'decisions/${world.projectOf(coordinator)}/shell/p1',
                    ],
                  ],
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

        group(
          'when it opens "What does the inbox\'s badge count?" in topic shell, going on with A meanwhile,',
          () {
            late String line;
            late List<Decision> rows;

            setUpAll(() async {
              line = await world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: false,
                goesOnWith: 'A',
                markdown: badge,
              );
              rows = await world.rowsOf(coordinator);
            });

            test(
              'then it prints "shell/p1 · not blocking, goes on with A · v1".',
              () {
                expect(line, 'shell/p1 · not blocking, goes on with A · v1');
              },
            );

            test('then its row is not blocking, going on with A.', () {
              expect(
                [
                  for (final row in rows) [row.state, row.goesOnWith],
                ],
                [
                  [DecisionState.notBlocking, 'A'],
                ],
              );
            });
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
          'when it opens "Which next steps start now?" in topic prototypes, for several choices, waiting for your answer,',
          () {
            late String line;
            late List<Decision> rows;

            setUpAll(() async {
              line = await world.decisions.open(
                coordinator.token,
                topic: 'prototypes',
                kind: DecisionKind.several,
                waits: true,
                markdown: nextSteps,
              );
              rows = await world.rowsOf(coordinator);
            });

            test('then it prints "prototypes/p1 · waiting · v1".', () {
              expect(line, 'prototypes/p1 · waiting · v1');
            });

            test('then its row is one of several choices.', () {
              expect(
                [for (final row in rows) row.kind],
                [DecisionKind.several],
              );
            });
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
          'when it opens the check "Close Ruddr on Windows" in topic round2, not blocking,',
          () {
            late String line;
            late List<Decision> rows;

            setUpAll(() async {
              line = await world.decisions.open(
                coordinator.token,
                topic: 'round2',
                kind: DecisionKind.check,
                waits: false,
                markdown: closeRuddr,
              );
              rows = await world.rowsOf(coordinator);
            });

            test('then it prints "round2/c1 · not blocking".', () {
              expect(line, 'round2/c1 · not blocking');
            });

            test(
              'then its row is a check, not blocking, going on with no option.',
              () {
                expect(
                  [
                    for (final row in rows)
                      [row.code, row.kind, row.state, row.goesOnWith],
                  ],
                  [
                    ['c1', DecisionKind.check, DecisionState.notBlocking, null],
                  ],
                );
              },
            );
          },
        );
      });

      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        test(
          'when it opens the check "Close Ruddr on Windows" in topic round2, waiting for you, '
          'then it prints "round2/c1 · waiting".',
          () async {
            final line = await world.decisions.open(
              coordinator.token,
              topic: 'round2',
              kind: DecisionKind.check,
              waits: true,
              markdown: closeRuddr,
            );

            expect(line, 'round2/c1 · waiting');
          },
        );
      });

      group(
        'Given shell/p1 and shell/p2 open in the project "app", and a coordinator in the project "site",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late Teammate site;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            site = await world.coordinatorOf('site');
            for (final markdown in [window, badge]) {
              await world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
              );
            }
          });

          test(
            'when its coordinator opens another in topic shell, '
            'then it is shell/p3.',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              );

              expect(line, 'shell/p3 · waiting · v1');
            },
          );

          test(
            'when its coordinator opens a check in topic shell, '
            'then it is shell/c1, numbered apart from the decisions.',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.check,
                waits: false,
                markdown: closeRuddr,
              );

              expect(line, 'shell/c1 · not blocking');
            },
          );

          test(
            'when its coordinator opens one in topic decisions, '
            'then it is decisions/p1.',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'decisions',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              );

              expect(line, 'decisions/p1 · waiting · v1');
            },
          );

          test(
            'when the coordinator in "site" opens one in topic shell, '
            'then it is shell/p1 of its own project.',
            () async {
              final line = await world.decisions.open(
                site.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              );

              expect(line, 'shell/p1 · waiting · v1');
            },
          );
        },
      );

      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        group(
          'when it opens "Where does the live app\'s window go?" and "What does the inbox\'s badge count?" in topic shell at once,',
          () {
            late List<String> lines;
            late List<String> stored;

            setUpAll(() async {
              lines = await Future.wait([
                for (final markdown in [window, badge])
                  world.decisions.open(
                    coordinator.token,
                    topic: 'shell',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: markdown,
                  ),
              ]);
              stored = [
                for (final code in ['p1', 'p2'])
                  await File(
                    '${world.folderOf(coordinator, 'shell', code)}/v1.md',
                  ).readAsString(),
              ];
            });

            test(
              'then they are shell/p1 and shell/p2, in the order the server took them.',
              () {
                expect(lines, [
                  'shell/p1 · waiting · v1',
                  'shell/p2 · waiting · v1',
                ]);
              },
            );

            test('then each one\'s folder holds its own Markdown.', () {
              expect(stored, [window, badge]);
            });
          },
        );
      });

      group(
        'Given a coordinator in the project "app", the app watching the decisions, and a server that stops as a decision\'s row reaches the database,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              decisionSessions: <T>(action) {
                if (T == Decision) throw StateError('the server stopped');
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            events = [];
            final subscription = world.decisions.watch().listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group(
            'when it opens "Where does the live app\'s window go?" in topic shell,',
            () {
              late Object? refusal;
              late String stored;
              late List<Decision> rows;

              setUpAll(() async {
                refusal = await failureOf(
                  () => world.decisions.open(
                    coordinator.token,
                    topic: 'shell',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: window,
                  ),
                );
                stored = await File(
                  '${world.folderOf(coordinator, 'shell', 'p1')}/v1.md',
                ).readAsString();
                rows = await world.rowsOf(coordinator);
              });

              test('then the open fails.', () {
                expect(refusal, isA<StateError>());
              });

              test(
                'then shell/p1\'s folder holds its Markdown, written first.',
                () {
                  expect(stored, window);
                },
              );

              test('then the project has no row.', () {
                expect(rows, isEmpty);
              });

              test('then the app is told nothing after its snapshot.', () {
                expect(
                  [for (final event in events) event.kind],
                  [DecisionEventKind.snapshot],
                );
              });
            },
          );
        },
      );

      group(
        'Given shell/p1\'s folder left without its row in the project "app", the server having stopped as the row reached the database,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              decisionSessions: <T>(action) {
                if (T == Decision) throw StateError('the server stopped');
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              ),
            );
          });

          group(
            'when the server restarts and its coordinator opens "What does the inbox\'s badge count?" in topic shell,',
            () {
              late String line;
              late List<Decision> rows;

              setUpAll(() async {
                await world.restart();
                line = await world.decisions.open(
                  coordinator.token,
                  topic: 'shell',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown: badge,
                );
                rows = await world.rowsOf(coordinator);
              });

              test(
                'then it is shell/p2: the folder left keeps p1 taken.',
                () {
                  expect(line, 'shell/p2 · waiting · v1');
                },
              );

              test('then the project has that one row, p2.', () {
                expect([for (final row in rows) row.code], ['p2']);
              });
            },
          );
        },
      );

      group(
        'Given shell/p1 open in the project "app", and the server restarted,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            await world.restart();
          });

          test(
            'when its coordinator opens another in topic shell, '
            'then it is shell/p2.',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: badge,
              );

              expect(line, 'shell/p2 · waiting · v1');
            },
          );

          test(
            'when its coordinator lists the open decisions, '
            'then shell/p1 is there as it was opened.',
            () async {
              final listed = await world.decisions.listOpen(coordinator.token);

              expect(
                listed,
                "shell/p1 · waiting · Where does the live app's window go?",
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the project "app", and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;
          late List<bool> onDisk;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            final version = File(
              '${world.folderOf(coordinator, 'shell', 'p1')}/v1.md',
            );
            events = [];
            onDisk = [];
            final subscription = endpoints.decisions
                .watch(asOwner(sessionBuilder))
                .listen((event) {
                  events.add(event);
                  onDisk.add(version.existsSync());
                });
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group(
            'when the coordinator opens "Where does the live app\'s window go?" in topic shell,',
            () {
              setUpAll(() async {
                await world.decisions.open(
                  coordinator.token,
                  topic: 'shell',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown: window,
                );
                await until(() => events.length > 1);
              });

              test(
                'then, after its snapshot, the app is told shell/p1\'s row, waiting.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        [
                          event.kind,
                          event.decision?.projectId,
                          event.decision?.topic,
                          event.decision?.code,
                          event.decision?.state,
                        ],
                    ],
                    [
                      [
                        DecisionEventKind.changed,
                        world.projectOf(coordinator),
                        'shell',
                        'p1',
                        DecisionState.waiting,
                      ],
                    ],
                  );
                },
              );

              test('then its v1.md was on disk when the app was told.', () {
                expect(onDisk.skip(1), [true]);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator in the project "app" whose open of "Where does the live app\'s window go?" in topic shell waits for its row to be written,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late Future<String> opening;
          final reached = Completer<void>();
          final release = Completer<void>();

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              decisionSessions: <T>(action) async {
                if (T == Decision) {
                  if (!reached.isCompleted) reached.complete();
                  await release.future;
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            opening = world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            await untilDone(reached.future, 'its row\'s write begun');
          });

          group('when the app starts watching and the row is written,', () {
            late List<DecisionEvent> events;

            setUpAll(() async {
              events = [];
              final subscription = world.decisions.watch().listen(events.add);
              addTearDown(subscription.cancel);
              await until(() => events.isNotEmpty);
              release.complete();
              await opening;
              await until(() => events.length > 1);
            });

            test('then its snapshot holds no row of the project yet.', () {
              expect(
                [
                  for (final row in events.first.decisions!)
                    if (row.projectId == world.projectOf(coordinator)) row.code,
                ],
                isEmpty,
              );
            });

            test('then the change after the snapshot brings shell/p1.', () {
              expect(
                [
                  for (final event in events.skip(1))
                    [event.kind, event.decision?.code],
                ],
                [
                  [DecisionEventKind.changed, 'p1'],
                ],
              );
            });
          });
        },
      );

      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
        });

        test(
          'when it opens one in topic "Shell", '
          'then it is refused as invalid: a topic is lowercase letters, digits and -.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'Shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'topic "Shell": a topic is lowercase letters, digits and -',
              ),
            );
          },
        );

        test(
          'when it opens one in topic "shell/ui", '
          'then it is refused as invalid: a topic is lowercase letters, digits and -.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'shell/ui',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'topic "shell/ui": a topic is lowercase letters, digits and -',
              ),
            );
          },
        );

        test(
          'when it opens one waiting for your answer and going on with A, '
          'then it is refused as invalid: the two don\'t go together.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                goesOnWith: 'A',
                markdown: window,
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                '--waits and --goes-on-with don\'t go together',
              ),
            );
          },
        );

        test(
          'when it opens one neither waiting nor going on with an option, '
          'then it is refused as invalid: a decision is one or the other.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: false,
                markdown: window,
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'a decision is waited for (--waits) or goes on with an option '
                '(--goes-on-with)',
              ),
            );
          },
        );

        test(
          'when it opens "Where does the live app\'s window go?", with options A and B, going on with C, '
          'then it is refused as invalid: there is no C.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: false,
                goesOnWith: 'C',
                markdown: window,
              ),
            );

            expect(
              refusal,
              agentError(AgentErrorKind.invalid, 'no option "C" to go on with'),
            );
          },
        );

        test(
          'when it opens a check going on with A, '
          'then it is refused as invalid: a check has no option to go on with.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                coordinator.token,
                topic: 'round2',
                kind: DecisionKind.check,
                waits: false,
                goesOnWith: 'A',
                markdown: closeRuddr,
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'a check has no option to go on with',
              ),
            );
          },
        );

        test(
          'when a call with a token of no chat opens one, '
          'then it is refused as unauthorized.',
          () async {
            final refusal = await failureOf(
              () => world.decisions.open(
                'not-a-token',
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              ),
            );

            expect(
              refusal,
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.unauthorized,
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
