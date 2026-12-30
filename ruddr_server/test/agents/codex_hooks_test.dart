import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:test/test.dart';

const command = '/srv/ruddr/hooks/on-session-start.sh';

/// The hook as an entry of its own.
const CodexHookEntry entry = (
  event: 'SessionStart',
  command: command,
  matcher: null,
  timeout: null,
  replaces: [],
);

/// The hook in the place of the one that runs `former start`.
const CodexHookEntry inPlaceOfFormer = (
  event: 'SessionStart',
  command: command,
  matcher: null,
  timeout: null,
  replaces: ['former start'],
);

/// Another tool's entry, as herdr's or Orca's would be.
const otherTools = '''
{
  "hooks": {
    "SessionStart": [
      {"hooks": [{"type": "command", "command": "/opt/other/start.sh"}]}
    ],
    "Stop": [
      {"hooks": [{"type": "command", "command": "/opt/other/stop.sh"}]}
    ]
  }
}
''';

void main() {
  group('Given a Codex home without hooks.json,', () {
    late Directory codexHome;

    setUpAll(() async {
      codexHome = await Directory.systemTemp.createTemp('codex.');
      addTearDown(() => codexHome.delete(recursive: true));
    });

    group('when the hook is installed,', () {
      late CodexHookInstall result;
      late Object? installed;

      setUpAll(() async {
        result = (await installCodexHooks(
          codexHome: codexHome.path,
          entries: const [entry],
        )).single;
        installed = jsonDecode(
          await File('${codexHome.path}/hooks.json').readAsString(),
        );
      });

      test('then it reports installed.', () {
        expect(result, CodexHookInstall.installed);
      });

      test('then hooks.json holds one SessionStart entry running it.', () {
        expect(installed, {
          'hooks': {
            'SessionStart': [
              {
                'hooks': [
                  {'type': 'command', 'command': command},
                ],
              },
            ],
          },
        });
      });
    });
  });

  group('Given a hooks.json with other tools\' entries,', () {
    late Directory codexHome;

    setUpAll(() async {
      codexHome = await Directory.systemTemp.createTemp('codex.');
      addTearDown(() => codexHome.delete(recursive: true));
      await File('${codexHome.path}/hooks.json').writeAsString(otherTools);
    });

    group('when the hook is installed,', () {
      late CodexHookInstall result;
      late Map installedHooks;
      late String backup;

      setUpAll(() async {
        result = (await installCodexHooks(
          codexHome: codexHome.path,
          entries: const [entry],
          now: () => DateTime.fromMillisecondsSinceEpoch(1794031257032),
        )).single;
        installedHooks =
            jsonDecode(
                  await File('${codexHome.path}/hooks.json').readAsString(),
                )['hooks']
                as Map;
        backup = await File(
          '${codexHome.path}/hooks.json.bak-1794031257032',
        ).readAsString();
      });

      test('then it follows theirs and their entries stay as they were.', () {
        expect(installedHooks, {
          'SessionStart': [
            {
              'hooks': [
                {'type': 'command', 'command': '/opt/other/start.sh'},
              ],
            },
            {
              'hooks': [
                {'type': 'command', 'command': command},
              ],
            },
          ],
          'Stop': [
            {
              'hooks': [
                {'type': 'command', 'command': '/opt/other/stop.sh'},
              ],
            },
          ],
        });
      });

      test('then the file as it was is kept beside it.', () {
        expect(backup, otherTools);
      });

      test('then it reports installed.', () {
        expect(result, CodexHookInstall.installed);
      });
    });
  });

  group('Given a hooks.json with this hook installed beside other tools,', () {
    late Directory codexHome;
    late String before;

    setUpAll(() async {
      codexHome = await Directory.systemTemp.createTemp('codex.');
      addTearDown(() => codexHome.delete(recursive: true));
      await File('${codexHome.path}/hooks.json').writeAsString(otherTools);
      await installCodexHooks(
        codexHome: codexHome.path,
        entries: const [entry],
      );
      before = await File('${codexHome.path}/hooks.json').readAsString();
    });

    test(
      'when the hook is installed again, '
      'then it reports already installed and changes nothing.',
      () async {
        final again = (await installCodexHooks(
          codexHome: codexHome.path,
          entries: const [entry],
        )).single;
        final after = await File('${codexHome.path}/hooks.json').readAsString();

        expect(again, CodexHookInstall.alreadyInstalled);
        expect(after, before);
      },
    );
  });

  group(
    'Given a hooks.json whose SessionStart runs the command from before the rename between other tools\' hooks,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await File('${codexHome.path}/hooks.json').writeAsString(
          jsonEncode({
            'hooks': {
              'SessionStart': [
                {
                  'hooks': [
                    {'type': 'command', 'command': '/opt/other/start.sh'},
                    {'type': 'command', 'command': 'former start'},
                    {'type': 'command', 'command': '/opt/other/next.sh'},
                  ],
                },
              ],
            },
          }),
        );
      });

      group('when the hook is installed in its place,', () {
        late CodexHookInstall result;
        late Object? installed;

        setUpAll(() async {
          result = (await installCodexHooks(
            codexHome: codexHome.path,
            entries: const [inPlaceOfFormer],
          )).single;
          installed = jsonDecode(
            await File('${codexHome.path}/hooks.json').readAsString(),
          );
        });

        test('then it reports replaced.', () {
          expect(result, CodexHookInstall.replaced);
        });

        test(
          'then the hook runs the new command where the former one was.',
          () {
            expect(installed, {
              'hooks': {
                'SessionStart': [
                  {
                    'hooks': [
                      {'type': 'command', 'command': '/opt/other/start.sh'},
                      {'type': 'command', 'command': command},
                      {'type': 'command', 'command': '/opt/other/next.sh'},
                    ],
                  },
                ],
              },
            });
          },
        );
      });
    },
  );

  group(
    'Given a hooks.json whose SessionStart runs both the command from before the rename and the new one, each in an entry of its own,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await File('${codexHome.path}/hooks.json').writeAsString(
          jsonEncode({
            'hooks': {
              'SessionStart': [
                {
                  'hooks': [
                    {'type': 'command', 'command': 'former start'},
                  ],
                },
                {
                  'hooks': [
                    {'type': 'command', 'command': command},
                  ],
                },
              ],
            },
          }),
        );
      });

      test('when the hook is installed in its place, '
          'then only the new one stays.', () async {
        final result = (await installCodexHooks(
          codexHome: codexHome.path,
          entries: const [inPlaceOfFormer],
        )).single;
        final installed = jsonDecode(
          await File('${codexHome.path}/hooks.json').readAsString(),
        );

        expect(result, CodexHookInstall.replaced);
        expect(installed, {
          'hooks': {
            'SessionStart': [
              {
                'hooks': [
                  {'type': 'command', 'command': command},
                ],
              },
            ],
          },
        });
      });
    },
  );

  group(
    'Given a hooks.json whose other tool\'s entries hold a PermissionRequest hook of its own,',
    () {
      late Directory codexHome;
      const theirs = '''
{
  "hooks": {
    "PermissionRequest": [
      {"hooks": [{"type": "command", "command": "/opt/other/ask.sh", "timeout": 10}]}
    ]
  }
}
''';

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await File('${codexHome.path}/hooks.json').writeAsString(theirs);
      });

      group(
        'when Ruddr\'s SessionStart and PermissionRequest entries are installed together,',
        () {
          late List<CodexHookInstall> results;
          late Map installedHooks;
          late List<String> backups;

          setUpAll(() async {
            results = await installCodexHooks(
              codexHome: codexHome.path,
              entries: const [codexSessionStartEntry, codexPermissionEntry],
              now: () => DateTime.fromMillisecondsSinceEpoch(1794031257032),
            );
            installedHooks =
                jsonDecode(
                      await File('${codexHome.path}/hooks.json').readAsString(),
                    )['hooks']
                    as Map;
            backups = [
              for (final file in codexHome.listSync())
                if (file.path.contains('.bak-')) file.uri.pathSegments.last,
            ];
          });

          test(
            'then the PermissionRequest entry follows theirs, for Bash, waiting up to 3600 s.',
            () {
              expect(installedHooks['PermissionRequest'], [
                {
                  'hooks': [
                    {
                      'type': 'command',
                      'command': '/opt/other/ask.sh',
                      'timeout': 10,
                    },
                  ],
                },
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
              ]);
            },
          );

          test('then the SessionStart entry runs its own command.', () {
            expect(installedHooks['SessionStart'], [
              {
                'hooks': [
                  {'type': 'command', 'command': codexSessionStartCommand},
                ],
              },
            ]);
          });

          test('then the file as it was is kept beside it once.', () {
            expect(backups, ['hooks.json.bak-1794031257032']);
          });

          test('then it reports each installed.', () {
            expect(results, [
              CodexHookInstall.installed,
              CodexHookInstall.installed,
            ]);
          });
        },
      );
    },
  );

  group('Given a hooks.json that is a JSON list,', () {
    late Directory codexHome;

    setUpAll(() async {
      codexHome = await Directory.systemTemp.createTemp('codex.');
      addTearDown(() => codexHome.delete(recursive: true));
      await File('${codexHome.path}/hooks.json').writeAsString('[]');
    });

    test(
      'when the hook is installed, '
      'then it is refused and the file is untouched.',
      () async {
        Object? failure;
        try {
          await installCodexHooks(
            codexHome: codexHome.path,
            entries: const [entry],
          );
        } on FormatException catch (error) {
          failure = error;
        }
        final after = await File('${codexHome.path}/hooks.json').readAsString();

        expect(failure, isA<FormatException>());
        expect(after, '[]');
      },
    );
  });

  group('Given a Codex home whose team.rules allows mail,', () {
    late Directory codexHome;

    setUpAll(() async {
      codexHome = await Directory.systemTemp.createTemp('codex.');
      addTearDown(() => codexHome.delete(recursive: true));
      await Directory('${codexHome.path}/rules').create();
      await File('${codexHome.path}/rules/team.rules').writeAsString(
        'prefix_rule(pattern=["python3", "team.py", "mail"], '
        'decision="allow")\n',
      );
    });

    group('when the members\' unit rule is installed,', () {
      late bool changed;
      late String rule;
      late String team;

      setUpAll(() async {
        changed = await installCodexUnitRule(codexHome: codexHome.path);
        rule = await File(
          '${codexHome.path}/rules/ruddr.rules',
        ).readAsString();
        team = await File('${codexHome.path}/rules/team.rules').readAsString();
      });

      test(
        'then ruddr.rules beside it holds three rules, for a member\'s verbs of `ruddr unit`: next, show, done, ask, findings and pass, for `ruddr agent send` to any target, and for the navigator\'s `ruddr rows`: add, mark and ls.',
        () {
          expect(
            (changed, rule),
            (
              true,
              'prefix_rule(pattern=["ruddr", "unit", '
                  '["next", "show", "done", "ask", "findings", "pass", "try"]], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "agent", "send"], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "rows", '
                  '["add", "mark", "ls"]], decision="allow")\n',
            ),
          );
        },
      );

      test('then team.rules is as it was.', () {
        expect(
          team,
          'prefix_rule(pattern=["python3", "team.py", "mail"], '
          'decision="allow")\n',
        );
      });
    });
  });

  group(
    'Given a Codex home whose ruddr.rules holds the rule from before, for `ruddr unit next` and `show` alone,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        await File('${codexHome.path}/rules/ruddr.rules').writeAsString(
          'prefix_rule(pattern=["ruddr", "unit", ["next", "show"]], '
          'decision="allow")\n',
        );
      });

      test(
        'when the members\' unit rule is installed, '
        'then the members\' rule takes its place whole.',
        () async {
          final changed = await installCodexUnitRule(
            codexHome: codexHome.path,
          );
          final rule = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).readAsString();

          expect(
            (changed, rule),
            (
              true,
              'prefix_rule(pattern=["ruddr", "unit", '
                  '["next", "show", "done", "ask", "findings", "pass", "try"]], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "agent", "send"], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "rows", '
                  '["add", "mark", "ls"]], decision="allow")\n',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a Codex home whose ruddr.rules holds the rule from before sends, for the members\' verbs of `ruddr unit` alone,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        await File('${codexHome.path}/rules/ruddr.rules').writeAsString(
          'prefix_rule(pattern=["ruddr", "unit", '
          '["next", "show", "done", "ask", "findings", "pass", "try"]], '
          'decision="allow")\n',
        );
      });

      test(
        'when the members\' rules are installed, '
        'then the file holds the members\' rules, the send\'s with no target after it.',
        () async {
          final changed = await installCodexUnitRule(
            codexHome: codexHome.path,
          );
          final rule = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).readAsString();

          expect(
            (changed, rule),
            (
              true,
              'prefix_rule(pattern=["ruddr", "unit", '
                  '["next", "show", "done", "ask", "findings", "pass", "try"]], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "agent", "send"], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "rows", '
                  '["add", "mark", "ls"]], decision="allow")\n',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a Codex home whose ruddr.rules holds launch 25\'s rules, for the members\' verbs of `ruddr unit`, `ruddr agent send` and their own `ruddr agent compact`,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        await File('${codexHome.path}/rules/ruddr.rules').writeAsString(
          'prefix_rule(pattern=["ruddr", "unit", '
          '["next", "show", "done", "ask", "findings", "pass", "try"]], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "agent", "send"], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "agent", "compact"], '
          'decision="allow")\n',
        );
      });

      test(
        'when the members\' rules are installed, '
        'then the file holds the unit\'s rule, the send\'s and the rows\', with none for `ruddr agent compact`.',
        () async {
          final changed = await installCodexUnitRule(
            codexHome: codexHome.path,
          );
          final rule = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).readAsString();

          expect(
            (changed, rule),
            (
              true,
              'prefix_rule(pattern=["ruddr", "unit", '
                  '["next", "show", "done", "ask", "findings", "pass", "try"]], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "agent", "send"], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "rows", '
                  '["add", "mark", "ls"]], decision="allow")\n',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a Codex home whose ruddr.rules holds launch 26\'s rules, for the members\' verbs of `ruddr unit` and `ruddr agent send` alone,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        await File('${codexHome.path}/rules/ruddr.rules').writeAsString(
          'prefix_rule(pattern=["ruddr", "unit", '
          '["next", "show", "done", "ask", "findings", "pass", "try"]], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "agent", "send"], '
          'decision="allow")\n',
        );
      });

      test(
        'when the members\' rules are installed, '
        'then the file gains the navigator\'s rule for `ruddr rows` add, mark and ls, after the two it held.',
        () async {
          final changed = await installCodexUnitRule(
            codexHome: codexHome.path,
          );
          final rule = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).readAsString();

          expect(
            (changed, rule),
            (
              true,
              'prefix_rule(pattern=["ruddr", "unit", '
                  '["next", "show", "done", "ask", "findings", "pass", "try"]], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "agent", "send"], '
                  'decision="allow")\n'
                  'prefix_rule(pattern=["ruddr", "rows", '
                  '["add", "mark", "ls"]], decision="allow")\n',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a Codex home whose ruddr.rules is already the members\' rule, dated 2026-01-01,',
    () {
      late Directory codexHome;
      final dated = DateTime(2026);

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        final file = File('${codexHome.path}/rules/ruddr.rules');
        await file.writeAsString(
          'prefix_rule(pattern=["ruddr", "unit", '
          '["next", "show", "done", "ask", "findings", "pass", "try"]], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "agent", "send"], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "rows", ["add", "mark", "ls"]], '
          'decision="allow")\n',
        );
        await file.setLastModified(dated);
      });

      test(
        'when the members\' unit rule is installed, '
        'then the file is kept as it was, still dated 2026-01-01.',
        () async {
          final changed = await installCodexUnitRule(
            codexHome: codexHome.path,
          );
          final modified = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).lastModified();

          expect((changed, modified), (false, dated));
        },
      );
    },
  );
}
