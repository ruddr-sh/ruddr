import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// Serverpod's model files in Serverpod's language server (L395; review.md,
/// *Any language server*: the owner, 2026-12-11, ".spy.yaml must use the
/// Serverpod icon and Serverpod LSP"): a `.spy.yaml` goes to it before
/// YAML's, its server started at the server package that holds the file,
/// and, where it isn't on the machine, to no server at all. Through Files'
/// endpoint, read by the tests' server, or by `serverpod language-server`
/// as `serverpod` on PATH runs it, on a scratch server package resolved by
/// this package's own configuration: skipped where Serverpod's CLI isn't
/// installed.
void main() {
  final noServerpodHere = _noServerpod();

  withServerpod('Serverpod\'s model files in Files', (
    sessionBuilder,
    endpoints,
  ) {
    /// [places] as the tests read them: each one's file, line and column.
    List<(String, int, int)> placesOf(List<ReviewPlace> places) => [
      for (final place in places) (place.path, place.line, place.start),
    ];

    group(
      'Given app, its server package packages/sled_server, whose model rider.spy.yaml declares Rider on line 1 and whose model sled.spy.yaml names Rider in its fields on line 3, its package configuration written, read by Serverpod\'s server,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final world = await FilesWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.serverpod]),
          );
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled\'s models out',
            branch: 'main',
            at: '2026-12-11T08:00:00Z',
            files: {
              '.gitignore': '.dart_tool/\n',
              'packages/sled_server/pubspec.yaml':
                  'name: sled_server\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n'
                  'dependencies:\n'
                  '  serverpod: any\n',
              'packages/sled_client/pubspec.yaml':
                  'name: sled_client\n'
                  'dependencies:\n'
                  '  serverpod_client: any\n',
              'packages/sled_server/lib/src/models/rider.spy.yaml':
                  'class: Rider\n'
                  'fields:\n'
                  '  name: String\n',
              'packages/sled_server/lib/src/models/sled.spy.yaml':
                  'class: Sled\n'
                  'fields:\n'
                  '  rider: Rider\n',
            },
          );
          await _writePackageConfig('$app/packages/sled_server', 'sled_server');
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app asks for the definition of Rider in sled.spy.yaml\'s fields, '
          'then it is Rider\'s class, on line 1 of rider.spy.yaml.',
          () async {
            final places = await endpoints.files.definition(
              asOwner(sessionBuilder),
              projectId,
              app,
              'packages/sled_server/lib/src/models/sled.spy.yaml',
              3,
              9,
            );

            expect(placesOf(places), [
              ('packages/sled_server/lib/src/models/rider.spy.yaml', 1, 7),
            ]);
          },
          tags: 'here',
          skip: noServerpodHere,
        );

        test(
          'when the app asks for the usages of Rider at its class in rider.spy.yaml, '
          'then they are its field in sled.spy.yaml, on line 3.',
          () async {
            final places = await endpoints.files.usages(
              asOwner(sessionBuilder),
              projectId,
              app,
              'packages/sled_server/lib/src/models/rider.spy.yaml',
              1,
              7,
            );

            expect(placesOf(places), [
              ('packages/sled_server/lib/src/models/sled.spy.yaml', 3, 9),
            ]);
          },
          tags: 'here',
          skip: noServerpodHere,
        );
      },
    );

    group(
      'Given app, its server packages packages/sled_server, with its model sled.spy.yaml and its pubspec.yaml, and packages/lift_server, with its model lift.spy.yaml, read by the tests\' server as Serverpod\'s and as YAML\'s, each writing its starts to a log of its own,',
      () {
        late String app;
        late int projectId;
        late String serverpodLog;
        late String yamlLog;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('serverpod.');
          addTearDown(() => scratch.delete(recursive: true));
          serverpodLog = '${scratch.path}/serverpod.log';
          yamlLog = '${scratch.path}/yaml.log';
          final world = await FilesWorld.start(
            sessionBuilder,
            languages: Languages([
              Languages.serverpod.copyWith(
                command: fakeServerCommand(serverpodLog),
              ),
              Languages.yaml.copyWith(command: fakeServerCommand(yamlLog)),
            ]),
          );
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled\'s model out',
            branch: 'main',
            at: '2026-12-11T08:00:00Z',
            files: {
              'packages/sled_server/pubspec.yaml':
                  'name: sled_server\n'
                  'dependencies:\n'
                  '  serverpod: any\n',
              'packages/sled_server/lib/src/models/sled.spy.yaml':
                  'class: Sled\n'
                  'fields:\n'
                  '  rider: String\n',
              'packages/lift_server/pubspec.yaml':
                  'name: lift_server\n'
                  'dependencies:\n'
                  '  serverpod: any\n',
              'packages/lift_server/lib/src/models/lift.spy.yaml':
                  'class: Lift\n'
                  'fields:\n'
                  '  seats: int\n',
            },
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app asks for sled.spy.yaml\'s code, then lift.spy.yaml\'s, '
          'then Serverpod\'s server starts twice, at packages/sled_server and at packages/lift_server, each package\'s models read by its own.',
          () async {
            for (final path in [
              'packages/sled_server/lib/src/models/sled.spy.yaml',
              'packages/lift_server/lib/src/models/lift.spy.yaml',
            ]) {
              await _codeOf(endpoints, sessionBuilder, projectId, app, path);
            }

            expect(_startsIn(serverpodLog), [
              '$app/packages/sled_server',
              '$app/packages/lift_server',
            ]);
          },
        );

        test(
          'when the app asks for sled.spy.yaml\'s code, '
          'then Serverpod\'s server starts, at packages/sled_server, and YAML\'s doesn\'t.',
          () async {
            await _codeOf(
              endpoints,
              sessionBuilder,
              projectId,
              app,
              'packages/sled_server/lib/src/models/sled.spy.yaml',
            );

            expect(
              [_startsIn(serverpodLog), _startsIn(yamlLog)],
              [
                ['$app/packages/sled_server'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when the app asks for pubspec.yaml\'s code, '
          'then YAML\'s server starts, at the worktree\'s top, and Serverpod\'s doesn\'t.',
          () async {
            await _codeOf(
              endpoints,
              sessionBuilder,
              projectId,
              app,
              'packages/sled_server/pubspec.yaml',
            );

            expect(
              [_startsIn(serverpodLog), _startsIn(yamlLog)],
              [
                isEmpty,
                [app],
              ],
            );
          },
        );
      },
    );

    group(
      'Given app, its model packages/sled_server/lib/src/models/sled.spy.yaml, '
      'and YAML\'s server alone, the tests\' one writing its starts to a log, as a machine without Serverpod\'s finds them,',
      () {
        late String app;
        late int projectId;
        late String yamlLog;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('serverpod.');
          addTearDown(() => scratch.delete(recursive: true));
          yamlLog = '${scratch.path}/yaml.log';
          final world = await FilesWorld.start(
            sessionBuilder,
            languages: Languages([
              Languages.yaml.copyWith(command: fakeServerCommand(yamlLog)),
            ]),
          );
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled\'s model out',
            branch: 'main',
            at: '2026-12-11T08:00:00Z',
            files: {
              'packages/sled_server/lib/src/models/sled.spy.yaml':
                  'class: Sled\n'
                  'fields:\n'
                  '  rider: String\n',
            },
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        group('when the app asks for sled.spy.yaml\'s code,', () {
          late FilesCode? code;

          setUpAll(() async {
            code = await _codeOf(
              endpoints,
              sessionBuilder,
              projectId,
              app,
              'packages/sled_server/lib/src/models/sled.spy.yaml',
            );
          });

          test(
            'then it comes with no tokens and no symbols, lacking symbols and places, as a file of a server that isn\'t here.',
            () {
              expect(
                [code?.tokens, code?.symbols, code?.lacks],
                [
                  isEmpty,
                  isEmpty,
                  [ReviewCodePart.symbols, ReviewCodePart.places],
                ],
              );
            },
          );

          test('then no server starts for it, YAML\'s none.', () {
            expect(_startsIn(yamlLog), isEmpty);
          });
        });
      },
    );
  });
}

