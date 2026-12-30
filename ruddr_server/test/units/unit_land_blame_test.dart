import 'dart:io';

import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/packed_patches.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A commit Ruddr's team landed names the units that landed it, their
/// members and their rounds (S199; review.md, Round 4, Blame on the
/// cursor's line and Commits): in a review's commits, and in a line's
/// blame, at a review's head and in Files, read from each entry's commit
/// since S227 (LandEntry.commit), and from a land's one commit before it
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
      'and S80, built by server-implementer, adding the line "S80 round 2" to notes.txt from its round 2, and S81, built by server-implementer too, writing other.txt from its round 1, landed together, each a commit of its own, its files then checked out,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String repository;
        late String notes;
        late String s80;
        late String s81;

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
          await world.units.land(
            coordinator.token,
            [
              'S80',
              'S81',
            ],
            message: 'feat: Add S80\'s line\nfeat: Add S81\'s file',
          );
          await world.units.lands;
          // The land moves the branch and its index; its files are checked
          // out of that index here, as you'd see them.
          await world.git(repository, ['checkout', '--', '.']);
          notes = await world.git(repository, ['rev-parse', 'main']);
          final entries = (await world.landsOf(coordinator)).single.entries!;
          s80 = entries.first.commit!;
          s81 = entries.last.commit!;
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
            'then its commits are the land\'s, S80\'s landed by S80, server-implementer\'s, in round 2, and S81\'s by S81, server-implementer\'s, in round 1.',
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
                    s80,
                    [('S80', 'server-implementer', 2)],
                  ],
                  [
                    s81,
                    [('S81', 'server-implementer', 1)],
                  ],
                ],
              );
            },
          );

          test(
            'when a device follows it, '
            'then each of its commits\' units names the coordinator\'s chat as its team (L364).',
            () async {
              final view =
                  (await world.decisions.reviews.get(pageId).first).view!;

              expect(
                [
                  for (final commit in view.commits)
                    [
                      for (final unit in commit.landed!) unit.coordinatorChatId,
                    ],
                ],
                [
                  [coordinator.chatId],
                  [coordinator.chatId],
                ],
              );
            },
          );

          test(
            'when a device asks for notes.txt\'s blame, '
            'then its line 1 names Notes, landed by none, and its line 2 S80\'s commit, landed by S80, server-implementer\'s, in round 2.',
            () async {
              final blame = await world.decisions.reviews.blame(
                pageId,
                'notes.txt',
              );

              expect(namedIn(blame!), [
                [notes, null],
                [
                  s80,
                  [('S80', 'server-implementer', 2)],
                ],
              ]);
            },
          );
        });

        test(
          'when Files is asked for other.txt\'s blame in the coordinator\'s folder, as it stands, '
          'then its line 1 names S81\'s commit, landed by S81, server-implementer\'s, in round 1.',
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
                s81,
                [('S81', 'server-implementer', 1)],
              ],
            ]);
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, '
      'and S80, built by server-implementer, passed in its round 2, whose land committed its entry, then failed before its own commit was written, '
      'and its row left as it was, the units started again,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String committed;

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
          final repository = world.repositoryOf(coordinator);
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
          committed = await committedNotLanded(
            world,
            sessionBuilder,
            coordinator,
            'S80',
            message: 'feat: Add S80\'s line',
          );
        });

        test(
          'when a device follows the coordinator\'s review of stop, '
          'then its commit in Landed since main names no unit: the land never wrote it landed (S597).',
          () async {
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;

            final view = (await untilDone(
              world.decisions.reviews.get(pageId).first,
              'the review\'s first event',
            )).view!;

            expect(
              [
                for (final commit in view.commits)
                  if (commit.folder == '') [commit.sha, unitsOf(commit.landed)],
              ],
              [
                [committed, null],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, '
      'and S80, built by server-implementer, adding the line "S80 round 2" to notes.txt from its round 2, landed, '
      'and its lands\' entries then out of their index, as a server from before S597 left them, the units started again,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String s80;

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
          final repository = world.repositoryOf(coordinator);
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
          await world.units.land(coordinator.token, [
            'S80',
          ], message: 'feat: Add S80\'s line');
          await world.units.lands;
          await world.git(repository, ['checkout', '--', '.']);
          s80 = (await world.landsOf(
            coordinator,
          )).single.entries!.single.commit!;
          // As a server from before S597 left them (mechanics only).
          await world.restart(
            whileDown: () => LandEntryIndex.db.deleteWhere(
              sessionBuilder.build(),
              where: (t) => t.id.notEquals(null),
            ),
          );
        });

        test(
          'when a device follows the coordinator\'s review of stop, '
          'then its commit is still S80\'s, landed by S80, server-implementer\'s, in round 2 (S597).',
          () async {
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;

            final view = (await untilDone(
              world.decisions.reviews.get(pageId).first,
              'the review\'s first event',
            )).view!;

            expect(
              [
                for (final commit in view.commits)
                  [commit.sha, unitsOf(commit.landed)],
              ],
              [
                [
                  s80,
                  [('S80', 'server-implementer', 2)],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, whose commit "chore: Number the notes" wrote notes.txt\'s 20 numbered lines, '
      'and S80, built by server-implementer, writing notes.txt\'s line 2 over from its round 1, and S81, built by server-implementer too, its line 18 from its round 1, landed as one commit by a land from before S227, as its row keeps them, its files then checked out,',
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
          landed = await landedBefore227(
            world,
            sessionBuilder,
            coordinator,
            ['S80', 'S81'],
            message: 'feat: Write S80\'s and S81\'s lines',
          );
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

        group('and S80\'s and S81\'s patches packed since (S863),', () {
          List<String> patches() => [
            for (final unit in ['S80', 'S81'])
              world.units.files.patchOf(coordinator.chatId, unit, 1),
          ];

          setUp(() async {
            for (final path in patches()) {
              await PackedPatches.pack(
                path,
                before: DateTime.now().add(const Duration(days: 1)),
                least: 0,
              );
            }
          });

          tearDown(() async {
            for (final path in patches()) {
              await PackedPatches.putBack(path);
            }
          });

          test(
            'when a device asks the coordinator\'s review of stop for notes.txt\'s blame, '
            'then its lines 2 and 18 name S80 alone and S81 alone still.',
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
        });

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
      'and S80, built by server-implementer, writing line 2 of both over from its round 1, and S81, built by server-implementer too, their line 18 from its round 1, landed together, each a commit of its own, '
      'and notes.txt then renamed history.txt on stop, and the coordinator\'s review of stop open,',
      () {
        late UnitWorld world;
        late String s80;
        late String s81;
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
          await world.units.land(
            coordinator.token,
            [
              'S80',
              'S81',
            ],
            message: 'feat: Write S80\'s lines\nfeat: Write S81\'s lines',
          );
          await world.units.lands;
          await world.git(repository, ['checkout', '--', '.']);
          final entries = (await world.landsOf(coordinator)).single.entries!;
          s80 = entries.first.commit!;
          s81 = entries.last.commit!;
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
          'then its line 2 names S80\'s commit, landed by S80, and its line 18 S81\'s, landed by S81.',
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
                  s80,
                  [('S80', 'server-implementer', 1)],
                ],
                [
                  s81,
                  [('S81', 'server-implementer', 1)],
                ],
              ],
            );
          },
        );

        test(
          'when a device asks for history.txt\'s blame, '
          'then its line 2 names S80\'s commit, landed by S80, and its line 18 S81\'s, landed by S81, as they wrote notes.txt there.',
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
                  s80,
                  [('S80', 'server-implementer', 1)],
                ],
                [
                  s81,
                  [('S81', 'server-implementer', 1)],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, whose commit "Notes" wrote notes.txt\'s line "first", '
      'and S80, "Ease off the brakes", built by server-implementer, adding the line "S80" to notes.txt from its round 1, landed alone, its files then checked out,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String repository;
        late String s80;

        /// [blame]'s line 2 as the tests read it: its commit's sha, then
        /// each unit that landed it, its name, its title, its member, its
        /// round and whether you landed it.
        List<Object?> secondLineOf(ReviewBlame blame) {
          final commit = blame.commits[blame.lines[1]];
          return [
            commit.sha,
            for (final each in commit.landed ?? const <ReviewLanded>[])
              [each.unit, each.title, each.member, each.round, each.byYou],
          ];
        }

        /// notes.txt's blame as Files gives it in the coordinator's
        /// folder, as it stands.
        Future<ReviewBlame?> notesBlame() async {
          final FilesService files = await world.files();
          final projectId = world.chats.agents
              .chat(coordinator.chatId)!
              .projectId!;
          final file = await files.file(projectId, repository, 'notes.txt');
          return files.blame(projectId, repository, 'notes.txt', file.hash!);
        }

        /// notes.txt's blame as the coordinator's review of stop gives it
        /// to a device.
        Future<ReviewBlame?> reviewedNotesBlame() async {
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          return world.decisions.reviews.blame(pageId, 'notes.txt');
        }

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
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchAdding(coordinator, 'S80'),
            title: 'Ease off the brakes',
          );
          await world.units.land(coordinator.token, [
            'S80',
          ], message: 'fix: Ease off the brakes');
          await world.units.lands;
          await world.git(repository, ['checkout', '--', '.']);
          s80 = (await world.landsOf(
            coordinator,
          )).single.entries!.single.commit!;
        });

        group(
          'and your git email in the coordinator\'s folder the one S80\'s commit names as its author,',
          () {
            setUpAll(() async {
              final author = await world.git(repository, [
                'log',
                '-1',
                '--format=%ae',
                s80,
              ]);
              await world.git(repository, ['config', 'user.email', author]);
            });

            test(
              'when Files is asked for notes.txt\'s blame in the coordinator\'s folder, as it stands, '
              'then its line 2 names S80\'s commit, landed by S80, "Ease off the brakes", server-implementer\'s, in round 1, by you (S374).',
              () async {
                final blame = await notesBlame();

                expect(secondLineOf(blame!), [
                  s80,
                  ['S80', 'Ease off the brakes', 'server-implementer', 1, true],
                ]);
              },
            );

            test(
              'when a device follows the coordinator\'s review of stop, '
              'then its commit is S80\'s, landed by S80, "Ease off the brakes", server-implementer\'s, in round 1, by you (S374).',
              () async {
                final pageId = (await world.decisions.reviews.openForChat(
                  coordinator.chatId,
                )).id!;

                final view =
                    (await world.decisions.reviews.get(pageId).first).view!;

                expect(
                  [
                    for (final commit in view.commits)
                      [
                        commit.sha,
                        for (final each
                            in commit.landed ?? const <ReviewLanded>[])
                          [
                            each.unit,
                            each.title,
                            each.member,
                            each.round,
                            each.byYou,
                          ],
                      ],
                  ],
                  [
                    [
                      s80,
                      [
                        'S80',
                        'Ease off the brakes',
                        'server-implementer',
                        1,
                        true,
                      ],
                    ],
                  ],
                );
              },
            );

            test(
              'when a device asks the coordinator\'s review of stop for notes.txt\'s blame, '
              'then its line 2 names S80\'s commit, landed by S80, "Ease off the brakes", server-implementer\'s, in round 1, by you (S374).',
              () async {
                final blame = await reviewedNotesBlame();

                expect(secondLineOf(blame!), [
                  s80,
                  ['S80', 'Ease off the brakes', 'server-implementer', 1, true],
                ]);
              },
            );
          },
        );

        group(
          'and your git email in the coordinator\'s folder another@example.com, not the one S80\'s commit names,',
          () {
            setUpAll(() async {
              await world.git(repository, [
                'config',
                'user.email',
                'another@example.com',
              ]);
            });

            test(
              'when Files is asked for notes.txt\'s blame in the coordinator\'s folder, as it stands, '
              'then its line 2 names S80\'s commit, landed by S80, "Ease off the brakes", server-implementer\'s, in round 1, not by you (S374).',
              () async {
                final blame = await notesBlame();

                expect(secondLineOf(blame!), [
                  s80,
                  [
                    'S80',
                    'Ease off the brakes',
                    'server-implementer',
                    1,
                    false,
                  ],
                ]);
              },
            );
          },
        );

        group(
          'and your git email in the coordinator\'s folder the one S80\'s commit names as its author, which the folder\'s .mailmap shows as canonical@example.com,',
          () {
            setUpAll(() async {
              final author = await world.git(repository, [
                'log',
                '-1',
                '--format=%ae',
                s80,
              ]);
              await world.git(repository, ['config', 'user.email', author]);
              await File(
                '$repository/.mailmap',
              ).writeAsString('Owner <canonical@example.com> <$author>\n');
            });

            tearDownAll(() => File('$repository/.mailmap').delete());

            test(
              'when Files is asked for notes.txt\'s blame in the coordinator\'s folder, as it stands, '
              'then its line 2 names S80\'s commit, landed by S80, "Ease off the brakes", server-implementer\'s, in round 1, by you (S374).',
              () async {
                final blame = await notesBlame();

                expect(secondLineOf(blame!), [
                  s80,
                  ['S80', 'Ease off the brakes', 'server-implementer', 1, true],
                ]);
              },
            );

            test(
              'when a device asks the coordinator\'s review of stop for notes.txt\'s blame, '
              'then its line 2 names S80\'s commit, landed by S80, "Ease off the brakes", server-implementer\'s, in round 1, by you (S374).',
              () async {
                final blame = await reviewedNotesBlame();

                expect(secondLineOf(blame!), [
                  s80,
                  ['S80', 'Ease off the brakes', 'server-implementer', 1, true],
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, its repository\'s own git email test@example.com, '
      'and S80, "Ease off the brakes", built by server-implementer, adding the line "S80" to notes.txt from its round 1, landed alone, its files then checked out, and main then checked out there, so stop is checked out nowhere,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String s80;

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
          final repository = world.repositoryOf(coordinator);
          await world.git(repository, ['checkout', '-q', '-b', 'stop']);
          await world.git(repository, [
            'config',
            '--local',
            'user.email',
            'test@example.com',
          ]);
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchAdding(coordinator, 'S80'),
            title: 'Ease off the brakes',
          );
          await world.units.land(coordinator.token, [
            'S80',
          ], message: 'fix: Ease off the brakes');
          await world.units.lands;
          await world.git(repository, ['checkout', '--', '.']);
          await world.git(repository, ['checkout', '-q', 'main']);
          s80 = (await world.landsOf(
            coordinator,
          )).single.entries!.single.commit!;
        });

        group(
          'when you open a review of the local branch stop against main, read in the server\'s clone,',
          () {
            late ReviewBlame blame;
            late ReviewView view;

            setUpAll(() async {
              await world.decisions.reviews.openFor(
                coordinator.token,
                null,
                cwd: world.repositoryOf(coordinator),
                branch: 'stop',
                base: 'main',
              );
              final page = await Page.db.findFirstRow(
                sessionBuilder.build(),
                where: (t) =>
                    t.chatId.equals(coordinator.chatId) &
                    t.topic.equals('review-stop'),
              );
              blame = (await world.decisions.reviews.blame(
                page!.id!,
                'notes.txt',
              ))!;
              view = (await untilDone(
                world.decisions.reviews.get(page.id!).first,
                'the read of the review',
              )).view!;
            });

            test(
              'then notes.txt\'s line 2 names S80\'s commit, landed by S80, "Ease off the brakes", by you, as the repository\'s email names you (S374).',
              () {
                final commit = blame.commits[blame.lines[1]];

                expect(
                  [
                    commit.sha,
                    for (final each in commit.landed ?? const <ReviewLanded>[])
                      [each.unit, each.title, each.byYou],
                  ],
                  [
                    s80,
                    ['S80', 'Ease off the brakes', true],
                  ],
                );
              },
            );

            test(
              'then its commit is S80\'s, landed by S80, "Ease off the brakes", by you (S374).',
              () {
                expect(
                  [
                    for (final commit in view.commits)
                      [
                        commit.sha,
                        for (final each
                            in commit.landed ?? const <ReviewLanded>[])
                          [each.unit, each.title, each.byYou],
                      ],
                  ],
                  [
                    [
                      s80,
                      ['S80', 'Ease off the brakes', true],
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    /// [path]'s blame as Files reads it in [coordinator]'s folder, as it
    /// stands.
    Future<ReviewBlame> filesBlameOf(
      UnitWorld world,
      Teammate coordinator,
      String path,
    ) async {
      final FilesService files = await world.files();
      final projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
      final repository = world.repositoryOf(coordinator);
      final file = await files.file(projectId, repository, path);
      return (await files.blame(projectId, repository, path, file.hash!))!;
    }

    /// Lands S80, built by server-implementer, writing other.txt from its
    /// round 1, on [coordinator]'s branch "stop" over main, its files then
    /// checked out; returns its commit.
    Future<String> landOnStop(UnitWorld world, Teammate coordinator) async {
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
      await world.git(repository, ['checkout', '-q', '-b', 'stop']);
      await File(
        world.teamYaml,
      ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
      await world.passedWith(
        coordinator,
        implementer,
        reviewer,
        'S80',
        await world.patchWriting(coordinator, {'other.txt': 'S80\n'}),
      );
      await world.units.land(coordinator.token, [
        'S80',
      ], message: 'feat: Add S80\'s file');
      await world.units.lands;
      await world.git(repository, ['checkout', '--', '.']);
      return (await world.landsOf(coordinator)).single.entries!.single.commit!;
    }

    group(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, whose commit "Notes" wrote notes.txt\'s line "first", '
      'and S80, built by server-implementer, writing other.txt from its round 1, landed on stop, its files then checked out,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String s80;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          s80 = await landOnStop(world, coordinator);
        });

        group(
          'when Files is asked for other.txt\'s and notes.txt\'s blame in the coordinator\'s folder, as they stand,',
          () {
            late ReviewBlame other;
            late ReviewBlame notes;

            setUpAll(() async {
              other = await filesBlameOf(world, coordinator, 'other.txt');
              notes = await filesBlameOf(world, coordinator, 'notes.txt');
            });

            test(
              'then other.txt\'s line 1, S80\'s commit, names the coordinator\'s chat as S80\'s team, and its team\'s review holds it, stop holding it beyond main (L364).',
              () {
                final commit = other.commits[other.lines.single];
                expect(
                  [
                    commit.sha,
                    [for (final unit in commit.landed!) unit.coordinatorChatId],
                    commit.held,
                  ],
                  [
                    s80,
                    [coordinator.chatId],
                    true,
                  ],
                );
              },
            );

            test(
              'then notes.txt\'s line 1, Notes, a commit no unit landed, names no team, and no hold is read for it (L364).',
              () {
                final commit = notes.commits[notes.lines.single];
                expect(
                  (
                    subject: commit.subject,
                    landed: commit.landed,
                    held: commit.held,
                  ),
                  (subject: 'Notes', landed: null, held: null),
                );
              },
            );
          },
        );
      },
    );

    test(
      'Given a team whose project app lands on the branch "stop", its coordinator\'s folder on stop over main, '
      'and S80, built by server-implementer, writing other.txt from its round 1, landed on stop, its files then checked out, '
      'and main then fast-forwarded to stop, '
      'when Files is asked for other.txt\'s blame in the coordinator\'s folder, as it stands, '
      'then its line 1, S80\'s commit, still names the coordinator\'s chat as S80\'s team, and its team\'s review no longer holds it (L364).',
      () async {
        final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
        final coordinator = await world.coordinator();
        final s80 = await landOnStop(world, coordinator);
        await world.git(world.repositoryOf(coordinator), [
          'branch',
          '-f',
          'main',
          'stop',
        ]);

        final blame = await filesBlameOf(world, coordinator, 'other.txt');

        final commit = blame.commits[blame.lines.single];
        expect(
          [
            commit.sha,
            [for (final unit in commit.landed!) unit.coordinatorChatId],
            commit.held,
          ],
          [
            s80,
            [coordinator.chatId],
            false,
          ],
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Lands [coordinator]'s passed units [names] as a land from before S227
/// did, its row as that land kept it: their round's patches applied in
/// [coordinator]'s folder as one commit with [message] on its branch, and
/// a row naming them and that commit alone, written while the units are
/// down, as such a land's row is there when a server of now starts
/// (mechanics only). Returns the commit.
Future<String> landedBefore227(
  UnitWorld world,
  TestSessionBuilder sessionBuilder,
  Teammate coordinator,
  List<String> names, {
  required String message,
}) async {
  final repository = world.repositoryOf(coordinator);
  final units = [
    for (final name in names) await world.unitOf(coordinator, name),
  ];
  final patches = [
    for (final unit in units)
      '${world.directory}/units/${coordinator.chatId}/'
          '${unit.name}.r${unit.round}.patch',
  ];
  for (final patch in patches) {
    await world.git(repository, ['apply', '--index', patch]);
  }
  await world.git(repository, ['commit', '-q', '-m', message]);
  final commit = await world.git(repository, ['rev-parse', 'HEAD']);
  final branch = await world.git(repository, ['branch', '--show-current']);
  final row = UnitLand(
    key: 'b227b227b227b227',
    coordinatorChatId: coordinator.chatId,
    units: [for (final unit in units) unit.id!],
    patches: patches,
    shas: [for (final unit in units) unit.patchSha!],
    message: message,
    checks: const [],
    place: LandPlace(
      project: 'app',
      folder: repository,
      branch: branch,
      push: const [],
    ),
    phase: LandPhase.landed,
    queuedAt: DateTime.now().toUtc(),
    endedAt: DateTime.now().toUtc(),
    commit: commit,
  );
  await world.restart(
    whileDown: () => UnitLand.db.insertRow(sessionBuilder.build(), row),
  );
  return commit;
}

/// Commits [coordinator]'s passed unit [name]'s round's patch in
/// [coordinator]'s folder with [message] on its branch, as a land does its
/// entry, and writes that land's row as it left it once it failed before
/// its own commit was written: its entry's commit there, the land's none,
/// written while the units are down (mechanics only). Returns the commit.
Future<String> committedNotLanded(
  UnitWorld world,
  TestSessionBuilder sessionBuilder,
  Teammate coordinator,
  String name, {
  required String message,
}) async {
  final repository = world.repositoryOf(coordinator);
  final unit = await world.unitOf(coordinator, name);
  final patch =
      '${world.directory}/units/${coordinator.chatId}/'
      '${unit.name}.r${unit.round}.patch';
  await world.git(repository, ['apply', '--index', patch]);
  await world.git(repository, ['commit', '-q', '-m', message]);
  final commit = await world.git(repository, ['rev-parse', 'HEAD']);
  final branch = await world.git(repository, ['branch', '--show-current']);
  final at = DateTime.now().toUtc();
  final row = UnitLand(
    key: 'f597f597f597f597',
    coordinatorChatId: coordinator.chatId,
    units: [unit.id!],
    patches: [patch],
    shas: [unit.patchSha!],
    message: message,
    entries: [
      LandEntry(
        unit: unit.id,
        patch: patch,
        sha: unit.patchSha!,
        message: message,
        flags: const [],
        readyAt: at,
        commit: commit,
      ),
    ],
    checks: const [],
    place: LandPlace(
      project: 'app',
      folder: repository,
      branch: branch,
      push: const [],
    ),
    phase: LandPhase.failed,
    queuedAt: at,
    endedAt: at,
  );
  await world.restart(
    whileDown: () => UnitLand.db.insertRow(sessionBuilder.build(), row),
  );
  return commit;
}
