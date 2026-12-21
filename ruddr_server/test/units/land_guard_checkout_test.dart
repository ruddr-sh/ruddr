import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A land's check runs its project's guard from the project's own checkout
/// (L481; S450): a guard given as a path from the repository's top is the
/// project folder's file, never the copy in the land's worktree, on a
/// team's branch of its own or on the project's, so one guard keeps one
/// ledger for every run on the machine. Its log names that guard. A
/// project with no guard runs its checks bare, as before. The guard here
/// notes who it is and each run's name, then runs it (mechanics only).
void main() {
  withServerpod(
    'A land\'s guard from its project\'s checkout',
    (sessionBuilder, _) {
      /// Writes [text] to [path] as a file that runs (mechanics only).
      Future<void> runnable(String path, String text) async {
        await File(path).create(recursive: true);
        await Process.run('chmod', ['+x', path]);
        await File(path).writeAsString(text);
      }

      /// A guard that notes [who], the path it was run by and the name of
      /// each run it takes in [scripts]' guarded.txt, then runs it.
      String guardNoting(String who, String scripts) =>
          '#!/bin/sh\nshift; echo "$who \$0 \$GUARD_KEY" >> $scripts/guarded.txt; "\$@"\n';

      group(
        'Given a project app landing on main under its guard tool/guard.sh, which notes "project", the path it was run by and each run\'s name, its check `true`, '
        'and its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud, whose commit makes its copy of tool/guard.sh note "copy" instead, '
        'and Payments\'s S134 passed, its patch adding "S134 round 1" to notes.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String home;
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
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            final repository = world.repositoryOf(coordinator);
            home = Directory(repository).resolveSymbolicLinksSync();
            scripts = await scratchFolder('land');
            await runnable(
              '$repository/tool/guard.sh',
              guardNoting('project', scripts),
            );
            await world.commitWriting(coordinator, {
              'tool/guard.sh': guardNoting('project', scripts),
            });
            final cloud = '${Directory(repository).parent.path}/app-cloud';
            await world.git(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'cloud',
              cloud,
              'main',
            ]);
            await File('$cloud/notes.txt').writeAsString('first\ncloud\n');
            await File(
              '$cloud/tool/guard.sh',
            ).writeAsString(guardNoting('copy', scripts));
            await world.git(cloud, ['add', 'notes.txt', 'tool/guard.sh']);
            await world.git(cloud, [
              '-c',
              'user.name=Test',
              '-c',
              'user.email=test@example.com',
              'commit',
              '-q',
              '-m',
              'feat: Start the cloud',
            ]);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    guard: tool/guard.sh
    check: 'true'
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S134',
              await world.patchAdding(
                coordinator,
                'S134 round 1',
                worktree: cloud,
              ),
            );
          });

          group('when you land S134,', () {
            late List<String> guarded;
            late TeamUnit unit;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S134',
              ], message: 'feat: Add S134\'s line');
              await world.units.lands;
              guarded = await File('$scripts/guarded.txt').readAsLines();
              unit = await world.unitOf(coordinator, 'S134');
            });

            test(
              'then its check ran under app\'s own guard, by its path in app\'s checkout, never app-cloud\'s copy.',
              () {
                expect(guarded, ['project $home/tool/guard.sh land - check']);
              },
            );

            test('then S134 is landed.', () {
              expect(unit.status, UnitStatus.landed);
            });
          });
        },
      );

      group(
        'Given a project app landing on main under its guard tool/guard.sh, which notes "project", the path it was run by and each run\'s name, its check `true`, '
        'and S80 passed, its patch making tool/guard.sh note "patched" instead and writing s80.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String home;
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
            final repository = world.repositoryOf(coordinator);
            home = Directory(repository).resolveSymbolicLinksSync();
            scripts = await scratchFolder('land');
            await runnable(
              '$repository/tool/guard.sh',
              guardNoting('project', scripts),
            );
            await world.commitWriting(coordinator, {
              'tool/guard.sh': guardNoting('project', scripts),
            });
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    guard: tool/guard.sh
    check: 'true'
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'tool/guard.sh': guardNoting('patched', scripts),
                's80.txt': 'S80\n',
              }),
            );
          });

          group('when you land S80,', () {
            late List<String> guarded;
            late TeamUnit unit;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;
              guarded = await File('$scripts/guarded.txt').readAsLines();
              unit = await world.unitOf(coordinator, 'S80');
            });

            test(
              'then its check ran under app\'s guard as its checkout holds it, by its path there, never the patched copy in its worktree.',
              () {
                expect(guarded, ['project $home/tool/guard.sh land - check']);
              },
            );

            test('then S80 is landed.', () {
              expect(unit.status, UnitStatus.landed);
            });
          });
        },
      );

      group(
        'Given a project app landing on main under no guard, its check `true`, and S81 passed, writing s81.txt,',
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'true'
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {'s81.txt': 'S81\n'}),
            );
          });

          group('when you land S81,', () {
            late TeamUnit unit;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S81',
              ], message: 'feat: Add S81');
              await world.units.lands;
              unit = await world.unitOf(coordinator, 'S81');
            });

            test('then S81 is landed.', () {
              expect(unit.status, UnitStatus.landed);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
