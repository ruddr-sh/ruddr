import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A team on its own branch (S134; team/p12 A): `team.yaml`'s
/// `projects: <name>: teams: <coordinator>: {branch, worktree, …}`, by the
/// coordinator's chat's name, has that team's units checked at its
/// worktree's HEAD and landed on its branch, the project's branch, index,
/// push and after-land script left alone. Every other team of the project
/// lands as it did. A team on the project's branch in another worktree,
/// and a worktree not on its branch, are refused with the reason.
void main() {
  withServerpod(
    'A team on its own branch',
    (sessionBuilder, _) {
      /// The worktree [name] beside [repository], on [branch], a branch
      /// from main, whose one commit, [message], writes [notes] as
      /// notes.txt; returns its path.
      Future<String> worktreeWith(
        UnitWorld world,
        String repository, {
        required String name,
        required String branch,
        required String message,
        required String notes,
      }) async {
        final worktree = '${Directory(repository).parent.path}/$name';
        await world.git(repository, [
          'worktree',
          'add',
          '-q',
          '-b',
          branch,
          worktree,
          'main',
        ]);
        await File('$worktree/notes.txt').writeAsString(notes);
        await world.git(worktree, ['commit', '-q', '-am', message]);
        return worktree;
      }

      group(
        'Given a project app landing on main, pushed to its remote, checked that notes.txt holds S134\'s line, with an after-land script that notes what it\'s handed; '
        'its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud, whose commit adds "cloud" to notes.txt; '
        'staged.txt staged in app; and S134 given to Payments\'s server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String repository;
          late String cloud;
          late String remote;
          late String scripts;
          late String cloudBefore;
          late String mainBefore;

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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            repository = world.repositoryOf(coordinator);
            remote = await world.remoteOf(coordinator);
            cloud = await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await File('$repository/staged.txt').writeAsString('staged\n');
            await world.git(repository, ['add', 'staged.txt']);
            scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" > $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    check: grep -q "S134 round 1" notes.txt
    after: sh $scripts/after.sh
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            cloudBefore = await world.git(repository, ['rev-parse', 'cloud']);
            mainBefore = await world.git(repository, ['rev-parse', 'main']);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
          });

          group(
            'when its server-implementer hands S134 in with a patch adding "S134 round 1" after cloud\'s line, its server-reviewer passes it, and you land it with "feat: Add S134\'s line",',
            () {
              late String done;
              late String reviewHead;
              late String handed;
              late String landing;
              late String commit;
              late String notes;
              late List<String> tips;
              late String staged;
              late String cloudStaged;
              late bool afterRan;
              late TeamUnit unit;

              setUpAll(() async {
                done = await world.units.done(
                  implementer.token,
                  'S134',
                  await world.patchAdding(
                    coordinator,
                    'S134 round 1',
                    worktree: cloud,
                  ),
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S134 to review, round 1');
                reviewHead = await world.git(
                  '$repository/.ruddr/review-s134',
                  ['rev-parse', 'HEAD'],
                );
                handed = (await world.units.next(reviewer.token))
                    .split('\n')
                    .firstWhere((line) => line.startsWith('worktree '));
                await world.units.pass(reviewer.token, 'S134');
                landing = await world.units.land(coordinator.token, [
                  'S134',
                ], message: 'feat: Add S134\'s line');
                await world.units.lands;
                commit = await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%s%n%P',
                  'cloud',
                ]);
                notes = await world.git(repository, [
                  'show',
                  'cloud:notes.txt',
                ]);
                tips = [
                  await world.git(repository, ['rev-parse', 'main']),
                  await world.git(remote, ['rev-parse', 'main']),
                ];
                staged = await world.git(repository, [
                  'diff',
                  '--cached',
                  '--name-only',
                ]);
                cloudStaged = await world.git(cloud, [
                  'diff',
                  '--cached',
                  '--name-only',
                ]);
                afterRan = File('$scripts/after.txt').existsSync();
                unit = await world.unitOf(coordinator, 'S134');
              });

              test('then its done goes to its server-reviewer.', () {
                expect(done, startsWith('S134 · to server-reviewer, round 1'));
              });

              test(
                'then its review worktree is made at cloud\'s HEAD in app-cloud, as its reviewer is told.',
                () {
                  expect(
                    [reviewHead, handed],
                    [
                      cloudBefore,
                      'worktree $repository/.ruddr/review-s134, at cloud\'s '
                          'HEAD in app-cloud with its patch applied',
                    ],
                  );
                },
              );

              test(
                'then it prints that S134 lands on cloud, its check running.',
                () {
                  expect(
                    landing,
                    'S134 · landing on cloud: its check runs, and a failure '
                    'wakes you',
                  );
                },
              );

              test(
                'then cloud is one commit on, with that message, holding S134\'s line after cloud\'s.',
                () {
                  expect(
                    [commit, notes],
                    [
                      'feat: Add S134\'s line\n$cloudBefore',
                      'first\ncloud\nS134 round 1',
                    ],
                  );
                },
              );

              test(
                'then main and its remote\'s main stay where they were, and app\'s index keeps staged.txt alone.',
                () {
                  expect(
                    [...tips, staged],
                    [mainBefore, mainBefore, 'staged.txt'],
                  );
                },
              );

              test(
                'then app-cloud\'s index holds the commit, nothing in it staged.',
                () {
                  expect(cloudStaged, isEmpty);
                },
              );

              test('then the project\'s after-land script didn\'t run.', () {
                expect(afterRan, isFalse);
              });

              test('then S134 is landed.', () {
                expect(unit.status, UnitStatus.landed);
              });
            },
          );
        },
      );

      group(
        'Given a project app landing on main, pushed to its remote, with an after-land script that notes what it\'s handed; '
        'its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud, pushed as cloud, with an after-land script of its own that notes where it runs and what it\'s handed; '
        'and Payments\'s S134 passed in round 1, its patch adding "S134 round 1" after cloud\'s line,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String cloud;
          late String remote;
          late String scripts;
          late String mainBefore;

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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            repository = world.repositoryOf(coordinator);
            remote = await world.remoteOf(coordinator);
            cloud = await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" > $scripts/after.txt\n');
            await File('$scripts/cloud-after.sh').writeAsString(
              'pwd > $scripts/cloud-after.txt; '
              'printf "%s\\n" "\$@" >> $scripts/cloud-after.txt\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
    teams:
      Payments:
        branch: cloud
        worktree: app-cloud
        push: [cloud]
        after: sh $scripts/cloud-after.sh
''');
            mainBefore = await world.git(repository, ['rev-parse', 'main']);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
            await world.units.done(
              implementer.token,
              'S134',
              await world.patchAdding(
                coordinator,
                'S134 round 1',
                worktree: cloud,
              ),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S134 to review, round 1');
            await world.units.pass(reviewer.token, 'S134');
          });

          group('when you land it,', () {
            late String tip;
            late List<String> remoteTips;
            late String cloudAfter;
            late bool afterRan;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S134',
              ], message: 'feat: Add S134\'s line');
              await world.units.lands;
              tip = await world.git(repository, ['rev-parse', 'cloud']);
              remoteTips = [
                await world.git(remote, ['rev-parse', 'cloud']),
                await world.git(remote, ['rev-parse', 'main']),
              ];
              cloudAfter = await File(
                '$scripts/cloud-after.txt',
              ).readAsString();
              afterRan = File('$scripts/after.txt').existsSync();
            });

            test(
              'then its remote\'s cloud is the landed commit, its main where it was.',
              () {
                expect(remoteTips, [tip, mainBefore]);
              },
            );

            test(
              'then its own after-land script ran in app-cloud, handed the commit and S134, and the project\'s didn\'t.',
              () {
                expect([cloudAfter, afterRan], ['$cloud\n$tip\nS134\n', false]);
              },
            );
          });
        },
      );

      group(
        'Given a project app landing on main, pushed to its remote, with an after-land script that notes what it\'s handed; '
        'its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud; '
        'and another coordinator in app, Server, whose S80 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate server;
          late String repository;
          late String remote;
          late String scripts;
          late String mainBefore;
          late String cloudBefore;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final payments = await world.coordinator();
            await world.chats.agents.rename(payments.chatId, 'Payments');
            repository = world.repositoryOf(payments);
            remote = await world.remoteOf(payments);
            await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            server = await coordinatorIn(world.chats, cwd: repository);
            await world.chats.agents.rename(server.chatId, 'Server');
            final implementer = await world.member(
              server,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              server,
              'reviewer',
              name: 'server-reviewer',
            );
            scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" > $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            await world.inReview(
              server,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            mainBefore = await world.git(repository, ['rev-parse', 'main']);
            cloudBefore = await world.git(repository, ['rev-parse', 'cloud']);
          });

          group('when Server lands S80 with "feat: Add S80\'s line",', () {
            late String landing;
            late String commit;
            late String remoteTip;
            late String after;
            late String cloudTip;

            setUpAll(() async {
              landing = await world.units.land(server.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = await world.git(repository, [
                'log',
                '-1',
                '--format=%H%n%s%n%P',
                'main',
              ]);
              remoteTip = await world.git(remote, ['rev-parse', 'main']);
              after = await File('$scripts/after.txt').readAsString();
              cloudTip = await world.git(repository, ['rev-parse', 'cloud']);
            });

            test('then it prints that S80 lands on main.', () {
              expect(landing, 'S80 · landing on main: a failure wakes you');
            });

            test(
              'then main is one commit on, with that message, its remote\'s main that commit, its after-land script handed it and S80.',
              () {
                final [sha, subject, parent] = commit.split('\n');

                expect(
                  [subject, parent, remoteTip, after],
                  ['feat: Add S80\'s line', mainBefore, sha, '$sha\nS80\n'],
                );
              },
            );

            test('then cloud stays where it was.', () {
              expect(cloudTip, cloudBefore);
            });
          });
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams in the worktree app-cloud on cloud, with no branch of its own, '
        'and S134 given to Payments\'s server-implementer,',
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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            await worktreeWith(
              world,
              world.repositoryOf(coordinator),
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { worktree: app-cloud }
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
          });

          test(
            'when its server-implementer hands S134 in, '
            'then the done is refused: a team on app\'s branch lands in app\'s worktree.',
            () async {
              expect(
                await failureOf(
                  () async => world.units.done(
                    implementer.token,
                    'S134',
                    await world.patchAdding(coordinator, 'S134 round 1'),
                    '',
                  ),
                ),
                agentError(
                  AgentErrorKind.invalid,
                  'team Payments lands on main, app\'s own branch, so its '
                  'worktree is app\'s, not app-cloud: give it a branch of its '
                  'own, or no worktree',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams on cloud in the worktree app-sled, which is on sled, cloud checked out in app-cloud, '
        'and S134 given to Payments\'s server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String cloud;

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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            final repository = world.repositoryOf(coordinator);
            cloud = await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await world.git(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sled',
              '${Directory(repository).parent.path}/app-sled',
              'main',
            ]);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app-sled }
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
          });

          test(
            'when its server-implementer hands S134 in, '
            'then the done is refused: app-sled isn\'t on cloud, which app-cloud has.',
            () async {
              expect(
                await failureOf(
                  () async => world.units.done(
                    implementer.token,
                    'S134',
                    await world.patchAdding(
                      coordinator,
                      'S134 round 1',
                      worktree: cloud,
                    ),
                    '',
                  ),
                ),
                agentError(
                  AgentErrorKind.invalid,
                  'team Payments\'s worktree app-sled isn\'t on its branch '
                  'cloud, which $cloud has checked out',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main; its coordinator Payments, working in a clone of app that holds a branch cloud of its own, '
        'named in app\'s teams, landing on cloud in the worktree app-cloud beside app, whose commit adds "cloud" to notes.txt; '
        'and S134 handed in by Payments\'s server-implementer with a patch adding "S134 round 1" after cloud\'s line, its review made,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late String repository;
          late String clone;
          late String cloudBefore;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            repository = world.repositoryOf(await world.coordinator());
            final cloud = await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            clone = await gitClone(repository, name: 'app-copy');
            await world.git(clone, ['branch', 'cloud', 'origin/cloud']);
            coordinator = await coordinatorIn(world.chats, cwd: clone);
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
            await world.units.done(
              implementer.token,
              'S134',
              await world.patchAdding(
                coordinator,
                'S134 round 1',
                worktree: cloud,
              ),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S134 to review, round 1');
            cloudBefore = await world.git(repository, ['rev-parse', 'cloud']);
          });

          group(
            'when its server-reviewer reads its unit, passes S134, and Payments lands it,',
            () {
              late String handed;
              late String notes;
              late String cloneTip;
              late bool reviewKept;
              late TeamUnit unit;

              setUpAll(() async {
                handed = (await world.units.next(reviewer.token))
                    .split('\n')
                    .firstWhere((line) => line.startsWith('worktree '));
                await world.units.pass(reviewer.token, 'S134');
                await world.units.land(coordinator.token, [
                  'S134',
                ], message: 'feat: Add S134\'s line');
                await world.units.lands;
                notes = await world.git(repository, [
                  'show',
                  'cloud:notes.txt',
                ]);
                cloneTip = await world.git(clone, ['rev-parse', 'cloud']);
                reviewKept = Directory(
                  '$repository/.ruddr/review-s134',
                ).existsSync();
                unit = await world.unitOf(coordinator, 'S134');
              });

              test(
                'then its server-reviewer is told its review worktree, in app\'s .ruddr, at cloud\'s HEAD in app-cloud.',
                () {
                  expect(
                    handed,
                    'worktree $repository/.ruddr/review-s134, at cloud\'s HEAD '
                    'in app-cloud with its patch applied',
                  );
                },
              );

              test(
                'then app\'s cloud holds S134\'s line after cloud\'s, and S134 is landed.',
                () {
                  expect(
                    [notes, unit.status],
                    ['first\ncloud\nS134 round 1', UnitStatus.landed],
                  );
                },
              );

              test('then the clone\'s cloud stays where it was.', () {
                expect(cloneTip, cloudBefore);
              });

              test('then its review worktree is gone.', () {
                expect(reviewKept, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud, '
        'whose commit adds "cloud" to notes.txt, a branch sled from main beside it, '
        'and Payments\'s S134 passed in round 1, its patch adding "S134 round 1" after cloud\'s line,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String cloud;
          late String cloudBefore;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            repository = world.repositoryOf(coordinator);
            cloud = await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await world.git(repository, ['branch', 'sled', 'main']);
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
            await world.units.done(
              implementer.token,
              'S134',
              await world.patchAdding(
                coordinator,
                'S134 round 1',
                worktree: cloud,
              ),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S134 to review, round 1');
            await world.units.pass(reviewer.token, 'S134');
            cloudBefore = await world.git(repository, ['rev-parse', 'cloud']);
          });

          group(
            'when you land it with a check that switches app-cloud to sled,',
            () {
              late List<String> wake;
              late String tip;
              late TeamUnit unit;

              setUpAll(() async {
                await world.units.land(
                  coordinator.token,
                  ['S134'],
                  message: 'feat: Add S134\'s line',
                  check: "git -C '$cloud' switch -q sled",
                );
                await world.units.lands;
                wake = await world.lineIn(coordinator, 'unit S134 not landed');
                tip = await world.git(repository, ['rev-parse', 'cloud']);
                unit = await world.unitOf(coordinator, 'S134');
              });

              test(
                'then you are woken: app-cloud isn\'t on cloud now, nothing committed, with the findings that give it back.',
                () {
                  expect(wake, [
                    'unit S134 not landed: team Payments\'s worktree app-cloud '
                        'isn\'t on its branch cloud now, which no worktree has '
                        'checked out, so nothing was committed · ruddr unit '
                        'findings S134 gives it back',
                  ]);
                },
              );

              test('then cloud stays where it was, and S134 passed.', () {
                expect([tip, unit.status], [cloudBefore, UnitStatus.passed]);
              });
            },
          );
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams on cloud in the worktree cloud-link, '
        'a symbolic link beside app to app-cloud, which is on cloud, whose commit adds "cloud" to notes.txt, '
        'and S134 given to Payments\'s server-implementer,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late Teammate coordinator;
          late String cloud;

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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            final repository = world.repositoryOf(coordinator);
            cloud = await worktreeWith(
              world,
              repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await Link(
              '${Directory(repository).parent.path}/cloud-link',
            ).create(cloud);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: cloud-link }
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
          });

          test(
            'when its server-implementer hands S134 in with a patch adding "S134 round 1" after cloud\'s line, '
            'then its done goes to its server-reviewer.',
            () async {
              final done = await world.units.done(
                implementer.token,
                'S134',
                await world.patchAdding(
                  coordinator,
                  'S134 round 1',
                  worktree: cloud,
                ),
                '',
              );

              expect(done, startsWith('S134 · to server-reviewer, round 1'));
            },
          );
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams on cloud with no worktree, '
        'cloud checked out in app itself, and S134 given to Payments\'s server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;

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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            repository = world.repositoryOf(coordinator);
            await world.git(repository, ['switch', '-q', '-c', 'cloud']);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud }
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Run on its own branch'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
          });

          test(
            'when its server-implementer hands S134 in, '
            'then the done is refused: a team on a branch of its own names its worktree, cloud being checked out in app.',
            () async {
              expect(
                await failureOf(
                  () async => world.units.done(
                    implementer.token,
                    'S134',
                    await world.patchAdding(coordinator, 'S134 round 1'),
                    '',
                  ),
                ),
                agentError(
                  AgentErrorKind.invalid,
                  'team Payments lands on cloud, a branch of its own, so it '
                  'names its worktree: cloud is checked out in $repository',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams on cloud in the worktree app, '
        'cloud checked out in app itself, and Payments\'s S134 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String cloudBefore;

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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            repository = world.repositoryOf(coordinator);
            await world.git(repository, ['switch', '-q', '-c', 'cloud']);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app }
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S134',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S134');
            cloudBefore = await world.git(repository, ['rev-parse', 'cloud']);
          });

          group(
            'when Payments\'s line comes to name no worktree and you land S134,',
            () {
              late Object? refused;
              late String tip;
              late TeamUnit unit;

              setUpAll(() async {
                await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud }
''');
                refused = await failureOf(
                  () => world.units.land(coordinator.token, [
                    'S134',
                  ], message: 'feat: Add S134\'s line'),
                );
                await world.units.lands;
                tip = await world.git(repository, ['rev-parse', 'cloud']);
                unit = await world.unitOf(coordinator, 'S134');
              });

              test(
                'then the land is refused: a team on a branch of its own names its worktree, cloud being checked out in app.',
                () {
                  expect(
                    refused,
                    agentError(
                      AgentErrorKind.invalid,
                      'team Payments lands on cloud, a branch of its own, so '
                      'it names its worktree: cloud is checked out in '
                      '$repository',
                    ),
                  );
                },
              );

              test('then cloud stays where it was, and S134 passed.', () {
                expect([tip, unit.status], [cloudBefore, UnitStatus.passed]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
