import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A review's findings by kind (S310; team/p15 A, design page 46, item 1):
/// nits and flags never hold a unit, and ride the pass, which takes a note;
/// from round 2, only a blocker holds it, one that says `meets:` how the
/// owner meets it or `regression:` the fix it broke; from round 4, a
/// reviewer's findings park the unit at its coordinator, to land with its
/// flags or split. The coordinator's own go as it gives them.
void main() {
  withServerpod(
    'A review\'s findings by kind',
    (sessionBuilder, _) {
      group('Given S79 in its second review with its server-reviewer,', () {
        late UnitWorld world;
        late Teammate implementer;
        late Teammate reviewer;

        setUp(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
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
            round: 2,
          );
        });

        test(
          'when the reviewer gives a blocker that says neither how the owner meets it nor the fix it broke, '
          'then the findings are refused with the rule.',
          () async {
            final failure = await failureOf(
              () => world.units.findings(
                reviewer.token,
                'S79',
                'blocker: notes.txt:2 drops a line between two awaits.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                "round 2's blocker 1 says neither how the owner meets it "
                '(meets:) nor the fix it broke (regression:), as a blocker '
                'does from round 2 (team/p15 A): say one, or make it a flag, '
                'which rides the pass',
              ),
            );
          },
        );

        test(
          'when the reviewer gives a blocker whose meets: has nothing after it, '
          'then the findings are refused with the rule.',
          () async {
            final failure = await failureOf(
              () => world.units.findings(
                reviewer.token,
                'S79',
                'blocker: a restart between two writes drops a note. meets:',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                "round 2's blocker 1 says neither how the owner meets it "
                '(meets:) nor the fix it broke (regression:), as a blocker '
                'does from round 2 (team/p15 A): say one, or make it a flag, '
                'which rides the pass',
              ),
            );
          },
        );

        test(
          'when the reviewer gives a fix and a flag with no blocker, '
          'then the findings are refused: from round 2, only a blocker holds a unit.',
          () async {
            final failure = await failureOf(
              () => world.units.findings(
                reviewer.token,
                'S79',
                'fix: a.txt:1 says less.\n'
                    'flag: a restart between two writes.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                "round 2's findings hold no blocker: from round 2, only a "
                'blocker holds a unit (team/p15 A), and the rest ride the '
                "pass, ruddr unit pass S79 <<'MD'",
              ),
            );
          },
        );

        test(
          'when the reviewer gives a blocker with meets:, '
          'then the findings go to the implementer, with the command to hand it on again.',
          () async {
            final printed = await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: notes.txt:2 drops the line. meets: the owner sends '
                  'two notes at once.',
            );
            final line = await world.lineIn(
              implementer,
              'unit S79 findings, round 2',
            );

            expect(
              [printed, ...line],
              [
                'S79 · findings to server-implementer, round 2',
                'unit S79 findings, round 2, from server-reviewer · fix them, '
                    'then ruddr unit done S79 --patch <file>',
                'blocker: notes.txt:2 drops the line. meets: the owner sends '
                    'two notes at once.',
              ],
            );
          },
        );
      });

      group('Given S79 in its first review with its server-reviewer,', () {
        late UnitWorld world;
        late Teammate reviewer;

        setUp(() async {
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
            round: 1,
          );
        });

        test(
          'when the reviewer gives a nit and a flag alone, '
          'then the findings are refused: they ride the pass.',
          () async {
            final failure = await failureOf(
              () => world.units.findings(
                reviewer.token,
                'S79',
                "nit: a comment's typo.\n"
                    'flag: a restart between two writes.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'nits and flags never hold a unit: they ride the pass, '
                "ruddr unit pass S79 <<'MD'",
              ),
            );
          },
        );

        test(
          'when the reviewer passes it with a note holding a blocker, '
          'then the pass is refused: a blocker goes as findings.',
          () async {
            final failure = await failureOf(
              () => world.units.pass(
                reviewer.token,
                'S79',
                note: 'blocker: notes.txt:2 drops the line.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'a blocker holds the unit: give it with ruddr unit findings '
                "S79 <<'MD'",
              ),
            );
          },
        );
      });

      group(
        'Given S79 in its second review with its server-reviewer, on our settings, whose standard lane wakes the coordinator on a pass,',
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
              round: 2,
            );
          });

          group(
            'when the reviewer passes it with a note of a nit and a flag,',
            () {
              late String printed;
              late List<String> wake;
              late String shown;

              setUpAll(() async {
                printed = await world.units.pass(
                  reviewer.token,
                  'S79',
                  note:
                      "nit: a comment's typo.\n"
                      'flag: a restart between two writes.\n',
                );
                wake = await world.lineIn(coordinator, 'unit S79 passed');
                shown = await world.units.show(coordinator.token, 'S79');
              });

              test('then it prints its round.', () {
                expect(printed, 'S79 · passed, round 2');
              });

              test(
                'then the coordinator is woken with the note under its line.',
                () async {
                  final unit = await world.unitOf(coordinator, 'S79');
                  expect(wake, [
                    'unit S79 passed, round 2, by server-reviewer · sha256 '
                        '${unit.patchSha!.substring(0, 12)} · ruddr unit land S79',
                    "nit: a comment's typo.",
                    'flag: a restart between two writes.',
                  ]);
                },
              );

              test(
                "then S79's steps list the whole note on its pass, its flag under its nit.",
                () {
                  final lines = shown.split('\n');
                  final at = lines.indexWhere(
                    (line) => line.endsWith(
                      "passed by server-reviewer, round 2: nit: a comment's "
                      'typo.',
                    ),
                  );
                  expect(
                    lines.sublist(at + 1, at + 2),
                    ['    flag: a restart between two writes.'],
                  );
                },
              );
            },
          );
        },
      );

      group('Given S79 in its fourth review with its server-reviewer,', () {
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
            round: 4,
          );
        });

        group('when the reviewer gives a blocker with meets:,', () {
          late String printed;
          late List<String> wake;

          setUpAll(() async {
            printed = await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: notes.txt:2 drops the line. meets: the owner sends '
                  'two notes at once.',
            );
            wake = await world.lineIn(coordinator, 'unit S79 parked');
          });

          test(
            'then it prints that S79 is parked at its coordinator, to land with its flags or split.',
            () {
              expect(
                printed,
                'S79 · parked at its coordinator, round 4: land it with its '
                'flags, or split it',
              );
            },
          );

          test(
            'then the coordinator is woken with the findings and the release\'s two ways.',
            () {
              expect(wake, [
                'unit S79 parked at its coordinator, round 4, by '
                    'server-reviewer: land it with its flags, or split it · '
                    'ruddr unit release S79 --flag, or ruddr unit release S79 '
                    'for another round',
                'blocker: notes.txt:2 drops the line. meets: the owner sends '
                    'two notes at once.',
              ]);
            },
          );

          test('then S79 is parked.', () async {
            expect(
              (await world.unitOf(coordinator, 'S79')).status,
              UnitStatus.parked,
            );
          });
        });
      });

      group('Given S79 in its fourth review with its server-reviewer,', () {
        late UnitWorld world;
        late Teammate reviewer;

        setUp(() async {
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
            round: 4,
          );
        });

        test(
          'when the reviewer reads its next, '
          'then it says how a blocker holds from round 2 and that this round\'s findings park it at its coordinator.',
          () async {
            final next = await world.units.next(reviewer.token);

            expect(
              next.split('\n'),
              containsAllInOrder([
                'from this round on: a blocker says meets: how the owner '
                    'meets it, or regression: the fix it broke; the rest are '
                    'flags, which ride the pass',
                'from this round on: findings park it at its coordinator, to '
                    'land with its flags or split',
              ]),
            );
          },
        );
      });

      group(
        'Given S79 parked at its coordinator in its fourth review, on its server-reviewer\'s findings,',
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
              round: 4,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: notes.txt:2 drops the line. meets: the owner sends '
                  'two notes at once.',
            );
          });

          test(
            'when the coordinator releases it with --flag, '
            'then it passes, its findings kept as flags.',
            () async {
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ], flag: true);

              expect(
                (printed, (await world.unitOf(coordinator, 'S79')).status),
                ('S79 · passed, its findings kept as flags', UnitStatus.passed),
              );
            },
          );

          test(
            'when the coordinator releases it, '
            'then it goes back to the implementer with its findings, as its coordinator allows another round.',
            () async {
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ]);
              final line = await world.lineIn(
                implementer,
                'unit S79 findings, round 4',
              );

              expect(
                [printed, ...line],
                [
                  'S79 · back to server-implementer with its findings, for '
                      'round 5',
                  'unit S79 findings, round 4, from server-reviewer · its '
                      'coordinator allows another round · fix them, then '
                      'ruddr unit done S79 --patch <file>',
                  'blocker: notes.txt:2 drops the line. meets: the owner '
                      'sends two notes at once.',
                ],
              );
            },
          );
        },
      );

      group(
        'Given S79 parked at its coordinator in its fourth review, on its server-reviewer\'s findings, '
        'and then held by its coordinator,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
              round: 4,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: notes.txt:2 drops the line. meets: the owner sends '
                  'two notes at once.',
            );
            await world.units.hold(coordinator.token, ['S79']);
          });

          test(
            'when the coordinator releases the hold, then releases it with --flag, '
            'then it passes, its findings kept as flags.',
            () async {
              await world.units.release(coordinator.token, ['S79']);
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ], flag: true);

              expect(
                (printed, (await world.unitOf(coordinator, 'S79')).status),
                ('S79 · passed, its findings kept as flags', UnitStatus.passed),
              );
            },
          );

          test(
            'when the server starts again, and the coordinator releases the hold, then releases it with --flag, '
            'then it passes, its findings kept as flags.',
            () async {
              await world.restart();
              await world.units.release(coordinator.token, ['S79']);
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ], flag: true);

              expect(
                (printed, (await world.unitOf(coordinator, 'S79')).status),
                ('S79 · passed, its findings kept as flags', UnitStatus.passed),
              );
            },
          );
        },
      );

      group(
        'Given S79 parked on a repeat in its fourth review by a server before S310, its parked step naming no coordinator, and the server started again,',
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
              round: 4,
            );
            final unit = await world.unitOf(coordinator, 'S79');
            final at = DateTime.now().toUtc();
            await world.restart(
              whileDown: () => world.chats.withSession((session) async {
                await TeamUnit.db.updateRow(
                  session,
                  unit.copyWith(status: UnitStatus.parked, handedAt: null),
                );
                await UnitStep.db.insert(session, [
                  UnitStep(
                    unitId: unit.id!,
                    at: at,
                    kind: UnitStepKind.findings,
                    by: 'server-reviewer',
                    round: 4,
                    text: 'blocker: notes.txt:2 drops the line again.',
                  ),
                  UnitStep(
                    unitId: unit.id!,
                    at: at,
                    kind: UnitStepKind.parked,
                    by: 'server-reviewer',
                    round: 4,
                  ),
                ]);
              }),
            );
          });

          test(
            'when the coordinator releases it, '
            'then it goes back to the implementer with its findings, as the owner allows another fix.',
            () async {
              final printed = await world.units.release(coordinator.token, [
                'S79',
              ]);
              final line = await world.lineIn(
                implementer,
                'unit S79 findings, round 4',
              );

              expect(
                [printed, ...line],
                [
                  'S79 · back to server-implementer with its findings, for '
                      'round 5',
                  'unit S79 findings, round 4, from server-reviewer · the '
                      'owner allows another fix · fix them, then ruddr unit '
                      'done S79 --patch <file>',
                  'blocker: notes.txt:2 drops the line again.',
                ],
              );
            },
          );
        },
      );

      group(
        'Given S82, the light-implementer\'s, at the coordinator\'s gate in its second round,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate light;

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
            for (final round in [1, 2]) {
              await world.units.done(
                light.token,
                'S82',
                await world.patchAdding(coordinator, 'S82 round $round'),
                '',
              );
              await world.endTurn(light);
              await world.lineIn(
                coordinator,
                'unit S82 done, light, round $round',
              );
              if (round == 1) {
                await world.units.findings(
                  coordinator.token,
                  'S82',
                  'fix: round 1.',
                );
                await world.lineIn(light, 'unit S82 findings, round 1');
              }
            }
          });

          test(
            'when the coordinator gives a fix alone, '
            'then the findings go to its member.',
            () async {
              final printed = await world.units.findings(
                coordinator.token,
                'S82',
                'fix: a.txt:1 says less.',
              );

              expect(printed, 'S82 · findings to light-implementer, round 2');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
