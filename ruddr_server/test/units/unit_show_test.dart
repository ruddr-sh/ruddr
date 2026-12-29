import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// `ruddr unit show` prints a unit's questions and answers whole (L307):
/// the member and its reviewer agree on the map a question holds, so an
/// asked, blocked or answered step gives its whole text, indented under
/// its line; every other step its text's first line, on its own. With
/// `--notes` (S794), every step gives its whole text.
void main() {
  withServerpod(
    'A unit shown with its questions and answers',
    (sessionBuilder, _) {
      group(
        'Given S79 given back by its server-reviewer with findings of two lines, '
        'and its server-implementer asking a question of several lines, then blocking on one of two, '
        'and the coordinator answering in two lines,',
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
              'S79',
              round: 1,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'fix: the store reads twice.\n'
                  'units.dart:1184 reads it again.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.units.ask(
              implementer.token,
              'S79',
              'Which store keeps the drafts? A, unless you say B.\n'
                  '\n'
                  'The map:\n'
                  "- drafts: the composer's store\n"
                  "- sends: the thread's queue\n",
            );
            await world.units.ask(
              implementer.token,
              'S79',
              'May I touch docs/SPEC.md?\n'
                  'Its §12.1 names the wire models.',
              block: true,
            );
            await world.watchWith(coordinator, 'unit S79 question');
            await world.units.answer(
              coordinator.token,
              'S79',
              "A, the composer's store.\n"
                  'No: mail your line for SPEC.md.',
            );
          });

          group('when the coordinator shows it,', () {
            late String shown;

            setUpAll(() async {
              shown = (await world.units.show(
                coordinator.token,
                'S79',
              )).replaceAll(RegExp(r'\d{4}-\d\d-\d\d \d\d:\d\d'), '<time>');
            });

            test(
              'then the question prints whole, indented under its step.',
              () {
                expect(
                  shown,
                  contains(
                    '\n  <time> asked by server-implementer, round 1:\n'
                    '    Which store keeps the drafts? A, unless you say B.\n'
                    '\n'
                    '    The map:\n'
                    "    - drafts: the composer's store\n"
                    "    - sends: the thread's queue\n"
                    '  <time> blocked by',
                  ),
                );
              },
            );

            test(
              'then the blocking question prints whole, indented under its step.',
              () {
                expect(
                  shown,
                  contains(
                    '\n  <time> blocked by server-implementer, round 1:\n'
                    '    May I touch docs/SPEC.md?\n'
                    '    Its §12.1 names the wire models.\n'
                    '  <time> answered by',
                  ),
                );
              },
            );

            test('then the answer prints whole, indented under its step.', () {
              expect(
                shown,
                contains(
                  '\n  <time> answered by coordinator, round 1:\n'
                  "    A, the composer's store.\n"
                  '    No: mail your line for SPEC.md.\n'
                  '\n',
                ),
              );
            });

            test(
              "then the findings print their first line alone, on their step's line.",
              () {
                expect(
                  shown,
                  contains(
                    '\n  <time> findings by server-reviewer, round 1: '
                    'fix: the store reads twice.\n'
                    '  <time> asked by',
                  ),
                );
              },
            );
          });

          group('when the coordinator shows it with its notes,', () {
            late List<String> shown;

            setUpAll(() async {
              shown =
                  (await world.units.show(
                        coordinator.token,
                        'S79',
                        notes: true,
                      ))
                      .replaceAll(
                        RegExp(r'\d{4}-\d\d-\d\d \d\d:\d\d'),
                        '<time>',
                      )
                      .split('\n');
            });

            test(
              'then each step from its hand-in on prints its note whole, in order (S794).',
              () {
                expect(
                  shown.sublist(
                    shown.indexWhere((line) => line.contains(' done by ')),
                    shown.indexWhere((line) => line.contains(' answered by ')),
                  ),
                  [
                    '  <time> done by server-implementer, round 1',
                    '  <time> findings by server-reviewer, round 1:',
                    '    fix: the store reads twice.',
                    '    units.dart:1184 reads it again.',
                    '  <time> asked by server-implementer, round 1:',
                    '    Which store keeps the drafts? A, unless you say B.',
                    '',
                    '    The map:',
                    "    - drafts: the composer's store",
                    "    - sends: the thread's queue",
                    '  <time> blocked by server-implementer, round 1:',
                    '    May I touch docs/SPEC.md?',
                    '    Its §12.1 names the wire models.',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given S79 handed in with a note that starts in an indented block,',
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
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'A quicker start'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '\n    dart run start.dart\n\nIt takes 2.1 s.\n',
            );
          });

          test(
            'when the coordinator shows it with its notes, '
            'then the block keeps its indent (S794).',
            () async {
              final shown = await world.units.show(
                coordinator.token,
                'S79',
                notes: true,
              );

              expect(
                shown,
                contains(
                  ' done by server-implementer, round 1:\n'
                  '        dart run start.dart\n'
                  '\n'
                  '    It takes 2.1 s.',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
