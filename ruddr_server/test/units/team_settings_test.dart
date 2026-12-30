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
      'then kestrel lands on projects, pushed as projects and main, under our guard, with the changelog\'s check and its after-land script.',
      () {
        final kestrel = workflow.projects['kestrel'];

        expect(
          (
            kestrel?.branch,
            kestrel?.push.join(' '),
            kestrel?.guard,
            kestrel?.check,
            kestrel?.after,
          ),
          (
            'projects',
            'projects main',
            'GUARD_PROFILE=small '
                '.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
            'dart run tool/changelog.dart check',
            '~/.local/share/ruddr/after-land/kestrel.sh',
          ),
        );
      },
    );
  });

  test(
    'Given a team.yaml whose project kestrel lands on projects, pushed as projects and main, under our guard, with its check and its after-land script, when the server reads it, then kestrel lands as it says.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    push: [projects, main] # main follows projects
    guard: GUARD_PROFILE=small .agents/skills/design-qa-coordinator/scripts/guarded-test.sh
    check: dart run tool/changelog.dart check
    after: ~/.local/share/ruddr/after-land/kestrel.sh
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
            'kestrel',
            'projects',
            'projects main',
            'GUARD_PROFILE=small '
                '.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
            'dart run tool/changelog.dart check',
            '~/.local/share/ruddr/after-land/kestrel.sh',
          ),
        ],
      );
    },
  );

  test(
    'Given no team.yaml yet, as at a first install\'s first start, '
    'when the server reads it, '
    'then the workflow is the one it falls back on, and the log says nothing.',
    () async {
      final logged = <String>[];
      final settings = TeamSettings(
        path: '${await scratchFolder('team')}/team.yaml',
        log: logged.add,
      );

      final workflow = settings.current;

      expect([workflow, logged], [TeamWorkflow.fallback, isEmpty]);
    },
  );

  test(
    'Given a team.yaml the server read, '
    'when it goes, and the server reads it again, '
    'then the log says that it\'s missing.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(
        path,
      ).writeAsString('projects:\n  kestrel:\n    branch: main\n');
      final logged = <String>[];
      final settings = TeamSettings(path: path, log: logged.add);
      settings.current;

      await File(path).delete();
      settings.current;

      expect(logged, [
        'no team settings: $path is missing; the fallback holds',
      ]);
    },
  );

  test(
    'Given a team.yaml whose project kestrel lands on fix/ação, when the server reads it, then kestrel lands on fix/ação.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(
        path,
      ).writeAsString('projects:\n  kestrel:\n    branch: fix/ação\n');

      final settings = TeamSettings(path: path);

      expect(
        (settings.current.projects['kestrel']?.branch, settings.refusal),
        ('fix/ação', null),
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel lands on projects, pushed as projects and main, and names team Payments landing on cloud in kestrel-cloud, pushed as cloud, with its own check and after-land script, '
    'when the server reads it, then Payments lands as it says, kestrel as it did.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    push: [projects, main]
    teams:
      Payments:
        branch: cloud
        worktree: kestrel-cloud
        push: [cloud]
        check: dart analyze
        after: ~/after-cloud.sh
''');

      final kestrel = TeamSettings(path: path).current.projects['kestrel'];
      final payments = kestrel?.teams['Payments'];

      expect(
        [
          [kestrel?.branch, kestrel?.push],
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
            'kestrel-cloud',
            ['cloud'],
            'dart analyze',
            '~/after-cloud.sh',
          ],
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel lands on projects by pull request, prs: true, and project heron names no prs, '
    'when the server reads it, then kestrel lands by pull request, and heron as before (S425).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    prs: true
  heron:
    branch: main
''');

      final projects = TeamSettings(path: path).current.projects;

      expect([projects['kestrel']?.prs, projects['heron']?.prs], [true, false]);
    },
  );

  test(
    'Given a team.yaml whose project kestrel says prs: often, '
    'when the server reads it, then it is refused on that line: prs is true or false (S425).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    prs: often
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 4: project kestrel\'s prs is true or false',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel says prs_at_once: 4, and project heron names none, '
    'when the server reads it, then four of kestrel\'s pull requests run their CI at once, and two of heron\'s (S670).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    prs_at_once: 4
  heron:
    branch: main
''');

      final projects = TeamSettings(path: path).current.projects;

      expect(
        [projects['kestrel']?.prsAtOnce, projects['heron']?.prsAtOnce],
        [4, 2],
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel says prs_at_once: 0, '
    'when the server reads it, then it is refused on that line: prs_at_once is a whole number from 1 (S670).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    prs_at_once: 0
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 4: project kestrel\'s prs_at_once is a whole number from 1',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel says checks: here, project heron says checks: github, and project finch names none, '
    'when the server reads it, then kestrel\'s lands by pull request alone are checked on this PC (S885).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: main
    checks: here
  heron:
    branch: main
    checks: github
  finch:
    branch: main
''');

      final projects = TeamSettings(path: path).current.projects;

      expect(
        [
          for (final name in ['kestrel', 'heron', 'finch'])
            projects[name]?.prsHere,
        ],
        [true, false, false],
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel says checks: there, '
    'when the server reads it, then it is refused on that line: checks is github or here (S885).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: main
    checks: there
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 4: project kestrel\'s checks is github or here: where a land '
        'by pull request is checked',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel says checks: here, and whose one checker is on another machine, '
    'when the server reads it, then it is refused on that line: a checker on this PC takes all its parts (S885).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: main
    checks: here
    guard: guarded-test.sh
    checkers:
      mac: { host: kestrel-mac, folder: checker, load: 3 }
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 4: project kestrel checks its lands by pull request here, so '
        'one of its checkers on this PC takes all its parts',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel runs a nightly at 02:00 with its guard, 5 cores, 5 jobs, its files line, its tests and its rerun, and project heron names none, '
    'when the server reads it, then kestrel\'s nightly is all of those, and heron has none (S473; lands-speed/p5 C).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    nightly:
      at: '02:00'
      guard: GUARD_CPU_WEIGHT=20 guarded-test.sh
      cores: 5
      jobs: 5
      files: cd ruddr_server && ../tool/ci/nightly.sh --files
      tests: tool/ci/nightly.sh
      rerun: tool/ci/nightly.sh "\$@"
  heron:
    branch: main
''');

      final projects = TeamSettings(path: path).current.projects;

      expect(
        [projects['kestrel']?.nightly, projects['heron']?.nightly],
        [
          (
            hour: 2,
            minute: 0,
            files: 'cd ruddr_server && ../tool/ci/nightly.sh --files',
            tests: 'tool/ci/nightly.sh',
            rerun: 'tool/ci/nightly.sh "\$@"',
            guard: 'GUARD_CPU_WEIGHT=20 guarded-test.sh',
            cores: 5,
            jobs: 5,
          ),
          null,
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel\'s tries run by try.yml on 12 machines at most, project heron\'s by checks.yaml, and project tern names none, '
    'when the server reads it, then each has its own, heron 20 machines, and tern none (S679; team/p33 A).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    tries: { workflow: try.yml, machines: 12 }
  heron:
    branch: main
    tries: { workflow: checks.yaml }
  tern:
    branch: main
''');

      final projects = TeamSettings(path: path).current.projects;

      expect(
        [
          for (final name in ['kestrel', 'heron', 'tern'])
            projects[name]?.tries,
        ],
        [
          (workflow: 'try.yml', machines: 12),
          (workflow: 'checks.yaml', machines: 20),
          null,
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel\'s tries name a workflow by its path, '
    'when the server reads it, then it is refused on that line: they name its file in .github/workflows/ (S679).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    tries: { workflow: .github/workflows/try.yml }
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 4: project kestrel\'s tries name their workflow, a file in '
        '.github/workflows/: workflow: try.yml',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel runs a nightly at 2am, '
    'when the server reads it, then it is refused on that line: a nightly runs at a time of day, its hours and minutes (S473).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    nightly:
      at: 2am
      files: cd ruddr_server && ../tool/ci/nightly.sh --files
      tests: tool/ci/nightly.sh
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 5: project kestrel\'s nightly runs at a time of day, its hours '
        'and minutes: at: \'02:00\'',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel runs a nightly at 02:00 that lists its files but names no tests, '
    'when the server reads it, then it is refused on its line: a nightly names the tests it runs (S473).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    nightly:
      at: '02:00'
      files: cd ruddr_server && ../tool/ci/nightly.sh --files
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 5: project kestrel\'s nightly names the tests it runs: tests: '
        'tool/ci/nightly.sh',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel runs a nightly at 02:00 that names its tests but no files line, '
    'when the server reads it, then it is refused on its line: a nightly names the line that lists its tests\' files, whose reports alone say a night is clean (S473; the ruling on its round 3).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    nightly:
      at: '02:00'
      tests: tool/ci/nightly.sh
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 5: project kestrel\'s nightly names the line that lists its '
        'tests\' files, whose reports alone say a night is clean: files: '
        '\'cd ruddr_server && ../tool/ci/nightly.sh --files\'',
      );
    },
  );

  test(
    'Given a team.yaml whose team Payments gives its worktree in full, /work/kestrel-cloud, '
    'when the server reads it, then it is refused on that line: a worktree is its path from the repository\'s parent.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    teams:
      Payments:
        branch: cloud
        worktree: /work/kestrel-cloud
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 7: team Payments\'s worktree is its path from the repository\'s '
        'parent, as kestrel-cloud, not /work/kestrel-cloud',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel has parts server, client and app, app reading client, and checkers here-1, with 6 cores and 8 test jobs, and here-2, taking server and client lands, '
    'when the server reads it, then kestrel is checked by here-1, then here-2, as it says, and app reads client.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      server: { paths: [ruddr_server/] }
      client: { paths: [ruddr_client/] }
      app: { paths: [ruddr_flutter/], reads: [client] }
    checkers:
      here-1: { cores: 6, jobs: 8 }
      here-2: { parts: [server, client] }
''');

      final kestrel = TeamSettings(path: path).current.projects['kestrel'];

      expect(
        [
          for (final checker in kestrel?.checkers ?? const [])
            [checker.name, checker.cores, checker.jobs, checker.parts],
          [for (final part in kestrel?.parts ?? const []) part.reads],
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
    'Given a team.yaml whose part generated names server/lib/src/*.spy.yaml, with a single star, '
    'when the server reads it, then it is refused on that line, naming how a folder\'s files are named by their ending (L477).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      generated:
        paths: [server/lib/src/*.spy.yaml]
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: part generated\'s paths name a folder\'s files by how their '
        'names end, as ruddr_server/lib/src/**/*.spy.yaml, not '
        'server/lib/src/*.spy.yaml',
      );
    },
  );

  test(
    'Given a team.yaml whose project kestrel names a generator, serverpod, its files and what writes them, '
    'when the server reads it, then kestrel has that generator.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    generators:
      serverpod: { paths: [server/lib/src/generated/, 'client/**/*.g.dart'], run: cd server && dart run serverpod_cli generate }
''');

      final kestrel = TeamSettings(path: path).current.projects['kestrel'];

      expect(
        [
          for (final each in kestrel?.generators ?? const [])
            [each.name, each.paths, each.run],
        ],
        [
          [
            'serverpod',
            ['server/lib/src/generated/', 'client/**/*.g.dart'],
            'cd server && dart run serverpod_cli generate',
          ],
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose generator serverpod names no line that writes its files, '
    'when the server reads it, then it is refused on that line, naming run.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    generators:
      serverpod: { paths: [server/lib/src/generated/] }
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 5: generator serverpod names what writes its files: run: cd '
        'ruddr_server && dart run serverpod_cli --no-analytics generate',
      );
    },
  );

  test(
    'Given a team.yaml whose checker here-2 takes part web, which kestrel hasn\'t, '
    'when the server reads it, then it is refused on that line, naming kestrel\'s parts.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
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
    'Given a team.yaml whose project kestrel has parts server and app, and checkers server-only, taking server lands, and app-only, taking app lands, '
    'when the server reads it, then it is refused on the checkers\' line: none takes a land of server and app.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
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
        'line 8: project kestrel\'s checkers leave a land of server and app to '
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
  kestrel:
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
  kestrel:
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
    'Given a team.yaml whose part app reads part web, which kestrel hasn\'t, '
    'when the server reads it, then it is refused on app\'s line, naming kestrel\'s other parts.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      client: { paths: [ruddr_client/] }
      app: { paths: [ruddr_flutter/], reads: [web] }
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: part app reads another of project kestrel\'s parts, client, '
        'not web',
      );
    },
  );

  test(
    'Given a team.yaml whose part server has a check, its tests, and a rerun of those it\'s given, '
    'when the server reads it, then server\'s tests and rerun are those lines, beside its check (S469).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      server:
        paths: [ruddr_server/]
        check: 'cd ruddr_server && dart analyze'
        tests: 'cd ruddr_server && dart test -j 5'
        rerun: 'cd ruddr_server && dart test -j 5 "\$@"'
''');

      final server = TeamSettings(
        path: path,
      ).current.projects['kestrel']?.parts.single;

      expect(
        [server?.check, server?.tests, server?.rerun],
        [
          'cd ruddr_server && dart analyze',
          'cd ruddr_server && dart test -j 5',
          'cd ruddr_server && dart test -j 5 "\$@"',
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose part server has a rerun, and no tests, '
    'when the server reads it, then it is refused on the rerun\'s line (S469).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      server:
        paths: [ruddr_server/]
        rerun: 'cd ruddr_server && dart test "\$@"'
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 7: part server\'s rerun runs some of its tests again: give it '
        'its tests too',
      );
    },
  );

  test(
    'Given a team.yaml whose part server has its tests, a rerun of those it\'s given, and a files line that prints its test files, '
    'when the server reads it, then server\'s files are that line, beside its tests and its rerun (S487).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      server:
        paths: [ruddr_server/]
        tests: 'cd ruddr_server && dart test --fail-fast'
        rerun: 'cd ruddr_server && dart test --fail-fast "\$@"'
        files: 'cd ruddr_server && find test -name "*_test.dart"'
''');

      final server = TeamSettings(
        path: path,
      ).current.projects['kestrel']?.parts.single;

      expect(
        [server?.tests, server?.rerun, server?.files],
        [
          'cd ruddr_server && dart test --fail-fast',
          'cd ruddr_server && dart test --fail-fast "\$@"',
          'cd ruddr_server && find test -name "*_test.dart"',
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose part server has its tests and a files line, and no rerun, '
    'when the server reads it, then it is refused on the files\' line (S487).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    parts:
      server:
        paths: [ruddr_server/]
        tests: 'cd ruddr_server && dart test --fail-fast'
        files: 'cd ruddr_server && find test -name "*_test.dart"'
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 8: part server\'s files are what its tests run after their '
        'first failure, through its rerun line: give it its tests and its '
        'rerun too',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host you@mac.local, in folder ~/ruddr-checker, under load 3, with guard words of its own, and here has none of those, '
    'when the server reads it, then mac checks on that host, in ruddr-checker from its home, under its own guard words, and here on this machine, under the project\'s.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    guard: GUARD_PROFILE=suite guard.sh
    checkers:
      here: { cores: 6 }
      mac: { host: you@mac.local, folder: ~/ruddr-checker, load: 3, jobs: 2, guard: 'GUARD_PROFILE=small guard.sh' }
''');

      final kestrel = TeamSettings(path: path).current.projects['kestrel'];

      expect(
        [
          for (final checker in kestrel?.checkers ?? const [])
            [checker.name, checker.host, checker.guard],
        ],
        [
          ['here', null, null],
          [
            'mac',
            (address: 'you@mac.local', folder: 'ruddr-checker', load: 3.0),
            'GUARD_PROFILE=small guard.sh',
          ],
        ],
      );
    },
  );

  test(
    'Given a team.yaml whose checkers mac-1 and mac-2, on host ruddr-mac, name their folders ./checker/ and checker, '
    'when the server reads it, then both check in one folder there, checker.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    guard: guard.sh
    checkers:
      mac-1: { host: ruddr-mac, folder: ./checker/, load: 3 }
      mac-2: { host: ruddr-mac, folder: checker, load: 3 }
''');

      final kestrel = TeamSettings(path: path).current.projects['kestrel'];

      expect(
        [
          for (final checker in kestrel?.checkers ?? const [])
            checker.host?.folder,
        ],
        ['checker', 'checker'],
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host -oProxyCommand=sh, '
    'when the server reads it, then it is refused on that line: a host is an SSH destination, never an option.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac:
        host: -oProxyCommand=sh
        folder: ruddr-checker
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker mac\'s host is an SSH destination, as ruddr-mac or '
        'you@mac.local, not -oProxyCommand=sh',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac with no folder there, '
    'when the server reads it, then it is refused on the host\'s line: a host needs its folder.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac:
        host: ruddr-mac
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker mac\'s host needs its folder there, as ruddr-checker',
      );
    },
  );

  test(
    'Given a team.yaml whose checker here names a folder and no host, '
    'when the server reads it, then it is refused on the folder\'s line: a folder is a host\'s.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      here:
        folder: ruddr-checker
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker here\'s folder is its host\'s: name its host, as '
        'ruddr-mac',
      );
    },
  );

  test(
    'Given a team.yaml whose checker here names a prepare and no host, '
    'when the server reads it, then it is refused on the prepare\'s line: a prepare runs on a host (S438).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      here:
        prepare: tool/ci/fetch.sh ruddr_server
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker here\'s prepare is its host\'s: name its host, as '
        'ruddr-mac',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac, under guard words of its own, its prepare fetching its packages, '
    'when the server reads it, then mac\'s prepare is that line (S438).',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac: { host: ruddr-mac, folder: ruddr-checker, load: 3, guard: 'GUARD_PROFILE=small guard.sh', prepare: 'tool/ci/fetch.sh ruddr_client ruddr_server' }
''');

      final mac = TeamSettings(
        path: path,
      ).current.projects['kestrel']?.checkers.single;

      expect(mac?.prepare, 'tool/ci/fetch.sh ruddr_client ruddr_server');
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac under load 0, '
    'when the server reads it, then it is refused on the load\'s line: a load is a number above 0.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac:
        host: ruddr-mac
        folder: ruddr-checker
        load: 0
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 8: checker mac\'s load is a number above 0, as 3',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac with no load, '
    'when the server reads it, then it is refused on the host\'s line: a host needs the load it takes a land under.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    guard: guard.sh
    checkers:
      mac:
        host: ruddr-mac
        folder: ruddr-checker
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 7: checker mac\'s host needs its load, the 1-minute load it '
        'takes a land under, as 3',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac, with no guard words of its own, in a project with none, '
    'when the server reads it, then it is refused on mac\'s line: its idle rule reads guard words.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac:
        host: ruddr-mac
        folder: ruddr-checker
        load: 3
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker mac checks on another machine under guard words, '
        'which its idle rule reads: give it guard:, or its project guard:',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac, its guard words umask 077; GUARD_PROFILE=small MAX_MEMORY=2G guard.sh, '
    'when the server reads it, then it is refused on mac\'s line: its idle rule reads the guard\'s settings where its words lead with them.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac:
        host: ruddr-mac
        folder: ruddr-checker
        load: 3
        guard: umask 077; GUARD_PROFILE=small MAX_MEMORY=2G guard.sh
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker mac\'s guard words set GUARD_PROFILE after umask, '
        'where its idle rule doesn\'t read it: give the guard\'s settings '
        'first, as GUARD_PROFILE=small MAX_MEMORY=2G …/guarded-test.sh',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac, in a project whose guard words are GUARD_STATE=\$HOME/guard GUARD_PROFILE=small guard.sh, '
    'when the server reads it, then it is refused on mac\'s line: its idle rule reads the guard\'s settings as written, never run.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString(r'''
projects:
  kestrel:
    branch: projects
    guard: GUARD_STATE=$HOME/guard GUARD_PROFILE=small guard.sh
    checkers:
      mac:
        host: ruddr-mac
        folder: ruddr-checker
        load: 3
''');

      expect(
        TeamSettings(path: path).refusal,
        r"line 7: checker mac's guard words set GUARD_STATE to $HOME/guard, "
        'which its idle rule reads as written, never run: write it out',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac, its guard words GUARD_PROFILE="small guard.sh, a quote left open, '
    'when the server reads it, then it is refused on mac\'s line: its guard words don\'t split.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    checkers:
      mac:
        host: ruddr-mac
        folder: ruddr-checker
        load: 3
        guard: GUARD_PROFILE="small guard.sh
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 6: checker mac\'s guard words don\'t split as a shell splits '
        'them: Unmatched double quote.',
      );
    },
  );

  test(
    'Given a team.yaml whose checker mac is on host ruddr-mac in folder it\'s, with a quote, '
    'when the server reads it, then it is refused on the folder\'s line: a folder there holds no quote or backslash.',
    () async {
      final path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('''
projects:
  kestrel:
    branch: projects
    guard: guard.sh
    checkers:
      mac:
        host: ruddr-mac
        folder: "it's"
        load: 3
''');

      expect(
        TeamSettings(path: path).refusal,
        'line 8: checker mac\'s folder is a folder there, from its home or '
        'absolute, with no quote or backslash, as ruddr-checker, not it\'s',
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
        ).writeAsString(
          'stall: 10m\nprojects:\n  kestrel:\n    push: [main]\n',
        );

        expect(
          settings.refusal,
          'line 4: project kestrel names the branch it lands on: branch: '
          'projects',
        );
      },
    );

    test(
      'when it\'s rewritten with a project that pushes a branch no git names, then the file is refused with its line.',
      () async {
        await File(path).writeAsString(
          'projects:\n  kestrel:\n    branch: projects\n    push: [main, "-f"]\n',
        );

        expect(settings.refusal, 'line 4: -f is no branch\'s name');
      },
    );

    test(
      'when it\'s rewritten with a project that pushes main.lock, a name git keeps for its locks, then the file is refused with its line.',
      () async {
        await File(path).writeAsString(
          'projects:\n  kestrel:\n    branch: projects\n    push: [main.lock]\n',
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

  test(
    'Given a team.yaml whose members first and second share, by an anchor and its alias, a line naming grok their reviewer, '
    'when grok is renamed app-builder (S525), '
    'then the anchor\'s line names app-builder, once, and the alias stays.',
    () {
      const text = '''
members:
  first: &shared { lane: standard, reviewer: grok }
  second: *shared
''';

      expect(withMemberRenamed(text, 'grok', 'app-builder'), '''
members:
  first: &shared { lane: standard, reviewer: app-builder }
  second: *shared
''');
    },
  );
}
