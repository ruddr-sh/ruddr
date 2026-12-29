import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/ci_jobs.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../tool/ci_parts.dart' as ci_parts;
import '../../tool/ci_parts.dart' show ciPartsOf, ciPartsText, teamYamlHere;
import '../../tool/ci_touched.dart'
    show CiChangeException, ciPartsFile, ciPartsTouched, ciTouchedLines;
import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';

/// The CI's parts (S399; docs/features/lands.md, The checks on GitHub): the
/// parts stay one list, team.yaml's, and a pull request runs the jobs of
/// the parts it touches, as a land runs their checks.
void main() {
  /// The repository's file at [path], from its root.
  File inRepository(String path) =>
      File('${Directory.current.parent.path}/$path');

  /// Each part's line of [text], a filters' file, its comments left out.
  List<String> partLines(String text) => [
    for (final line in text.split('\n'))
      if (line.isNotEmpty && !line.startsWith('#')) line,
  ];

  test(
    'Given a team.yaml whose project ruddr has the parts server, at ruddr_server/, and units, at ruddr_server/lib/src/units/ and ruddr_client/lib/src/cli/unit.dart, '
    'when the tool writes the CI\'s filters from it, '
    'then their file holds a line for each part, its name then its paths, in team.yaml\'s order (S399).',
    () async {
      final folder = await scratchFolder('ci');
      final team = File('$folder/team.yaml')
        ..writeAsStringSync('''
projects:
  ruddr:
    branch: projects
    parts:
      server: { paths: [ruddr_server/] }
      units: { paths: [ruddr_server/lib/src/units/, ruddr_client/lib/src/cli/unit.dart] }
''');

      await ci_parts.main(['--team', team.path, '--out', '$folder/parts.txt']);

      expect(partLines(File('$folder/parts.txt').readAsStringSync()), [
        'server ruddr_server/',
        'units ruddr_server/lib/src/units/ ruddr_client/lib/src/cli/unit.dart',
      ]);
    },
  );

  test(
    'Given this machine\'s team.yaml, the server\'s own, '
    'when the CI\'s filters are written from its project ruddr\'s parts, '
    'then they are tool/ci/parts.txt as it stands, which ruddr_server/tool/ci_parts.dart writes again once they change (S399).',
    () {
      final team = teamYamlHere();
      final parts = team == null || !File(team).existsSync()
          ? null
          : ciPartsOf(File(team).readAsStringSync());
      if (parts == null) {
        markTestSkipped('no team.yaml here whose project ruddr has parts');
        return;
      }

      final text = ciPartsText(parts);

      expect(inRepository('tool/ci/parts.txt').readAsStringSync(), text);
    },
    tags: 'here',
  );

  test(
    'Given a team.yaml whose project ruddr\'s part server has a check, its tests and a rerun line, '
    'when the tool writes the CI\'s filters from it, '
    'then their file holds server\'s name and paths alone, as before (S469).',
    () async {
      final folder = await scratchFolder('ci');
      final team = File('$folder/team.yaml')
        ..writeAsStringSync('''
projects:
  ruddr:
    branch: projects
    parts:
      server: { paths: [ruddr_server/], check: 'dart analyze', tests: 'dart test', rerun: 'dart test "\$@"' }
''');

      await ci_parts.main(['--team', team.path, '--out', '$folder/parts.txt']);

      expect(partLines(File('$folder/parts.txt').readAsStringSync()), [
        'server ruddr_server/',
      ]);
    },
  );

  test(
    'Given this machine\'s team.yaml, the server\'s own, whose project ruddr\'s parts run their tests on lines of their own, '
    'when its parts are read, '
    'then server, client, units and app each run tests, with a rerun line, and client\'s check analyzes the app before its tests (S469; checks.md, check 3).',
    () {
      final team = teamYamlHere();
      final parts = team == null || !File(team).existsSync()
          ? null
          : ciPartsOf(File(team).readAsStringSync());
      if (parts == null || parts.every((part) => part.tests == null)) {
        markTestSkipped(
          'no team.yaml here whose project ruddr\'s parts run their tests on '
          'lines of their own',
        );
        return;
      }
      final named = {for (final part in parts) part.name: part};

      expect(
        [
          for (final name in ['server', 'client', 'units', 'app'])
            '$name ${named[name]?.tests != null} ${named[name]?.rerun != null}',
          'client analyzes the app '
              '${named['client']?.check?.contains('flutter analyze') ?? false}',
        ],
        [
          'server true true',
          'client true true',
          'units true true',
          'app true true',
          'client analyzes the app true',
        ],
      );
    },
    tags: 'here',
  );

  group('Given tool/ci/parts.txt and the workflow, '
      'when the workflow\'s jobs are read,', () {
    late List<String> parts;
    late YamlMap jobs;

    setUpAll(() {
      parts = [
        for (final line in partLines(
          inRepository('tool/ci/parts.txt').readAsStringSync(),
        ))
          line.split(' ').first,
      ];
      final workflow =
          loadYaml(inRepository('.github/workflows/ci.yml').readAsStringSync())
              as YamlMap;
      jobs = workflow['jobs'] as YamlMap;
    });

    test(
      'then the project job gives each part\'s output, then each job\'s machines and shards, as the parts step gave them, then the table of seconds its lookup found, and no other (S399, L516, A469).',
      () {
        final outputs = jobs['project']['outputs'] as YamlMap;

        expect(
          [for (final MapEntry(:key, :value) in outputs.entries) (key, value)],
          [
            for (final part in parts)
              (part, '\${{ steps.parts.outputs.$part }}'),
            for (final job in ciJobs) ...[
              (
                '${job.name}_jobs',
                '\${{ steps.parts.outputs.${job.name}_jobs }}',
              ),
              (
                '${job.name}_shards',
                '\${{ steps.parts.outputs.${job.name}_shards }}',
              ),
            ],
            ('seconds', '\${{ steps.seconds.outputs.cache-matched-key }}'),
          ],
        );
      },
    );

    test('then each part starts a job of the tool\'s deal (S399, L516).', () {
      expect(
        [
          for (final part in parts)
            if (!ciJobs.any((job) => job.parts.contains(part))) part,
        ],
        isEmpty,
      );
    });

    test(
      'then each job of the deal runs once its machines aren\'t 0 (L516).',
      () {
        expect(
          [for (final job in ciJobs) (job.name, jobs[job.name]?['if'])],
          [
            for (final job in ciJobs)
              (job.name, 'needs.project.outputs.${job.name}_jobs != \'0\''),
          ],
        );
      },
    );

    test(
      'then the app\'s, the server\'s and the units\' jobs are dealt their shards, the total in each one\'s name and in its tests\' command (L516).',
      () {
        String? commandOf(String job) => [
          for (final step in jobs[job]['steps'] as YamlList)
            if (step case {'name': 'Its tests', 'run': final String run}) run,
        ].singleOrNull;

        expect(
          [
            for (final job in ['app', 'server', 'units'])
              (
                jobs[job]['strategy']['matrix']['shard'],
                jobs[job]['name'],
                commandOf(job),
              ),
          ],
          [
            for (final job in ['app', 'server', 'units'])
              (
                '\${{ fromJSON(needs.project.outputs.${job}_shards) }}',
                '$job \${{ matrix.shard }} of \${{ needs.project.outputs.${job}_jobs }}',
                'tool/ci/tests.sh $job \${{ matrix.shard }} \${{ needs.project.outputs.${job}_jobs }}',
              ),
          ],
        );
      },
    );

    test(
      'then a change to the server runs the tests that start hc\'s core, on the runner\'s hc, and the checks wait for them (S639).',
      () {
        final hc = jobs['hc'] as YamlMap;

        expect(
          [
            ciJobs.singleWhere((job) => job.name == 'hc').parts,
            [
              for (final step in hc['steps'] as YamlList)
                if (step case {'with': {'needs': final String needs}})
                  needs.split(' ').contains('hc'),
            ],
            [
              for (final step in hc['steps'] as YamlList)
                if (step case {'run': final String run}) run,
            ],
            (jobs['checks']['needs'] as YamlList).contains('hc'),
          ],
          [
            ['server'],
            [true],
            ['tool/ci/tests.sh hc 1 1'],
            true,
          ],
        );
      },
    );
  });

  group(
    'Given a repository whose CI filters give the parts client, at the folder ruddr_client, named without its /, and units, at ruddr_server/test/units/ and ruddr_client/lib/src/cli/unit.dart,',
    () {
      late String repository;

      setUp(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-08T09:00:00Z',
          files: {
            ciPartsFile:
                'client ruddr_client\n'
                'units ruddr_server/test/units/ ruddr_client/lib/src/cli/unit.dart\n',
          },
        );
      });

      test(
        'when a change adds ruddr_server/test/units/café.md and ruddr_clientele/notes.md, and its parts are asked, '
        'then units is touched, by a name git quotes, and client isn\'t, by a folder whose name only begins as its does (S399).',
        () async {
          await commitChanges(
            repository,
            'A change',
            branch: 'main',
            at: '2026-12-08T09:10:00Z',
            files: {
              'ruddr_server/test/units/café.md': 'A note\n',
              'ruddr_clientele/notes.md': 'A note\n',
            },
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(touched, [('client', false), ('units', true)]);
        },
      );

      test(
        'when the parts of a change from a commit it hasn\'t are asked, '
        'then the asking fails, as what it changes can\'t be read (S399).',
        () async {
          final asked = ciPartsTouched(
            repository,
            from: 'HEAD~5',
            to: 'HEAD',
          );

          await expectLater(asked, throwsA(isA<CiChangeException>()));
        },
      );
    },
  );

  group(
    'Given a repository whose CI filters give the part generated, at server/lib/src/generated/ and the files under server/lib/src/ ending in _endpoint.dart and in .spy.yaml, and the part server, at server/, '
    'and whose main holds server/lib/src/chats/chats_endpoint.dart, server/lib/src/chats/chat.spy.yaml and server/lib/src/chats/chat_list.dart,',
    () {
      late String repository;

      setUp(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-20T09:00:00Z',
          files: {
            ciPartsFile:
                'generated server/lib/src/generated/ '
                'server/lib/src/**/*_endpoint.dart '
                'server/lib/src/**/*.spy.yaml\n'
                'server server/\n',
            'server/lib/src/chats/chats_endpoint.dart': '/// Names a chat.\n',
            'server/lib/src/chats/chat.spy.yaml': 'class: Chat\n',
            'server/lib/src/chats/chat_list.dart': 'class ChatList {}\n',
          },
        );
      });

      test(
        'when a change edits the endpoint\'s doc alone, and its parts are asked, '
        'then generated and server are touched, as a land checks both (L477).',
        () async {
          await commitChanges(
            repository,
            'Its doc',
            branch: 'main',
            at: '2026-12-20T09:10:00Z',
            files: {
              'server/lib/src/chats/chats_endpoint.dart':
                  '/// Names a chat, yours.\n',
            },
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(touched, [('generated', true), ('server', true)]);
        },
      );

      test(
        'when a change edits the model alone, and its parts are asked, '
        'then generated and server are touched, as a land checks both (L477).',
        () async {
          await commitChanges(
            repository,
            'Its field',
            branch: 'main',
            at: '2026-12-20T09:10:00Z',
            files: {
              'server/lib/src/chats/chat.spy.yaml':
                  'class: Chat\nfields:\n  name: String?\n',
            },
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(touched, [('generated', true), ('server', true)]);
        },
      );

      test(
        'when a change edits server/lib/src/chats/chat_list.dart alone, and its parts are asked, '
        'then server alone is touched, as a land checks it alone (L477).',
        () async {
          await commitChanges(
            repository,
            'Its list',
            branch: 'main',
            at: '2026-12-20T09:10:00Z',
            files: {
              'server/lib/src/chats/chat_list.dart':
                  'class ChatList {\n  ChatList();\n}\n',
            },
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(touched, [('generated', false), ('server', true)]);
        },
      );
    },
  );

  group(
    'Given a repository of this one\'s CI filters, its changelog, the wire\'s check at tool/wire_check.dart and what that imports at tool/changelog_versions.dart,',
    () {
      late String repository;

      setUp(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-24T09:00:00Z',
          files: {
            ciPartsFile: inRepository('tool/ci/parts.txt').readAsStringSync(),
            'CHANGELOG.md': '# Changelog\n',
            'changelog.d/20261224090000-S80.md': '- feat: Adds S80.\n',
            'tool/wire_check.dart': "import 'changelog_versions.dart';\n",
            'tool/changelog_versions.dart': '',
          },
        );
      });

      test(
        'when a version, which writes CHANGELOG.md and takes an entry out of changelog.d, is asked its parts, '
        'then it touches the wire alone, whose check reads the newest install there (L549).',
        () async {
          await commitChanges(
            repository,
            'Ruddr 0.1.1',
            branch: 'main',
            at: '2026-12-24T09:10:00Z',
            files: {
              'CHANGELOG.md': '# Changelog\n\n## 0.1.1\n\n- feat: Adds S80.\n',
              'changelog.d/20261224090000-S80.md': null,
            },
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(
            [
              for (final (part, touches) in touched)
                if (touches) part,
            ],
            ['wire'],
          );
        },
      );

      test(
        'when a change to wire_check.dart alone is asked its parts, '
        'then it touches the wire and the tools, so the check it changes runs (S704), and the tools\' tests (S842).',
        () async {
          await commitChanges(
            repository,
            'Its check',
            branch: 'main',
            at: '2026-12-24T09:10:00Z',
            files: {
              'tool/wire_check.dart':
                  "import 'changelog_versions.dart';\n\nvoid main() {}\n",
            },
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(
            [
              for (final (part, touches) in touched)
                if (touches) part,
            ],
            ['wire', 'tool'],
          );
        },
      );

      test(
        'when a change to changelog_versions.dart alone is asked its parts, '
        'then it touches the wire, as its check finds the newest install by it (S704), and the tools (S842).',
        () async {
          await commitChanges(
            repository,
            'Its versions',
            branch: 'main',
            at: '2026-12-24T09:10:00Z',
            files: {'tool/changelog_versions.dart': 'void main() {}\n'},
          );

          final touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
          );

          expect(
            [
              for (final (part, touches) in touched)
                if (touches) part,
            ],
            ['wire', 'tool'],
          );
        },
      );
    },
  );

  group(
    'Given a repository whose CI filters give the parts generated, at ruddr_server/lib/src/generated/, wire, at ruddr_client/lib/src/protocol/, client, at ruddr_client/, server, at ruddr_server/ and ruddr_client/, units, at ruddr_server/lib/src/units/, app, at ruddr_flutter/, whose tests are 97 files, and tool, at tool/,',
    () {
      late String repository;

      setUp(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-22T09:00:00Z',
          files: {
            'tool/ci/app.sh': 'package=ruddr_flutter\ntests="test/shell"\n',
            for (var n = 1; n <= 97; n++)
              'ruddr_flutter/test/shell/a${n}_test.dart': '',
            ciPartsFile:
                'generated ruddr_server/lib/src/generated/\n'
                'wire ruddr_client/lib/src/protocol/\n'
                'client ruddr_client/\n'
                'server ruddr_server/ ruddr_client/\n'
                'units ruddr_server/lib/src/units/\n'
                'app ruddr_flutter/\n'
                'tool tool/\n',
          },
        );
      });

      /// The machines each job takes for what the last commit of
      /// [repository] changes.
      Future<Map<String, int>> jobsOfLastCommit() async => ciJobsFor(
        repository,
        await ciPartsTouched(repository, from: 'HEAD^1', to: 'HEAD'),
      );

      test(
        'when a change edits tool/release.sh alone, and its jobs are dealt, '
        'then the client\'s job takes 1 machine, which runs the tool\'s tests, and no other any (S842).',
        () async {
          await commitChanges(
            repository,
            'The release',
            branch: 'main',
            at: '2026-12-22T09:10:00Z',
            files: {'tool/release.sh': 'exit 0\n'},
          );

          final jobs = await jobsOfLastCommit();

          expect(jobs, {
            'analysis': 0,
            'client': 1,
            'server': 0,
            'hc': 0,
            'units': 0,
            'app': 0,
          });
        },
      );

      test(
        'when a change edits ruddr_flutter/lib/main.dart alone, and its jobs are dealt, '
        'then analysis takes 1 machine and the app\'s tests 2, 96 files a machine at most (L516, A581).',
        () async {
          await commitChanges(
            repository,
            'The app',
            branch: 'main',
            at: '2026-12-22T09:10:00Z',
            files: {'ruddr_flutter/lib/main.dart': 'void main() {}\n'},
          );

          final jobs = await jobsOfLastCommit();

          expect(jobs, {
            'analysis': 1,
            'client': 0,
            'server': 0,
            'hc': 0,
            'units': 0,
            'app': 2,
          });
        },
      );

      test(
        'when a change edits ruddr_server/lib/src/chats/chat_list.dart alone, and its jobs are dealt, '
        'then analysis takes 1 machine, the server\'s tests 4 and those that start hc\'s core 1, 6 in all (L516, L541, S639, S796).',
        () async {
          await commitChanges(
            repository,
            'The server',
            branch: 'main',
            at: '2026-12-22T09:10:00Z',
            files: {
              'ruddr_server/lib/src/chats/chat_list.dart':
                  'class ChatList {}\n',
            },
          );

          final jobs = await jobsOfLastCommit();

          expect(jobs, {
            'analysis': 1,
            'client': 0,
            'server': 4,
            'hc': 1,
            'units': 0,
            'app': 0,
          });
          expect(jobs.values.fold(0, (sum, each) => sum + each), 6);
        },
      );

      test(
        'when a change edits ruddr_flutter/lib/main.dart and ruddr_server/lib/src/chats/chat_list.dart, and its jobs are dealt, '
        'then analysis takes 1 machine, the server\'s tests 4, those that start hc\'s core 1 and the app\'s the 2 they have alone (L516, S639, S734, S796).',
        () async {
          await commitChanges(
            repository,
            'Both',
            branch: 'main',
            at: '2026-12-22T09:10:00Z',
            files: {
              'ruddr_flutter/lib/main.dart': 'void main() {}\n',
              'ruddr_server/lib/src/chats/chat_list.dart':
                  'class ChatList {}\n',
            },
          );

          final jobs = await jobsOfLastCommit();

          expect(jobs, {
            'analysis': 1,
            'client': 0,
            'server': 4,
            'hc': 1,
            'units': 0,
            'app': 2,
          });
        },
      );

      test(
        'when a change edits a file of each part, and its jobs are dealt, '
        'then analysis, the client and the tests that start hc\'s core take 1 machine each, the server\'s tests 4, the units\' 4, and the app\'s the 2 they have alone (L516, L541, S639, S734, S796).',
        () async {
          await commitChanges(
            repository,
            'Everything',
            branch: 'main',
            at: '2026-12-22T09:10:00Z',
            files: {
              'ruddr_server/lib/src/generated/protocol.dart': '// Made.\n',
              'ruddr_client/lib/src/protocol/client.dart': '// Made.\n',
              'ruddr_server/lib/src/units/units.dart': 'class Units {}\n',
              'ruddr_flutter/lib/main.dart': 'void main() {}\n',
            },
          );

          final jobs = await jobsOfLastCommit();

          expect(jobs, {
            'analysis': 1,
            'client': 1,
            'server': 4,
            'hc': 1,
            'units': 4,
            'app': 2,
          });
        },
      );

      test(
        'when a change edits README.md alone, at the root, and its jobs are dealt, '
        'then none takes a machine (L516).',
        () async {
          await commitChanges(
            repository,
            'The root',
            branch: 'main',
            at: '2026-12-22T09:10:00Z',
            files: {'README.md': '# Atlas\n'},
          );

          final jobs = await jobsOfLastCommit();

          expect(jobs, {
            'analysis': 0,
            'client': 0,
            'server': 0,
            'hc': 0,
            'units': 0,
            'app': 0,
          });
        },
      );

      test(
        'when its parts are told as a run by hand takes them, '
        'then the tool prints each part touched, then each job\'s machines and its matrix\'s shards, the app\'s tests taking their 2 (L516, S639, S734).',
        () async {
          final lines = ciTouchedLines(
            repository,
            await ciPartsTouched(repository),
          );

          expect(lines, [
            'generated=true',
            'wire=true',
            'client=true',
            'server=true',
            'units=true',
            'app=true',
            'tool=true',
            'analysis_jobs=1',
            'analysis_shards=[1]',
            'client_jobs=1',
            'client_shards=[1]',
            'server_jobs=4',
            'server_shards=[1,2,3,4]',
            'hc_jobs=1',
            'hc_shards=[1]',
            'units_jobs=4',
            'units_shards=[1,2,3,4]',
            'app_jobs=2',
            'app_shards=[1,2]',
          ]);
        },
      );
    },
  );

  group(
    'Given a repository whose app has 192 test files, as many as 2 machines run with each of their 4 processes taking one batch of 24,',
    () {
      late String repository;

      /// The machines the app's tests take, every part touched.
      Future<int> appsMachines() async => ciJobsFor(
        repository,
        await ciPartsTouched(repository),
      )['app']!;

      setUp(() async {
        repository = await gitRepository();
        await writeIn(
          repository,
          ciPartsFile,
          'server ruddr_server/\napp ruddr_flutter/\n',
        );
        await writeIn(
          repository,
          'tool/ci/app.sh',
          'package=ruddr_flutter\ntests="test/shell"\n',
        );
        for (var n = 1; n <= 192; n++) {
          await writeIn(
            repository,
            'ruddr_flutter/test/shell/a${n}_test.dart',
            '',
          );
        }
      });

      test('when its jobs are dealt, '
          'then the app\'s tests take 2 machines (A581).', () async {
        expect(await appsMachines(), 2);
      });

      test('when one more test file is added, and its jobs are dealt, '
          'then the app\'s tests take 3 machines (S734).', () async {
        await writeIn(
          repository,
          'ruddr_flutter/test/shell/new_test.dart',
          '',
        );

        expect(await appsMachines(), 3);
      });
    },
  );

  group(
    'Given this repository, '
    'when the machines a change to every part gives the app\'s tests are each dealt their files for 4 processes,',
    () {
      late List<String> files;
      late Map<String, int> jobs;
      late List<List<String>> dealt;

      setUpAll(() async {
        final root = Directory.current.parent.path;
        files = ciPartFilesIn(root, 'app');
        jobs = ciJobsFor(root, await ciPartsTouched(root));
        final machines = jobs['app']!;
        // The most files app.sh gives a batch, by its own word.
        final most = RegExp(
          r'^most=(\d+)$',
          multiLine: true,
        ).firstMatch(inRepository('tool/ci/app.sh').readAsStringSync())![1]!;
        dealt = [
          for (var machine = 1; machine <= machines; machine++)
            await dealtBy(root, files, ['$machine', '$machines', '4', most]),
        ];
      });

      test(
        'then each of the app\'s test files is on one machine, and none is left out (S734).',
        () {
          expect(
            [
              for (final machine in dealt)
                for (final line in machine) line.split(' ').last,
            ]..sort(),
            files,
          );
        },
      );

      test(
        'then no machine has more than 4 batches, one a process (S734).',
        () {
          expect(
            [
              for (final machine in dealt)
                {for (final line in machine) line.split(' ').first}.length,
            ],
            everyElement(lessThanOrEqualTo(4)),
          );
        },
      );

      test(
        'then every job\'s machines, and the one that builds the programs, are within the 60 GitHub runs at once (L541, S735).',
        () {
          expect(
            jobs.values.fold(1, (sum, each) => sum + each),
            lessThanOrEqualTo(60),
          );
        },
      );
    },
  );

  test(
    'Given this repository, '
    'when the tool runs as the project job runs it, on a change of nothing, from HEAD to HEAD, '
    'then it ends, exit 0, having printed each part untouched and each job at 0 machines (L515, L516).',
    () async {
      final parts = [
        for (final line in partLines(
          inRepository('tool/ci/parts.txt').readAsStringSync(),
        ))
          line.split(' ').first,
      ];

      final run = await Process.run(Platform.resolvedExecutable, [
        'run',
        'tool/ci_touched.dart',
        'HEAD',
        'HEAD',
      ]).timeout(const Duration(minutes: 2));

      expect(run.exitCode, 0);
      expect('${run.stdout}'.trim().split('\n'), [
        for (final part in parts) '$part=false',
        for (final job in ciJobs) ...[
          '${job.name}_jobs=0',
          '${job.name}_shards=[]',
        ],
      ]);
    },
  );

  test(
    'Given a repository with no tool/ci/parts.txt, '
    'when its parts are asked, '
    'then the asking fails, as the file can\'t be read (S399).',
    () async {
      final repository = await gitRepository();

      final asked = ciPartsTouched(repository);

      await expectLater(asked, throwsA(isA<FileSystemException>()));
    },
  );
}

/// What tool/ci/seconds.py in the repository at [root] deals of [files] for
/// [job], its machine, its machines, its processes and the most files of a
/// batch, with no table: a line each, its batch then its path.
Future<List<String>> dealtBy(
  String root,
  List<String> files,
  List<String> job,
) async {
  final deal = await Process.start('python3', [
    '$root/tool/ci/seconds.py',
    'deal',
    ...job,
  ]);
  final said = deal.stdout.transform(utf8.decoder).join();
  deal.stdin.writeAll(files, '\n');
  await deal.stdin.close();
  final dealt = await untilDone(said, 'the deal of machine ${job.first}');
  if (await untilDone(deal.exitCode, 'the deal\'s end') != 0) {
    throw StateError('seconds.py deal failed');
  }
  return const LineSplitter().convert(dealt);
}
