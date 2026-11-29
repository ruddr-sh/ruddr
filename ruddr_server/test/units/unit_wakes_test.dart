import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What wakes the coordinator (S79; design page 10, Through Ruddr): a
/// light unit's done, a question and a block, a third round and each after
/// it, a repeat's park, and a stall; the wakes that come within the
/// gathering go as one message. A question's answer goes to the member
/// that asked.
void main() {
  withServerpod(
    'What wakes the coordinator',
    (sessionBuilder, _) {
      group(
        'Given S82 worked on by the light-implementer, on our settings, whose light lane the coordinator reviews,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate light;
          late String patch;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S82', 'A light one'),
            );
            await world.watchWith(light, 'unit S82 is yours');
            patch = await world.patchAdding(coordinator, 'from S82');
          });

          group('when its done comes with its note,', () {
            late String printed;
            late List<String> wake;

            setUpAll(() async {
              printed = await world.units.done(
                light.token,
                'S82',
                patch,
                'Captures: two.',
              );
              wake = await world.watchWith(coordinator, 'unit S82 done');
            });

            test('then it prints that it went to the coordinator.', () {
              expect(printed, startsWith('S82 · to the coordinator, round 1'));
            });

            test(
              'then the coordinator is woken with its patch, its sha256, the commands at its gate and its note.',
              () async {
                final unit = await world.unitOf(coordinator, 'S82');
                expect(wake, [
                  'unit S82 done, light, round 1, by light-implementer · its '
                      'patch ${world.directory}/units/${coordinator.chatId}/'
                      'S82.r1.patch · sha256 ${unit.patchSha} · ruddr unit '
                      'findings S82, or unit pass S82',
                  'Captures: two.',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given S79 worked on by its server-implementer, on a coordinator whose wakes gather for 300 ms,',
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
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group(
            'when the implementer asks a question and then is blocked on another, one after the other,',
            () {
              late List<String> printed;
              late List<String> wake;

              setUpAll(() async {
                printed = [
                  await world.units.ask(
                    implementer.token,
                    'S79',
                    'Which store? A, unless you say B.',
                  ),
                  await world.units.ask(
                    implementer.token,
                    'S79',
                    'May I touch docs/SPEC.md?',
                    block: true,
                  ),
                ];
                wake = await world.watchWith(coordinator, 'unit S79 question');
              });

              test('then each prints that the coordinator is told.', () {
                expect(printed, [
                  'S79 · asked the coordinator',
                  'S79 · blocked: the coordinator is told',
                ]);
              });

              test(
                'then the coordinator is woken once, with both, the question first.',
                () {
                  expect(wake, [
                    'unit S79 question from server-implementer · ruddr unit '
                        'answer S79',
                    'Which store? A, unless you say B.',
                    'unit S79 blocked: server-implementer asks · ruddr unit '
                        'answer S79',
                    'May I touch docs/SPEC.md?',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 worked on by its server-implementer, on a coordinator whose wakes gather for 300 ms, the units\' clock and timers held by the test,',
        () {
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group(
            'when the implementer asks a question, and the gather\'s timer fires a microsecond before the clock reaches its end, then again once it has,',
            () {
              late List<Duration> setAgain;
              late List<String> wake;
              late int wakes;
              late List<Duration> left;

              setUpAll(() async {
                await world.units.ask(
                  implementer.token,
                  'S79',
                  'Which store? A, unless you say B.',
                );
                clock = clock.add(const Duration(microseconds: 299999));
                timers.fire();
                setAgain = timers.running;
                clock = clock.add(const Duration(microseconds: 1));
                timers.fire();
                wake = await world.watchWith(coordinator, 'unit S79 question');
                await until(
                  () => world.units.owedTo(coordinator.chatId).isEmpty,
                );
                wakes = world
                    .watchesOf(coordinator)
                    .where(
                      (lines) => lines.any(
                        (line) => line.startsWith('unit S79 question'),
                      ),
                    )
                    .length;
                left = timers.running;
              });

              test(
                'then the early one times the wake again, for the millisecond left.',
                () {
                  expect(setAgain, [const Duration(milliseconds: 1)]);
                },
              );

              test(
                'then the coordinator is woken with the question, once.',
                () {
                  expect(wake, [
                    'unit S79 question from server-implementer · ruddr unit '
                        'answer S79',
                    'Which store? A, unless you say B.',
                  ]);
                  expect(wakes, 1);
                },
              );

              test('then no timer of the units is left.', () {
                expect(left, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given S79 worked on by its server-implementer, which asked a question and then was blocked on another,',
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
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.ask(
              implementer.token,
              'S79',
              'Which store? A, unless you say B.',
            );
            await world.units.ask(
              implementer.token,
              'S79',
              'May I touch docs/SPEC.md?',
              block: true,
            );
            await world.watchWith(coordinator, 'unit S79 question');
          });

          group('when the coordinator answers,', () {
            late String answered;
            late List<String> line;

            setUpAll(() async {
              answered = await world.units.answer(
                coordinator.token,
                'S79',
                'No: mail your line for it.',
              );
              line = await world.watchWith(implementer, 'unit S79 answer');
            });

            test('then it prints whom the answer went to.', () {
              expect(answered, 'S79 · answered server-implementer');
            });

            test('then the implementer is typed the answer.', () {
              expect(line, [
                'unit S79 answer from the coordinator:',
                'No: mail your line for it.',
              ]);
            });
          });
        },
      );

      group(
        'Given S79 in its third review with its server-reviewer, on our settings, whose standard lane wakes on a third round and parks a repeat,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUp(() async {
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
              round: 3,
            );
          });

          test(
            'when the reviewer gives findings, then the coordinator is woken with them, as they go back to the implementer.',
            () async {
              await world.units.findings(
                reviewer.token,
                'S79',
                'blocker: the order.',
              );
              final wake = await world.watchWith(
                coordinator,
                'unit S79 findings',
              );
              final line = await world.watchWith(
                implementer,
                'unit S79 findings, round 3',
              );

              expect(wake, [
                'unit S79 findings, round 3, by server-reviewer, back to '
                    'server-implementer',
                'blocker: the order.',
              ]);
              expect(line.last, 'blocker: the order.');
            },
          );

          test(
            'when the reviewer says a blocker repeats an earlier round\'s fix, then S79 parks and the coordinator is woken for the owner\'s decision.',
            () async {
              final printed = await world.units.findings(
                reviewer.token,
                'S79',
                'blocker: the hold again.',
                repeats: true,
              );
              final wake = await world.watchWith(
                coordinator,
                'unit S79 parked',
              );

              expect(printed, 'S79 · parked: a repeat, for the owner');
              expect(wake, [
                'unit S79 parked, round 3: server-reviewer says a blocker '
                    'repeats what an earlier round fixed · the owner\'s '
                    'decision · ruddr unit release S79, or with --flag',
                'blocker: the hold again.',
              ]);
              expect(
                (await world.unitOf(coordinator, 'S79')).status,
                UnitStatus.parked,
              );
            },
          );
        },
      );

      group('Given S79 in its second review with its server-reviewer,', () {
        late UnitWorld world;
        late Teammate reviewer;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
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
            round: 2,
          );
        });

        test(
          'when the reviewer says a blocker repeats, then the findings are refused before a third review.',
          () async {
            final failure = await failureOf(
              () => world.units.findings(
                reviewer.token,
                'S79',
                'blocker: again.',
                repeats: true,
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                '--repeats is for a third review on: S79 is in its round 2',
              ),
            );
          },
        );
      });

      group(
        'Given settings whose stall is 1s, and S79 handed to its server-implementer, which runs nothing in the background,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst('stall: never', 'stall: 1s'),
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group(
            'when the implementer ends its turn and rests with no step,',
            () {
              late List<String> wake;

              setUpAll(() async {
                await world.endTurn(implementer);
                wake = await world.watchWith(coordinator, 'unit S79 stalls');
              });

              test('then the coordinator is woken with the stall.', () {
                expect(wake, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '1s',
                ]);
              });

              test('then S79\'s steps keep the stall, by Ruddr.', () async {
                expect(
                  (await world.stepsOf(coordinator, 'S79')).last,
                  (UnitStepKind.stalled, 'ruddr'),
                );
              });
            },
          );
        },
      );

      group(
        'Given settings whose stall is 1s, and S79 handed to its server-implementer, which runs `tail -f build.log` in the background as "Follow the build",',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst('stall: never', 'stall: 1s'),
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.taskStarts(
              implementer,
              'build',
              command: 'tail -f build.log',
              description: 'Follow the build',
            );
            await until(
              () => world.chats.agents
                  .backgroundRunning(implementer.chatId)
                  .isNotEmpty,
              what: 'the implementer\'s record to hold its shell',
            );
          });

          group(
            'when the implementer ends its turn and rests with no step,',
            () {
              late List<String> wake;

              setUpAll(() async {
                await world.endTurn(implementer);
                wake = await world.watchWith(coordinator, 'unit S79 stalls');
              });

              test(
                'then the coordinator is woken with the stall, naming the shell still running.',
                () {
                  expect(wake, [
                    'unit S79 stalls: server-implementer rests with no step for '
                        '1s, with its shell `Follow the build` still running',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 parked in its third review, its server-reviewer saying a blocker repeats an earlier round\'s fix,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 3,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: the hold again.',
              repeats: true,
            );
          });

          test(
            'when the coordinator releases it once the owner allows another fix, then it goes back to the implementer with its findings, for a fourth round.',
            () async {
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ]);
              final line = await world.watchWith(
                implementer,
                'unit S79 findings, round 3',
              );

              expect(
                printed,
                'S79 · back to server-implementer with its findings, for '
                'round 4',
              );
              expect(line, [
                'unit S79 findings, round 3, from server-reviewer · the owner '
                    'allows another fix · fix them, then ruddr unit done S79 '
                    '--patch <file>',
                'blocker: the hold again.',
              ]);
              expect(
                (await world.unitOf(coordinator, 'S79')).status,
                UnitStatus.fixing,
              );
            },
          );

          test(
            'when the coordinator releases it with --flag, then it passes, its repeat kept as a flag by the coordinator.',
            () async {
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ], flag: true);
              final unit = await world.unitOf(coordinator, 'S79');
              final steps = await world.stepsOf(coordinator, 'S79');

              expect(printed, 'S79 · passed, its repeat kept as a flag');
              expect(unit.status, UnitStatus.passed);
              expect(steps.skip(steps.length - 2), [
                (UnitStepKind.released, 'coordinator'),
                (UnitStepKind.passed, 'coordinator'),
              ]);
            },
          );
        },
      );

      group('Given S79 held before it started,', () {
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
          await world.member(
            coordinator,
            'reviewer',
            name: 'server-reviewer',
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'The first'),
            hold: true,
          );
        });

        test(
          'when the coordinator releases it with --flag, then it is refused, as --flag is for a parked unit.',
          () async {
            final failure = await failureOf(
              () => world.units.release(coordinator.token, ['S79'], flag: true),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                '--flag is for a parked unit: S79 is held',
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
