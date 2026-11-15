import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/codex_hooks.dart';
import 'package:test/test.dart';

void main() {
  group(
    'Given the SessionStart hook installed in a scratch Codex home by the installer of a checkout in a folder containing spaces,',
    () {
      late Directory scratch;
      late String serviceHooks;
      late String command;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        final app = await Directory('${scratch.path}/app with spaces').create();
        await Directory('${app.path}/bin').create();
        final installer = await File('bin/install_codex_hooks.dart').copy(
          '${app.path}/bin/install_codex_hooks.dart',
        );
        await _writeHook('${app.path}/hooks', "the checkout's hook ran");
        serviceHooks = '${scratch.path}/service/hooks';
        await _writeHook(serviceHooks, "the service's hook ran");
        final installed = await Process.run(
          Platform.resolvedExecutable,
          [
            '--packages=${Directory.current.path}/.dart_tool/package_config.json',
            installer.path,
          ],
          environment: {
            'HOME': '${scratch.path}/home',
            'CODEX_HOME': '${scratch.path}/codex',
            'PATH': '/usr/bin:/bin',
          },
          includeParentEnvironment: false,
        );
        if (installed.exitCode != 0) {
          throw StateError('the installer failed: ${installed.stderr}');
        }
        final document =
            jsonDecode(
                  await File('${scratch.path}/codex/hooks.json').readAsString(),
                )
                as Map;
        command =
            document['hooks']['SessionStart'][0]['hooks'][0]['command']
                as String;
      });

      group(
        'when Codex runs it in an agent the installed service launched, whose RUDDR_HOOKS names the service\'s hooks,',
        () {
          late _Run run;
          late String input;

          setUpAll(() async {
            final home = await Directory('${scratch.path}/agent').create();
            run = await _runHook(command, {
              'HOME': home.path,
              'PATH': '/usr/bin:/bin',
              'RUDDR_AGENT': '1',
              'RUDDR_HOOKS': serviceHooks,
            });
            input = File('${home.path}/input.json').readAsStringSync();
          });

          test('then the service\'s hook ran and succeeded.', () {
            expect(run.exitCode, 0, reason: run.stderr);
            expect(run.stdout, "the service's hook ran\n");
          });

          test('then the hook read the session\'s input.', () {
            expect(input, _sessionStart);
          });
        },
      );

      group(
        'when Codex runs it in an agent the service launched before the rename, whose COMMAND_HOOKS names the service\'s hooks,',
        () {
          late _Run run;

          setUpAll(() async {
            final home = await Directory('${scratch.path}/former').create();
            run = await _runHook(command, {
              'HOME': home.path,
              'PATH': '/usr/bin:/bin',
              'COMMAND_AGENT': '1',
              'COMMAND_HOOKS': serviceHooks,
            });
          });

          test('then the service\'s hook ran and succeeded.', () {
            expect(run.exitCode, 0, reason: run.stderr);
            expect(run.stdout, "the service's hook ran\n");
          });
        },
      );

      group(
        'when Codex runs it in a session of the owner\'s own, without RUDDR_HOOKS,',
        () {
          late String home;
          late _Run run;

          setUpAll(() async {
            home = (await Directory('${scratch.path}/owner').create()).path;
            run = await _runHook(command, {
              'HOME': home,
              'PATH': '/usr/bin:/bin',
            });
          });

          test('then it succeeds and says nothing.', () {
            expect(run.exitCode, 0);
            expect(run.stdout, '');
            expect(run.stderr, '');
          });

          test('then no hook ran.', () {
            expect(File('$home/input.json').existsSync(), isFalse);
          });
        },
      );
    },
  );

  group(
    'Given a scratch Codex home whose hooks.json runs the SessionStart command from before the rename, as the owner trusted it,',
    () {
      late Directory scratch;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        await Directory('${scratch.path}/codex').create();
        await File('${scratch.path}/codex/hooks.json').writeAsString(
          jsonEncode({
            'hooks': {
              'SessionStart': [
                {
                  'hooks': [
                    {
                      'type': 'command',
                      'command':
                          r'test -n "$COMMAND_HOOKS" && exec '
                          r'"$COMMAND_HOOKS/on-session-start.sh"; '
                          'cat >/dev/null',
                    },
                  ],
                },
              ],
            },
          }),
        );
      });

      group('when the installer runs,', () {
        late ProcessResult installed;
        late List<Object?> commands;

        setUpAll(() async {
          final app = await Directory('${scratch.path}/app/bin').create(
            recursive: true,
          );
          final installer = await File(
            'bin/install_codex_hooks.dart',
          ).copy('${app.path}/install_codex_hooks.dart');
          installed = await Process.run(
            Platform.resolvedExecutable,
            [
              '--packages=${Directory.current.path}/.dart_tool/package_config.json',
              installer.path,
            ],
            environment: {
              'HOME': '${scratch.path}/home',
              'CODEX_HOME': '${scratch.path}/codex',
              'PATH': '/usr/bin:/bin',
            },
            includeParentEnvironment: false,
          );
          final document =
              jsonDecode(
                    await File(
                      '${scratch.path}/codex/hooks.json',
                    ).readAsString(),
                  )
                  as Map;
          commands = [
            for (final group in document['hooks']['SessionStart'] as List)
              for (final hook in (group as Map)['hooks'] as List)
                (hook as Map)['command'],
          ];
        });

        test('then hooks.json runs the new command alone, in its place.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(commands, [codexSessionStartCommand]);
        });

        test(
          'then it writes no rule: the members\' ruddr.rules is the server\'s.',
          () {
            expect(
              Directory('${scratch.path}/codex/rules').existsSync(),
              false,
            );
          },
        );

        test('then it says the hook from before the rename runs it now.', () {
          expect(
            installed.stdout,
            startsWith(
              'The SessionStart hook in ${scratch.path}/codex/hooks.json from '
              'before the rename runs $codexSessionStartCommand now\n',
            ),
          );
        });
      });
    },
  );
}

/// A SessionStart input, as Codex gives it on stdin.
const _sessionStart =
    '{"session_id":"s1","transcript_path":"/tmp/rollout.jsonl",'
    '"source":"startup"}\n';

/// A stand-in for `on-session-start.sh` in [folder]: it keeps its input in
/// `$HOME/input.json` and prints [says].
Future<void> _writeHook(String folder, String says) async {
  await Directory(folder).create(recursive: true);
  final hook = File('$folder/on-session-start.sh');
  await hook.writeAsString(
    '#!/bin/sh\ncat > "\$HOME/input.json"\nprintf \'%s\\n\' "$says"\n',
  );
  await Process.run('/bin/chmod', ['+x', hook.path]);
}

typedef _Run = ({int exitCode, String stdout, String stderr});

/// Runs [command] as Codex runs a hook's command: through a shell, with the
/// session's input on stdin.
Future<_Run> _runHook(String command, Map<String, String> environment) async {
  final process = await Process.start(
    '/bin/sh',
    ['-c', command],
    environment: environment,
    includeParentEnvironment: false,
  );
  final stdout = process.stdout.transform(utf8.decoder).join();
  final stderr = process.stderr.transform(utf8.decoder).join();
  process.stdin.write(_sessionStart);
  await process.stdin.close();
  return (
    exitCode: await process.exitCode,
    stdout: await stdout,
    stderr: await stderr,
  );
}
