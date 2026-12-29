import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart' show YamlList, YamlMap;

import '../projects/support/folders.dart';
import 'support/handed_programs.dart';
import 'support/server_suite.dart';
import 'support/workflow_steps.dart';

/// The slow programs the server's tests start, built once for a land and
/// handed to the machines of its tests (S735; tool/ci/programs.sh,
/// tool/test_build.sh): each is taken by its whole name alone, so it's always
/// of the sources under test, and whatever keeps it from coming, the machine
/// builds its own and says why.
void main() {
  late HandedPrograms machine;

  setUp(() async {
    machine = await HandedPrograms.create();
    addTearDown(machine.project.close);
  });

  group(
    'Given a machine whose run\'s programs job left the server of its sources, "first", then the server of others, "second",',
    () {
      setUp(() async {
        await machine.leaves('first');
        await machine.leaves('second');
        await machine.ends();
        await machine.project.source('first');
      });

      group('when a test asks for the server,', () {
        late String ran;

        setUp(() async {
          ran = await machine.project.run(await machine.asked());
        });

        test('then it runs the one of its own sources.', () {
          expect(ran, 'first|sdk-one');
        });

        test('then the machine built none.', () async {
          expect(await machine.project.builds(), isEmpty);
        });

        test('then the machine notes that it was handed over.', () {
          expect(machine.cameFrom(), ['bin/main.dart handed over']);
        });
      });

      test(
        'when two tests ask for the server at once, '
        'then both run the one the machine fetched once.',
        () async {
          final [one, other] = await Future.wait([
            machine.asked(),
            machine.asked(),
          ]);

          expect((one, machine.fetched()), (other, 1));
        },
      );
    },
  );

  group(
    'Given a machine whose run\'s programs job left the server of other sources than its own, "first", and ended,',
    () {
      setUp(() async {
        await machine.leaves('second');
        await machine.ends();
        await machine.project.source('first');
      });

      group('when a test asks for the server,', () {
        late String ran;

        setUp(() async {
          ran = await machine.project.run(await machine.asked());
        });

        test('then it runs the one of its own sources.', () {
          expect(ran, 'first|sdk-one');
        });

        test('then the machine notes that it built it, and why.', () {
          expect(machine.cameFrom(), [
            'bin/main.dart built here, as the job that builds it ended without it',
          ]);
        });
      });
    },
  );

  group(
    'Given a machine whose run\'s programs job left the server, "first", in one program with the fixture with_a_project,',
    () {
      setUp(() async {
        await machine.project.servers(
          fixture: 'with_a_project',
          part: 'whole_file',
        );
        await machine.leaves('first');
        await machine.ends();
      });

      group('when a test asks for that fixture,', () {
        late String ran;

        setUp(() async {
          ran = await machine.project.run(
            await machine.asked(target: 'test/fixtures/with_a_project.dart'),
          );
        });

        test('then the fixture runs, of the machine\'s own sources.', () {
          expect(ran, 'first|sdk-one|with_a_project');
        });

        test('then the machine built none (S821).', () async {
          expect(await machine.project.builds(), isEmpty);
        });
      });
    },
  );

  test(
    'Given a machine whose run\'s programs job is still building the server, '
    'when a test asks for it, and the job leaves it before the machine looks again, '
    'then it\'s handed over.',
    () async {
      await machine.leaves('first');
      await machine.leavesAtTheNextLook();

      await machine.asked();

      expect(machine.cameFrom(), ['bin/main.dart handed over']);
    },
  );

  test(
    'Given a machine whose run\'s programs job is still building the server once the time to wait for it is past, '
    'when a test asks for it, '
    'then the machine builds it, and notes why.',
    () async {
      await machine.project.source('first');

      await machine.asked(by: 0);

      expect(machine.cameFrom(), [
        'bin/main.dart built here, as none was handed over in time',
      ]);
    },
  );

  test(
    'Given a machine whose run\'s programs job left the server, and GitHub refusing its calls, '
    'when a test asks for the server, '
    'then the machine builds it, and notes why.',
    () async {
      await machine.leaves('first');
      await machine.refuses();

      await machine.asked();

      expect(machine.cameFrom(), [
        'bin/main.dart built here, as GitHub twice gave no list of what was handed over',
      ]);
    },
  );

  group(
    'Given a machine whose run\'s programs job left the server, "first", in a broken archive,',
    () {
      setUp(() async {
        await machine.leaves('first');
        await machine.archivesHold('no archive');
      });

      group('when a test asks for the server,', () {
        late String ran;

        setUp(() async {
          ran = await machine.project.run(await machine.asked());
        });

        test('then it runs the one of its own sources.', () {
          expect(ran, 'first|sdk-one');
        });

        test('then the machine notes that it built it, and why.', () {
          expect(machine.cameFrom(), [
            'bin/main.dart built here, as what was handed over didn\'t come whole',
          ]);
        });
      });
    },
  );

  test(
    'Given a machine whose run\'s programs job left the server, and GitHub stalling on its archive, '
    'when a test asks for the server, '
    'then the machine builds it once the time to wait for the archive is past, and notes why.',
    () async {
      await machine.leaves('first');
      await machine.stalls();

      await machine.asked();

      expect(machine.cameFrom(), [
        'bin/main.dart built here, as what was handed over didn\'t come whole',
      ]);
    },
  );

  group('Given the programs job of a run,', () {
    late Directory folder;

    setUp(() async {
      await machine.project.source('first');
      folder = Directory(await scratchFolder('programs'));
    });

    test(
      'when its change touches the server\'s part, '
      'then it leaves each program under the name the tests\' machines know it by.',
      () async {
        final built = await machine.programs(
          ['build', folder.path],
          parts: 'server=true',
        );
        final names = await machine.programs(['names']);

        final [server] = '${names.stdout}'.trim().split(' ');
        expect('${built.stdout}'.trim().split('\n'), ['program_1=$server']);
      },
    );

    test(
      'when its change touches the app\'s part alone, '
      'then it builds none.',
      () async {
        final built = await machine.programs(
          ['build', folder.path],
          parts: 'server=false\napp=true',
        );

        expect(
          [built.exitCode, built.stdout, await machine.project.builds()],
          [0, '', isEmpty],
        );
      },
    );

    test(
      'when its change touches the server\'s part, and the server doesn\'t build, '
      'then it leaves none, and fails nothing.',
      () async {
        await machine.project.file('fail-main').create();

        final built = await machine.programs(
          ['build', folder.path],
          parts: 'server=true',
        );

        expect([built.exitCode, built.stdout], [0, isEmpty]);
      },
    );
  });

  group('Given a land\'s workflow, when its jobs are read,', () {
    late YamlMap jobs;

    setUpAll(() {
      jobs =
          workflowAt(
                '${Directory.current.parent.path}/.github/workflows/ci.yml',
              )['jobs']
              as YamlMap;
    });

    test(
      'then the programs job waits for no other, and no other waits for it.',
      () {
        expect(
          [
            jobs['programs']['needs'],
            for (final MapEntry(:key, :value) in jobs.entries)
              if (value case {'needs': final Object needs}
                  when needs == 'programs' ||
                      needs is YamlList && needs.contains('programs'))
                key,
          ],
          [null],
        );
      },
    );

    test(
      'then the programs job goes on past each of its steps that fails, so none fails a land.',
      () {
        expect(
          [
            for (final step in jobs['programs']['steps'] as YamlList)
              if (step['continue-on-error'] != true)
                step['name'] ?? step['uses'],
          ],
          isEmpty,
        );
      },
    );

    test(
      'then the programs job\'s steps are each stopped in time for the job to end by itself, so none that hangs fails a land.',
      () {
        final limits = [
          for (final step in jobs['programs']['steps'] as YamlList)
            step['timeout-minutes'] as int? ?? double.infinity,
        ];

        expect(
          limits.fold<num>(0, (sum, limit) => sum + limit),
          lessThan(jobs['programs']['timeout-minutes'] as int),
        );
      },
    );

    test(
      'then the server\'s jobs, and they alone, may list what the run\'s jobs left.',
      () {
        expect(
          {
            for (final MapEntry(:key, :value) in jobs.entries)
              if (value case {'permissions': final YamlMap permissions})
                key: permissions['actions'],
          },
          {'server': 'read', 'hc': 'read'},
        );
      },
    );
  });

  test(
    'Given a run whose programs job builds bin_main_dart-0a1b, and a server\'s test that notes the builds it\'s told are handed over, then one it made here, '
    'when the server\'s job runs with a token to take them, '
    'then its log says both on one line.',
    () async {
      final suite = await serverSuite({
        for (final folder in ['transcripts', 'agents', 'machine'])
          'test/$folder/b_test.dart': 'void main() {}\n',
        'test/chats/a_test.dart': r'''
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('a', () {
    final log = File(Platform.environment['RUDDR_BUILDS_LOG']!);
    log.writeAsStringSync(
      '${Platform.environment['RUDDR_HANDED_OVER']} named\n'
      'bin/main.dart built here in 84 s\n',
    );
  });
}
''',
      }, programs: 'bin_main_dart-0a1b');

      final ran = await suite.job(
        'server.sh',
        shard: 1,
        total: 1,
        given: {'RUDDR_PROGRAMS_TOKEN': 'a-token'},
      );

      expect(
        [ran.exitCode, ran.stdout],
        [
          0,
          contains(
            'server.sh: the programs its tests started: bin_main_dart-0a1b named; bin/main.dart built here in 84 s\n',
          ),
        ],
      );
    },
  );
}
