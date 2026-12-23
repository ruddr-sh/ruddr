import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/landed_units.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// What landed of a review's commits is asked once a read, for all its
/// folders' commits at once, never once a folder (S597;
/// docs/probes/s597-slow-calls.md, The design, step 1): each folder's
/// commits name the units of Ruddr's team that landed them, as Units tell
/// them, here a stand-in for them.
void main() {
  withServerpod(
    'What landed in a review of two folders',
    (sessionBuilder, _) {
      DateTime at(int hour, int minute) =>
          DateTime.utc(2026, 11, 15, hour, minute);

      group(
        'Given a coordinator in "app" on the branch "picker", whose agent committed lib/picker.dart there as "feat: Draw the picker", '
        'and made the worktree app-sled beside it on the branch "sled" and committed lib/sled.dart there as "feat: Steer the sled", '
        'and the first commit landed by S80, server-implementer\'s round 2, and the second by S81, app-implementer\'s round 1,',
        () {
          late LandedUnits units;
          late DecisionWorld world;
          late Teammate first;
          late String draw;
          late String steer;

          setUpAll(() async {
            final repository = await gitRepository(name: 'app');
            final sled = '${Directory(repository).parent.path}/app-sled';
            draw = await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sled',
              sled,
              'main',
            ]);
            steer = await commitChanges(
              sled,
              'feat: Steer the sled',
              branch: 'sled',
              at: '2026-11-15T09:30:00Z',
              files: {'lib/sled.dart': numberedLines(2)},
            );
            units = LandedUnits({
              draw: [
                landedUnit(
                  'S80',
                  title: 'Draw the picker',
                  member: 'server-implementer',
                  round: 2,
                ),
              ],
              steer: [
                landedUnit(
                  'S81',
                  title: 'Steer the sled',
                  member: 'app-implementer',
                  round: 1,
                ),
              ],
            });
            world = await DecisionWorld.start(sessionBuilder, teamUnits: units);
            first = await world.coordinatorInRepository(repository);
            await world.recordFor(first, [
              claudeWrite(
                '$repository/lib/picker.dart',
                cwd: repository,
                at: at(8, 50),
              ),
              claudeCommand(
                'git worktree add -b sled ../app-sled main',
                cwd: repository,
                at: at(9, 10),
              ),
              claudeWrite(
                '$sled/lib/sled.dart',
                cwd: repository,
                at: at(9, 20),
              ),
            ], session: 'work-sled');
          });

          group('when its agent opens its review and the app reads it,', () {
            late ReviewView view;
            late List<Set<String>> asked;

            setUpAll(() async {
              await world.reviews.openFor(first.token, null);
              final pageId = (await world.pageRowsOf(
                first,
              )).singleWhere((page) => page.topic == 'review-picker').id!;
              view = (await world.reviewViewing(pageId)).first.view!;
              asked = [...units.asked];
            });

            test(
              'then each folder\'s commit names the unit that landed it, its member and its round.',
              () {
                expect(
                  [
                    for (final commit in view.commits)
                      [
                        commit.folder,
                        commit.sha,
                        for (final landed
                            in commit.landed ?? const <ReviewLanded>[])
                          (landed.unit, landed.member, landed.round),
                      ],
                  ],
                  [
                    ['', draw, ('S80', 'server-implementer', 2)],
                    ['../app-sled', steer, ('S81', 'app-implementer', 1)],
                  ],
                );
              },
            );

            test(
              'then what landed is asked once a read, each time for both folders\' commits.',
              () {
                expect(
                  asked,
                  allOf(
                    isNotEmpty,
                    everyElement(equals({draw, steer})),
                  ),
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
