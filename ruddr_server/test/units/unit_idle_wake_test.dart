import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show StillRuns;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// An implementer that rests with nothing it can start wakes its
/// coordinator (S439): with no unit in hand and none to hand now, its wake
/// says what holds each unit of its queue, a unit's land with its place in
/// the land queue, or that it has no unit. It wakes once a stretch, from
/// that rest until it's handed a unit: neither a line it answers meanwhile
/// nor a restart wakes it again, and a hand that comes while its wake
/// still gathers takes the wake back. One handed its next at its rest
/// wakes no one, and a reviewer or the navigator rests by its nature.
void main() {
  withServerpod(
    'An implementer resting with nothing to start',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its part notes\'s check waiting at a gate, '
        'and S80, which writes notes.txt, landing, its check at the gate, with S81, which writes s81.txt, queued to land after it, '
        'and the server-implementer holding S79, its S85 in review, round 1, with three units queued for it in this order: S82, after S81\'s land, S83, held, and S84, after S85\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            final scripts = await gatedFolder();
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'true'
    parts:
      notes:
        paths: [notes.txt]
        check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''');
            for (final (name, file) in [
              ('S80', 'notes.txt'),
              ('S81', 's81.txt'),
            ]) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {file: '$name\n'}),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            await world.units.land(coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S85',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            for (final (name, after) in [
              ('S82', 'S81'),
              ('S83', null),
              ('S84', 'S85'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, 'Queued'),
                afterLand: after,
              );
            }
            await world.units.hold(coordinator.token, ['S83']);
          });

          group('when the implementer hands S79 in and its turn ends,', () {
            late List<String> wakes;

            setUpAll(() async {
              final before = (await world.wakesOf(coordinator)).length;
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchWriting(coordinator, {'s79.txt': 'S79\n'}),
                '',
              );
              await world.endTurn(implementer);
              await world.watchWith(
                coordinator,
                'server-implementer rests with nothing to start',
              );
              wakes = (await world.wakesOf(coordinator)).skip(before).toList();
            });

            test(
              'then its coordinator is woken once, naming each queued unit in its order with what holds it: S81\'s land and its place in the land queue, 2nd, S83\'s hold, and S85, whose land no queue holds yet, as it stands.',
              () {
                expect(wakes, [
                  'server-implementer rests with nothing to start: S82 '
                      'waits for S81\'s land, 2nd in line; S83 is held; S84 '
                      'waits for S85\'s land: S85 is in review, round 1',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its parts s81 and s83 each checked at a gate, '
        'and S81 and S83 landing together, split as S83\'s part failed, S81\'s half checking at its gate ahead of S83\'s half, queued, '
        'and the server-implementer holding S79, with S84 queued for it after S83\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            final scripts = await gatedFolder();
            final gated = gatedCheck(
              scripts,
              passingWord: 'long',
              failureExit: 3,
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      s81:
        paths: [s81.txt]
        check: '$gated'
      s83:
        paths: [s83.txt]
        check: '$gated'
''');
            for (final name in ['S81', 'S83']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S84', 'After S83'),
              afterLand: 'S83',
            );
            await world.units.land(coordinator.token, [
              'S81',
              'S83',
            ], message: 'feat: Add S81\nfeat: Add S83');
            await untilChecking(scripts);
            await sayThenUntilNext(scripts, 'long');
            await sayThenUntilNext(scripts, 'short');
          });

          group('when the implementer hands S79 in and its turn ends,', () {
            late List<String> wakes;

            setUpAll(() async {
              final before = (await world.wakesOf(coordinator)).length;
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchWriting(coordinator, {'s79.txt': 'S79\n'}),
                '',
              );
              await world.endTurn(implementer);
              await world.watchWith(
                coordinator,
                'server-implementer rests with nothing to start',
              );
              wakes = (await world.wakesOf(coordinator)).skip(before).toList();
            });

            test(
              'then its coordinator is woken once, naming S83\'s land 2nd in line, behind the half under way, never landing now.',
              () {
                expect(wakes, [
                  'server-implementer rests with nothing to start: S84 '
                      'waits for S83\'s land, 2nd in line',
                ]);
              },
            );
          });
        },
      );

      group('Given a team whose coordinator added no unit,', () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
        });

        group('when a server-implementer is started and rests,', () {
          late List<String> wakes;

          setUpAll(() async {
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.watchWith(coordinator, 'server-implementer rests');
            wakes = await world.wakesOf(coordinator);
          });

          test(
            'then its coordinator is woken once, saying it has no unit.',
            () {
              expect(wakes, ['server-implementer rests with no unit']);
            },
          );
        });
      });

      group(
        'Given a server-implementer that rests with no unit, reviewed by the server-reviewer, its coordinator\'s wake saying so gathering for 300 ms, the units\' clock and timers held by the test,',
        () {
          const gather = Duration(milliseconds: 300);
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late DateTime clock;
          late HeldTimers timers;

          setUpAll(() async {
            // Whole milliseconds, as a unit's line keeps its time.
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
            await until(
              () => timers.running.contains(gather),
              what: 'its wake to gather',
            );
          });

          group(
            'when S80 is added for it, which it\'s handed, and the gather\'s time then passes,',
            () {
              late List<String> wakes;
              late int owed;

              setUpAll(() async {
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S80', 'The next'),
                );
                await world.watchWith(implementer, 'unit S80 is yours');
                clock = clock.add(gather);
                timers.fireFor(gather);
                wakes = await world.wakesOf(coordinator);
                owed = world.units.owedTo(coordinator.chatId).length;
              });

              test(
                'then no wake goes to its coordinator, nor is one left to go.',
                () {
                  expect([wakes, owed], [<String>[], 0]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a server-implementer that handed S80 in and rests with no unit, S80 then passed by the server-reviewer, both within one gather of 300 ms, the units\' clock and timers held by the test,',
        () {
          const gather = Duration(milliseconds: 300);
          late UnitWorld world;
          late Teammate coordinator;
          late DateTime clock;
          late HeldTimers timers;

          setUpAll(() async {
            // Whole milliseconds, as a unit's line keeps its time.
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
              'S80',
              round: 1,
            );
            await until(
              () => timers.running.contains(gather),
              what: 'its rest\'s wake to gather',
            );
            await world.units.pass(reviewer.token, 'S80');
          });

          group('when the gather\'s time passes,', () {
            late List<String> watch;

            setUpAll(() async {
              clock = clock.add(gather);
              timers.fireFor(gather);
              watch = await world.watchWith(coordinator, 'unit S80 passed');
            });

            test(
              'then its coordinator is woken once with both, its rest first.',
              () {
                expect(watch, [
                  'server-implementer rests with no unit',
                  startsWith('unit S80 passed, round 1, by server-reviewer'),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a server-implementer, reviewed by the server-reviewer, and a light-implementer, each resting with no unit, the light-implementer\'s wake 250 ms after the server-implementer\'s, both gathering for 300 ms, the units\' clock and timers held by the test,',
        () {
          const gather = Duration(milliseconds: 300);
          const apart = Duration(milliseconds: 250);
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late DateTime clock;
          late HeldTimers timers;
          late DateTime light;

          setUpAll(() async {
            // Whole milliseconds, as a unit's line keeps its time.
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
            await until(
              () => timers.running.contains(gather),
              what: 'the server-implementer\'s wake to gather',
            );
            clock = clock.add(apart);
            light = clock;
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
          });

          group(
            'when, 25 ms on, S80 is added for the server-implementer, which it\'s handed, taking its wake back,',
            () {
              late List<Duration> running;
              late List<String> wakes;

              setUpAll(() async {
                clock = clock.add(const Duration(milliseconds: 25));
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S80', 'The next'),
                );
                await world.watchWith(implementer, 'unit S80 is yours');
                running = timers.running;
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then its coordinator\'s gather is timed again from the light-implementer\'s wake, for the time that one has left, so it never waits for none.',
                () {
                  expect(
                    [running, wakes],
                    [
                      [light.add(gather).difference(clock)],
                      ['light-implementer rests with no unit'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a server-implementer with no unit, reviewed by the server-reviewer, whose coordinator was woken once it rested, saying so,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await world.watchWith(
              coordinator,
              'server-implementer rests with no unit',
            );
            await until(
              () => world.units.owedTo(coordinator.chatId).isEmpty,
              what: 'the wake to be told',
            );
          });

          group(
            'when it is handed S80, hands it in and rests again with no unit,',
            () {
              late List<String> wakes;

              setUpAll(() async {
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S80', 'The next'),
                );
                await world.watchWith(implementer, 'unit S80 is yours');
                await world.units.done(
                  implementer.token,
                  'S80',
                  await world.patchAdding(coordinator, 'from S80'),
                  '',
                );
                await world.endTurn(implementer);
                await until(
                  () =>
                      world
                          .watchesOf(coordinator)
                          .where(
                            (lines) => lines.contains(
                              'server-implementer rests with no unit',
                            ),
                          )
                          .length ==
                      2,
                  what: 'its second rest\'s wake',
                );
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then its coordinator is woken again, as a new stretch begins.',
                () {
                  expect(wakes, [
                    'server-implementer rests with no unit',
                    'server-implementer rests with no unit',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given the server-implementer holding S79, with S80 next in its queue,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The next'),
            );
          });

          group('when it hands S79 in and its turn ends,', () {
            late List<String> line;
            late List<String> wakes;

            setUpAll(() async {
              final before = (await world.wakesOf(coordinator)).length;
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'from S79'),
                '',
              );
              await world.endTurn(implementer);
              line = await world.lineIn(implementer, 'unit S80 is yours');
              wakes = (await world.wakesOf(coordinator)).skip(before).toList();
            });

            test(
              'then it is handed S80, as at any rest, and its coordinator is woken by none.',
              () {
                expect(
                  [line, wakes],
                  [
                    ['unit S80 is yours: The next · ruddr unit next'],
                    <String>[],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a server-implementer with no unit, whose coordinator was woken once it rested, saying so,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.watchWith(
              coordinator,
              'server-implementer rests with no unit',
            );
            await until(
              () => world.units.owedTo(coordinator.chatId).isEmpty,
              what: 'the wake to be told',
            );
          });

          group(
            'when its coordinator\'s line "Read the brief again" goes in, which it answers, resting again with still no unit, and a light-implementer then starts and rests with no unit,',
            () {
              late List<String> wakes;

              setUpAll(() async {
                await world.chats.team.send(
                  coordinator.token,
                  'server-implementer',
                  'Read the brief again',
                );
                await world.endTurn(implementer);
                await world.chats.agents.until(
                  implementer.chatId,
                  (record) => record.rests(StillRuns.untold),
                  timeout: hangAfter,
                );
                await world.member(
                  coordinator,
                  'implementer',
                  name: 'light-implementer',
                );
                await world.watchWith(
                  coordinator,
                  'light-implementer rests with no unit',
                );
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then its coordinator was woken for the server-implementer that once alone, before the line, and then for the light-implementer.',
                () {
                  expect(wakes, [
                    'server-implementer rests with no unit',
                    'light-implementer rests with no unit',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a server-implementer with no unit, whose coordinator was woken once it rested, saying so, and then a restart,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.watchWith(
              coordinator,
              'server-implementer rests with no unit',
            );
            await until(
              () => world.units.owedTo(coordinator.chatId).isEmpty,
              what: 'the wake to be told',
            );
            await world.restart();
          });

          group(
            'when the restarted server looks at it, still resting with no unit, and a light-implementer then starts and rests with no unit,',
            () {
              late List<String> wakes;

              setUpAll(() async {
                await world.member(
                  coordinator,
                  'implementer',
                  name: 'light-implementer',
                );
                await world.watchWith(
                  coordinator,
                  'light-implementer rests with no unit',
                );
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then its coordinator was woken for the server-implementer that once alone, before the restart, and then for the light-implementer.',
                () {
                  expect(wakes, [
                    'server-implementer rests with no unit',
                    'light-implementer rests with no unit',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose server-reviewer and navigator were each started and rest with nothing to do,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.navigator(coordinator);
          });

          group(
            'when a server-implementer is started after them and rests with no unit,',
            () {
              late List<String> wakes;

              setUpAll(() async {
                await world.member(
                  coordinator,
                  'implementer',
                  name: 'server-implementer',
                );
                await world.watchWith(coordinator, 'server-implementer rests');
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then its coordinator is woken for the implementer alone, never for the reviewer or the navigator.',
                () {
                  expect(wakes, ['server-implementer rests with no unit']);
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
