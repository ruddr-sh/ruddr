import 'dart:io';

import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../tool/ci_parts.dart' as ci_parts;
import '../../tool/ci_parts.dart'
    show ciPartsFile, ciPartsOf, ciPartsText, ciPartsTouched, teamYamlHere;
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
      'then the project job gives each part\'s output, and no other, as the parts step gave it for that part (S399).',
      () {
        final outputs = jobs['project']['outputs'] as YamlMap;

        expect(
          [for (final MapEntry(:key, :value) in outputs.entries) (key, value)],
          [
            for (final part in parts)
              (part, '\${{ steps.parts.outputs.$part }}'),
          ],
        );
      },
    );

    test('then each part\'s output starts a job of its own (S399).', () {
      final conditions = [
        for (final job in jobs.values)
          if ((job as YamlMap)['if'] case final String condition) condition,
      ];

      expect(
        [
          for (final part in parts)
            if (!conditions.any(
              (condition) => condition.contains(
                'needs.project.outputs.$part == \'true\'',
              ),
            ))
              part,
        ],
        isEmpty,
      );
    });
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

          await expectLater(asked, throwsA(isA<LandException>()));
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
    'Given a repository whose CI filters give the part units, at ruddr_server/test/units/, and whose last commit adds ruddr_server/test/units/notes.md, '
    'and the server\'s spawner, started through a shell that writes its pid,',
    () {
      late String repository;
      late File spawnerPid;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-22T09:00:00Z',
          files: {ciPartsFile: 'units ruddr_server/test/units/\n'},
        );
        await commitChanges(
          repository,
          'A change',
          branch: 'main',
          at: '2026-12-22T09:10:00Z',
          files: {'ruddr_server/test/units/notes.md': 'A note\n'},
        );
        spawnerPid = File('${await scratchFolder('spawner')}/pid');
      });

      group('when the parts of its last commit are asked,', () {
        late List<(String, bool)> touched;

        setUpAll(() async {
          touched = await ciPartsTouched(
            repository,
            from: 'HEAD^1',
            to: 'HEAD',
            spawner: () => spawnerWritingPid(spawnerPid),
          );
        });

        test('then units is told as touched (S399).', () {
          expect(touched, [('units', true)]);
        });

        test(
          'then the spawner it started has ended once they\'re told, so the tool\'s process ends after its lines (L515).',
          () {
            expect(running(pidIn(spawnerPid)), isFalse);
          },
        );
      });

      group(
        'when the parts of a change from a commit it hasn\'t are asked,',
        () {
          late Object? failure;

          setUpAll(() async {
            spawnerPid.deleteSync();
            try {
              await ciPartsTouched(
                repository,
                from: 'HEAD~5',
                to: 'HEAD',
                spawner: () => spawnerWritingPid(spawnerPid),
              );
              failure = null;
            } on Object catch (error) {
              failure = error;
            }
          });

          test(
            'then the asking fails, as what it changes can\'t be read (S399).',
            () {
              expect(failure, isA<LandException>());
            },
          );

          test(
            'then the spawner it started has ended once it fails, so the tool\'s process ends after its error (L515).',
            () {
              expect(running(pidIn(spawnerPid)), isFalse);
            },
          );
        },
      );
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

/// The server's spawner ([Starts.spawnerHere]), run through a shell that
/// first writes its pid, the spawner's once it execs, to [file].
Future<List<String>> spawnerWritingPid(File file) async => [
  'sh',
  '-c',
  r'echo $$ > "$0" && exec "$@"',
  file.path,
  ...await Starts.spawnerHere(),
];

/// The pid in [file], as [spawnerWritingPid] wrote it.
int pidIn(File file) => int.parse(file.readAsStringSync().trim());

/// Whether process [pid] runs, neither gone nor waiting to be reaped.
bool running(int pid) {
  final shown = Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']);
  final state = '${shown.stdout}'.trim();
  return state.isNotEmpty && !state.startsWith('Z');
}
