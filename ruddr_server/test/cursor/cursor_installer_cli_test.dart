import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/installer_run.dart';

/// Orca's stop entry, as your own `~/.cursor/hooks.json` holds others'
/// (made up).
const _orcasEntry = '''
{
  "version": 1,
  "hooks": {
    "stop": [{"command": "/opt/orca/stop.sh", "timeout": 5}]
  }
}
''';

/// `bin/install_cursor_hooks.dart` as you run it (L312): it reads its
/// arguments before it writes anything.
void main() {
  group(
    'Given a scratch home whose Cursor hooks.json holds Orca\'s stop entry,',
    () {
      late Directory home;
      late Map<String, List<int>> before;

      setUp(() async {
        home = await Directory.systemTemp.createTemp('installer.');
        addTearDown(() => home.delete(recursive: true));
        await Directory('${home.path}/.cursor').create();
        await File(
          '${home.path}/.cursor/hooks.json',
        ).writeAsString(_orcasEntry);
        before = filesIn([home.path]);
      });

      group('when the installer runs with --help,', () {
        late ProcessResult run;
        late Map<String, List<int>> after;

        setUp(() async {
          run = await runInstaller(
            'bin/install_cursor_hooks.dart',
            [
              '--help',
            ],
            {'HOME': home.path, 'PATH': '/usr/bin:/bin'},
          );
          after = filesIn([home.path]);
        });

        test(
          'then it prints what it changes, in the hooks.json it names, and exits 0.',
          () {
            expect(run.exitCode, 0, reason: '${run.stderr}');
            expect(
              '${run.stdout}'.split('\n'),
              containsAllInOrder([
                'Usage: dart run bin/install_cursor_hooks.dart [--help]',
                '  ${home.path}/.cursor/hooks.json',
              ]),
            );
          },
        );

        test(
          'then every file in the home is as it was, and none is added.',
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
            run = await runInstaller(
              'bin/install_cursor_hooks.dart',
              [
                '--dry-run',
              ],
              {'HOME': home.path, 'PATH': '/usr/bin:/bin'},
            );
            after = filesIn([home.path]);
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
                  'Usage: dart run bin/install_cursor_hooks.dart [--help]\n',
                ),
              );
            },
          );

          test(
            'then every file in the home is as it was, and none is added.',
            () {
              expect(after, before);
            },
          );
        },
      );

      group('when the installer runs with no argument,', () {
        late ProcessResult run;
        late Object? installed;

        setUp(() async {
          run = await runInstaller('bin/install_cursor_hooks.dart', [], {
            'HOME': home.path,
            'PATH': '/usr/bin:/bin',
          });
          installed = jsonDecode(
            await File('${home.path}/.cursor/hooks.json').readAsString(),
          );
        });

        test(
          'then it says it added the prompt\'s and the stop\'s entries, and exits 0.',
          () {
            expect(run.exitCode, 0, reason: '${run.stderr}');
            expect(
              run.stdout,
              'Added beforeSubmitPrompt, stop to ${home.path}/.cursor/hooks.json, '
              'each answering as no hook would\n',
            );
          },
        );

        test(
          'then hooks.json names the prompt, and the stop after Orca\'s entry, each answering as no hook would.',
          () {
            expect(installed, {
              'version': 1,
              'hooks': {
                'stop': [
                  {'command': '/opt/orca/stop.sh', 'timeout': 5},
                  {'command': "cat >/dev/null; echo '{}'"},
                ],
                'beforeSubmitPrompt': [
                  {'command': "cat >/dev/null; echo '{\"continue\":true}'"},
                ],
              },
            });
          },
        );
      });
    },
  );
}
