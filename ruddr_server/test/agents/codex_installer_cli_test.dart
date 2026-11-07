import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  group(
    'Given the app installed in a folder containing spaces and a scratch Codex home,',
    () {
      late Directory scratch;
      late File installer;
      late Map<String, String> environment;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        final app = await Directory('${scratch.path}/app with spaces').create();
        await Directory('${app.path}/bin').create();
        await Directory('${app.path}/hooks').create();
        installer = await File('bin/install_codex_hooks.dart').copy(
          '${app.path}/bin/install_codex_hooks.dart',
        );
        final hook = File('${app.path}/hooks/on-session-start.sh');
        await hook.writeAsString('#!/bin/sh\nprintf "hook ran\\n"\n');
        await Process.run('/bin/chmod', ['+x', hook.path]);
        environment = {
          'HOME': '${scratch.path}/home',
          'CODEX_HOME': '${scratch.path}/codex',
          'PATH': '/usr/bin:/bin',
        };
      });

      group(
        'when its installer runs and the configured hook command is invoked,',
        () {
          late ProcessResult installed;
          late ProcessResult invoked;

          setUpAll(() async {
            installed = await Process.run(
              Platform.resolvedExecutable,
              [
                '--packages=${Directory.current.path}/.dart_tool/package_config.json',
                installer.path,
              ],
              environment: environment,
              includeParentEnvironment: false,
            );
            final document =
                jsonDecode(
                      await File(
                        '${environment['CODEX_HOME']}/hooks.json',
                      ).readAsString(),
                    )
                    as Map;
            final command =
                document['hooks']['SessionStart'][0]['hooks'][0]['command']
                    as String;
            invoked = await Process.run(
              '/bin/sh',
              ['-c', command],
              environment: environment,
              includeParentEnvironment: false,
            );
          });

          test('then the installed command runs the intended hook.', () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(invoked.exitCode, 0, reason: '${invoked.stderr}');
            expect(invoked.stdout, 'hook ran\n');
          });
        },
      );
    },
  );
}
