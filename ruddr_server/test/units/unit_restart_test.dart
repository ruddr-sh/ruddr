import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// The units across a restart (S79): what's queued, what's in a member's
/// hand and the wakes still gathering are the database's, so a restarted
/// server hands on each unit once, and wakes the coordinator once. A
/// unit's row, its item's line and the line it owes are one write, and no
/// file copies them (team/p7 C): a server that stops just after it still
/// owes the line when it comes back, its item and `ruddr unit next` saying
/// what the rows say, the item before the line goes.
void main() {
  withServerpod(
    'The units across a restart',
    (sessionBuilder, _) {
      group(
        'Given S79 added for a server-implementer that works on something else, and then a restart,',
        () {
          late UnitWorld world;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(implementer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.restart();
          });

          group('when the implementer comes to rest,', () {
            setUpAll(() async {
              await world.status(implementer, 'idle');
              await world.watchWith(implementer, 'unit S79 is yours');
            });

            test('then it is typed S79\'s line once.', () {
              expect(world.watchesOf(implementer), [
                ['unit S79 is yours: The first · ruddr unit next'],
              ]);
            });
          });
        },
      );

      group(
        'Given S79 handed to its server-implementer, and then a restart,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.restart();
          });

          group('when its done comes,', () {
            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'from S79'),
                '',
              );
              await world.watchWith(reviewer, 'unit S79 to review');
            });

            test(
              'then the implementer was typed S79\'s line once, before the restart.',
              () {
                expect(world.watchesOf(implementer), [
                  ['unit S79 is yours: The first · ruddr unit next'],
                ]);
              },
            );
          });
        },
      );

      test(
        'Given S79 with no step kept of it, and S80 whose landed step was written twice, as abc1234 and then as def5678, '
        'when the server starts again, '
        'then S80 landed as def5678, and S79 as nothing.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(
            coordinator,
            'reviewer',
            name: 'server-reviewer',
          );
          for (final name in ['S79', 'S80']) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(name, 'One of two'),
              hold: true,
            );
          }
          await world.units.landed(coordinator.chatId, [
            'S80',
          ], commit: 'abc1234');
          final bare = await world.unitOf(coordinator, 'S79');
          final twice = await world.unitOf(coordinator, 'S80');

          await world.restart(
            whileDown: () => world.chats.withSession((session) async {
              await UnitStep.db.deleteWhere(
                session,
                where: (t) => t.unitId.equals(bare.id!),
              );
              final landed = (await UnitStep.db.find(
                session,
                where: (t) =>
                    t.unitId.equals(twice.id!) &
                    t.kind.equals(UnitStepKind.landed),
              )).single;
              await UnitStep.db.insertRow(
                session,
                UnitStep(
                  unitId: landed.unitId,
                  at: landed.at,
                  kind: landed.kind,
                  by: landed.by,
                  round: landed.round,
                  text: 'def5678',
                ),
              );
            }),
          );

          expect(
            {
              for (final name in ['S79', 'S80'])
                name: world.units.landedAs(
                  world.units.unitNamed(coordinator.chatId, name),
                ),
            },
            {'S79': null, 'S80': 'def5678'},
          );
        },
      );

      group(
        'Given S79 passed while the coordinator\'s wakes gather for 3s,',
        () {
          const gather = Duration(seconds: 3);
          late UnitWorld world;
          late Teammate coordinator;
          late DateTime clock;
          late HeldTimers timers;

          setUpAll(() async {
            // The units' clock and timers, held by the test, so the wakes
            // still gather as the server restarts, however long its steps
            // take under load (S451); whole milliseconds, as a unit's line
            // keeps its time.
            clock = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch,
              isUtc: true,
            );
            timers = HeldTimers();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              gather: gather,
              now: () => clock,
              timers: timers,
            );
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S79');
          });

          group('when the server restarts before they go,', () {
            late List<String> wake;

            setUpAll(() async {
              await world.restart();
              await until(
                () => timers.running.contains(gather),
                what: 'the restarted server to gather the wakes again',
              );
              clock = clock.add(gather);
              timers.fireFor(gather);
              wake = await world.watchWith(coordinator, 'unit S79 passed');
            });

            test('then the coordinator is woken with the pass once.', () {
              // Its implementer's rests gather with it (S439).
              final pass = wake.singleWhere(
                (line) => line.startsWith('unit S79 passed'),
              );
              expect(
                world
                    .watchesOf(coordinator)
                    .where((lines) => lines.contains(pass))
                    .length,
                1,
              );
            });
          });
        },
      );

      group(
        'Given S79 added with --item s79, the coordinator\'s item up next since before its team came, for its server-implementer, which works on something else, on a server that stops just after it writes S79 handed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.next(
              coordinator.token,
              's79',
              kind: StateItemKind.feature,
              title: 'Handed',
              line: 'Next: S79',
            );
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(implementer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Handed'),
              item: 's79',
            );
            await world.restartStoppingWhen(
              () async =>
                  (await world.unitOf(coordinator, 'S79')).handedAt != null,
            );
          });

          group(
            'when the implementer rests, and the server comes back,',
            () {
              final itemAsTyped = <String?>[];
              late String next;
              late String shown;

              setUpAll(() async {
                world.chats.terminals.answeringSend = (terminal, text) {
                  if (terminal == implementer.agent.id &&
                      text.contains('unit S79 is yours')) {
                    itemAsTyped.add(world.itemLineOf(coordinator, 's79'));
                  }
                };
                await world.status(implementer, 'idle');
                await until(
                  () => world.logLines.any(
                    (line) => line.contains('the server stopped'),
                  ),
                );
                await world.restart(
                  beforeFollow: () async {
                    next = await world.units.next(implementer.token);
                    shown = await world.state.show(coordinator.token);
                  },
                );
                await world.watchWith(implementer, 'unit S79 is yours');
              });

              test('then the implementer is typed S79\'s line once.', () {
                expect(world.watchesOf(implementer), [
                  ['unit S79 is yours: Handed · ruddr unit next'],
                ]);
              });

              test(
                'then the item said the implementer works on S79 as its line was typed.',
                () {
                  expect(itemAsTyped, ['S79 · server-implementer works on it']);
                },
              );

              test(
                'then, as the server came back, the item said the implementer works on it.',
                () {
                  expect(
                    shown,
                    contains('S79 · server-implementer works on it'),
                  );
                },
              );

              test(
                'then, as the server came back, `ruddr unit next` gave the implementer S79, worked on.',
                () {
                  expect(next, startsWith('unit S79 · Handed · working'));
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 in its first review, on a server that stops just after it writes S79\'s findings,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.restartStoppingWhen(
              () async =>
                  (await world.unitOf(coordinator, 'S79')).status ==
                  UnitStatus.fixing,
            );
          });

          group(
            'when the reviewer gives findings, and the server comes back,',
            () {
              late Object? failure;
              late String implementerNext;
              late String reviewerNext;

              setUpAll(() async {
                failure = await failureOf(
                  () => world.units.findings(reviewer.token, 'S79', 'fix: it.'),
                );
                await world.restart();
                await world.watchWith(implementer, 'unit S79 findings');
                implementerNext = await world.units.next(implementer.token);
                reviewerNext = await world.units.next(reviewer.token);
              });

              test('then the findings failed as the server stopped.', () {
                expect(failure, isA<StateError>());
              });

              test(
                'then `ruddr unit next` gives the implementer S79 to fix, with the findings.',
                () {
                  expect(
                    implementerNext,
                    allOf(
                      startsWith(
                        'unit S79 · Reviewed · fixing round 1\'s findings',
                      ),
                      contains('findings, round 1:\nfix: it.'),
                    ),
                  );
                },
              );

              test('then `ruddr unit next` gives the reviewer nothing.', () {
                expect(reviewerNext, 'nothing for you: your queue is empty');
              });

              test('then the implementer is typed the findings once.', () {
                expect(
                  world
                      .watchesOf(implementer)
                      .where(
                        (lines) => lines.first.startsWith('unit S79 findings'),
                      ),
                  [
                    [
                      'unit S79 findings, round 1, from server-reviewer · fix '
                          'them, then ruddr unit done S79 --patch <file>',
                      'fix: it.',
                    ],
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given S79 in its first review, on a server that stops just after it writes S79 passed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.restartStoppingWhen(
              () async =>
                  (await world.unitOf(coordinator, 'S79')).status ==
                  UnitStatus.passed,
            );
          });

          group('when the reviewer passes it, and the server comes back,', () {
            late List<String> wake;

            setUpAll(() async {
              await failureOf(() => world.units.pass(reviewer.token, 'S79'));
              await world.restart();
              // The pass's own lines: its implementer's rest with no unit
              // gathers with it when it comes within the gather (S439).
              wake = await world.lineIn(coordinator, 'unit S79 passed');
            });

            test('then the coordinator is woken with the pass.', () {
              expect(wake, [
                startsWith(
                  'unit S79 passed, round 1, by server-reviewer · sha256 ',
                ),
              ]);
            });
          });
        },
      );

      group(
        'Given S79 worked on by its server-implementer and S80 queued after it, shown by the coordinator\'s item s80, up next since before its team came, with the light-implementer at work on something else, on a server that stops just after it writes S80 moved to the light-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate light;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.next(
              coordinator.token,
              's80',
              kind: StateItemKind.feature,
              title: 'Moved',
              line: 'Next: S80',
            );
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.status(light, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'First'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Moved'),
              item: 's80',
            );
            await world.restartStoppingWhen(
              () async =>
                  (await world.unitOf(coordinator, 'S80')).member ==
                  'light-implementer',
            );
          });

          group(
            'when the coordinator moves S80, the server comes back, and the light-implementer rests,',
            () {
              late String implementerNext;
              late List<String> files;
              late String lightNext;
              late String shown;

              setUpAll(() async {
                await failureOf(
                  () => world.units.move(
                    coordinator.token,
                    'S80',
                    to: 'light-implementer',
                  ),
                );
                await world.restart(
                  beforeFollow: () async {
                    implementerNext = await world.units.next(
                      implementer.token,
                    );
                    files = world.filesOf(coordinator);
                  },
                );
                await world.status(light, 'idle');
                await world.watchWith(light, 'unit S80 is yours');
                lightNext = await world.units.next(light.token);
                shown = await world.state.show(coordinator.token);
              });

              test(
                'then, as the server came back, no file in the units\' folder says where S80 stood before.',
                () {
                  expect(files, unorderedEquals(['S79.md', 'S80.md']));
                },
              );

              test(
                'then, as the server came back, `ruddr unit next` gave the server-implementer S79, with nothing queued after it.',
                () {
                  expect(
                    implementerNext,
                    allOf(
                      startsWith('unit S79 · First · working'),
                      isNot(contains('your queue after it')),
                    ),
                  );
                },
              );

              test(
                'then `ruddr unit next` gives the light-implementer S80, worked on.',
                () {
                  expect(lightNext, startsWith('unit S80 · Moved · working'));
                },
              );

              test(
                'then the item says the light-implementer works on S80.',
                () {
                  expect(
                    shown,
                    contains('S80 · light-implementer works on it'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 passed for its server-implementer, shown by the coordinator\'s item s79, up next since before its team came, and S81 queued for it after S79\'s land, on a server that stops just after it writes S79 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.next(
              coordinator.token,
              's79',
              kind: StateItemKind.feature,
              title: 'Landed',
              line: 'Next: S79',
            );
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Landed'),
              item: 's79',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After it'),
              afterLand: 'S79',
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S79 to review');
            await world.units.pass(reviewer.token, 'S79');
            await world.restartStoppingWhen(
              () async =>
                  (await world.unitOf(coordinator, 'S79')).status ==
                  UnitStatus.landed,
            );
          });

          group(
            'when S79 lands as abc1234, and the server comes back,',
            () {
              late String shown;
              late String next;
              late (String?, String?) briefs;

              setUpAll(() async {
                await failureOf(
                  () => world.units.landed(coordinator.chatId, [
                    'S79',
                  ], commit: 'abc1234'),
                );
                await world.restart(
                  beforeFollow: () async {
                    shown = await world.state.show(coordinator.token);
                    briefs = (
                      world.fileOf(coordinator, 'S79.md'),
                      world.fileOf(coordinator, 'done/S79.md'),
                    );
                  },
                );
                await world.watchWith(implementer, 'unit S81 is yours');
                next = await world.units.next(implementer.token);
              });

              test(
                'then, as the server came back, the item said S79 landed as abc1234, done.',
                () {
                  expect(
                    shown,
                    contains('done: s79 · S79 · landed as abc1234'),
                  );
                },
              );

              test(
                'then `ruddr unit next` gives the implementer S81, its land come.',
                () {
                  expect(next, startsWith('unit S81 · After it · working'));
                },
              );

              test(
                'then, as the server came back, S79\'s brief stayed where it was, landed by its row.',
                () {
                  expect(briefs, ('${briefOf('S79', 'Landed')}\n', null));
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
