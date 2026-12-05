import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/machine/cursor_hooks_left.dart';
import 'package:test/test.dart';

/// Ruddr's two entries in your Cursor's `hooks.json`, as its launches
/// added them (L242), beside Orca's stop and tool entries and a status
/// line's of yours (made up).
const withRuddrs = '''
{
  "version": 1,
  "hooks": {
    "stop": [
      {"command": "/opt/orca/stop.sh", "timeout": 5},
      {"command": "cat >/dev/null; echo '{}'"}
    ],
    "preToolUse": [{"command": "/opt/orca/tool.sh"}],
    "beforeSubmitPrompt": [
      {"command": "cat >/dev/null; echo '{\\"continue\\":true}'"}
    ]
  },
  "statusLine": {"command": "~/bin/line.sh"}
}
''';

/// Orca's entries alone, as a `hooks.json` Ruddr never wrote holds them.
const othersOnly = '''
{
  "version": 1,
  "hooks": {
    "stop": [{"command": "/opt/orca/stop.sh", "timeout": 5}]
  }
}
''';

/// Your prompt entry of the same command as Ruddr's, with a timeout of
/// its own, which L242 never added to, beside Ruddr's stop entry.
const yoursBesideRuddrs = '''
{
  "version": 1,
  "hooks": {
    "beforeSubmitPrompt": [
      {"command": "cat >/dev/null; echo '{\\"continue\\":true}'", "timeout": 5}
    ],
    "stop": [{"command": "cat >/dev/null; echo '{}'"}]
  }
}
''';

/// Your dotfiles' copy of `hooks.json`: your stop entry, then Ruddr's.
const dotfilesStop = '''
{
  "hooks": {
    "stop": [
      {"command": "./my-stop.sh"},
      {"command": "cat >/dev/null; echo '{}'"}
    ]
  }
}
''';

