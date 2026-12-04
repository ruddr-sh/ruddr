import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:test/test.dart';

import '../support/installer_run.dart' show filesIn;
import '../support/server_process.dart' show compiledServer;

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
        final installer = await _installerIn(app.path);
        await _writeHook('${app.path}/hooks', "the checkout's hook ran");
        serviceHooks = '${scratch.path}/service/hooks';
        await _writeHook(serviceHooks, "the service's hook ran");
        final installed = await Process.run(
          installer,
          const [],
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
          final installer = await _installerIn('${scratch.path}/app');
          installed = await Process.run(
            installer,
            const [],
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

  group(
    'Given a scratch Codex home, and a Codex whose app server lists each hook of its hooks.json untrusted, on the PATH,',
    () {
      late Directory scratch;
      late String codexHome;
      late String bin;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        codexHome = (await Directory('${scratch.path}/codex').create()).path;
        bin = await _fakeCodex('${scratch.path}/bin');
      });

      group('when the installer runs,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await _install(scratch.path, codexHome, bin);
        });

        test(
          'then Codex is asked to trust the PermissionRequest entry alone, by the hash it listed.',
          () {
            expect(_writes(codexHome), [
              {
                'edits': [
                  {
                    'keyPath': 'hooks.state',
                    'value': {
                      '$codexHome/hooks.json:permission_request:0:0': {
                        'trusted_hash': 'sha256:permission_request-0-0',
                      },
                    },
                    'mergeStrategy': 'upsert',
                  },
                ],
                'reloadUserConfig': false,
              },
            ]);
          },
        );

        test('then it says Codex trusts the PermissionRequest hook now.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            '${installed.stdout}'.split('\n'),
            contains(
              'Codex trusts the PermissionRequest hook now: its hash is under '
              '[hooks.state] in $codexHome/config.toml',
            ),
          );
        });
      });
    },
  );

  group(
    'Given a scratch Codex home whose PermissionRequest entry Codex trusts already, and that Codex on the PATH,',
    () {
      late Directory scratch;
      late String codexHome;
      late String bin;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        codexHome = (await Directory('${scratch.path}/codex').create()).path;
        await File('$codexHome/hooks.json').writeAsString(
          jsonEncode({
            'hooks': {
              'SessionStart': [
                {
                  'hooks': [
                    {'type': 'command', 'command': codexSessionStartCommand},
                  ],
                },
              ],
              'PermissionRequest': [
                {
                  'matcher': 'Bash',
                  'hooks': [
                    {
                      'type': 'command',
                      'command': codexPermissionCommand,
                      'timeout': 3600,
                    },
                  ],
                },
              ],
            },
          }),
        );
        await File('$codexHome/trusted.json').writeAsString(
          jsonEncode({
            '$codexHome/hooks.json:permission_request:0:0':
                'sha256:permission_request-0-0',
          }),
        );
        bin = await _fakeCodex('${scratch.path}/bin');
      });

      group('when the installer runs,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await _install(scratch.path, codexHome, bin);
        });

        test('then Codex is asked to write nothing.', () {
          expect(_writes(codexHome), isEmpty);
        });

        test('then it says Codex trusted it already.', () {
          expect(
            '${installed.stdout}'.split('\n'),
            contains('Codex trusted the PermissionRequest hook already'),
          );
        });
      });
    },
  );

  group(
    'Given a scratch Codex home, and a Codex on the PATH whose app server lists its hooks in a shape the installer doesn\'t know, its data an object,',
    () {
      late Directory scratch;
      late String codexHome;
      late String bin;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        codexHome = (await Directory('${scratch.path}/codex').create()).path;
        await File('$codexHome/listing.json').writeAsString(
          jsonEncode({
            'data': {'hooks': 'none'},
          }),
        );
        bin = await _fakeCodex('${scratch.path}/bin');
      });

      group('when the installer runs,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await _install(scratch.path, codexHome, bin);
        });

        test(
          'then it says Codex lists no such hook, and how to trust it yourself, and exits 0.',
          () {
            expect(
              [
                installed.exitCode,
                '${installed.stdout}'
                    .split('\n')
                    .where(
                      (line) => line.startsWith(
                        'Codex lists no PermissionRequest hook',
                      ),
                    )
                    .single,
              ],
              [
                0,
                'Codex lists no PermissionRequest hook running '
                    '$codexPermissionCommand. Its next start shows "Hooks need '
                    'review": choose "Trust all and continue" once, in a Codex '
                    'you start yourself. Until then an agent the server '
                    'launches stops at that screen, and it doesn\'t run.',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a scratch home and Codex home, each holding a hooks.json and a config.toml, and a Codex on the PATH that leaves a file in the Codex home as it starts,',
    () {
      late Directory scratch;
      late String codexHome;
      late String bin;
      late Map<String, List<int>> before;

      setUp(() async {
        scratch = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => scratch.delete(recursive: true));
        codexHome = '${scratch.path}/codex';
        for (final folder in [codexHome, '${scratch.path}/home/.codex']) {
          await Directory(folder).create(recursive: true);
          await File('$folder/hooks.json').writeAsString('{"hooks": {}}\n');
          await File(
            '$folder/config.toml',
          ).writeAsString('model = "gpt-6-luna"\n');
        }
        bin = await _markingCodex('${scratch.path}/bin');
        before = filesIn([codexHome, '${scratch.path}/home']);
      });

      group('when the installer runs with --help,', () {
        late ProcessResult run;
        late Map<String, List<int>> after;

        setUp(() async {
          run = await _install(scratch.path, codexHome, bin, ['--help']);
          after = filesIn([codexHome, '${scratch.path}/home']);
        });

        test(
          'then it prints what it changes, in the Codex home it names, and exits 0.',
          () {
            expect(run.exitCode, 0, reason: '${run.stderr}');
            expect(
              '${run.stdout}'.split('\n'),
              containsAllInOrder([
                'Usage: dart run bin/install_codex_hooks.dart [--help]',
                '  $codexHome',
              ]),
            );
          },
        );

        test(
          'then every file in both homes is as it was, and none is added.',
          () {
            expect(after, before);
          },
        );
      });

      group(
        'when the installer runs with --dry-run, which it doesn\'t know,',
        () {
          late ProcessResult run;
          late Map<String, List<int>> after;

          setUp(() async {
            run = await _install(scratch.path, codexHome, bin, ['--dry-run']);
            after = filesIn([codexHome, '${scratch.path}/home']);
          });

          test(
            'then it names the argument above what it changes, on stderr, and exits 64.',
            () {
              expect(run.exitCode, 64);
              expect(run.stdout, '');
              expect(
                run.stderr,
                startsWith(
                  'Unknown argument "--dry-run": nothing changed.\n\n'
                  'Usage: dart run bin/install_codex_hooks.dart [--help]\n',
                ),
              );
            },
          );

          test(
            'then every file in both homes is as it was, and none is added.',
            () {
              expect(after, before);
            },
          );
        },
      );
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

/// The installer of this checkout, compiled once for the tests that run it
/// (S306; [compiledServer]), its bundle copied into the checkout's folder
/// [app]: its executable's path there.
Future<String> _installerIn(String app) async {
  final executable = await compiledServer(
    target: 'bin/install_codex_hooks.dart',
  );
  // <bundle>/bin/install_codex_hooks, beside the libraries <bundle>/lib holds.
  final bundle = File(executable).parent.parent.path;
  for (final folder in ['bin', 'lib']) {
    final from = Directory('$bundle/$folder');
    if (!await from.exists()) continue;
    await Directory('$app/$folder').create(recursive: true);
    await for (final file in from.list()) {
      if (file is! File) continue;
      await file.copy('$app/$folder/${file.uri.pathSegments.last}');
    }
  }
  return '$app/bin/${executable.split('/').last}';
}

/// Runs the installer of this checkout, copied into [scratch], on the Codex
/// home [codexHome], with [bin] first on the PATH, and [arguments].
Future<ProcessResult> _install(
  String scratch,
  String codexHome,
  String bin, [
  List<String> arguments = const [],
]) async {
  return Process.run(
    await _installerIn('$scratch/app'),
    arguments,
    environment: {
      'HOME': '$scratch/home',
      'CODEX_HOME': codexHome,
      'PATH': '$bin:/usr/bin:/bin',
    },
    includeParentEnvironment: false,
  );
}

/// A `codex` in [folder] that leaves `codex-started` in `$CODEX_HOME` as it
/// starts, and does nothing else. Returns [folder].
Future<String> _markingCodex(String folder) async {
  await Directory(folder).create(recursive: true);
  final codex = File('$folder/codex');
  await codex.writeAsString(
    '#!/bin/sh\n: > "\$CODEX_HOME/codex-started"\n',
  );
  await Process.run('/bin/chmod', ['+x', codex.path]);
  return folder;
}

/// A `codex` in [folder] whose app server answers as Codex's does what the
/// installer asks: `hooks/list` lists each hook of `$CODEX_HOME/hooks.json`
/// by Codex's key, with a hash of its own for each, trusted where
/// `trusted.json` beside it names that hash, or answers `listing.json`
/// beside it as it is, when there's one; `config/batchWrite` keeps its
/// request in `writes.jsonl`. Returns [folder].
Future<String> _fakeCodex(String folder) async {
  await Directory(folder).create(recursive: true);
  final codex = File('$folder/codex');
  await codex.writeAsString(r'''#!/usr/bin/python3
import json
import os
import re
import sys

home = os.environ['CODEX_HOME']
if sys.argv[1:2] != ['app-server']:
    sys.exit(2)

def listed():
    path = os.path.join(home, 'hooks.json')
    data = json.load(open(path)) if os.path.exists(path) else {}
    trusted_path = os.path.join(home, 'trusted.json')
    trusted = json.load(open(trusted_path)) if os.path.exists(trusted_path) else {}
    hooks = []
    for event, groups in data.get('hooks', {}).items():
        snake = re.sub(r'(?<!^)([A-Z])', r'_\1', event).lower()
        for g, group in enumerate(groups):
            for h, hook in enumerate(group.get('hooks', [])):
                key = '%s/hooks.json:%s:%d:%d' % (home, snake, g, h)
                current = 'sha256:%s-%d-%d' % (snake, g, h)
                hooks.append({
                    'key': key,
                    'eventName': event[0].lower() + event[1:],
                    'handlerType': 'command',
                    'command': hook.get('command'),
                    'source': 'user',
                    'currentHash': current,
                    'trustStatus':
                        'trusted' if trusted.get(key) == current else 'untrusted',
                })
    return hooks

for line in sys.stdin:
    message = json.loads(line)
    if 'id' not in message:
        continue
    method = message['method']
    if method == 'initialize':
        result = {}
    elif method == 'hooks/list' and os.path.exists(os.path.join(home, 'listing.json')):
        result = json.load(open(os.path.join(home, 'listing.json')))
    elif method == 'hooks/list':
        result = {'data': [{
            'cwd': message['params']['cwds'][0],
            'hooks': listed(),
            'warnings': [],
            'errors': [],
        }]}
    elif method == 'config/batchWrite':
        with open(os.path.join(home, 'writes.jsonl'), 'a') as writes:
            writes.write(json.dumps(message['params']) + '\n')
        result = {'status': 'ok', 'version': '1'}
    else:
        print(json.dumps({'id': message['id'], 'error': {'message': method}}), flush=True)
        continue
    print(json.dumps({'id': message['id'], 'result': result}), flush=True)
''');
  await Process.run('/bin/chmod', ['+x', codex.path]);
  return folder;
}

/// The requests to write Codex's config that its app server took in
/// [codexHome], in order.
List<Object?> _writes(String codexHome) {
  final file = File('$codexHome/writes.jsonl');
  if (!file.existsSync()) return const [];
  return [for (final line in file.readAsLinesSync()) jsonDecode(line)];
}
