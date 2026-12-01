import 'dart:io';

import 'package:ruddr_server/src/units/team_settings.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// The team's settings (S79; design page 10, Our workflow, as settings):
/// team.yaml's lanes, members, compaction and stall, read again whenever
/// the file changes; ours is the checkout's; a file that can't be read is
/// refused with its line, and the last good one stays.
void main() {
  group('Given the checkout\'s team.yaml, ours, when the server reads it,', () {
    late TeamWorkflow workflow;

    setUpAll(() {
      workflow = TeamSettings(path: 'team.yaml').current;
    });

    test(
      'then its light lane is the coordinator\'s gate, waking it on nothing more.',
      () {
        expect(workflow.lanes['light'], (
          byCoordinator: true,
          tests: null,
          wakesOnPass: false,
          wakesOnThirdRound: false,
          parksRepeats: false,
        ));
      },
    );

    test(
      'then its standard lane is a reviewer\'s, waking on a pass and a third round, parking a repeat.',
      () {
        expect(workflow.lanes['standard'], (
          byCoordinator: false,
          tests: null,
          wakesOnPass: true,
          wakesOnThirdRound: true,
          parksRepeats: true,
        ));
      },
    );

    test('then its shared lane has the reviewer rewrite the tests.', () {
      expect(workflow.lanes['shared']?.tests, 'reviewer');
    });

    test('then each member has its lane and its reviewer.', () {
      expect(workflow.members, {
        'app-implementer': (lane: 'standard', reviewer: 'app-reviewer'),
        'server-implementer': (lane: 'standard', reviewer: 'server-reviewer'),
        'cli-implementer': (lane: 'standard', reviewer: 'server-reviewer'),
        'light-implementer': (lane: 'light', reviewer: null),
      });
    });

    test(
      'then a reviewer compacts before each unit, an implementer over 250k, and a stall is 15 minutes.',
      () {
        expect(
          (
            workflow.compactReviewer,
            workflow.compactImplementer,
            workflow.stall,
          ),
          (0, 250000, const Duration(minutes: 15)),
        );
      },
    );

    test(
      'then herdr lands on projects, pushed as projects and main, under our guard, with the changelog\'s check and its after-land script.',
      () {
        final herdr = workflow.projects['herdr'];

        expect(
          (
            herdr?.branch,
            herdr?.push.join(' '),
            herdr?.guard,
            herdr?.check,
            herdr?.after,
          ),
          (
            'projects',
            'projects main',
            'GUARD_PROFILE=small '
                '.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
            'dart run tool/changelog.dart check',
            '~/.local/share/ruddr/after-land/herdr.sh',
          ),
        );
      },
    );
  });

  test(
    'Given a team.yaml whose project herdr lands on projects, pushed as projects and main, under our guard, with its check and its after-land script, when the server reads it, then herdr lands as it says.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    push: [projects, main] # main follows projects
    guard: GUARD_PROFILE=small .agents/skills/design-qa-coordinator/scripts/guarded-test.sh
    check: dart run tool/changelog.dart check
    after: ~/.local/share/ruddr/after-land/herdr.sh
''');

      final projects = TeamSettings(path: path).current.projects;

      expect(
        [
          for (final MapEntry(key: name, value: land) in projects.entries)
            (
              name,
              land.branch,
              land.push.join(' '),
              land.guard,
              land.check,
              land.after,
            ),
        ],
        [
          (
            'herdr',
            'projects',
            'projects main',
            'GUARD_PROFILE=small '
                '.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
            'dart run tool/changelog.dart check',
            '~/.local/share/ruddr/after-land/herdr.sh',
          ),
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose project herdr lands on fix/ação, when the server reads it, then herdr lands on fix/ação.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(
        path,
      ).writeAsString('projects:\n  herdr:\n    branch: fix/ação\n');

      final settings = TeamSettings(path: path);

      expect(
        (settings.current.projects['herdr']?.branch, settings.refusal),
        ('fix/ação', null),
      );
    },
  );

  test(
    'Given a team.yaml whose project herdr lands on projects, pushed as projects and main, and names team Payments landing on cloud in herdr-cloud, pushed as cloud, with its own check and after-land script, '
    'when the server reads it, then Payments lands as it says, herdr as it did.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    push: [projects, main]
    teams:
      Payments:
        branch: cloud
        worktree: herdr-cloud
        push: [cloud]
        check: dart analyze
        after: ~/after-cloud.sh
''');

      final herdr = TeamSettings(path: path).current.projects['herdr'];
      final payments = herdr?.teams['Payments'];

      expect(
        [
          [herdr?.branch, herdr?.push],
          [
            payments?.branch,
            payments?.worktree,
            payments?.push,
            payments?.check,
            payments?.after,
          ],
        ],
        [
          [
            'projects',
            ['projects', 'main'],
          ],
          [
            'cloud',
            'herdr-cloud',
            ['cloud'],
            'dart analyze',
            '~/after-cloud.sh',
          ],
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose team Payments gives its worktree in full, /work/herdr-cloud, '
    'when the server reads it, then it is refused on that line: a worktree is its path from the repository\'s parent.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    teams:
      Payments:
        branch: cloud
        worktree: /work/herdr-cloud
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 7: team Payments\'s worktree is its path from the repository\'s '
        'parent, as herdr-cloud, not /work/herdr-cloud',
      );
    },
  );

  test(
    'Given a team.yaml whose project herdr has parts server, client and app, app reading client, and checkers here-1, with 6 cores and 8 test jobs, and here-2, taking server and client lands, '
    'when the server reads it, then herdr is checked by here-1, then here-2, as it says, and app reads client.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    parts:
      server: { paths: [ruddr_server/] }
      client: { paths: [ruddr_client/] }
      app: { paths: [ruddr_flutter/], reads: [client] }
    checkers:
      here-1: { cores: 6, jobs: 8 }
      here-2: { parts: [server, client] }
''');

      final herdr = TeamSettings(path: path).current.projects['herdr'];

      expect(
        [
          for (final checker in herdr?.checkers ?? const [])
            [checker.name, checker.cores, checker.jobs, checker.parts],
          [for (final part in herdr?.parts ?? const []) part.reads],
        ],
        [
          ['here-1', 6, 8, null],
          [
            'here-2',
            null,
            null,
            ['server', 'client'],
          ],
          [
            <String>[],
            <String>[],
            ['client'],
          ],
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose checker here-2 takes part web, which herdr hasn\'t, '
    'when the server reads it, then it is refused on that line, naming herdr\'s parts.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    parts:
      server: { paths: [ruddr_server/] }
    checkers:
      here-2:
        parts: [web]
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 8: checker here-2 takes its project\'s parts, server, not web',
      );
    },
  );

  test(
    'Given a team.yaml whose project herdr has parts server and app, and checkers server-only, taking server lands, and app-only, taking app lands, '
    'when the server reads it, then it is refused on the checkers\' line: none takes a land of server and app.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    parts:
      server: { paths: [ruddr_server/] }
      app: { paths: [ruddr_flutter/] }
    checkers:
      server-only: { parts: [server] }
      app-only: { parts: [app] }
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 8: project herdr\'s checkers leave a land of server and app to '
        'none: one takes all its parts',
      );
    },
  );

  test(
    'Given a team.yaml whose checker is named here_1, '
    'when the server reads it, then it is refused on that line: a checker\'s name is letters, digits and -.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    checkers:
      here_1: {}
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 5: a checker\'s name is letters, digits and -, as here-1, not '
        'here_1',
      );
    },
  );

  test(
    'Given a team.yaml whose checker here-1 has 0 cores, '
    'when the server reads it, then it is refused on that line: cores are a whole number from 1.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    checkers:
      here-1:
        cores: 0
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker here-1\'s cores is a whole number from 1',
      );
    },
  );

  test(
    'Given a team.yaml whose part app reads part web, which herdr hasn\'t, '
    'when the server reads it, then it is refused on app\'s line, naming herdr\'s other parts.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  herdr:
    branch: projects
    parts:
      client: { paths: [ruddr_client/] }
      app: { paths: [ruddr_flutter/], reads: [web] }
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: part app reads another of project herdr\'s parts, client, '
        'not web',
      );
    },
  );

  group('Given a team.yaml read once with stall: 30m,', () {
    late String path;
    late TeamSettings settings;
    late List<String> logged;

    setUp(() async {
      path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('stall: 30m\n');
      logged = [];
      settings = TeamSettings(path: path, log: logged.add);
      settings.current;
    });

    test(
      'when it\'s rewritten with stall: 10m, then 10 minutes is read.',
      () async {
        await File(path).writeAsString('stall: 10m # sooner\n');

        expect(settings.current.stall, const Duration(minutes: 10));
      },
    );

    group('when it\'s rewritten with a lane that names no reviewer,', () {
      late TeamWorkflow workflow;

      setUp(() async {
        await File(
          path,
        ).writeAsString('stall: 10m\nlanes:\n  odd:\n    wake: [pass]\n');
        workflow = settings.current;
      });

      test('then the last good settings stay, with their stall.', () {
        expect(workflow.stall, const Duration(minutes: 30));
      });

      test('then the file is refused with the lane\'s line.', () {
        expect(
          settings.refusal,
          'line 4: lane odd names who reviews: review: reviewer, or review: '
          'coordinator',
        );
      });

      test('then the refusal is logged.', () {
        expect(
          logged.last,
          'refused $path: ${settings.refusal}; the last '
          'good settings hold',
        );
      });
    });

    test(
      'when it\'s rewritten with a setting it doesn\'t know, then the file is refused with its line.',
      () async {
        await File(path).writeAsString('stall: 10m\nlands: [main]\n');

        expect(
          (settings.current.stall, settings.refusal),
          (
            const Duration(minutes: 30),
            'line 2: no setting lands; one of lanes, members, compact, '
                'stall, projects',
          ),
        );
      },
    );

    test(
      'when it\'s rewritten with a compaction it can\'t read, then the file is refused with its line.',
      () async {
        await File(path).writeAsString('compact:\n  reviewer: sometimes\n');

        expect(
          settings.refusal,
          'line 2: a compaction is before each unit, over <n>k or never, not '
          'sometimes',
        );
      },
    );

    test(
      'when it\'s rewritten with a compaction past the largest number, then the file is refused with its line, and the last good settings stay.',
      () async {
        await File(
          path,
        ).writeAsString('compact:\n  reviewer: over 999999999999999999999k\n');

        expect(
          (settings.current.stall, settings.refusal),
          (
            const Duration(minutes: 30),
            'line 2: 999999999999999999999 is more than 1000000000',
          ),
        );
      },
    );

    test(
      'when it\'s rewritten with a project that names no branch, then the file is refused with the project\'s line.',
      () async {
        await File(
          path,
        ).writeAsString('stall: 10m\nprojects:\n  herdr:\n    push: [main]\n');

        expect(
          settings.refusal,
          'line 4: project herdr names the branch it lands on: branch: '
          'projects',
        );
      },
    );

    test(
      'when it\'s rewritten with a project that pushes a branch no git names, then the file is refused with its line.',
      () async {
        await File(path).writeAsString(
          'projects:\n  herdr:\n    branch: projects\n    push: [main, "-f"]\n',
        );

        expect(settings.refusal, 'line 4: -f is no branch\'s name');
      },
    );

    test(
      'when it\'s rewritten with a project that pushes main.lock, a name git keeps for its locks, then the file is refused with its line.',
      () async {
        await File(path).writeAsString(
          'projects:\n  herdr:\n    branch: projects\n    push: [main.lock]\n',
        );

        expect(settings.refusal, 'line 4: main.lock is no branch\'s name');
      },
    );

    test(
      'when it\'s rewritten with a stall past the largest number, then the file is refused with its line.',
      () async {
        await File(path).writeAsString('stall: 1000000001h\n');

        expect(
          settings.refusal,
          'line 1: 1000000001 is more than 1000000000',
        );
      },
    );

    group('when a folder takes its place, which can\'t be read as a file,', () {
      late TeamWorkflow workflow;

      setUp(() async {
        await File(path).delete();
        await Directory(path).create();
        workflow = settings.current;
      });

      test('then the last good settings stay, with their stall.', () {
        expect(workflow.stall, const Duration(minutes: 30));
      });

      test('then the file is refused as one that can\'t be read.', () {
        expect(settings.refusal, startsWith('can\'t be read: '));
      });

      test('then the refusal is logged.', () {
        expect(
          logged.last,
          'refused $path: ${settings.refusal}; the last good settings hold',
        );
      });
    });

    test('when it\'s removed, then our workflow holds.', () async {
      await File(path).delete();

      expect(
        (settings.current.stall, settings.refusal),
        (TeamWorkflow.fallback.stall, null),
      );
    });
  });

  withServerpod(
    'A unit added on settings that went bad',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose team.yaml, read with our members, then went bad,',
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
            await world.status(implementer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S78', 'Before'),
            );
            await File(world.teamYaml).writeAsString('members: [broken\n');
          });

          group('when it adds S79 for its server-implementer,', () {
            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'After'),
              );
            });

            test(
              'then S79 has the last good settings\' lane and reviewer.',
              () async {
                final unit = await world.unitOf(coordinator, 'S79');
                expect(
                  (unit.lane, unit.reviewer),
                  (
                    'standard',
                    'server-reviewer',
                  ),
                );
              },
            );

            test('then the bad file is logged, refused.', () {
              expect(
                world.logLines,
                contains(startsWith('refused ${world.teamYaml}: line ')),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