/// Ruddr's entries come back out of your Cursor's `hooks.json` now that
/// Cursor is gone (S316): at the server's start, as they went in at a
/// launch, every other entry kept.
void main() {
  /// A Cursor home whose `hooks.json` holds [text], removed after the test
  /// or group that made it (mechanics only).
  Future<String> cursorHomeHolding(String? text) async {
    final home = await Directory.systemTemp.createTemp('cursor.');
    addTearDown(() => home.delete(recursive: true));
    if (text != null) {
      await File('${home.path}/hooks.json').writeAsString(text);
    }
    return home.path;
  }

  /// A user's home whose Cursor's `hooks.json` holds [text], removed after
  /// the test that made it (mechanics only).
  Future<String> userHomeHolding(String text) async {
    final home = await Directory.systemTemp.createTemp('home.');
    addTearDown(() => home.delete(recursive: true));
    await File(
      '${home.path}/.cursor/hooks.json',
    ).create(recursive: true).then((file) => file.writeAsString(text));
    return home.path;
  }

  group(
    'Given a hooks.json holding Ruddr\'s stop and prompt entries beside Orca\'s stop and tool entries and your status line,',
    () {
      late String home;

      setUpAll(() async {
        home = await cursorHomeHolding(withRuddrs);
      });

      group('when Ruddr\'s entries are taken out at 1796428800000 ms,', () {
        late bool removed;

        setUpAll(() async {
          removed = await removeRuddrCursorEntries(
            cursorHome: home,
            now: () => DateTime.fromMillisecondsSinceEpoch(1796428800000),
          );
        });

        test('then it says it changed the file.', () {
          expect(removed, isTrue);
        });

        test(
          'then Orca\'s entries and your status line stay as they were, and the prompt, left with none, is gone.',
          () {
            expect(jsonDecode(File('$home/hooks.json').readAsStringSync()), {
              'version': 1,
              'hooks': {
                'stop': [
                  {'command': '/opt/orca/stop.sh', 'timeout': 5},
                ],
                'preToolUse': [
                  {'command': '/opt/orca/tool.sh'},
                ],
              },
              'statusLine': {'command': '~/bin/line.sh'},
            });
          },
        );

        test('then the file as it was is kept beside it.', () {
          expect(
            File('$home/hooks.json.bak-1796428800000').readAsStringSync(),
            withRuddrs,
          );
        });
      });
    },
  );

  group('Given a hooks.json holding Orca\'s stop entry alone,', () {
    late String home;

    setUpAll(() async {
      home = await cursorHomeHolding(othersOnly);
    });

    group('when Ruddr\'s entries are taken out,', () {
      late bool removed;

      setUpAll(() async {
        removed = await removeRuddrCursorEntries(cursorHome: home);
      });

      test('then it says it changed nothing.', () {
        expect(removed, isFalse);
      });

      test('then the file is as it was, with nothing beside it.', () {
        expect(
          [
            File('$home/hooks.json').readAsStringSync(),
            [
              for (final entity in Directory(home).listSync())
                entity.uri.pathSegments.last,
            ],
          ],
          [
            othersOnly,
            ['hooks.json'],
          ],
        );
      });
    });
  });

  group(
    'Given a hooks.json whose prompt holds your entry of Ruddr\'s prompt command with a timeout of 5, and whose stop holds Ruddr\'s entry alone,',
    () {
      late String home;

      setUpAll(() async {
        home = await cursorHomeHolding(yoursBesideRuddrs);
      });

      group('when Ruddr\'s entries are taken out,', () {
        setUpAll(() async {
          await removeRuddrCursorEntries(cursorHome: home);
        });

        test(
          'then your prompt entry stays, with its timeout, and the stop, left with none, is gone.',
          () {
            expect(jsonDecode(File('$home/hooks.json').readAsStringSync()), {
              'version': 1,
              'hooks': {
                'beforeSubmitPrompt': [
                  {
                    'command': 'cat >/dev/null; echo \'{"continue":true}\'',
                    'timeout': 5,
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
    'Given a hooks.json that links to your dotfiles\' copy, holding your stop entry and Ruddr\'s,',
    () {
      late String home;

      setUpAll(() async {
        home = await cursorHomeHolding(null);
        await File('$home/dotfiles-hooks.json').writeAsString(dotfilesStop);
        await Link('$home/hooks.json').create('$home/dotfiles-hooks.json');
      });

      group('when Ruddr\'s entries are taken out,', () {
        setUpAll(() async {
          await removeRuddrCursorEntries(cursorHome: home);
        });

        test('then hooks.json is still the link to your copy.', () {
          expect(
            Link('$home/hooks.json').targetSync(),
            '$home/dotfiles-hooks.json',
          );
        });

        test('then your copy holds your stop entry alone.', () {
          expect(
            jsonDecode(File('$home/dotfiles-hooks.json').readAsStringSync()),
            {
              'hooks': {
                'stop': [
                  {'command': './my-stop.sh'},
                ],
              },
            },
          );
        });
      });
    },
  );

  group(
    'Given your home\'s Cursor hooks.json holding Ruddr\'s stop and prompt entries,',
    () {
      late String home;
      late List<String> logged;

      setUp(() async {
        home = await userHomeHolding(withRuddrs);
        logged = [];
      });

      test(
        'when a development run of the server starts, '
        'then the file is as it was, and it logs nothing.',
        () async {
          await retireRuddrCursorEntries(
            installed: false,
            home: home,
            log: logged.add,
          );

          expect(
            [File('$home/.cursor/hooks.json').readAsStringSync(), logged],
            [
              withRuddrs,
              isEmpty,
            ],
          );
        },
      );

      test(
        'when the installed server starts, '
        'then Ruddr\'s entries are out of it, and it logs that it took them.',
        () async {
          await retireRuddrCursorEntries(
            installed: true,
            home: home,
            log: logged.add,
          );

          expect(
            [
              File('$home/.cursor/hooks.json').readAsStringSync().contains(
                "echo '{}'",
              ),
              logged,
            ],
            [
              false,
              ['cursor: took Ruddr\'s entries out of $home/.cursor/hooks.json'],
            ],
          );
        },
      );
    },
  );

  test(
    'Given a Cursor home with no hooks.json, '
    'when Ruddr\'s entries are taken out, '
    'then it changes nothing and writes no file.',
    () async {
      final home = await cursorHomeHolding(null);

      final removed = await removeRuddrCursorEntries(cursorHome: home);

      expect([removed, Directory(home).listSync()], [false, isEmpty]);
    },
  );

  test(
    'Given a hooks.json that is a list, not Cursor\'s hooks object, '
    'when Ruddr\'s entries are taken out, '
    'then it fails as a format, and the file stays as it was.',
    () async {
      final home = await cursorHomeHolding('[]\n');

      final removing = removeRuddrCursorEntries(cursorHome: home);

      await expectLater(removing, throwsFormatException);
      expect(File('$home/hooks.json').readAsStringSync(), '[]\n');
    },
  );
}
