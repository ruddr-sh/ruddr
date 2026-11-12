import 'dart:async';
import 'dart:io';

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
    '\n'
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// `ruddr decision patch` (decisions.md, Patches by block): a block replaced
/// whole, or a new option appended, in a new version written once, one more
/// than the last; the rest stays as it was sent.
void main() {
  withServerpod(
    'Patching a decision',
    (sessionBuilder, _) {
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

      /// Version [version] of [caller]'s decision [topic]/[code], as its
      /// folder holds it.
      Future<String> versionIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String code,
        int version,
      ) => File(
        '${world.folderOf(caller, topic, code)}/v$version.md',
      ).readAsString();

      group(
        'Given shell/p1 "Where does the live app\'s window go?" waiting in the project "app", with options A and B, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          group(
            'when its coordinator patches block A to "Docked, with Expand {rec}",',
            () {
              late String line;
              late String first;
              late String second;
              late List<Decision> rows;
              late List<Object?> thread;

              setUpAll(() async {
                line = await world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'A',
                  '## A. Docked, with Expand {rec}\n'
                      'In the side panel, scaled to fit. Expand gives it the '
                      'whole window.\n',
                );
                first = await versionIn(world, coordinator, 'shell', 'p1', 1);
                second = await versionIn(world, coordinator, 'shell', 'p1', 2);
                rows = await world.rowsOf(coordinator);
                thread = world.threadOf(coordinator, 'shell', 'p1');
              });

              test('then it prints "shell/p1 · v2 · block A".', () {
                expect(line, 'shell/p1 · v2 · block A');
              });

              test(
                'then v2.md holds the version with A replaced and the rest as sent.',
                () {
                  expect(
                    second,
                    "# Where does the live app's window go?\n"
                    "It's a frameless WebView2 with its own title bar and size "
                    'presets.\n'
                    '\n'
                    '## A. Docked, with Expand {rec}\n'
                    'In the side panel, scaled to fit. Expand gives it the '
                    'whole window.\n'
                    '\n'
                    '## B. Always its own window\n'
                    'Real size every time, snapped beside the app.',
                  );
                },
              );

              test('then v1.md is still as it was sent.', () {
                expect(first, window);
              });

              test('then its row points at v2.', () {
                expect([for (final row in rows) row.latestVersion], [2]);
              });

              test(
                'then its thread holds the patch of block A as v2, at 14:30.',
                () {
                  expect(thread, [
                    {
                      'kind': 'patch',
                      'at': '2026-11-09T14:30:00.000Z',
                      'block': 'A',
                      'version': 2,
                    },
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" waiting in the project "app", with options A and B,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          test(
            'when its coordinator patches block C, the next option, '
            'then v2 holds C after B.',
            () async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'C',
                '## C. Beside the chat\nIn a split.',
              );

              expect(
                await versionIn(world, coordinator, 'shell', 'p1', 2),
                '$window\n## C. Beside the chat\nIn a split.',
              );
            },
          );

          test(
            'when its coordinator patches block q to "Where does the app\'s window go?", '
            'then v2 holds that question over the rest as sent.',
            () async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'q',
                "# Where does the app's window go?",
              );

              expect(
                await versionIn(world, coordinator, 'shell', 'p1', 2),
                window.replaceFirst(
                  "# Where does the live app's window go?",
                  "# Where does the app's window go?",
                ),
              );
            },
          );

          test(
            'when its coordinator patches block ctx to two lines, '
            'then v2 holds them under the question, before A.',
            () async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'ctx',
                'It has its own title bar.\nIt has size presets.',
              );

              expect(
                await versionIn(world, coordinator, 'shell', 'p1', 2),
                window.replaceFirst(
                  "It's a frameless WebView2 with its own title bar and size "
                      'presets.',
                  'It has its own title bar.\nIt has size presets.',
                ),
              );
            },
          );

          test(
            'when its coordinator patches block D, past the next option, '
            'then it is refused as invalid: a patch appends C.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'D',
                  '## D. Floating',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'no block "D": a patch replaces q, ctx or an option, or '
                  'appends C',
                ),
              );
            },
          );

          test(
            'when its coordinator patches block q with a "## " line, '
            'then it is refused as invalid: q is its "# " line alone.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'q',
                  "## Where does the app's window go?",
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'block q is its "# " line alone',
                ),
              );
            },
          );

          test(
            'when its coordinator patches block q with a second line under it, '
            'then it is refused as invalid: q is its "# " line alone.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'q',
                  "# Where does the app's window go?\n"
                      'It has its own title bar.',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'block q is its "# " line alone',
                ),
              );
            },
          );

          test(
            'when its coordinator patches block A under B\'s heading, '
            'then it is refused as invalid: block A starts with its heading.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'A',
                  '## B. Docked, with Expand',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'block A starts with its heading, "## A. <title>"',
                ),
              );
            },
          );

          test(
            'when its coordinator patches block ctx with a "## B." heading in it, '
            'then it is refused as invalid: it would change the other blocks.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'ctx',
                  'It has presets.\n## B. Never docked',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'block ctx\'s Markdown would change the other blocks',
                ),
              );
            },
          );

          test(
            'when its coordinator patches block A, then the server restarts, and it shows shell/p1, '
            'then it prints v2.',
            () async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Expand {rec}',
              );
              await world.restart();

              final shown = await world.decisions.show(
                coordinator.token,
                'shell/p1',
              );

              expect(
                shown,
                'shell/p1 · waiting · on the owner · v2\n'
                '${await versionIn(world, coordinator, 'shell', 'p1', 2)}',
              );
            },
          );
        },
      );

      group(
        'Given the check round2/c1 "Close Ruddr on Windows" waiting in the project "app",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'round2',
              closeRuddr,
              kind: DecisionKind.check,
            );
          });

          test(
            'when its coordinator patches block A, '
            'then it is refused as invalid: a check\'s blocks are q and ctx.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.patch(
                  coordinator.token,
                  'round2/c1',
                  'A',
                  '## A. Now',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'no block "A": a check\'s blocks are q and ctx',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            events = [];
            final subscription = world.decisions.watch().listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when its coordinator patches block B,', () {
            setUpAll(() async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'B',
                '## B. Its own window, snapped',
              );
              await until(() => events.length > 1);
            });

            test(
              'then, after its snapshot, the app is told shell/p1\'s row at v2.',
              () {
                expect(
                  [
                    for (final event in events.skip(1))
                      [
                        event.kind,
                        event.decision?.code,
                        event.decision?.latestVersion,
                      ],
                  ],
                  [
                    [DecisionEventKind.changed, 'p1', 2],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          group(
            'when its coordinator patches block A and block B at once,',
            () {
              late List<String> lines;
              late String third;

              setUpAll(() async {
                lines = await Future.wait([
                  world.decisions.patch(
                    coordinator.token,
                    'shell/p1',
                    'A',
                    '## A. Docked, with Expand {rec}',
                  ),
                  world.decisions.patch(
                    coordinator.token,
                    'shell/p1',
                    'B',
                    '## B. Its own window, snapped',
                  ),
                ]);
                third = await versionIn(world, coordinator, 'shell', 'p1', 3);
              });

              test(
                'then they make v2 and v3, in the order the server took them.',
                () {
                  expect(lines, [
                    'shell/p1 · v2 · block A',
                    'shell/p1 · v3 · block B',
                  ]);
                },
              );

              test('then v3 holds both patches.', () {
                expect(
                  third,
                  "# Where does the live app's window go?\n"
                  "It's a frameless WebView2 with its own title bar and size "
                  'presets.\n'
                  '\n'
                  '## A. Docked, with Expand {rec}\n'
                  '\n'
                  '## B. Its own window, snapped',
                );
              });
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", whose patch of block A wrote v2.md and its thread as the server stopped, before its row,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String orphan;

          setUpAll(() async {
            var stopping = false;
            world = await DecisionWorld.start(
              sessionBuilder,
              decisionSessions: <T>(action) {
                if (stopping && T == Decision) {
                  throw StateError('the server stopped');
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            stopping = true;
            await failureOf(
              () => world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Expand {rec}',
              ),
            );
            orphan = await versionIn(world, coordinator, 'shell', 'p1', 2);
          });

          group(
            'when the server restarts and its coordinator patches block B,',
            () {
              late String line;
              late String second;
              late String third;
              late List<Decision> rows;

              setUpAll(() async {
                await world.restart();
                line = await world.decisions.patch(
                  coordinator.token,
                  'shell/p1',
                  'B',
                  '## B. Its own window, snapped',
                );
                second = await versionIn(world, coordinator, 'shell', 'p1', 2);
                third = await versionIn(world, coordinator, 'shell', 'p1', 3);
                rows = await world.rowsOf(coordinator);
              });

              test(
                'then it makes v3: the v2 left without its row keeps its number.',
                () {
                  expect(line, 'shell/p1 · v3 · block B');
                },
              );

              test('then v2.md is unchanged.', () {
                expect(second, orphan);
              });

              test(
                'then v3 is v1 with B patched, the version its row pointed at.',
                () {
                  expect(
                    third,
                    window.replaceFirst(
                      '## B. Always its own window\n'
                          'Real size every time, snapped beside the app.',
                      '## B. Its own window, snapped',
                    ),
                  );
                },
              );

              test('then its row points at v3.', () {
                expect([for (final row in rows) row.latestVersion], [3]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
