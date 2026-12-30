import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What the coordinator's Today and Next are drawn from (S102; state.md,
/// Today and Next): its state's stream carries its team's units, those open
/// and those landed or dropped in the last week, each with its kind, its
/// member and reviewer, where it stands, its place in its member's order
/// and its steps with their times and who took them, but not the text or
/// the patch a step keeps; then tells each unit again as a step or a move
/// changes it, from the writes the units make already.
void main() {
  withServerpod(
    'The coordinator\'s units on its state',
    (sessionBuilder, _) {
      /// The wall clock two hours ago, in whole seconds: the units' clock
      /// runs behind the chats' (mechanics only).
      DateTime twoHoursAgo() => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
        isUtc: true,
      ).subtract(const Duration(hours: 2));

      group(
        'Given the coordinator\'s S101, a feature, taken by its server-implementer as it was added, said done an hour later and given findings by its server-reviewer half an hour after, and S102, a fix, added after it, which the implementer took as S101 went to review,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late DateTime added;

          setUpAll(() async {
            added = twoHoursAgo();
            var clock = added;
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S101', 'The server\'s reads'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S102', 'The panel'),
              fix: true,
            );
            clock = added.add(const Duration(hours: 1));
            await world.units.done(
              implementer.token,
              'S101',
              await world.patchAdding(coordinator, 'from S101'),
              'Built it.',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S101 to review');
            await world.watchWith(implementer, 'unit S102 is yours');
            clock = added.add(const Duration(hours: 1, minutes: 30));
            await world.units.findings(
              reviewer.token,
              'S101',
              'fix: the names.',
            );
          });

          group('when you watch the coordinator\'s state,', () {
            late List<StateUnit> units;

            setUpAll(() async {
              units = (await world.watching(coordinator)).first.units!;
            });

            test(
              'then it carries S101 and S102, in the order they were added, each with its kind, member, reviewer and where it stands.',
              () {
                expect(
                  [
                    for (final unit in units)
                      (
                        unit.name,
                        unit.title,
                        unit.kind,
                        unit.member,
                        unit.reviewer,
                        unit.status,
                      ),
                  ],
                  [
                    (
                      'S101',
                      'The server\'s reads',
                      StateItemKind.feature,
                      'server-implementer',
                      'server-reviewer',
                      UnitStatus.fixing,
                    ),
                    (
                      'S102',
                      'The panel',
                      StateItemKind.fix,
                      'server-implementer',
                      'server-reviewer',
                      UnitStatus.working,
                    ),
                  ],
                );
              },
            );

            test(
              'then S101 carries its steps, the oldest first: added by the coordinator and started by the implementer as it was added, done by the implementer an hour later, findings by the reviewer half an hour after.',
              () {
                expect(
                  [
                    for (final step in units.first.steps)
                      (step.kind, step.by, step.at),
                  ],
                  [
                    (UnitStepKind.added, 'coordinator', added),
                    (UnitStepKind.started, 'server-implementer', added),
                    (
                      UnitStepKind.done,
                      'server-implementer',
                      added.add(const Duration(hours: 1)),
                    ),
                    (
                      UnitStepKind.findings,
                      'server-reviewer',
                      added.add(const Duration(hours: 1, minutes: 30)),
                    ),
                  ],
                );
              },
            );

            test('then no step carries a note, the findings or a patch.', () {
              expect(
                [
                  for (final unit in units)
                    for (final step in unit.steps)
                      if (step.text != null || step.patchSha != null) step.kind,
                ],
                isEmpty,
              );
            });

            test(
              'then S101 stands before S102 in the implementer\'s order.',
              () {
                expect(units.first.place, lessThan(units.last.place));
              },
            );
          });
        },
      );

      group(
        'Given you watching the coordinator\'s state, its S101 taken by its server-implementer as it was added, and S102 and S103 queued after it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late DateTime added;
          late List<StateEvent> events;
          late DateTime clock;

          setUp(() async {
            added = twoHoursAgo();
            clock = added;
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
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
            events = await world.watching(coordinator);
            for (final (name, title) in [
              ('S101', 'The server\'s reads'),
              ('S102', 'The panel'),
              ('S103', 'The team\'s strip'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
              );
            }
            await world.watchWith(implementer, 'unit S101 is yours');
          });

          test(
            'when the implementer says S101 done an hour later, '
            'then a unit event tells S101 in review, its last step done by the implementer an hour later.',
            () async {
              clock = added.add(const Duration(hours: 1));
              await world.units.done(
                implementer.token,
                'S101',
                await world.patchAdding(coordinator, 'from S101'),
                'Built it.',
              );
              await until(
                () => events.any(
                  (event) =>
                      event.unit?.steps.lastOrNull?.kind == UnitStepKind.done,
                ),
              );

              final told = events.lastWhere(
                (event) => event.kind == StateEventKind.unit,
              );
              expect(
                (
                  told.unit?.name,
                  told.unit?.status,
                  told.unit?.steps.last.kind,
                  told.unit?.steps.last.by,
                  told.unit?.steps.last.at,
                ),
                (
                  'S101',
                  UnitStatus.review,
                  UnitStepKind.done,
                  'server-implementer',
                  added.add(const Duration(hours: 1)),
                ),
              );
            },
          );

          test(
            'when the coordinator moves S103 after S101, '
            'then the units\' events put S103 before S102 in the implementer\'s order.',
            () async {
              await world.units.move(coordinator.token, 'S103', after: 'S101');
              await until(
                () => events.any(
                  (event) =>
                      event.unit?.steps.lastOrNull?.kind == UnitStepKind.moved,
                ),
              );

              final places = <String, int>{
                for (final event in events)
                  if (event.unit case final unit?) unit.name: unit.place,
              };
              expect(places['S103'], lessThan(places['S102']!));
            },
          );
        },
      );

      group(
        'Given the coordinator\'s S101, handed in by its server-implementer and passed, and S102, built over it, handed in after it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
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
              'S101',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S101');
            await world.endTurn(reviewer);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S102', 'The panel'),
              over: 'S101',
            );
            await world.watchWith(implementer, 'unit S102 is yours');
            await world.units.done(
              implementer.token,
              'S102',
              await world.patchAdding(
                coordinator,
                'S102 line',
                over: ['S101 round 1'],
              ),
              '',
            );
          });

          test(
            'when you watch the coordinator\'s state, '
            'then S102\'s done names the round of S101\'s it was checked over, on the commit S101 was checked on (S913).',
            () async {
              final units = (await world.watching(coordinator)).first.units!;

              UnitStep doneOf(String name) => units
                  .singleWhere((unit) => unit.name == name)
                  .steps
                  .singleWhere((step) => step.kind == UnitStepKind.done);
              expect(doneOf('S102').over, [startsWith('S101:1:')]);
              expect(doneOf('S102').base, isNotNull);
              expect(doneOf('S102').base, doneOf('S101').base);
            },
          );
        },
      );

      group(
        'Given the coordinator\'s S100 and S101 added for its server-implementer a fortnight ago with S102, S100 dropped eight days ago and S101 six days ago,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            final now = twoHoursAgo();
            var clock = now.subtract(const Duration(days: 14));
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
            );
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
            for (final (name, title) in [
              ('S100', 'Long gone'),
              ('S101', 'Gone this week'),
              ('S102', 'Still to do'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
              );
            }
            clock = now.subtract(const Duration(days: 8));
            await world.units.drop(coordinator.token, 'S100');
            clock = now.subtract(const Duration(days: 6));
            await world.units.drop(coordinator.token, 'S101');
            clock = now;
          });

          group('when you watch the coordinator\'s state,', () {
            late List<StateUnit> units;

            setUpAll(() async {
              units = (await world.watching(coordinator)).first.units!;
            });

            test(
              'then it carries S101 and S102, and not S100, dropped more than a week ago.',
              () {
                expect(
                  [for (final unit in units) (unit.name, unit.status)],
                  [('S101', UnitStatus.dropped), ('S102', UnitStatus.queued)],
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
