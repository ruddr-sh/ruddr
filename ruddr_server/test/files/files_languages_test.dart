import 'dart:io';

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
/// told the file's own id. Through Files' endpoint, the machine found in a
/// scratch folder, its login shell a stand-in, the server the tests' fake
/// one.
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
