import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Any language whose server is installed (S149; review/p2 A): this machine
/// finds the usual servers as it finds a tool, and Files reads a file of
/// one through it, its server started with the PATH it was found on, and
/// told the file's own id; one its settings name with a program that
/// isn't one here lacks every part of its code (S198). Through Files'
/// endpoint, the machine found in a scratch folder, its login shell a
/// stand-in, the server the tests' fake one.
void main() {
  withServerpod('Files\' languages', (sessionBuilder, endpoints) {
    group(
      'Given app, its web/sled.tsx, where "brake" calls "slow", and the fake server installed as typescript-language-server on the login shell\'s PATH, '
      'a script run through env by sledrun, which is on that PATH alone, writing the id each document is read as, and the machine found,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('languages.');
          addTearDown(() => scratch.delete(recursive: true));
          final folder = scratch.path;
          log = '$folder/server.log';
          final command = [
            for (final word in fakeServerCommand(log)) "'$word'",
          ].join(' ');
          await _program(
            '$folder/shell-bin/sledrun',
            '#!/bin/sh\nSLED_LOG_LANGUAGES=1 exec $command\n',
          );
          await _program(
            '$folder/shell-bin/typescript-language-server',
            '#!/usr/bin/env sledrun\n',
          );
          final shell = await _program(
            '$folder/shell',
            "#!/bin/sh\nPATH='$folder/shell-bin'\nexport PATH\nshift\n"
                'exec /bin/sh -c "\$1"\n',
          );
          final machine = await ThisMachine.find(
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              ThisMachine.shellVariable: shell,
              ThisMachine.portVariable: '0',
            },
            installed: false,
            serverFolder: folder,
            os: MachineOs.linux,
            ports: const [],
            root: folder,
            systemShell: () async => null,
          );
          final world = await FilesWorld.start(
            sessionBuilder,
            languages: machine.languages,
          );
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'web/sled.tsx':
                  'fn brake(speed) {\n'
                  '  return slow(speed)\n'
                  '}\n'
                  'fn slow(grip) {\n'
                  '  return 1\n'
                  '}\n',
            },
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        group('when the app hovers "slow" on line 2 of web/sled.tsx,', () {
          late String? hover;

          setUpAll(() async {
            hover = await endpoints.files.hover(
              sessionBuilder,
              projectId,
              app,
              'web/sled.tsx',
              2,
              10,
            );
          });

          test('then the hover is that server\'s: "fn slow".', () {
            expect(hover, '```sled\nfn slow\n```');
          });

          test(
            'then that server was told web/sled.tsx is typescriptreact, TypeScript\'s id for it.',
            () {
              expect(
                [
                  for (final line in serverLines(log))
                    if (line.startsWith('language '))
                      line.split(' ').skip(2).toList(),
                ],
                [
                  [Uri.file('$app/web/sled.tsx').toString(), 'typescriptreact'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given app, its lib/brake.sled, and the machine\'s settings.yaml naming sled for .sled files, its server a program that isn\'t one here, the machine found,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('languages.');
          addTearDown(() => scratch.delete(recursive: true));
          final folder = scratch.path;
          await File('$folder/${ThisMachine.settingsName}').writeAsString(
            'languages:\n'
            '  sled:\n'
            '    extensions: [.sled]\n'
            '    command: [$folder/no-sled-server]\n',
          );
          final machine = await ThisMachine.find(
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              ThisMachine.portVariable: '0',
            },
            installed: false,
            serverFolder: folder,
            os: MachineOs.linux,
            ports: const [],
            root: folder,
            systemShell: () async => null,
          );
          final world = await FilesWorld.start(
            sessionBuilder,
            languages: machine.languages,
          );
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the brake out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/brake.sled': 'fn brake() {\n}\n'},
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app asks for lib/brake.sled\'s code, '
          'then it comes with no tokens and no symbols, lacking symbols and places.',
          () async {
            final file = await endpoints.files.file(
              sessionBuilder,
              projectId,
              app,
              'lib/brake.sled',
            );
            final code = await endpoints.files.code(
              sessionBuilder,
              projectId,
              app,
              'lib/brake.sled',
              file.hash!,
            );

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
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A program at [path] holding [script], its folders made; its path.
Future<String> _program(String path, String script) async {
  await File(path).create(recursive: true);
  await File(path).writeAsString(script);
  final made = await Process.run('chmod', ['755', path]);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  return path;
}
