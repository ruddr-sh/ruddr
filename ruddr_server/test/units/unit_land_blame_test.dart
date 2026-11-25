import 'dart:io';

import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A commit Ruddr's team landed names the units that landed it, their
/// members and their rounds (S199; review.md, Round 4, Blame on the
/// cursor's line and Commits): in a review's commits, and in a line's
/// blame, at a review's head and in Files, read from the land's commit
/// (UnitLand.commit).
void main() {
  withServerpod('A landed unit in blame', (sessionBuilder, _) {
    /// [landed] as the tests read them: each unit's name, member and
    /// round.
    List<(String, String, int)>? unitsOf(List<ReviewLanded>? landed) =>
        landed == null
        ? null
        : [for (final each in landed) (each.unit, each.member, each.round)];

    /// [blame]'s lines as the tests read them: each one's commit's sha,
    /// then the units that landed it ([unitsOf]).
    List<List<Object?>> namedIn(ReviewBlame blame) => [
      for (final place in blame.lines)
        [blame.commits[place].sha, unitsOf(blame.commits[place].landed)],
    ];

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, whose commit "Notes" wrote notes.txt\'s line "first", '
      'and S80, built by server-implementer, adding the line "S80 round 2" to notes.txt from its round 2, and S81, built by server-implementer too, writing other.txt from its round 1, landed as one commit, its files then checked out,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String repository;
        late String notes;
        late String landed;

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
          repository = world.repositoryOf(coordinator);
          await world.git(repository, ['checkout', '-q', '-b', 'stop']);
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
          await world.inReview(
            coordinator,
            implementer,
            reviewer,
            'S80',
            round: 2,
          );
          await world.units.pass(reviewer.token, 'S80');
          await world.endTurn(reviewer);
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S81',
            await world.patchWriting(coordinator, {'other.txt': 'S81\n'}),
          );
          await world.units.land(coordinator.token, [
            'S80',
            'S81',
          ], message: 'feat: Add S80\'s line and S81\'s file');
          await world.units.lands;
          // The land moves the branch and its index; its files are checked
          // out of that index here, as you'd see them.
          await world.git(repository, ['checkout', '--', '.']);
          notes = await world.git(repository, ['rev-parse', 'main']);
          landed = (await world.landsOf(coordinator)).single.commit!;
        });

        group('and the coordinator\'s review of stop open,', () {
          late int pageId;

          setUpAll(() async {
            pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
          });

          test(
            'when a device follows it, '
            'then its one commit is the land\'s, landed by S80, server-implementer\'s, in round 2, and S81, server-implementer\'s, in round 1.',
            () async {
              final view =
                  (await world.decisions.reviews.get(pageId).first).view!;

              expect(
                [
                  for (final commit in view.commits)
                    [commit.sha, unitsOf(commit.landed)],
                ],
                [
                  [
                    landed,
                    [
                      ('S80', 'server-implementer', 2),
                      ('S81', 'server-implementer', 1),
                    ],
                  ],
                ],
              );
            },
          );

          test(
            'when a device asks for notes.txt\'s blame, '
            'then its line 1 names Notes, landed by none, and its line 2 the land\'s commit, landed by S80 alone, server-implementer\'s, in round 2, as S81\'s patch left notes.txt alone.',
            () async {
              final blame = await world.decisions.reviews.blame(
                pageId,
                'notes.txt',
              );

              expect(namedIn(blame!), [
                [notes, null],
                [
                  landed,
                  [('S80', 'server-implementer', 2)],
                ],
              ]);
            },
          );
        });

        test(
          'when Files is asked for other.txt\'s blame in the coordinator\'s folder, as it stands, '
          'then its line 1 names the land\'s commit, landed by S81 alone, server-implementer\'s, in round 1.',
          () async {
            final FilesService files = await world.files();
            final projectId = world.chats.agents
                .chat(coordinator.chatId)!
                .projectId!;
            final file = await files.file(projectId, repository, 'other.txt');
            final blame = await files.blame(
              projectId,
              repository,
              'other.txt',
              file.hash!,
            );

            expect(namedIn(blame!), [
              [
                landed,
                [('S81', 'server-implementer', 1)],
              ],
            ]);
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, whose commit "chore: Number the notes" wrote notes.txt\'s 20 numbered lines, '
      'and S80, built by server-implementer, writing notes.txt\'s line 2 over from its round 1, and S81, built by server-implementer too, its line 18 from its round 1, landed as one commit, its files then checked out,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String repository;
        late String landed;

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
          repository = world.repositoryOf(coordinator);
          await commitChanges(
            repository,
            'chore: Number the notes',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'notes.txt': numberedLines(20)},
          );
          await world.git(repository, ['checkout', '-q', '-b', 'stop']);
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchWriting(coordinator, {
              'notes.txt': numberedLines(20, replaced: {2: 'S80 line'}),
            }),
          );
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S81',
            await world.patchWriting(coordinator, {
              'notes.txt': numberedLines(20, replaced: {18: 'S81 line'}),
            }),
          );
          await world.units.land(coordinator.token, [
            'S80',
            'S81',
          ], message: 'feat: Write S80\'s and S81\'s lines');
          await world.units.lands;
          await world.git(repository, ['checkout', '--', '.']);
          landed = (await world.landsOf(coordinator)).single.commit!;
        });

        test(
          'when a device asks the coordinator\'s review of stop for notes.txt\'s blame, '
          'then its line 2 names the land\'s commit, landed by S80 alone, and its line 18 the same commit, landed by S81 alone.',
          () async {
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
            final blame = await world.decisions.reviews.blame(
              pageId,
              'notes.txt',
            );

            final lines = namedIn(blame!);
            expect(
              [lines[1], lines[17]],
              [
                [
                  landed,
                  [('S80', 'server-implementer', 1)],
                ],
                [
                  landed,
                  [('S81', 'server-implementer', 1)],
                ],
              ],
            );
          },
        );

        test(
          'when Files is asked for notes.txt\'s blame in the coordinator\'s folder, as it stands, '
          'then its line 2 names the land\'s commit, landed by S80 alone, and its line 18 the same commit, landed by S81 alone.',
          () async {
            final FilesService files = await world.files();
            final projectId = world.chats.agents
                .chat(coordinator.chatId)!
                .projectId!;
            final file = await files.file(projectId, repository, 'notes.txt');
            final blame = await files.blame(
              projectId,
              repository,
              'notes.txt',
              file.hash!,
            );

            final lines = namedIn(blame!);
            expect(
              [lines[1], lines[17]],
              [
                [
                  landed,
                  [('S80', 'server-implementer', 1)],
                ],
                [
                  landed,
                  [('S81', 'server-implementer', 1)],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, whose commit "chore: Number the notes" wrote 20 numbered lines in "road map.txt" and in notes.txt, '
      'and S80, built by server-implementer, writing line 2 of both over from its round 1, and S81, built by server-implementer too, their line 18 from its round 1, landed as one commit, '
      'and notes.txt then renamed history.txt on stop, and the coordinator\'s review of stop open,',
      () {
        late UnitWorld world;
        late String landed;
        late int pageId;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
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
          final repository = world.repositoryOf(coordinator);
          await commitChanges(
            repository,
            'chore: Number the notes',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {
              'road map.txt': numberedLines(20),
              'notes.txt': numberedLines(20),
            },
          );
          await world.git(repository, ['checkout', '-q', '-b', 'stop']);
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
          final second = numberedLines(20, replaced: {2: 'S80 line'});
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchWriting(coordinator, {
              'road map.txt': second,
              'notes.txt': second,
            }),
          );
          final eighteenth = numberedLines(20, replaced: {18: 'S81 line'});
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S81',
            await world.patchWriting(coordinator, {
              'road map.txt': eighteenth,
              'notes.txt': eighteenth,
            }),
          );
          await world.units.land(coordinator.token, [
            'S80',
            'S81',
          ], message: 'feat: Write S80\'s and S81\'s lines');
          await world.units.lands;
          await world.git(repository, ['checkout', '--', '.']);
          landed = (await world.landsOf(coordinator)).single.commit!;
          await commitChanges(
            repository,
            'chore: Call the notes history',
            branch: 'stop',
            at: '2026-11-25T09:00:00Z',
            moves: {'notes.txt': 'history.txt'},
          );
          pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
        });

        test(
          'when a device asks for "road map.txt"\'s blame, '
          'then its line 2 names the land\'s commit, landed by S80 alone, and its line 18 the same commit, landed by S81 alone.',
          () async {
            final blame = await world.decisions.reviews.blame(
              pageId,
              'road map.txt',
            );

            final lines = namedIn(blame!);
            expect(
              [lines[1], lines[17]],
              [
                [
                  landed,
                  [('S80', 'server-implementer', 1)],
                ],
                [
                  landed,
                  [('S81', 'server-implementer', 1)],
                ],
              ],
            );
          },
        );

        test(
          'when a device asks for history.txt\'s blame, '
          'then its line 2 names the land\'s commit, landed by S80 alone, and its line 18 the same commit, landed by S81 alone, as they wrote notes.txt there.',
          () async {
            final blame = await world.decisions.reviews.blame(
              pageId,
              'history.txt',
            );

            final lines = namedIn(blame!);
            expect(
              [lines[1], lines[17]],
              [
                [
                  landed,
                  [('S80', 'server-implementer', 1)],
                ],
                [
                  landed,
                  [('S81', 'server-implementer', 1)],
                ],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
