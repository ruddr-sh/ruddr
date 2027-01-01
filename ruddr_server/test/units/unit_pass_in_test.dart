import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A finished unit that waits to land with others (S1031; lands.md, *A line of
/// units*): `unit pass --in <name> --read <reviewer>` passes one read by mail,
/// wherever it stood till then. It leaves its member's order at once, says what
/// it goes in with wherever it says where it stands, is landed by its line
/// alone, and goes back to its member, with why, by a release.
void main() {
  withServerpod(
    'A unit that waits to land with others',
    (sessionBuilder, _) {
      group(
        "Given S79 worked on by its server-implementer, under the coordinator's item s79, and S80 queued after it,",
        () {
          late _Team team;

          setUpAll(() async {
            team = await _Team.start(sessionBuilder);
            await team.add('S79', 'The locks open', item: 's79');
            await team.add('S80', 'The locks close');
            await team.world.watchWith(team.implementer, 'unit S79 is yours');
          });

          group(
            'when the coordinator passes S79, read by server-reviewer, to go in with the seventh part, and the implementer rests,',
            () {
              late String printed;
              late List<String> told;
              late List<String> next;
              late TeamUnit unit;
              late (UnitStepKind, String) lastStep;
              late List<String> shown;
              late String? itemSays;
              late StateUnit drawn;

              setUpAll(() async {
                final (:world, :coordinator, :implementer, reviewer: _) =
                    team.all;
                printed = await team.passIn(['S79'], 'the seventh part');
                told = await world.watchWith(implementer, 'unit S79 is passed');
                await world.endTurn(implementer);
                next = await world.watchWith(implementer, 'unit S80 is yours');
                unit = await world.unitOf(coordinator, 'S79');
                lastStep = (await world.stepsOf(coordinator, 'S79')).last;
                shown = (await world.units.show(
                  coordinator.token,
                  'S79',
                )).split('\n');
                itemSays = world.itemLineOf(coordinator, 's79');
                drawn = (await world.watching(
                  coordinator,
                )).first.units!.firstWhere((unit) => unit.name == 'S79');
              });

              test('then it prints who read S79 and what it goes in with.', () {
                expect(
                  printed,
                  'S79 · passed, read by server-reviewer · goes in with the '
                  'seventh part',
                );
              });

              test(
                'then the implementer is told to keep its work as a patch and take it out of its tree.',
                () {
                  expect(told, [
                    'unit S79 is passed, read by server-reviewer, and goes in '
                        'with the seventh part: keep your work on it as a '
                        'patch and take it out of your tree',
                  ]);
                },
              );

              test('then the implementer is handed S80.', () {
                expect(next, [
                  'unit S80 is yours: The locks close · ruddr unit next',
                ]);
              });

              test(
                'then S79 is passed, in nobody\'s hand, and goes in with the seventh part.',
                () {
                  expect(
                    (unit.status, unit.handedAt, unit.goesInWith),
                    (UnitStatus.passed, null, 'the seventh part'),
                  );
                },
              );

              test('then its pass is server-reviewer\'s.', () {
                expect(lastStep, (UnitStepKind.passed, 'server-reviewer'));
              });

              test(
                'then `ruddr unit show` says it passed and goes in with the seventh part.',
                () {
                  expect(
                    shown.first,
                    'unit S79 · The locks open · passed · goes in with the '
                    'seventh part · standard: server-implementer, reviewed by '
                    'server-reviewer · item s79',
                  );
                },
              );

              test('then its item\'s line says the same.', () {
                expect(
                  itemSays,
                  'S79 · passed · goes in with the seventh part',
                );
              });

              test('then the coordinator\'s state has it so.', () {
                expect(
                  (drawn.status, drawn.goesInWith),
                  (UnitStatus.passed, 'the seventh part'),
                );
              });
            },
          );
        },
      );

      group(
        'Given S79 queued for the server-implementer after S78, which it works on,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _Team.start(sessionBuilder);
            await team.add('S78', 'The locks');
            await team.add('S79', 'Written by mail');
            await team.world.watchWith(team.implementer, 'unit S78 is yours');
          });

          group(
            'when the coordinator passes S79 to go in with the seventh part,',
            () {
              late TeamUnit unit;
              late List<String> queue;

              setUpAll(() async {
                await team.passIn(['S79'], 'the seventh part');
                unit = await team.world.unitOf(team.coordinator, 'S79');
                queue = await team.world.queueOf(
                  team.coordinator,
                  'server-implementer',
                );
              });

              test('then S79 is passed.', () {
                expect(
                  (unit.status, unit.goesInWith),
                  (UnitStatus.passed, 'the seventh part'),
                );
              });

              test('then the implementer\'s queue is S78 alone.', () {
                expect(queue, ['S78']);
              });
            },
          );
        },
      );

      group("Given S79 in its server-reviewer's hand, in its round 1,", () {
        late _Team team;

        setUpAll(() async {
          team = await _Team.start(sessionBuilder);
          await team.inReview('S79', round: 1);
        });

        group(
          'when the coordinator passes it to go in with the seventh part,',
          () {
            late List<String> told;
            late TeamUnit unit;

            setUpAll(() async {
              await team.passIn(['S79'], 'the seventh part');
              told = await team.world.watchWith(
                team.reviewer,
                'unit S79 is passed',
              );
              unit = await team.world.unitOf(team.coordinator, 'S79');
            });

            test('then the reviewer is told to leave its review.', () {
              expect(told, [
                'unit S79 is passed, read by server-reviewer, and goes in with '
                    'the seventh part: leave its review',
              ]);
            });

            test('then S79 is passed, in its round 1.', () {
              expect(
                (unit.status, unit.round, unit.goesInWith),
                (UnitStatus.passed, 1, 'the seventh part'),
              );
            });
          },
        );
      });

      test(
        "Given S79 back with its server-implementer for round 1's findings, "
        'when the coordinator passes it to go in with the seventh part, '
        'then S79 is passed.',
        () async {
          final team = await _Team.start(sessionBuilder);
          await team.inReview('S79', round: 1);
          await team.world.units.findings(
            team.reviewer.token,
            'S79',
            'blocker: The gate sticks.',
          );

          await team.passIn(['S79'], 'the seventh part');

          final unit = await team.world.unitOf(team.coordinator, 'S79');
          expect(
            (unit.status, unit.goesInWith),
            (UnitStatus.passed, 'the seventh part'),
          );
        },
      );

      test(
        'Given S79 held while its server-implementer worked on it, until S80 lands, '
        'when the coordinator passes it to go in with the seventh part, '
        'then S79 is passed, held by nothing.',
        () async {
          final team = await _Team.start(sessionBuilder);
          await team.add('S79', 'The locks open');
          await team.add('S80', 'The locks close');
          await team.world.watchWith(team.implementer, 'unit S79 is yours');
          await team.world.units.hold(team.coordinator.token, [
            'S79',
          ], untilLand: 'S80');

          await team.passIn(['S79'], 'the seventh part');

          final unit = await team.world.unitOf(team.coordinator, 'S79');
          expect(
            (unit.status, unit.heldFrom, unit.heldUntil, unit.goesInWith),
            (UnitStatus.passed, null, null, 'the seventh part'),
          );
        },
      );

      group(
        'Given S79 passed by its reviewer and held since, and S80 held before its server-implementer started it,',
        () {
          late _Team team;
          late DateTime? passedAt;

          setUpAll(() async {
            team = await _Team.start(sessionBuilder);
            await team.inReview('S79', round: 1);
            await team.world.units.pass(team.reviewer.token, 'S79');
            passedAt = (await team.world.unitOf(
              team.coordinator,
              'S79',
            )).passedAt;
            await team.add('S80', 'The locks close', hold: true);
            await team.world.units.hold(team.coordinator.token, ['S79']);
          });

          group(
            'when the coordinator passes both in one call to go in with the seventh part,',
            () {
              late String printed;
              late List<TeamUnit> units;

              setUpAll(() async {
                printed = await team.passIn(['S79', 'S80'], 'the seventh part');
                units = [
                  for (final name in ['S79', 'S80'])
                    await team.world.unitOf(team.coordinator, name),
                ];
              });

              test('then it prints both on one line.', () {
                expect(
                  printed,
                  'S79 S80 · passed, read by server-reviewer · go in with the '
                  'seventh part',
                );
              });

              test('then both are passed.', () {
                expect(
                  [
                    for (final unit in units)
                      (unit.status, unit.heldFrom, unit.goesInWith),
                  ],
                  [
                    (UnitStatus.passed, null, 'the seventh part'),
                    (UnitStatus.passed, null, 'the seventh part'),
                  ],
                );
              });

              test('then S79 keeps when its reviewer passed it.', () {
                expect(units.first.passedAt, passedAt);
              });
            },
          );
        },
      );

      group(
        "Given S79 parked by its reviewer in round 3, S80 worked on by its server-implementer, and S81 dropped,",
        () {
          late _Team team;

          setUpAll(() async {
            team = await _Team.start(sessionBuilder);
            await team.inReview('S79', round: 3);
            await team.world.units.findings(
              team.reviewer.token,
              'S79',
              'blocker: The gate sticks. meets: opening it.',
              repeats: true,
            );
            await team.add('S80', 'The locks close');
            await team.add('S81', 'The locks sing', hold: true);
            await team.world.watchWith(team.implementer, 'unit S80 is yours');
            await team.world.units.drop(team.coordinator.token, 'S81');
          });

          test(
            'when the coordinator passes S80 and S79 to go in with the seventh part, '
            "then it's refused for S79, and S80 is worked on still.",
            () async {
              final refused = await failureOf(
                () => team.passIn(['S80', 'S79'], 'the seventh part'),
              );
              final unit = await team.world.unitOf(team.coordinator, 'S80');

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 is parked, round 3: --in takes a unit queued, worked '
                  'on, in review or passed, or held from there',
                ),
              );
              expect(unit.status, UnitStatus.working);
            },
          );

          test(
            'when the coordinator passes S81 to go in with the seventh part, '
            "then it's refused.",
            () async {
              final refused = await failureOf(
                () => team.passIn(['S81'], 'the seventh part'),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'S81 is dropped: --in takes a unit queued, worked on, in '
                  'review or passed, or held from there',
                ),
              );
            },
          );

          test(
            'when its server-implementer passes S80 to go in with the seventh part, '
            "then it's refused, as the coordinator's alone to do.",
            () async {
              final refused = await failureOf(
                () => team.world.units.passIn(
                  team.implementer.token,
                  ['S80'],
                  goesInWith: 'the seventh part',
                  reader: 'server-reviewer',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'only your coordinator does that',
                ),
              );
            },
          );

          test(
            'when the coordinator passes S80 as read by server-implementer, who reviews none of its units, '
            "then it's refused, asking who read it.",
            () async {
              final refused = await failureOf(
                () => team.world.units.passIn(
                  team.coordinator.token,
                  ['S80'],
                  goesInWith: 'the seventh part',
                  reader: 'server-implementer',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'server-implementer reviews no unit of your team: name who '
                  'read S80, --read <reviewer>',
                ),
              );
            },
          );

          test(
            'when the coordinator passes S80 to go in with a blank name, '
            "then it's refused, asking for one.",
            () async {
              final refused = await failureOf(() => team.passIn(['S80'], ' '));

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'name what they go in with on one line, as --in "the seventh '
                  'part"',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S79, never handed in here, passed to go in with the seventh part,',
        () {
          late _Team team;

          setUp(() async {
            team = await _Team.start(sessionBuilder);
            await team.add('S79', 'The locks open');
            await team.world.watchWith(team.implementer, 'unit S79 is yours');
            await team.passIn(['S79'], 'the seventh part');
            await team.world.watchWith(team.implementer, 'unit S79 is passed');
            await team.world.endTurn(team.implementer);
          });

          test(
            'when the coordinator lands it by itself, '
            "then it's refused, as its line lands it.",
            () async {
              final refused = await failureOf(
                () => team.world.units.land(
                  team.coordinator.token,
                  ['S79'],
                  message: 'feat: The locks open',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 goes in with the seventh part: the line it was joined '
                  'into lands it, ruddr unit land --line <commit>',
                ),
              );
            },
          );

          test(
            'when the coordinator releases it with no word of why, '
            "then it's refused, and S79 is passed still.",
            () async {
              final refused = await failureOf(
                () => team.world.units.release(team.coordinator.token, ['S79']),
              );
              final unit = await team.world.unitOf(team.coordinator, 'S79');

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'say why S79 goes back, for its member to read: ruddr unit '
                  "release S79 <<'MD'",
                ),
              );
              expect(
                (unit.status, unit.goesInWith),
                (UnitStatus.passed, 'the seventh part'),
              );
            },
          );

          test(
            'when the coordinator holds it and releases it, '
            'then it is passed again, to go in with the seventh part.',
            () async {
              await team.world.units.hold(team.coordinator.token, ['S79']);
              await team.world.units.release(team.coordinator.token, ['S79']);

              final unit = await team.world.unitOf(team.coordinator, 'S79');
              expect(
                (unit.status, unit.goesInWith),
                (UnitStatus.passed, 'the seventh part'),
              );
            },
          );

          test(
            'when the coordinator passes it to go in with the eighth part, '
            'then it goes in with that one.',
            () async {
              await team.passIn(['S79'], 'the eighth part');

              final unit = await team.world.unitOf(team.coordinator, 'S79');
              expect(
                (unit.status, unit.goesInWith),
                (UnitStatus.passed, 'the eighth part'),
              );
            },
          );
        },
      );

      group(
        'Given S80 held, and S79, never handed in here, passed to go in with the seventh part, saying Leaves: the upper gate, S80, and given back for the gate that sticks,',
        () {
          late _Team team;

          setUp(() async {
            team = await _Team.start(sessionBuilder);
            await team.add('S79', 'The locks open');
            await team.add('S80', 'The upper gate', hold: true);
            await team.passIn(
              ['S79'],
              'the seventh part',
              note: 'Leaves: the upper gate, S80',
            );
            await team.world.units.release(
              team.coordinator.token,
              ['S79'],
              ruling: 'The gate sticks at low water.',
            );
          });

          test(
            'when the coordinator passes S79 again, saying Leaves: none, and drops S80, '
            'then S80 is dropped, as nothing is left to it.',
            () async {
              await team.passIn(
                ['S79'],
                'the seventh part',
                note: 'Leaves: none',
              );

              final dropped = await team.world.units.drop(
                team.coordinator.token,
                'S80',
              );

              expect(dropped, 'S80 · dropped');
            },
          );

          test(
            'when the coordinator drops S80 before S79 passes again, '
            "then it's refused with what S79's pass left to it.",
            () async {
              final refused = await failureOf(
                () => team.world.units.drop(team.coordinator.token, 'S80'),
              );

              expect(
                refused,
                isA<AgentException>().having(
                  (refusal) => refusal.message,
                  'its words',
                  contains('\nS79 leaves "the upper gate, S80"\n'),
                ),
              );
            },
          );
        },
      );

      group(
        'Given S79, never handed in here, passed to go in with the seventh part, its server-implementer resting,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _Team.start(sessionBuilder);
            await team.add('S79', 'The locks open');
            await team.world.watchWith(team.implementer, 'unit S79 is yours');
            await team.passIn(['S79'], 'the seventh part');
            await team.world.watchWith(team.implementer, 'unit S79 is passed');
            await team.world.endTurn(team.implementer);
          });

          group(
            'when the coordinator releases it with "The gate sticks at low water.",',
            () {
              late String printed;
              late List<String> told;
              late TeamUnit unit;
              late String next;

              setUpAll(() async {
                final (:world, :coordinator, :implementer, reviewer: _) =
                    team.all;
                printed = await world.units.release(coordinator.token, [
                  'S79',
                ], ruling: 'The gate sticks at low water.');
                told = await world.watchWith(implementer, 'unit S79 findings');
                unit = await world.unitOf(coordinator, 'S79');
                next = await world.units.next(implementer.token);
              });

              test('then it prints that S79 is back with its member.', () {
                expect(
                  printed,
                  'S79 · back to server-implementer with why, for round 1',
                );
              });

              test('then the implementer is told why, as findings are.', () {
                expect(told, [
                  'unit S79 findings, from coordinator · fix them, then ruddr '
                      'unit done S79 --patch <file>',
                  'The gate sticks at low water.',
                ]);
              });

              test(
                'then S79 is being fixed, and goes in with nothing.',
                () {
                  expect(
                    (unit.status, unit.goesInWith),
                    (UnitStatus.fixing, null),
                  );
                },
              );

              test('then `ruddr unit next` gives the implementer why.', () {
                expect(
                  next,
                  allOf(
                    startsWith(
                      'unit S79 · The locks open · fixing its findings',
                    ),
                    contains('\nfindings:\nThe gate sticks at low water.\n'),
                  ),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A coordinator with its server-implementer and its server-reviewer, in a
/// world of their own (mechanics only).
final class _Team {
  _Team._(this.world, this.coordinator, this.implementer, this.reviewer);

  final UnitWorld world;
  final Teammate coordinator;
  final Teammate implementer;
  final Teammate reviewer;

  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
  })
  get all => (
    world: world,
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
  );

  static Future<_Team> start(TestSessionBuilder sessionBuilder) async {
    final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
    final coordinator = await world.coordinator();
    return _Team._(
      world,
      coordinator,
      await world.member(
        coordinator,
        'implementer',
        name: 'server-implementer',
      ),
      await world.member(coordinator, 'reviewer', name: 'server-reviewer'),
    );
  }

  /// Adds unit [name], [title], for the implementer, under [item] when given,
  /// held when it [hold]s.
  Future<void> add(
    String name,
    String title, {
    String? item,
    bool hold = false,
  }) => world.units.add(
    coordinator.token,
    member: 'server-implementer',
    brief: briefOf(name, title),
    item: item,
    hold: hold,
  );

  /// Unit [name] in the reviewer's hand, in its round [round].
  Future<void> inReview(String name, {required int round}) =>
      world.inReview(coordinator, implementer, reviewer, name, round: round);

  /// Passes [units], read by the reviewer, to go in with [goesInWith], with
  /// its [note].
  Future<String> passIn(
    List<String> units,
    String goesInWith, {
    String note = '',
  }) => world.units.passIn(
    coordinator.token,
    units,
    goesInWith: goesInWith,
    reader: 'server-reviewer',
    note: note,
  );
}
