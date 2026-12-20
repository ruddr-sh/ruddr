import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// A land survives the server's restart, or fails out loud (S164): a land
/// is a record, each step's start written before it runs and its end
/// after, and its check and its after-land script run by a runner of their
/// own, which holds a lock while they run and writes their exit status
/// once they end. The server, started again, takes each open land up where
/// it stood: a queued one in its place, a check still running waited for,
/// one that ended gone on from, one lost failed out loud; a commit, a move
/// and a sync never run twice, and the sync decides from its lock alone.
void main() {
  withServerpod(
    'A land across the server\'s restart',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, S80 landing, its check waiting at a gate, passing once the gate says long, and S81 and S82 passed and landed after it, each writing a file of its own,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            );
            coordinator = team.coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S81', 'S82']) {
              await world.passedWith(
                coordinator,
                team.implementer,
                team.reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            for (final name in ['S81', 'S82']) {
              await world.units.land(coordinator.token, [
                name,
              ], message: 'feat: Add $name');
            }
          });

          group(
            'when the server restarts while S80\'s check waits, and the gate then says long,',
            () {
              late String landed;

              setUpAll(() async {
                await world.restart();
                await say(scripts, 'long');
                await world.units.lands;
                landed = await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$before..main',
                ]);
              });

              test(
                'then main holds S80, S81 and S82, one commit each, in the order they were landed.',
                () {
                  expect(landed, 'feat: Add S80\nfeat: Add S81\nfeat: Add S82');
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 landing, its check waiting at a gate, passing once the gate says long,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await untilChecking(scripts);
          });

          group(
            'when the server restarts while the check waits, and the gate then says long,',
            () {
              late String commit;
              late TeamUnit unit;
              late List<String> wakes;

              setUpAll(() async {
                await world.restart();
                await say(scripts, 'long');
                await world.units.lands;
                commit = await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%s%n%P',
                  'main',
                ]);
                unit = await world.unitOf(coordinator, 'S80');
                wakes = await world.wakesButRestsOf(coordinator);
              });

              test(
                'then main is one commit on, with its message.',
                () {
                  expect(commit, 'feat: Add S80\'s line\n$before');
                },
              );

              test('then S80 is landed.', () {
                expect(unit.status, UnitStatus.landed);
              });

              test(
                'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
                () {
                  expect(wakes, [startsWith('unit S80 passed, round 1')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 landing, its check waiting at a gate, passing once the gate says long,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await untilChecking(scripts);
          });

          group(
            'when the server stops, the gate says long and the check passes while it\'s down, and the server starts,',
            () {
              late String commit;
              late TeamUnit unit;

              setUpAll(() async {
                final land = (await world.landsOf(coordinator)).single;
                await world.restart(
                  whileDown: () async {
                    await say(scripts, 'long');
                    await until(
                      () => File('${land.worktree}.exit').existsSync(),
                    );
                  },
                );
                await world.units.lands;
                commit = await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%s%n%P',
                  'main',
                ]);
                unit = await world.unitOf(coordinator, 'S80');
              });

              test(
                'then main is one commit on, with its message.',
                () {
                  expect(commit, 'feat: Add S80\'s line\n$before');
                },
              );

              test('then S80 is landed.', () {
                expect(unit.status, UnitStatus.landed);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 landing, its check waiting at a gate, passing once the gate says long, and the coordinator\'s ask to be woken once S80\'s land ends,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;
          late String code;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await untilChecking(scripts);
            code = (await world.wakes.land(
              coordinator.token,
              'S80',
            )).split(' · ').first;
          });

          group(
            'when the server stops, the gate says short and the check fails while it\'s down, and the server starts,',
            () {
              late UnitLand land;
              late List<String> wake;
              late List<String> asked;
              late String tip;

              setUpAll(() async {
                land = (await world.landsOf(coordinator)).single;
                await world.restart(
                  whileDown: () async {
                    await say(scripts, 'short');
                    await until(
                      () => File('${land.worktree}.exit').existsSync(),
                    );
                  },
                );
                await world.units.lands;
                wake = await world.lineIn(coordinator, 'unit S80 went back');
                asked = await world.watchWith(coordinator, 'wake $code');
                tip = await world.git(repository, ['rev-parse', 'main']);
              });

              test(
                'then you are woken: S80 went back to its member, the project\'s check failed with exit 3, with its log, its worktree and its last line (S469).',
                () {
                  expect(wake, [
                    'unit S80 went back to server-implementer, round 1: the '
                        'project\'s check failed with exit 3 · its log '
                        '$repository/.ruddr/land_${land.key}.log · its worktree '
                        '$repository/.ruddr/land_${land.key}',
                    'notes are short',
                  ]);
                },
              );

              test('then your ask to be woken fires with its words.', () {
                expect(
                  asked,
                  contains(
                    startsWith(
                      'wake $code · S80 not landed: the project\'s check '
                      'failed with exit 3',
                    ),
                  ),
                );
              });

              test('then main stays where it was.', () {
                expect(tip, before);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 landing, its check waiting at a gate,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await untilChecking(scripts);
          });

          group(
            'when the server stops, the check\'s runner is killed with what it runs while the server is down, and the server starts,',
            () {
              late UnitLand land;
              late List<String> wake;
              late String tip;

              setUpAll(() async {
                land = (await world.landsOf(coordinator)).single;
                await world.restart(
                  whileDown: () => killGroupOf('$scripts/check.pgid'),
                );
                await world.units.lands;
                wake = await world.lineIn(coordinator, 'unit S80 not landed');
                tip = await world.git(repository, ['rev-parse', 'main']);
              });

              test(
                'then you are woken: its check was lost in a restart, nothing committed, with its log, its worktree and the findings that give it back.',
                () {
                  expect(wake, [
                    'unit S80 not landed: its check was lost in a restart, so '
                        'nothing was committed · its log '
                        '$repository/.ruddr/land_${land.key}.log · its worktree '
                        '$repository/.ruddr/land_${land.key} · ruddr unit '
                        'findings S80 gives it back',
                  ]);
                },
              );

              test('then main stays where it was.', () {
                expect(tip, before);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check waiting at a gate, passing once the gate says long, S80\'s first land failed as its gate said short, its worktree and its files kept, S80 given back, passed again in round 2, and landing again, its check waiting at the gate,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;
          late UnitLand first;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            );
            coordinator = team.coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await untilChecking(scripts);
            await say(scripts, 'short');
            await world.units.lands;
            first = (await world.landsOf(coordinator)).single;
            await passedAgain(world, team, 'S80', round: 2);
            await File('$scripts/check.pgid').delete();
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await untilChecking(scripts);
          });

          group(
            'when the server restarts while the check waits, and the gate then says long,',
            () {
              late String commit;
              late TeamUnit unit;
              late List<bool> kept;

              setUpAll(() async {
                await world.restart();
                await say(scripts, 'long');
                await world.units.lands;
                commit = await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%s%n%P',
                  'main',
                ]);
                unit = await world.unitOf(coordinator, 'S80');
                kept = [
                  Directory(first.worktree!).existsSync(),
                  File('${first.worktree}.log').existsSync(),
                  File('${first.worktree}.exit').existsSync(),
                ];
              });

              test(
                'then main is one commit on, with its message: its second check passed it, not the first land\'s.',
                () {
                  expect(commit, 'feat: Add S80\'s line\n$before');
                },
              );

              test('then S80 is landed.', () {
                expect(unit.status, UnitStatus.landed);
              });

              test(
                'then the first land\'s worktree, its log and its status are gone.',
                () {
                  expect(kept, [false, false, false]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with an after-land script that notes what it\'s handed, S80 passed in round 1, and the server stopping once its land\'s commit is written,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String remote;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" >> $scripts/after.txt\n');
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            remote = await world.remoteOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(coordinator)).lastOrNull?.commit != null,
            );
          });

          group('when you land it, and the server starts again,', () {
            late String count;
            late String parent;
            late String tip;
            late String remoteTip;
            late String after;
            late List<String> wakes;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              await world.restart();
              await world.units.lands;
              count = await world.git(repository, [
                'rev-list',
                '--count',
                '$before..main',
              ]);
              parent = await world.git(repository, ['rev-parse', 'main^']);
              tip = await world.git(repository, ['rev-parse', 'main']);
              remoteTip = await world.git(remote, ['rev-parse', 'main']);
              after = await File('$scripts/after.txt').readAsString();
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test('then main is one commit on, made once.', () {
              expect((count, parent), ('1', before));
            });

            test('then the remote\'s main is that commit.', () {
              expect(remoteTip, tip);
            });

            test(
              'then the after-land script got the commit and S80, once.',
              () {
                expect(after, '$tip\nS80\n');
              },
            );

            test(
              'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
              () {
                expect(wakes, [startsWith('unit S80 passed, round 1')]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and the server stopping before its first write once its land\'s worktree holds its commit, the commit\'s end not written,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.restartStoppingBefore(() async {
              final worktree = (await world.landsOf(
                coordinator,
              )).lastOrNull?.worktree;
              return worktree != null &&
                  await world.git(worktree, ['rev-parse', 'HEAD']) != before;
            });
          });

          group('when you land it, and the server starts again,', () {
            late String count;
            late String parent;
            late TeamUnit unit;
            late List<String> wakes;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              await world.restart();
              await world.units.lands;
              count = await world.git(repository, [
                'rev-list',
                '--count',
                '$before..main',
              ]);
              parent = await world.git(repository, ['rev-parse', 'main^']);
              unit = await world.unitOf(coordinator, 'S80');
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test('then main is one commit on, made once.', () {
              expect((count, parent), ('1', before));
            });

            test('then S80 is landed.', () {
              expect(unit.status, UnitStatus.landed);
            });

            test(
              'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
              () {
                expect(wakes, [startsWith('unit S80 passed, round 1')]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with an after-land script that notes what it\'s handed, S80 passed in round 1, and the server stopping once S80 reads landed, its branch moved and the move\'s end not written,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String remote;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" >> $scripts/after.txt\n');
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            remote = await world.remoteOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.restartStoppingWhen(
              () async =>
                  (await world.unitOf(coordinator, 'S80')).status ==
                  UnitStatus.landed,
            );
          });

          group('when you land it, and the server starts again,', () {
            late String count;
            late String parent;
            late String tip;
            late String remoteTip;
            late String after;
            late List<String> wakes;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              await world.restart();
              await world.units.lands;
              count = await world.git(repository, [
                'rev-list',
                '--count',
                '$before..main',
              ]);
              parent = await world.git(repository, ['rev-parse', 'main^']);
              tip = await world.git(repository, ['rev-parse', 'main']);
              remoteTip = await world.git(remote, ['rev-parse', 'main']);
              after = await File('$scripts/after.txt').readAsString();
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test('then main is still one commit on, never two.', () {
              expect((count, parent), ('1', before));
            });

            test('then the remote\'s main is that commit.', () {
              expect(remoteTip, tip);
            });

            test(
              'then the after-land script got the commit and S80, once.',
              () {
                expect(after, '$tip\nS80\n');
              },
            );

            test(
              'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
              () {
                expect(wakes, [startsWith('unit S80 passed, round 1')]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with an after-land script that notes what it\'s handed, S80 passed in round 1, and the server stopping once its land\'s sync of your index is written as started,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" >> $scripts/after.txt\n');
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.remoteOf(coordinator);
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(
                    coordinator,
                  )).lastOrNull?.syncStartedAt !=
                  null,
            );
          });

          group(
            'when you land it, stage your own notes.txt while the server is down, and the server starts again,',
            () {
              late List<String> wake;
              late String tip;
              late String staged;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                await world.restart(
                  whileDown: () async {
                    await File(
                      '$repository/notes.txt',
                    ).writeAsString('first\nmine\n');
                    await world.git(repository, ['add', 'notes.txt']);
                  },
                );
                await world.units.lands;
                wake = await world.lineIn(coordinator, 'unit S80 landed');
                tip = await world.git(repository, ['rev-parse', 'main']);
                staged = await world.git(repository, ['show', ':notes.txt']);
              });

              test(
                'then you are woken: S80 landed, but your index holds staged changes to its files, so it wasn\'t pushed and its after-land script didn\'t run, with the files kept.',
                () {
                  expect(wake, [
                    'unit S80 landed as ${tip.substring(0, 7)}, but '
                        '$repository\'s index holds staged changes to its '
                        'files, so it wasn\'t pushed and its after-land '
                        'script didn\'t run: push it, then run it',
                    'notes.txt',
                  ]);
                },
              );

              test('then your index keeps notes.txt as you staged it.', () {
                expect(staged, 'first\nmine');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and the server stopping once its land\'s sync of your index is written as started,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(
                    coordinator,
                  )).lastOrNull?.syncStartedAt !=
                  null,
            );
          });

          group('when you land it, and the server starts again,', () {
            late String index;
            late String staged;
            late List<String> wakes;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              await world.restart();
              await world.units.lands;
              index = await world.git(repository, ['show', ':notes.txt']);
              staged = await world.git(repository, [
                'diff',
                '--cached',
                '--name-only',
              ]);
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test(
              'then your index holds the commit\'s notes.txt, nothing in it staged.',
              () {
                expect((index, staged), ('first\nS80 round 1', ''));
              },
            );

            test(
              'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
              () {
                expect(wakes, [startsWith('unit S80 passed, round 1')]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, S80 passed in round 1, and the server stopping once its land\'s push is written as started, its sync ended,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String remote;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    push: [main]
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            remote = await world.remoteOf(coordinator);
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(
                    coordinator,
                  )).lastOrNull?.pushStartedAt !=
                  null,
            );
          });

          group(
            'when you land it, stage your own notes.txt while the server is down, and the server starts again,',
            () {
              late String staged;
              late String tip;
              late String remoteTip;
              late List<String> wakes;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                await world.restart(
                  whileDown: () async {
                    await File(
                      '$repository/notes.txt',
                    ).writeAsString('first\nmine\n');
                    await world.git(repository, ['add', 'notes.txt']);
                  },
                );
                await world.units.lands;
                staged = await world.git(repository, ['show', ':notes.txt']);
                tip = await world.git(repository, ['rev-parse', 'main']);
                remoteTip = await world.git(remote, ['rev-parse', 'main']);
                wakes = await world.wakesButRestsOf(coordinator);
              });

              test('then your index keeps notes.txt as you staged it.', () {
                expect(staged, 'first\nmine');
              });

              test('then the remote\'s main is the landed commit.', () {
                expect(remoteTip, tip);
              });

              test(
                'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
                () {
                  expect(wakes, [startsWith('unit S80 passed, round 1')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with an after-land script that notes what it\'s handed, then waits at a gate, and S80 landing with its after-land script waiting there,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            await File('$scripts/after.sh').writeAsString(
              'ps -o pgid= -p \$\$ | tr -d " " > $scripts/after.pgid\n'
              'printf "%s\\n" "\$@" >> $scripts/after.txt\n'
              'read go < $scripts/gate\n',
            );
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await until(() => noted('$scripts/after.pgid'));
            addTearDown(() => killGroupIfRunning('$scripts/after.pgid'));
          });

          group(
            'when the server stops, the after-land script\'s runner is killed with what it runs while the server is down, and the server starts,',
            () {
              late List<String> wake;
              late String tip;
              late String after;

              setUpAll(() async {
                await world.restart(
                  whileDown: () => killGroupOf('$scripts/after.pgid'),
                );
                await world.units.lands;
                wake = await world.lineIn(coordinator, 'unit S80 landed');
                tip = await world.git(repository, ['rev-parse', 'main']);
                after = await File('$scripts/after.txt').readAsString();
              });

              test(
                'then you are woken: S80 landed, its after-land script\'s outcome unknown after a restart.',
                () {
                  expect(wake, [
                    'unit S80 landed as ${tip.substring(0, 7)} · its '
                        'after-land script\'s outcome is unknown after a '
                        'restart',
                  ]);
                },
              );

              test('then the after-land script ran once.', () {
                expect(after, '$tip\nS80\n');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and a land\'s git that holds its sync of your index at its update-index, after its comparison and before its write,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;

          setUpAll(() async {
            scripts = await gatedFolder();
            final git = '$scripts/git';
            writeExecutable(
              git,
              '#!/bin/sh\n'
              'case " \$* " in *" update-index "*) '
              'touch $scripts/held; read go < $scripts/gate;; esac\n'
              'exec git "\$@"\n',
            );
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              landGit: git,
            );
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
          });

          group(
            'when you land it, stage your own notes.txt while the sync is held, and the sync then goes on,',
            () {
              late ProcessResult added;
              late String index;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await until(() => File('$scripts/held').existsSync());
                await File(
                  '$repository/notes.txt',
                ).writeAsString('first\nmine\n');
                added = await Process.run('git', [
                  '-C',
                  repository,
                  'add',
                  'notes.txt',
                ], environment: scratchGit);
                await say(scripts, 'go');
                await world.units.lands;
                index = await world.git(repository, ['show', ':notes.txt']);
              });

              test(
                'then git refused your stage while the sync held your index\'s lock.',
                () {
                  expect(
                    [added.exitCode, '${added.stderr}'],
                    [isNot(0), contains("index.lock': File exists")],
                  );
                },
              );

              test('then your index holds the commit\'s notes.txt.', () {
                expect(index, 'first\nS80 round 1');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, S80 passed in round 1, and the server stopping before its first write once your index holds S80\'s line, its sync\'s lock renamed over your index and the sync\'s end not written,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String remote;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    push: [main]
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            remote = await world.remoteOf(coordinator);
            await world.restartStoppingBefore(
              () async =>
                  await world.git(repository, ['show', ':notes.txt']) ==
                  'first\nS80 round 1',
            );
          });

          group(
            'when you land it, put notes.txt back as it was before S80 and stage it while the server is down, and the server starts again,',
            () {
              late String staged;
              late String tip;
              late String remoteTip;
              late TeamUnit unit;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                await world.restart(
                  whileDown: () async {
                    await File(
                      '$repository/notes.txt',
                    ).writeAsString('first\n');
                    await world.git(repository, ['add', 'notes.txt']);
                  },
                );
                await world.units.lands;
                staged = await world.git(repository, ['show', ':notes.txt']);
                tip = await world.git(repository, ['rev-parse', 'main']);
                remoteTip = await world.git(remote, ['rev-parse', 'main']);
                unit = await world.unitOf(coordinator, 'S80');
              });

              test('then your index keeps notes.txt as you put it back.', () {
                expect(staged, 'first');
              });

              test('then S80 is landed, and pushed.', () {
                expect((unit.status, remoteTip), (UnitStatus.landed, tip));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and the server stopping once its land\'s sync is written as holding your index\'s lock,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(coordinator)).lastOrNull?.syncLock !=
                  null,
            );
          });

          group('when you land it, and the server starts again,', () {
            late bool lockedWhileDown;
            late String index;
            late bool locked;
            late TeamUnit unit;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              lockedWhileDown = File(
                '$repository/.git/index.lock',
              ).existsSync();
              await world.restart();
              await world.units.lands;
              index = await world.git(repository, ['show', ':notes.txt']);
              locked = File('$repository/.git/index.lock').existsSync();
              unit = await world.unitOf(coordinator, 'S80');
            });

            test(
              'then the land held your index\'s lock while it was down.',
              () {
                expect(lockedWhileDown, isTrue);
              },
            );

            test(
              'then your index holds the commit\'s notes.txt, its lock gone.',
              () {
                expect((index, locked), ('first\nS80 round 1', false));
              },
            );

            test('then S80 is landed.', () {
              expect(unit.status, UnitStatus.landed);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and the server stopping once its land\'s sync of your index is written as started,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(
                    coordinator,
                  )).lastOrNull?.syncStartedAt !=
                  null,
            );
          });

          group(
            'when you land it, another git\'s lock is left on your index while the server is down, and the server starts again,',
            () {
              late List<String> wake;
              late String tip;
              late String lock;

              setUpAll(() async {
                final left = File('$repository/.git/index.lock');
                addTearDown(() {
                  if (left.existsSync()) left.deleteSync();
                });
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                await world.restart(
                  whileDown: () => left.writeAsString('another git\'s'),
                );
                await world.units.lands;
                wake = await world.lineIn(coordinator, 'unit S80 landed');
                tip = await world.git(repository, ['rev-parse', 'main']);
                lock = await left.readAsString();
              });

              test(
                'then you are woken: S80 landed, but your index didn\'t take its files, with git\'s words.',
                () {
                  expect(wake, [
                    'unit S80 landed as ${tip.substring(0, 7)}, but '
                        '$repository\'s index didn\'t take its files: git '
                        'reset them there',
                    'Unable to create \'$repository/.git/index.lock\': File '
                        'exists.',
                  ]);
                },
              );

              test('then that lock is left as it was.', () {
                expect(lock, 'another git\'s');
              });
            },
          );
        },
      );

      group(
        'Given S80 landed on main with an after-land script that records its arguments and waits at a gate,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;
          late String tip;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            await File('$scripts/after.sh').writeAsString(
              'ps -o pgid= -p \$\$ | tr -d " " > $scripts/after.pgid\n'
              'printf "%s\\n" "\$@" >> $scripts/after.txt\n'
              'read go < $scripts/gate\n',
            );
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''',
            )).coordinator;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await until(() => noted('$scripts/after.pgid'));
            addTearDown(() => killGroupIfRunning('$scripts/after.pgid'));
            tip = await world.git(world.repositoryOf(coordinator), [
              'rev-parse',
              'main',
            ]);
          });

          group(
            'when the server restarts while the script waits and the gate then opens,',
            () {
              late String after;
              late LandPhase phase;
              late List<String> wakes;

              setUpAll(() async {
                await world.restart();
                await say(scripts, 'go');
                await world.units.lands;
                after = await File('$scripts/after.txt').readAsString();
                phase = (await world.landsOf(coordinator)).single.phase;
                wakes = await world.wakesButRestsOf(coordinator);
              });

              test(
                'then the after-land script finishes with the original arguments exactly once.',
                () {
                  expect(after, '$tip\nS80\n');
                },
              );

              test(
                'then the complete land succeeds without a failure wake.',
                () {
                  expect(phase, LandPhase.landed);
                  expect(wakes, [startsWith('unit S80 passed, round 1')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S80 passed with changes to notes.txt and added.txt, a land that pushes main and runs an after script, and an index sync stopped before it takes the lock,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String remote;
          late String before;
          late String scripts;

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
            remote = await world.remoteOf(coordinator);
            before = await world.git(remote, ['rev-parse', 'main']);
            scripts = await scratchFolder('s164-probe');
            await File(
              '$scripts/after.sh',
            ).writeAsString('echo ran > $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''$quietTeam
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'notes.txt': 'first\nS80 round 1\n',
                'added.txt': 'S80 added\n',
              }),
            );
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(
                    coordinator,
                  )).lastOrNull?.syncStartedAt !=
                  null,
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
          });

          group(
            'when notes.txt is staged with the owner\'s text and recovery restarts again after renaming the synced index but before recording its result,',
            () {
              late String staged;
              late String remoteTip;
              late bool afterRan;
              late UnitLand land;
              late List<String> wakes;
              late String added;

              setUpAll(() async {
                await File(
                  '$repository/notes.txt',
                ).writeAsString('first\nmine\n');
                await world.git(repository, ['add', 'notes.txt']);
                await world.restartStoppingBefore(() async {
                  final row = (await world.landsOf(coordinator)).single;
                  return row.syncLock != null &&
                      !File('$repository/.git/index.lock').existsSync();
                });
                await world.units.lands;
                added = await world.git(repository, ['show', ':added.txt']);
                await world.restart();
                await world.units.lands;
                staged = await world.git(repository, ['show', ':notes.txt']);
                remoteTip = await world.git(remote, ['rev-parse', 'main']);
                afterRan = File('$scripts/after.txt').existsSync();
                land = (await world.landsOf(coordinator)).single;
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then the index keeps the staged text and takes the other landed file.',
                () {
                  expect((staged, added), ('first\nmine', 'S80 added'));
                },
              );

              test(
                'then the preserved staged change still fails the land out loud.',
                () {
                  expect(land.phase, LandPhase.failed);
                  expect(
                    wakes,
                    contains(contains('index holds staged changes')),
                  );
                },
              );

              test('then neither the push nor the after script runs.', () {
                expect((remoteTip, afterRan), (before, false));
              });
            },
          );
        },
      );

      group(
        'Given S80 passed with changes to notes.txt and added.txt, a land that pushes main and runs an after script, and an index sync stopped before it takes the lock, the owner\'s own text in notes.txt staged meanwhile,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String remote;
          late String before;
          late String scripts;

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
            remote = await world.remoteOf(coordinator);
            before = await world.git(remote, ['rev-parse', 'main']);
            scripts = await scratchFolder('s164-kept');
            await File(
              '$scripts/after.sh',
            ).writeAsString('echo ran > $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''$quietTeam
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'notes.txt': 'first\nS80 round 1\n',
                'added.txt': 'S80 added\n',
              }),
            );
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(
                    coordinator,
                  )).lastOrNull?.syncStartedAt !=
                  null,
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            await File('$repository/notes.txt').writeAsString('first\nmine\n');
            await world.git(repository, ['add', 'notes.txt']);
          });

          group(
            'when recovery stops just after it writes the sync\'s end, before the land\'s failure is written, and the server starts again,',
            () {
              late String staged;
              late String remoteTip;
              late bool afterRan;
              late UnitLand land;
              late List<String> wakes;

              setUpAll(() async {
                await world.restartStoppingWhen(
                  () async =>
                      (await world.landsOf(coordinator)).single.syncedAt !=
                      null,
                );
                await world.units.lands;
                await world.restart();
                await world.units.lands;
                staged = await world.git(repository, ['show', ':notes.txt']);
                remoteTip = await world.git(remote, ['rev-parse', 'main']);
                afterRan = File('$scripts/after.txt').existsSync();
                land = (await world.landsOf(coordinator)).single;
                wakes = await world.wakesOf(coordinator);
              });

              test('then the index keeps the owner\'s staged text.', () {
                expect(staged, 'first\nmine');
              });

              test(
                'then the kept staged change fails the land out loud.',
                () {
                  expect(land.phase, LandPhase.failed);
                  expect(
                    wakes,
                    contains(contains('index holds staged changes')),
                  );
                },
              );

              test('then neither the push nor the after script runs.', () {
                expect((remoteTip, afterRan), (before, false));
              });
            },
          );
        },
      );

      group(
        'Given one team with S80 checking at a gate and another team with S81 queued to land after it,',
        () {
          late UnitWorld world;
          late Teammate first;
          late Teammate second;
          late String scripts;
          late String firstWorktree;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            first = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            second = (await passedUnit(
              world,
              'S81',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            await world.units.land(first.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            firstWorktree = (await world.landsOf(first)).single.worktree!;
            await world.units.land(second.token, [
              'S81',
            ], message: 'feat: Add S81');
          });

          group(
            'when the first coordinator is deleted, its check passes, and the server restarts,',
            () {
              late TeamUnit remaining;
              late List<LandPhase> phases;
              late String log;
              late List<bool> firstLeft;

              setUpAll(() async {
                await ChatDeletes(
                  agents: world.chats.agents,
                  list: world.chats.list,
                  transcripts: world.chats.transcripts,
                  state: world.state,
                  units: world.units,
                  asks: world.chats.asks,
                  wakes: world.wakes,
                  decisions: world.decisions,
                ).delete(first.chatId);
                await say(scripts, 'long');
                await world.units.lands;
                await world.restart();
                await world.units.lands;
                remaining = await world.unitOf(second, 'S81');
                phases = (await world.landsOf(
                  second,
                )).map((land) => land.phase).toList();
                log = world.logLines.join('\n');
                firstLeft = [
                  Directory(firstWorktree).existsSync(),
                  File('$firstWorktree.log').existsSync(),
                ];
              });

              test(
                'then the deleted team\'s land leaves neither its worktree nor its log behind.',
                () {
                  expect(firstLeft, [false, false]);
                },
              );

              test('then the remaining team\'s queued land completes.', () {
                expect(
                  (remaining.status, phases.single),
                  (UnitStatus.landed, LandPhase.landed),
                  reason: log,
                );
              });
            },
          );
        },
      );

      group(
        'Given a deleted coordinator whose S80 check still waits at a gate, and another team with S81 passed but not yet landing,',
        () {
          late UnitWorld world;
          late Teammate deleted;
          late Teammate remaining;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            deleted = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            remaining = (await passedUnit(
              world,
              'S81',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            await world.units.land(deleted.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              state: world.state,
              units: world.units,
              asks: world.chats.asks,
              wakes: world.wakes,
              decisions: world.decisions,
            ).delete(deleted.chatId);
          });

          group(
            'when S81 is queued before the deleted team\'s check finishes, and that check then passes,',
            () {
              late UnitStatus status;
              late List<LandPhase> phases;
              late List<UnitLand> forgotten;

              setUpAll(() async {
                await world.units.land(
                  remaining.token,
                  ['S81'],
                  message: 'feat: Add S81',
                );
                await say(scripts, 'long');
                await world.units.lands;
                status = (await world.unitOf(remaining, 'S81')).status;
                phases = (await world.landsOf(
                  remaining,
                )).map((land) => land.phase).toList();
                forgotten = await world.landsOf(deleted);
              });

              test('then S81 completes its own land.', () {
                expect(
                  [status, phases],
                  [
                    UnitStatus.landed,
                    [LandPhase.landed],
                  ],
                );
              });

              test('then no land of the deleted coordinator returns.', () {
                expect(forgotten, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given S80 passed and git waiting inside the index sync while the land owns the index lock,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;
          late String repository;

          setUpAll(() async {
            scripts = await gatedFolder();
            final git = '$scripts/git';
            writeExecutable(
              git,
              '#!/bin/sh\n'
              'case " \$* " in *" update-index "*) '
              'touch $scripts/held; read go < $scripts/gate;; esac\n'
              'exec git "\$@"\n',
            );
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              landGit: git,
            );
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.units.land(
              coordinator.token,
              ['S80'],
              message: 'feat: Add S80',
            );
            await until(() => File('$scripts/held').existsSync());
          });

          group(
            'when its coordinator is deleted and the index sync continues,',
            () {
              late bool lockRemains;

              setUpAll(() async {
                await ChatDeletes(
                  agents: world.chats.agents,
                  list: world.chats.list,
                  transcripts: world.chats.transcripts,
                  state: world.state,
                  units: world.units,
                  asks: world.chats.asks,
                  wakes: world.wakes,
                  decisions: world.decisions,
                ).delete(coordinator.chatId);
                await say(scripts, 'go');
                await world.units.lands;
                lockRemains = File('$repository/.git/index.lock').existsSync();
              });

              test('then the abandoned land releases its index lock.', () {
                expect(lockRemains, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given another team\'s S81 checking at a gate, and a coordinator whose S80 waits queued behind it,',
        () {
          late UnitWorld world;
          late Teammate other;
          late Teammate deleted;
          late String scripts;
          late String worktree;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            other = (await passedUnit(
              world,
              'S81',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S81',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            deleted = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S81',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            await world.units.land(other.token, [
              'S81',
            ], message: 'feat: Add S81');
            await untilChecking(scripts);
            await world.units.land(deleted.token, [
              'S80',
            ], message: 'feat: Add S80');
            final queued = (await world.landsOf(deleted)).single;
            worktree =
                '${world.repositoryOf(deleted)}/.ruddr/land_${queued.key}';
          });

          group(
            'when the queued land\'s coordinator is deleted, and S81\'s check then passes,',
            () {
              late UnitStatus status;
              late List<UnitLand> left;
              late bool made;

              setUpAll(() async {
                await ChatDeletes(
                  agents: world.chats.agents,
                  list: world.chats.list,
                  transcripts: world.chats.transcripts,
                  state: world.state,
                  units: world.units,
                  asks: world.chats.asks,
                  wakes: world.wakes,
                  decisions: world.decisions,
                ).delete(deleted.chatId);
                await say(scripts, 'long');
                await world.units.lands;
                status = (await world.unitOf(other, 'S81')).status;
                left = await world.landsOf(deleted);
                made = Directory(worktree).existsSync();
              });

              test('then S81 lands.', () {
                expect(status, UnitStatus.landed);
              });

              test(
                'then the deleted coordinator\'s land leaves neither its row nor a worktree.',
                () {
                  expect([left, made], [<UnitLand>[], false]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S80 checking at a gate, its coordinator\'s chat deleted while the units aren\'t told of it yet, as between the agents\' forgetting and the units\',',
        () {
          late UnitWorld world;
          late Teammate deleted;
          late String repository;
          late String tip;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            deleted = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            repository = world.repositoryOf(deleted);
            tip = await world.git(repository, ['rev-parse', 'main']);
            await world.units.land(deleted.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              state: world.state,
              asks: world.chats.asks,
              wakes: world.wakes,
              decisions: world.decisions,
            ).delete(deleted.chatId);
          });

          group('when its check passes,', () {
            late String main;
            late List<UnitLand> left;

            setUpAll(() async {
              await say(scripts, 'long');
              await world.units.lands;
              main = await world.git(repository, ['rev-parse', 'main']);
              left = await world.landsOf(deleted);
            });

            test('then main stays at its tip, as nothing was committed.', () {
              expect(main, tip);
            });

            test('then no land of the deleted coordinator is left.', () {
              expect(left, isEmpty);
            });
          });
        },
      );

      group(
        'Given S80 passed on main and its new land worktree waiting in a post-checkout hook,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;
          late String worktree;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            scripts = await gatedFolder();
            final repository = world.repositoryOf(coordinator);
            final hook = '$repository/.git/hooks/post-checkout';
            writeExecutable(
              hook,
              '#!/bin/sh\n'
              'case "\$PWD" in */.ruddr/land_*)\n'
              '  touch $scripts/held\n'
              '  read go < $scripts/gate\n'
              ';; esac\n',
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(() => File('$scripts/held').existsSync());
            final land = (await world.landsOf(coordinator)).single;
            worktree = '$repository/.ruddr/land_${land.key}';
          });

          group(
            'when its coordinator is deleted and the hook lets worktree preparation finish,',
            () {
              late List<UnitLand> left;
              late bool worktreeRemains;

              setUpAll(() async {
                await ChatDeletes(
                  agents: world.chats.agents,
                  list: world.chats.list,
                  transcripts: world.chats.transcripts,
                  state: world.state,
                  units: world.units,
                  asks: world.chats.asks,
                  wakes: world.wakes,
                  decisions: world.decisions,
                ).delete(coordinator.chatId);
                await say(scripts, 'go');
                await world.units.lands;
                left = await world.landsOf(coordinator);
                worktreeRemains = Directory(worktree).existsSync();
              });

              test('then the land record is gone.', () {
                expect(left, isEmpty);
              });

              test('then the abandoned worktree is gone.', () {
                expect(worktreeRemains, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given S80 landed on main with its after-land script waiting at a gate,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;
          late String afterFiles;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            await File('$scripts/after.sh').writeAsString(
              'ps -o pgid= -p \$\$ | tr -d " " > $scripts/after.pgid\n'
              'read go < $scripts/gate\n',
            );
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''',
            )).coordinator;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(() => noted('$scripts/after.pgid'));
            addTearDown(() => killGroupIfRunning('$scripts/after.pgid'));
            final land = (await world.landsOf(coordinator)).single;
            afterFiles =
                '${world.repositoryOf(coordinator)}/.ruddr/after-land-${land.key}';
          });

          group(
            'when its coordinator is deleted and its after-land script finishes,',
            () {
              late List<UnitLand> left;
              late List<String> filesLeft;

              setUpAll(() async {
                await ChatDeletes(
                  agents: world.chats.agents,
                  list: world.chats.list,
                  transcripts: world.chats.transcripts,
                  state: world.state,
                  units: world.units,
                  asks: world.chats.asks,
                  wakes: world.wakes,
                  decisions: world.decisions,
                ).delete(coordinator.chatId);
                await say(scripts, 'go');
                await world.units.lands;
                left = await world.landsOf(coordinator);
                filesLeft = [
                  for (final suffix in ['log', 'exit', 'lock'])
                    if (File('$afterFiles.$suffix').existsSync()) suffix,
                ];
              });

              test('then the land record is gone.', () {
                expect(left, isEmpty);
              });

              test('then its after-land runner files are gone.', () {
                expect(filesLeft, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a deleted team whose S80 after-land script finished successfully, and a new team in the same repository whose S81 after-land script waits at a gate,',
        () {
          late UnitWorld world;
          late Teammate next;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            await File('$scripts/after.sh').writeAsString(
              'ps -o pgid= -p \$\$ | tr -d " " > $scripts/after.pgid\n'
              'read go < $scripts/gate\n',
            );
            final first = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''',
            )).coordinator;
            final repository = world.repositoryOf(first);
            await world.units.land(first.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(() => noted('$scripts/after.pgid'));
            addTearDown(() => killGroupIfRunning('$scripts/after.pgid'));
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              state: world.state,
              units: world.units,
              asks: world.chats.asks,
              wakes: world.wakes,
              decisions: world.decisions,
            ).delete(first.chatId);
            await say(scripts, 'go');
            await world.units.lands;
            await File('$scripts/after.pgid').delete();
            next = await coordinatorIn(world.chats, cwd: repository);
            final implementer = await world.member(
              next,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              next,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.passedWith(
              next,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(next, {'second.txt': 'S81\n'}),
            );
            await world.units.land(next.token, [
              'S81',
            ], message: 'feat: Add S81');
            await until(() => noted('$scripts/after.pgid'));
          });

          group(
            'when the server stops, S81\'s script runner is killed, and the server restarts,',
            () {
              late UnitLand recovered;
              late List<String> wake;

              setUpAll(() async {
                await world.restart(
                  whileDown: () => killGroupOf('$scripts/after.pgid'),
                );
                await world.units.lands;
                recovered = (await world.landsOf(next)).single;
                wake = (await world.wakesOf(
                  next,
                )).where((line) => line.startsWith('unit S81 landed')).toList();
              });

              test('then the lost script fails S81\'s land.', () {
                expect(recovered.phase, LandPhase.failed);
              });

              test(
                'then the coordinator is woken with S81\'s unknown script outcome.',
                () {
                  expect(wake, [
                    'unit S81 landed as ${recovered.commit!.substring(0, 7)} · its '
                        'after-land script\'s outcome is unknown after a restart',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S80 passed on main, its first land failed as its patch didn\'t apply in its new worktree, which a post-checkout hook changed, that worktree left half made, and S80 given back,',
        () {
          late UnitWorld world;
          late ({Teammate coordinator, Teammate implementer, Teammate reviewer})
          team;
          late Teammate coordinator;
          late String hook;
          late UnitLand first;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            );
            coordinator = team.coordinator;
            final repository = world.repositoryOf(coordinator);
            hook = '$repository/.git/hooks/post-checkout';
            writeExecutable(
              hook,
              '#!/bin/sh\n'
              'case "\$PWD" in */.ruddr/land_*)\n'
              '  echo changed > notes.txt\n'
              ';; esac\n',
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            first = (await world.landsOf(coordinator)).single;
          });

          group(
            'when the hook is gone, S80 is passed again in round 2, and lands again,',
            () {
              late TeamUnit unit;
              late bool firstWorktreeStays;

              setUpAll(() async {
                await File(hook).delete();
                await passedAgain(world, team, 'S80', round: 2);
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await world.units.lands;
                unit = await world.unitOf(coordinator, 'S80');
                firstWorktreeStays = Directory(
                  '${world.repositoryOf(coordinator)}/.ruddr/land_${first.key}',
                ).existsSync();
              });

              test('then S80 is landed.', () {
                expect(unit.status, UnitStatus.landed);
              });

              test('then its first land\'s half made worktree is gone.', () {
                expect(firstWorktreeStays, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given a team whose S80 land failed by its check\'s exit 3, its worktree and its log kept,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late UnitLand failed;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    check: exit 3
''',
            )).coordinator;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            failed = (await world.landsOf(coordinator)).single;
          });

          group('when its coordinator\'s chat is deleted,', () {
            late List<UnitLand> left;
            late List<bool> made;

            setUpAll(() async {
              await ChatDeletes(
                agents: world.chats.agents,
                list: world.chats.list,
                transcripts: world.chats.transcripts,
                state: world.state,
                units: world.units,
                asks: world.chats.asks,
                wakes: world.wakes,
                decisions: world.decisions,
              ).delete(coordinator.chatId);
              left = await world.landsOf(coordinator);
              made = [
                Directory(failed.worktree!).existsSync(),
                File('${failed.worktree}.log').existsSync(),
              ];
            });

            test('then its land record is gone.', () {
              expect(left, isEmpty);
            });

            test('then its worktree and its log are gone.', () {
              expect(made, [false, false]);
            });
          });
        },
      );

      group(
        'Given a deleted team whose S80 land failed by its check\'s exit 3, its worktree and its log kept, its coordinator\'s chat deleted while the units weren\'t told of it, as a stop between the agents\' forgetting and the units\' leaves it, and a live team in the same repository whose S81 land failed the same way,',
        () {
          late UnitWorld world;
          late Teammate deleted;
          late Teammate live;
          late UnitLand gone;
          late UnitLand kept;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            deleted = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    check: exit 3
''',
            )).coordinator;
            final repository = world.repositoryOf(deleted);
            await world.units.land(deleted.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            gone = (await world.landsOf(deleted)).single;
            live = await coordinatorIn(world.chats, cwd: repository);
            final implementer = await world.member(
              live,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              live,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.passedWith(
              live,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(live, {'second.txt': 'S81\n'}),
            );
            await world.units.land(live.token, [
              'S81',
            ], message: 'feat: Add S81');
            await world.units.lands;
            kept = (await world.landsOf(live)).single;
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              state: world.state,
              asks: world.chats.asks,
              wakes: world.wakes,
              decisions: world.decisions,
            ).delete(deleted.chatId);
          });

          group('when the server restarts,', () {
            late List<UnitLand> deletedLands;
            late List<bool> deletedMade;
            late List<UnitLand> liveLands;
            late List<bool> liveMade;

            setUpAll(() async {
              await world.restart();
              await world.units.lands;
              deletedLands = await world.landsOf(deleted);
              deletedMade = [
                Directory(gone.worktree!).existsSync(),
                File('${gone.worktree}.log').existsSync(),
              ];
              liveLands = await world.landsOf(live);
              liveMade = [
                Directory(kept.worktree!).existsSync(),
                File('${kept.worktree}.log').existsSync(),
              ];
            });

            test('then the deleted team\'s land record is gone.', () {
              expect(deletedLands, isEmpty);
            });

            test(
              'then the deleted team\'s land worktree and its log are gone.',
              () {
                expect(deletedMade, [false, false]);
              },
            );

            test('then the live team\'s land record stays, failed.', () {
              expect(
                [
                  for (final land in liveLands) (land.key, land.phase),
                ],
                [(kept.key, LandPhase.failed)],
              );
            });

            test('then the live team\'s land worktree and its log stay.', () {
              expect(liveMade, [true, true]);
            });
          });
        },
      );

      group(
        'Given S80 checking at a gate, its coordinator\'s chat deleted, on a server whose writes stop once its land\'s delete is written,',
        () {
          late UnitWorld world;
          late Teammate deleted;
          late String scripts;
          late UnitLand checking;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            deleted = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            await world.units.land(deleted.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            checking = (await world.landsOf(deleted)).single;
            await world.restartStoppingWhen(
              () async =>
                  (await world.landsOf(deleted)).firstOrNull?.deletedAt != null,
            );
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              state: world.state,
              units: world.units,
              asks: world.chats.asks,
              wakes: world.wakes,
              decisions: world.decisions,
            ).delete(deleted.chatId);
          });

          group(
            'when its check passes, the land is let go up to its delete\'s record, and the server restarts,',
            () {
              late List<UnitLand> left;
              late List<bool> made;

              setUpAll(() async {
                await say(scripts, 'long');
                await world.units.lands;
                await world.restart();
                await world.units.lands;
                left = await world.landsOf(deleted);
                made = [
                  Directory(checking.worktree!).existsSync(),
                  File('${checking.worktree}.log').existsSync(),
                  File('${checking.worktree}.exit').existsSync(),
                  File('${checking.worktree}.lock').existsSync(),
                ];
              });

              test('then the land record is gone.', () {
                expect(left, isEmpty);
              });

              test(
                'then its worktree, its log, its exit status and its lock are gone.',
                () {
                  expect(made, [false, false, false, false]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked under a guard that writes its memory beside the check\'s log by a command that fails with exit 3 for S80\'s round 1, and S80 passed in round 1, its first land failed by that exit 3 and S80 given back,',
        () {
          late UnitWorld world;
          late ({Teammate coordinator, Teammate implementer, Teammate reviewer})
          team;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final scripts = await scratchFolder('land');
            await File('$scripts/guard.sh').writeAsString(
              'log=\$1; shift; : > "\${log%.log}.mem.tsv"; '
              '"\$@" > "\$log" 2>&1\n',
            );
            team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects:
                  '''
projects:
  app:
    branch: main
    guard: sh $scripts/guard.sh
    check: '! grep -q "S80 round 1" notes.txt || exit 3'
''',
            );
            coordinator = team.coordinator;
            repository = world.repositoryOf(coordinator);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
          });

          group(
            'when S80 is passed again in round 2 and lands again, its check passing,',
            () {
              late TeamUnit unit;
              late List<String> left;

              setUpAll(() async {
                await passedAgain(world, team, 'S80', round: 2);
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await world.units.lands;
                unit = await world.unitOf(coordinator, 'S80');
                left = [
                  for (final entry in Directory(
                    '$repository/.ruddr',
                  ).listSync())
                    if (entry.path.contains('/.ruddr/land_')) entry.path,
                ];
              });

              test('then S80 is landed.', () {
                expect(unit.status, UnitStatus.landed);
              });

              test(
                'then nothing either land made for its check is left in app\'s .ruddr, the guard\'s files too.',
                () {
                  expect(left, isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 passed in round 1, its review worktree kept from its review, its land failed by its check\'s exit 3, its worktree and its log kept,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String review;
          late String land;
          late List<bool> made;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    check: exit 3
''',
            )).coordinator;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            review = '${world.repositoryOf(coordinator)}/.ruddr/review-s80';
            land = (await world.landsOf(coordinator)).single.worktree!;
            made = [
              Directory(review).existsSync(),
              Directory(land).existsSync(),
              File('$land.log').existsSync(),
            ];
          });

          group('when you drop S80,', () {
            late String printed;
            late List<bool> left;
            late String worktrees;

            setUpAll(() async {
              printed = await world.units.drop(coordinator.token, 'S80');
              left = [
                Directory(review).existsSync(),
                Directory(land).existsSync(),
                File('$land.log').existsSync(),
              ];
              worktrees = await world.git(world.repositoryOf(coordinator), [
                'worktree',
                'list',
              ]);
            });

            test('then it prints that S80 is dropped.', () {
              expect(printed, 'S80 · dropped');
            });

            test(
              'then its review worktree, and its failed land\'s worktree and log, are gone, from git\'s list too.',
              () {
                expect(
                  [
                    made,
                    left,
                    worktrees.contains(review) || worktrees.contains(land),
                  ],
                  [
                    [true, true, true],
                    [false, false, false],
                    false,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that fails with exit 3 for S80\'s round 1, S80 passed in round 1, its first land failed by that exit 3, its worktree and its log kept, and S80 given back, '
        'and another git holding the index of app\'s main,',
        () {
          late UnitWorld world;
          late ({Teammate coordinator, Teammate implementer, Teammate reviewer})
          team;
          late Teammate coordinator;
          late String land;
          late List<bool> made;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    check: '! grep -q "S80 round 1" notes.txt || exit 3'
''',
            );
            coordinator = team.coordinator;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            land = (await world.landsOf(coordinator)).single.worktree!;
            made = [
              Directory(land).existsSync(),
              File('$land.log').existsSync(),
            ];
            final lock = File(
              '${world.repositoryOf(coordinator)}/.git/index.lock',
            );
            await lock.create();
            addTearDown(lock.delete);
          });

          group(
            'when S80 is passed again in round 2 and lands again, its check passing,',
            () {
              late TeamUnit unit;
              late String words;
              late List<bool> left;

              setUpAll(() async {
                await passedAgain(world, team, 'S80', round: 2);
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await world.units.lands;
                unit = await world.unitOf(coordinator, 'S80');
                words = (await world.landsOf(coordinator)).last.words!;
                left = [
                  Directory(land).existsSync(),
                  File('$land.log').existsSync(),
                ];
              });

              test(
                'then S80 is landed, though main\'s index didn\'t take its files.',
                () {
                  expect(
                    [unit.status, words],
                    [
                      UnitStatus.landed,
                      contains('index didn\'t take its files'),
                    ],
                  );
                },
              );

              test('then its first land\'s worktree and log are gone.', () {
                expect(
                  [made, left],
                  [
                    [true, true],
                    [false, false],
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 passed in round 1, landing, its check waiting at its gate, its worktree and its log made,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;
          late String land;
          late List<bool> made;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            )).coordinator;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            land = (await world.landsOf(coordinator)).single.worktree!;
            made = [
              Directory(land).existsSync(),
              File('$land.log').existsSync(),
            ];
          });

          group('when you drop S80, and its check then fails,', () {
            late String printed;
            late LandPhase phase;
            late List<bool> left;
            late String worktrees;

            setUpAll(() async {
              printed = await world.units.drop(coordinator.token, 'S80');
              await say(scripts, 'short');
              await world.units.lands;
              phase = (await world.landsOf(coordinator)).single.phase;
              left = [
                Directory(land).existsSync(),
                File('$land.log').existsSync(),
              ];
              worktrees = await world.git(world.repositoryOf(coordinator), [
                'worktree',
                'list',
              ]);
            });

            test('then S80 is dropped, and its land failed.', () {
              expect([printed, phase], ['S80 · dropped', LandPhase.failed]);
            });

            test(
              'then its land\'s worktree and log are gone, from git\'s list too.',
              () {
                expect(
                  [made, left, worktrees.contains(land)],
                  [
                    [true, true],
                    [false, false],
                    false,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 landed and S81 passed, both in round 1, '
        'and what an older server left in app\'s .ruddr while it was down: S80\'s review worktree, land-s80 and land-s81 worktrees from before S164, each with its log, and a guard\'s file of S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String ruddr;
          late UnitLand landed;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            );
            coordinator = team.coordinator;
            await world.inReview(
              coordinator,
              team.implementer,
              team.reviewer,
              'S81',
              round: 1,
            );
            await world.units.pass(team.reviewer.token, 'S81');
            await world.endTurn(team.reviewer);
            await world.units.land(
              coordinator.token,
              ['S80'],
              message: 'feat: Add S80',
            );
            await world.units.lands;
            landed = (await world.landsOf(coordinator)).single;
            ruddr = '${world.repositoryOf(coordinator)}/.ruddr';
          });

          group('when the server restarts,', () {
            late List<String> names;
            late String worktrees;

            setUpAll(() async {
              final repository = world.repositoryOf(coordinator);
              await world.restart(
                whileDown: () async {
                  await world.git(repository, [
                    'worktree',
                    'add',
                    '-q',
                    '--detach',
                    '$ruddr/review-s80',
                    'main',
                  ]);
                  for (final unit in ['s80', 's81']) {
                    await Directory('$ruddr/land-$unit').create();
                    await File('$ruddr/land-$unit.log').writeAsString('');
                  }
                  await File(
                    '$ruddr/land-${landed.key}.mem.tsv',
                  ).writeAsString('');
                },
              );
              names = [
                for (final entry in Directory(ruddr).listSync())
                  entry.path.substring(ruddr.length + 1),
              ]..sort();
              worktrees = await world.git(repository, ['worktree', 'list']);
            });

            test(
              'then S80\'s leftovers are gone, its review worktree from git\'s list too.',
              () {
                expect(
                  [
                    [
                      for (final name in names)
                        if (name.contains('s80') || name.contains(landed.key))
                          name,
                    ],
                    worktrees.contains('$ruddr/review-s80'),
                  ],
                  [<String>[], false],
                );
              },
            );

            test(
              'then S81\'s review worktree, and land-s81 with its log, stay.',
              () {
                expect(
                  names,
                  containsAll(['land-s81', 'land-s81.log', 'review-s81']),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose S80 land failed by its check\'s exit 3, its worktree and its log kept, and in its repository\'s .ruddr a land\'s worktree and log whose key no land holds, and an old land-s166 folder,',
        () {
          late UnitWorld world;
          late String repository;
          late UnitLand failed;
          late String orphan;
          late String old;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    check: exit 3
''',
            )).coordinator;
            repository = world.repositoryOf(coordinator);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await world.units.lands;
            failed = (await world.landsOf(coordinator)).single;
            orphan = '$repository/.ruddr/land-0123456789abcdef';
            await world.git(repository, [
              'worktree',
              'add',
              '-q',
              '--detach',
              orphan,
              'main',
            ]);
            await File('$orphan.log').writeAsString('an old check\n');
            old = '$repository/.ruddr/land-s166';
            await Directory(old).create();
          });

          group('when the server restarts,', () {
            late List<bool> orphanMade;
            late List<bool> failedMade;
            late bool oldStays;
            late String worktrees;

            setUpAll(() async {
              await world.restart();
              await world.units.lands;
              orphanMade = [
                Directory(orphan).existsSync(),
                File('$orphan.log').existsSync(),
              ];
              failedMade = [
                Directory(failed.worktree!).existsSync(),
                File('${failed.worktree}.log').existsSync(),
              ];
              oldStays = Directory(old).existsSync();
              worktrees = await world.git(repository, ['worktree', 'list']);
            });

            test(
              'then the worktree and the log no land holds are gone, from git\'s list too.',
              () {
                expect(
                  [...orphanMade, worktrees.contains(orphan)],
                  [false, false, false],
                );
              },
            );

            test('then S80\'s failed land keeps its worktree and its log.', () {
              expect(failedMade, [true, true]);
            });

            test('then the old land-s166 folder stays.', () {
              expect(oldStays, isTrue);
            });
          });
        },
      );
      group(
        'Given S80 whose landed write is durable but its answer is held, and another team with S81 passed in the same repository,',
        () {
          late UnitWorld world;
          late Teammate first;
          late Teammate next;
          late Completer<void> release;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            first = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            )).coordinator;
            next = await coordinatorIn(
              world.chats,
              cwd: world.repositoryOf(first),
            );
            final implementer = await world.member(
              next,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              next,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.passedWith(
              next,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(next, {'second.txt': 'S81\n'}),
            );
            final held = Completer<void>();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            await world.restartAnsweringAfter(() async {
              if (held.isCompleted) return;
              final row = (await world.landsOf(first)).firstOrNull;
              if (row?.phase != LandPhase.landed) return;
              held.complete();
              await release.future;
            });
            await world.units.land(first.token, [
              'S80',
            ], message: 'feat: Add S80');
            await held.future;
          });

          group(
            'when S80\'s coordinator is deleted, S81 is queued, and S80\'s final write answer arrives,',
            () {
              late TeamUnit unit;
              late List<UnitLand> lands;

              setUpAll(() async {
                await ChatDeletes(
                  agents: world.chats.agents,
                  list: world.chats.list,
                  transcripts: world.chats.transcripts,
                  state: world.state,
                  units: world.units,
                  asks: world.chats.asks,
                  wakes: world.wakes,
                  decisions: world.decisions,
                ).delete(first.chatId);
                await world.units.land(next.token, [
                  'S81',
                ], message: 'feat: Add S81');
                release.complete();
                await world.units.lands;
                unit = await world.unitOf(next, 'S81');
                lands = await world.landsOf(next);
              });

              test('then S81 completes its own land.', () {
                expect(unit.status, UnitStatus.landed);
              });

              test('then S81\'s land record ends as landed.', () {
                expect(lands.map((land) => land.phase).toList(), [
                  LandPhase.landed,
                ]);
              });
            },
          );
        },
      );
      group(
        'Given S80 passed on main, checked by a command that exits 3, and the server started again with its start\'s cleanup waiting on its read of the lands,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Completer<void> release;
          late Future<void> restarting;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = (await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
    check: exit 3
''',
            )).coordinator;
            final held = Completer<void>();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            // The units' and the wakes' starts read first: the third answer
            // is the cleanup's read of the lands (mechanics only).
            var answers = 0;
            restarting = world.restartAnsweringAfter(() async {
              if (++answers != 3) return;
              held.complete();
              await release.future;
            });
            await held.future;
          });

          group(
            'when S80 is landed as the cleanup waits, and the cleanup then goes on,',
            () {
              late List<UnitLand> rows;
              late List<bool> made;
              late UnitLand failed;

              setUpAll(() async {
                final landing = world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await until(
                  () => world.logLines.contains(
                    'a land waits for the start\'s cleanup of the lands',
                  ),
                );
                release.complete();
                await restarting;
                await landing;
                await world.units.lands;
                rows = await world.landsOf(coordinator);
                failed = rows.single;
                made = [
                  Directory(failed.worktree!).existsSync(),
                  File('${failed.worktree}.log').existsSync(),
                ];
              });

              test('then its failed land keeps its own row.', () {
                expect(
                  rows.map((land) => (land.key, land.phase)).toList(),
                  [(failed.key, LandPhase.failed)],
                );
              });

              test('then its worktree and its log stay.', () {
                expect(made, [true, true]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [world]'s coordinator, its implementer and its reviewer, in a team whose
/// settings' projects are [projects], and [name] passed in [round], its
/// patch adding the named unit and round to notes.txt (mechanics only).
Future<({Teammate coordinator, Teammate implementer, Teammate reviewer})>
passedUnit(
  UnitWorld world,
  String name, {
  required int round,
  required String projects,
}) async {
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
  await File(world.teamYaml).writeAsString('$quietTeam\n$projects');
  await world.inReview(coordinator, implementer, reviewer, name, round: round);
  await world.units.pass(reviewer.token, name);
  await world.endTurn(reviewer);
  return (
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
  );
}

/// The settings' `projects:` for a project app landing on main, checked
/// by [gatedCheck] in [scripts] for a land whose patches add [unit]'s line
/// to notes.txt, and passing at once for any other (mechanics only).
String gatedFor(
  String scripts, {
  required String unit,
  required String passingWord,
  required int failureExit,
}) =>
    '''
projects:
  app:
    branch: main
    check: 'git diff --cached HEAD -- notes.txt | grep -q "^+$unit round" || exit 0; ${gatedCheck(scripts, passingWord: passingWord, failureExit: failureExit)}'
''';

/// Has [team]'s implementer, given [name] back, hand its round [round] in
/// with a patch adding the named unit and round to notes.txt, and its
/// reviewer pass it, each resting after (mechanics only).
Future<void> passedAgain(
  UnitWorld world,
  ({Teammate coordinator, Teammate implementer, Teammate reviewer}) team,
  String name, {
  required int round,
}) async {
  await world.watchWith(
    team.implementer,
    'unit $name findings, round ${round - 1}',
  );
  await world.units.done(
    team.implementer.token,
    name,
    await world.patchAdding(team.coordinator, '$name round $round'),
    '',
  );
  await world.endTurn(team.implementer);
  await world.watchWith(team.reviewer, 'unit $name to review, round $round');
  await world.units.pass(team.reviewer.token, name);
  await world.endTurn(team.reviewer);
}
