import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/view_moves.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A team's review told by what moved of its view (S665): its heads come by
/// two paths of their own, a unit's part read again with the others' kept,
/// and where its units stand alone. An app that reads the view's moves
/// holds the view and the state an app on A462 is told whole.
void main() {
  withServerpod(
    'A team\'s review told by what moved',
    (sessionBuilder, _) {
      group(
        'Given Payments\'s team, its server-implementer\'s S1 handed in with a patch writing a.txt as "a" and notes.txt as "first", "S1 round 1", '
        'then its S2 with one writing b.txt as "b"; their review opened from Payments\'s chat, followed by an app that reads the view\'s moves and by an app on A462, which reads the state\'s,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late List<ReviewEvent> heads;
          late List<ReviewEvent> moves;

          /// The first view's move [moves] told whose S1 [stands] so.
          ReviewViewMove moveWith(bool Function(ReviewUnitView unit) stands) =>
              moves
                  .firstWhere(
                    (event) =>
                        event.viewMove?.units?.any(
                          (unit) => unit.name == 'S1' && stands(unit),
                        ) ??
                        false,
                  )
                  .viewMove!;

          /// Waits until both apps hold a view whose S1 [stands] so.
          Future<void> bothHold(bool Function(ReviewUnitView unit) stands) =>
              until(
                () => [viewOf(heads), heldOf(moves).last.view].every(
                  (view) => view.units!.any(
                    (unit) => unit.name == 'S1' && stands(unit),
                  ),
                ),
                what: 'both apps told where S1 stands',
              );

          setUp(() async {
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            for (final (unit, title) in [
              ('S1', 'Write a'),
              ('S2', 'Write b'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(unit, title),
              );
            }
            await world.watchWith(implementer, 'unit S1 is yours');
            await handIn(
              world,
              implementer,
              'S1',
              await world.patchWriting(coordinator, {
                'a.txt': 'a\n',
                'notes.txt': 'first\nS1 round 1\n',
              }),
            );
            await world.watchWith(implementer, 'unit S2 is yours');
            await handIn(
              world,
              implementer,
              'S2',
              await world.patchWriting(coordinator, {'b.txt': 'b\n'}),
            );
            await world.watchWith(reviewer, 'unit S1 to review, round 1');
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
            heads = await following(world, pageId, readsMoves: true);
            moves = await following(
              world,
              pageId,
              readsMoves: true,
              readsViewMoves: true,
            );
          });

          group('when its server-reviewer passes S1,', () {
            setUp(() async {
              await world.units.pass(reviewer.token, 'S1');
              await bothHold((unit) => unit.status == UnitStatus.passed);
            });

            test(
              'then the app that reads the view\'s moves is told where its units stand alone, no file nor commit.',
              () {
                final move = moveWith(
                  (unit) => unit.status == UnitStatus.passed,
                );

                expect(
                  [
                    move.files,
                    move.filesGone,
                    move.commits,
                    move.commitsGone,
                    move.folders,
                    move.pushes,
                  ],
                  [isEmpty, isEmpty, isEmpty, isEmpty, isNull, isNull],
                );
              },
            );

            test(
              'then it holds the view and the state the app on A462 was told.',
              () {
                expect(movedOf(moves), wholeOf(heads));
              },
            );
          });

          group(
            'when Payments passes S1, read by server-reviewer, to go in with the seventh part,',
            () {
              setUp(() async {
                await world.units.passIn(
                  coordinator.token,
                  ['S1'],
                  goesInWith: 'the seventh part',
                  reader: 'server-reviewer',
                );
                await bothHold((unit) => unit.status == UnitStatus.passed);
              });

              test(
                'then both apps have S1 passed, going in with the seventh part (S1031).',
                () {
                  expect(
                    [
                      for (final view in [
                        viewOf(heads),
                        heldOf(moves).last.view,
                      ])
                        for (final unit in view.units!)
                          if (unit.name == 'S1') (unit.status, unit.goesInWith),
                    ],
                    [
                      (UnitStatus.passed, 'the seventh part'),
                      (UnitStatus.passed, 'the seventh part'),
                    ],
                  );
                },
              );
            },
          );

          group(
            'when its server-reviewer gives S1 findings, and its server-implementer hands in its round 2, writing a.txt as before and notes.txt as "first", "S1 round 2",',
            () {
              setUp(() async {
                await world.units.findings(
                  reviewer.token,
                  'S1',
                  'fix: notes.txt:2 — name its round.',
                );
                await world.endTurn(reviewer);
                await world.watchWith(implementer, 'unit S1 findings, round 1');
                await handIn(
                  world,
                  implementer,
                  'S1',
                  await world.patchWriting(coordinator, {
                    'a.txt': 'a\n',
                    'notes.txt': 'first\nS1 round 2\n',
                  }),
                );
                await bothHold((unit) => unit.round == 2);
              });

              test(
                'then the app that reads the view\'s moves is told S1\'s notes.txt and its new commit, its round 1\'s gone, and nothing of its a.txt nor of S2\'s.',
                () {
                  final move = moveWith((unit) => unit.round == 2);

                  expect(
                    [
                      [for (final file in move.files) file.path],
                      [for (final commit in move.commits) commit.folder],
                      move.commitsGone,
                    ],
                    [
                      ['S1/notes.txt'],
                      ['S1'],
                      hasLength(1),
                    ],
                  );
                },
              );

              test(
                'then it holds the view and the state the app on A462 was told.',
                () {
                  expect(movedOf(moves), wholeOf(heads));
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
