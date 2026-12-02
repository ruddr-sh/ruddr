import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/merge_drivers.dart';
import 'support/unit_world.dart';

/// A land's git runs as yours does (S303): with the PATH your login shell
/// gives (ThisMachine.toolEnvironment), so a merge driver of yours merges
/// its three-way applies as it does your rebase, and a file git leaves
/// unmerged goes back as a conflict, as it does in your terminal's git.
/// Every file merges by the driver drv, which runs `merge-lines %O %A
/// %B`; merge-lines is git's own merge of a file. The server's own PATH is
/// /usr/bin:/bin. lines.txt is twelve numbered lines, `1` to `12`, one a
/// line.
void main() {
  withServerpod(
    'A land merged by your merge driver',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, merge-lines in the folder your login shell\'s profile puts on its PATH, tools/bin under your home, which the server\'s own PATH doesn\'t reach, '
        'and S80 and S81 passed, S80 changing line 3 of lines.txt to three, S81 changing line 9 to nine, so S81 merges three-way once S80 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String before;

          setUpAll(() async {
            final (:tools, :home) = await toolsFound(
              profileFolder: 'tools/bin',
              serverPath: '/usr/bin:/bin',
            );
            await mergeFileProgram('$home/tools/bin/merge-lines');
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              tools: tools,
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await mergeDriverIn(
              repository,
              driver: 'drv',
              command: 'merge-lines %O %A %B',
              files: '*',
            );
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\nthree\n4\n5\n6\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\n6\n7\n8\nnine\n10\n11\n12\n',
              }),
            );
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late String lines;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              lines = await world.git(repository, ['show', 'main:lines.txt']);
            });

            test('then main holds both, S80\'s commit first.', () {
              expect(landed, 'feat: Add S80\nfeat: Add S81');
            });

            test(
              'then lines.txt on main reads S80\'s three and S81\'s nine.',
              () {
                expect(lines, '1\n2\nthree\n4\n5\n6\n7\n8\nnine\n10\n11\n12');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, merge-lines in the folder your login shell\'s profile puts on its PATH, tools/bin under your home, which the server\'s own PATH doesn\'t reach, '
        'and S80 and S81 passed, S80 changing line 6 of lines.txt to six, S81 changing it to SIX, so S81\'s change conflicts with S80\'s once S80 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late String before;

          setUpAll(() async {
            final (:tools, :home) = await toolsFound(
              profileFolder: 'tools/bin',
              serverPath: '/usr/bin:/bin',
            );
            await mergeFileProgram('$home/tools/bin/merge-lines');
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              tools: tools,
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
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
''');
            repository = world.repositoryOf(coordinator);
            await mergeDriverIn(
              repository,
              driver: 'drv',
              command: 'merge-lines %O %A %B',
              files: '*',
            );
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nSIX\n7\n8\n9\n10\n11\n12\n',
              }),
            );
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              back = await world.unitOf(coordinator, 'S81');
              findings = await world.lineIn(implementer, 'unit S81 findings');
            });

            test('then main holds S80 alone.', () {
              expect(landed, 'feat: Add S80');
            });

            test(
              'then S81 went back to server-implementer, with its findings: a blocker that its patch doesn\'t apply, and the file it conflicts in, lines.txt.',
              () {
                expect(
                  [back.status, findings[1], findings.last],
                  [
                    UnitStatus.fixing,
                    startsWith('blocker: its patch doesn\'t apply on main at '),
                    'a conflict in lines.txt',
                  ],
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