/// Why Serverpod's language server can't run here, as a test's `skip`: no
/// `serverpod` on PATH; null where it can.
String? _noServerpod() {
  for (final folder in (Platform.environment['PATH'] ?? '').split(':')) {
    if (folder.isNotEmpty && File('$folder/serverpod').existsSync()) {
      return null;
    }
  }
  return 'no serverpod on PATH';
}

/// Writes [package]'s package configuration, as `dart pub get` writes it,
/// from this package's own, which resolves Serverpod's: each package it
/// names from the pub cache, and [name] itself.
Future<void> _writePackageConfig(String package, String name) async {
  final own =
      jsonDecode(
            await File('.dart_tool/package_config.json').readAsString(),
          )
          as Map<String, Object?>;
  final config = File('$package/.dart_tool/package_config.json');
  await config.parent.create();
  await config.writeAsString(
    jsonEncode({
      'configVersion': 2,
      'packages': [
        for (final each in own['packages'] as List<Object?>)
          if (each case {
            'rootUri': final String root,
          } when root.startsWith('file:'))
            each,
        {
          'name': name,
          'rootUri': '../',
          'packageUri': 'lib/',
          'languageVersion': '3.0',
        },
      ],
    }),
  );
}

/// Files' code of the file at [path] in [app], read as it's written.
Future<FilesCode?> _codeOf(
  TestEndpoints endpoints,
  TestSessionBuilder sessionBuilder,
  int projectId,
  String app,
  String path,
) async {
  final file = await endpoints.files.file(
    asOwner(sessionBuilder),
    projectId,
    app,
    path,
  );
  return endpoints.files.code(
    asOwner(sessionBuilder),
    projectId,
    app,
    path,
    file.hash!,
  );
}

/// The folders the tests' server that writes [log] started at, each
/// without the `/` its folder's URI ends in.
List<String> _startsIn(String log) => [
  for (final line in serverLines(log))
    if (line.startsWith('start '))
      line.split(' ')[2].replaceFirst(RegExp(r'/$'), ''),
];
