import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show HeldGit;
import '../roles/support/held_role_read.dart';
import '../support/executables.dart' show writeExecutable;
import '../team/support/team_support.dart';
import 'support/land_teams.dart';
import 'support/unit_world.dart';

/// The rest of S599's rule (S613): the units' lock holds what's in memory
/// and its one write, never a file, git or a role's read. A land's end
/// reads its members' roles before its last lock and removes its review
/// worktree after it, and reads no brief: each one's decisions are kept as
/// it's added, and read again as the units start. A drop reads its
/// members' roles before its lock and removes what it made after it. A
/// chat's delete removes its lands' worktrees and its folders after it. A
/// land's row takes each of its values bound, a NUL among them.
void main() {
  withServerpod(
    'The units\' lock beside a file, git and a role\'s read',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and S82 queued for its implementer after S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: 'projects:\n  app:\n    branch: main\n',
            );
            coordinator = team.coordinator;
            implementer = team.implementer;
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              afterLand: 'S80',
              brief: briefOf('S82', 'Next'),
            );
          });

          group(
            'when S80 lands, the read of its implementer\'s role held, and the coordinator adds S83, held, as it\'s held, then the read goes on,',
            () {
              late String added;
              late String commit;
              late List<String> handOff;

              setUpAll(() async {
                final read = HeldRoleRead()
                  ..arm('${world.roles}/implementer.md');
                try {
                  await read.run(
                    () => world.units.land(coordinator.token, [
                      'S80',
                    ], message: 'feat: Add S80'),
                  );
                  await until(
                    () => read.reached,
                    what: 'S80\'s land reading its implementer\'s role',
                  );
                  added = await world.units
                      .add(
                        coordinator.token,
                        member: 'server-implementer',
                        brief: briefOf('S83', 'Beside'),
                        hold: true,
                      )
                      .timeout(hangAfter);
                } finally {
                  read.release();
                }
                await world.units.lands;
                commit = (await world.git(world.repositoryOf(coordinator), [
                  'rev-parse',
                  'main',
                ])).substring(0, 7);
                handOff = await world.watchWith(
                  implementer,
                  'unit S82 is yours',
                );
              });

              test(
                'then S83 is added while the read is held (S613).',
                () {
                  expect(added, 'S83 · held for server-implementer · 2nd');
                },
              );

              test(
                'then S82\'s hand-off carries S80\'s line first, then its own (S613; L228).',
                () {
                  expect(handOff, [
                    'S80 landed as $commit: remove the trees and copies you '
                        'made for it, keeping what you still need.',
                    'unit S82 is yours: Next · ruddr unit next',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its reviews\' git holding the removal of S80\'s review worktree, and S80 passed in round 1,',
        () {
          late UnitWorld world;
          late HeldGit git;
          late Teammate coordinator;
          late String review;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              reviewGit: git.git,
              reviewGitEnvironment: git.environment,
            );
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: 'projects:\n  app:\n    branch: main\n',
            );
            coordinator = team.coordinator;
            review = '${world.repositoryOf(coordinator)}/.ruddr/review-s80';
            await git.holdLast(review);
          });

          group(
            'when S80 lands, and the coordinator adds S83, held, as the removal is held, then the removal goes on,',
            () {
              late String added;
              late TeamUnit landed;

              setUpAll(() async {
                try {
                  await world.units.land(coordinator.token, [
                    'S80',
                  ], message: 'feat: Add S80');
                  await until(
                    () => git.held,
                    what: 'S80\'s review worktree\'s removal',
                  );
                  added = await world.units
                      .add(
                        coordinator.token,
                        member: 'server-implementer',
                        brief: briefOf('S83', 'Beside'),
                        hold: true,
                      )
                      .timeout(hangAfter);
                } finally {
                  await git.release();
                }
                await world.units.lands;
                await until(
                  () => !Directory(review).existsSync(),
                  what: 'S80\'s review worktree gone',
                );
                landed = await world.unitOf(coordinator, 'S80');
              });

              test(
                'then S83 is added while the removal is held (S613).',
                () {
                  expect(added, 'S83 · held for server-implementer · 1st');
                },
              );

              test('then S80 is landed (S613).', () {
                expect(landed.status, UnitStatus.landed);
              });
            },
          );
        },
      );

      group(
        'Given a team whose S80 its reviewer holds for its round 1 review, S81 done and waiting for that reviewer, and the reviewer at work on a message,',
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
              'S80',
              round: 1,
            );
            await world.endTurn(reviewer);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After'),
            );
            await world.watchWith(implementer, 'unit S81 is yours');
            await world.units.done(
              implementer.token,
              'S81',
              await world.patchAdding(coordinator, 'S81 round 1'),
              '',
            );
            await world.endTurn(implementer);
            // At work, so no hand of S81's review reads its role as the
            // drop does.
            await world.chats.team.send(
              coordinator.token,
              'server-reviewer',
              'Look at S78 first',
            );
            await until(
              () => world.typedInto(reviewer).contains('Look at S78 first'),
              what: 'the reviewer typed its message',
            );
          });

          group(
            'when the coordinator drops S80, the drop\'s read of its reviewer\'s role held, and adds S83, held, as it\'s held, then the read goes on and the reviewer rests,',
            () {
              late String added;
              late String dropped;
              late List<String> review;

              setUpAll(() async {
                final read = HeldRoleRead()..arm('${world.roles}/reviewer.md');
                final Future<String> drop;
                try {
                  drop = read.run(
                    () => world.units.drop(coordinator.token, 'S80'),
                  );
                  await until(
                    () => read.reached,
                    what: 'S80\'s drop reading its reviewer\'s role',
                  );
                  added = await world.units
                      .add(
                        coordinator.token,
                        member: 'server-implementer',
                        brief: briefOf('S83', 'Beside'),
                        hold: true,
                      )
                      .timeout(hangAfter);
                } finally {
                  read.release();
                }
                dropped = await drop.timeout(hangAfter);
                await world.endTurn(reviewer);
                review = await world.watchWith(
                  reviewer,
                  'unit S81 to review',
                );
              });

              test(
                'then S83 is added while the read is held (S613).',
                () {
                  expect(added, 'S83 · held for server-implementer · 1st');
                },
              );

              test('then S80 is dropped (S613).', () {
                expect(dropped, 'S80 · dropped');
              });

              test(
                'then S81\'s review carries S80\'s line first, then its own (S613; L228).',
                () {
                  expect(review, [
                    'S80 was dropped: remove the trees and copies you made '
                        'for it, keeping what you still need.',
                    'unit S81 to review, round 1, from server-implementer · '
                        'ruddr unit next',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose reviews\' git holds the removal of S80\'s review worktree, and S80 its reviewer holds for its round 1 review,',
        () {
          late UnitWorld world;
          late HeldGit git;
          late Teammate coordinator;
          late String review;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              reviewGit: git.git,
              reviewGitEnvironment: git.environment,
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
            review = '${world.repositoryOf(coordinator)}/.ruddr/review-s80';
            await git.holdLast(review);
          });

          group(
            'when the coordinator drops S80, and adds S83, held, as the removal is held, then the removal goes on,',
            () {
              late String added;
              late String dropped;

              setUpAll(() async {
                final Future<String> drop;
                try {
                  drop = world.units.drop(coordinator.token, 'S80');
                  await until(
                    () => git.held,
                    what: 'S80\'s review worktree\'s removal',
                  );
                  added = await world.units
                      .add(
                        coordinator.token,
                        member: 'server-implementer',
                        brief: briefOf('S83', 'Beside'),
                        hold: true,
                      )
                      .timeout(hangAfter);
                } finally {
                  await git.release();
                }
                dropped = await drop.timeout(hangAfter);
              });

              test(
                'then S83 is added while the removal is held (S613).',
                () {
                  expect(added, 'S83 · held for server-implementer · 1st');
                },
              );

              test(
                'then S80 is dropped, its review worktree gone (S613).',
                () {
                  expect(
                    (dropped, Directory(review).existsSync()),
                    (
                      'S80 · dropped',
                      false,
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given two teams, the first with S80 passed in round 1 and its land failed on its check, its land\'s worktree kept, and its reviews\' git holding that worktree\'s removal,',
        () {
          late UnitWorld world;
          late HeldGit git;
          late Teammate first;
          late Teammate second;
          late String worktree;
          late String folder;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              reviewGit: git.git,
              reviewGitEnvironment: git.environment,
            );
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  'projects:\n  app:\n    branch: main\n'
                  '    check: echo "two tests fail"; exit 3\n',
            );
            first = team.coordinator;
            await world.units.land(first.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            await world.lineIn(first, 'unit S80 went back');
            worktree = [
              for (final entry in Directory(
                '${world.repositoryOf(first)}/.ruddr',
              ).listSync())
                if (entry is Directory &&
                    entry.path.split('/').last.startsWith('land_'))
                  entry.path,
            ].single;
            folder = '${world.directory}/units/${first.chatId}';
            await git.holdLast(worktree);
            second = await world.coordinator();
            await world.member(
              second,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(second, 'reviewer', name: 'server-reviewer');
          });

          group(
            'when you delete the first team\'s coordinator, and the second\'s adds S90, held, as the removal is held, then the removal goes on,',
            () {
              late String added;

              setUpAll(() async {
                final Future<void> deleted;
                try {
                  deleted = world.delete(first);
                  await until(
                    () => git.held,
                    what: 'the failed land\'s worktree\'s removal',
                  );
                  added = await world.units
                      .add(
                        second.token,
                        member: 'server-implementer',
                        brief: briefOf('S90', 'Elsewhere'),
                        hold: true,
                      )
                      .timeout(hangAfter);
                } finally {
                  await git.release();
                }
                await deleted.timeout(hangAfter);
              });

              test(
                'then the second team\'s S90 is added while the removal is held (S613).',
                () {
                  expect(added, 'S90 · held for server-implementer · 1st');
                },
              );

              test(
                'then the failed land\'s worktree and the first team\'s units\' folder are gone (S613).',
                () {
                  expect(
                    (
                      Directory(worktree).existsSync(),
                      Directory(folder).existsSync(),
                    ),
                    (false, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its repository\'s pre-commit hook refusing a land\'s commit in words that hold a NUL, and S80 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: 'projects:\n  app:\n    branch: main\n',
            );
            coordinator = team.coordinator;
            writeExecutable(
              '${world.repositoryOf(coordinator)}/.git/hooks/pre-commit',
              '#!/bin/sh\n'
                  'case "\$PWD" in */.ruddr/land_*)\n'
                  '  printf "refused\\000here\\n" >&2\n'
                  '  exit 1\n'
                  ';; esac\n',
            );
          });

          test(
            'when S80 lands, then it keeps the hook\'s words, its NUL with them, as why its land failed (S613).',
            () async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;

              expect(
                (await world.unitOf(coordinator, 'S80')).landFailed,
                'not landed: the commit failed: refused\u0000here',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s page misses with misses/p1 settled on A, S80 passed, its brief naming (misses/p1 A), its team on main, and the server started again,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await _teamWithPage(world, 'misses');
            coordinator = team.coordinator;
            await _passedNaming(world, team, 'S80', 'misses/p1 A');
            await world.restart();
          });

          test(
            'when S80 lands, then it tells that page misses\'s drawings wait for their audit, as the start read S80\'s brief (S613).',
            () async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;

              expect(
                [
                  for (final line in await world.wakesOf(coordinator))
                    if (line.startsWith('page ')) line,
                ],
                [
                  "page misses's units have all landed, S80 the last, "
                      'building misses/p1: its drawings wait for their audit, '
                      'each chosen state against its capture · '
                      'design/misses.html',
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s page misses with misses/p1 settled on A, S80 passed and S81 held, each brief naming (misses/p1 A), its team on main, and the server started again,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await _teamWithPage(world, 'misses');
            coordinator = team.coordinator;
            implementer = team.implementer;
            await _passedNaming(world, team, 'S80', 'misses/p1 A');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'Held', body: 'Its next (misses/p1 A).'),
              hold: true,
            );
            await world.restart();
          });

          test(
            'when S80 lands, then it tells nothing of the page, as the start read S81\'s brief (S613).',
            () async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;
              await world.lineIn(implementer, 'S80 landed as');

              expect([
                for (final line in await world.wakesOf(coordinator))
                  if (line.startsWith('page ')) line,
              ], isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A coordinator, its server-implementer and its server-reviewer, its team
/// on main with a check that passes, and its page [topic],
/// `design/[topic].html`, with one decision, `[topic]/p1`, settled on A
/// (mechanics only).
Future<({Teammate coordinator, Teammate implementer, Teammate reviewer})>
_teamWithPage(UnitWorld world, String topic) async {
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
  await File(world.teamYaml).writeAsString(
    "$quietTeam\nprojects:\n  app:\n    branch: main\n    check: 'true'\n",
  );
  final repository = world.repositoryOf(coordinator);
  await Directory('$repository/design').create();
  await File(
    '$repository/design/$topic.html',
  ).writeAsString('<title>$topic</title><p id="checks">Checks</p>\n');
  await world.decisions.pages.open(
    coordinator.token,
    file: '$repository/design/$topic.html',
    topic: topic,
  );
  await world.decisions.open(
    coordinator.token,
    topic: topic,
    pageOn: '#checks',
    kind: DecisionKind.one,
    waits: true,
    markdown:
        '# Which checks catch a miss?\n'
        'Ruddr checks what it can.\n'
        '## A. All of them {rec}\n'
        'Each in its place.\n'
        '## B. None\n'
        'The owner checks.',
  );
  final projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
  await world.decisions.answer(
    world.decisions.decisionIn(projectId, '$topic/p1')!.id!,
    version: 1,
    options: ['A'],
  );
  await world.decisions.settle(coordinator.token, '$topic/p1', ['A']);
  return (
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
  );
}

/// [team]'s unit [name] passed in round 1, its brief naming the decision
/// [code] by its code (mechanics only).
Future<void> _passedNaming(
  UnitWorld world,
  ({Teammate coordinator, Teammate implementer, Teammate reviewer}) team,
  String name,
  String code,
) async {
  final (:coordinator, :implementer, :reviewer) = team;
  await world.passedWith(
    coordinator,
    implementer,
    reviewer,
    name,
    await world.patchWriting(coordinator, {
      '${name.toLowerCase()}.txt': '$name\n',
    }),
    brief: briefOf(name, 'Reviewed', body: 'Its check ($code).'),
  );
}
