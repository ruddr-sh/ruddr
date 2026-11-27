import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/cursor/cursor_hooks.dart';
import 'package:test/test.dart';

/// Orca's entries and a status line's, as your own `hooks.json` holds
/// others' (made up).
const othersEntries = '''
{
  "version": 1,
  "hooks": {
    "stop": [{"command": "/opt/orca/stop.sh", "timeout": 5}],
    "preToolUse": [{"command": "/opt/orca/tool.sh"}]
  }
}
''';

/// The entries Ruddr adds to your Cursor's `hooks.json` (S187;
/// other-agents/p11 A): one for each event whose hooks in Ruddr's plugin
/// Cursor runs only when your own file names it, each answering as no hook
/// would, after the others there, which stay as they were.
void main() {
  group('Given a Cursor home with no hooks.json,', () {
    late Directory cursorHome;

    setUpAll(() async {
      cursorHome = await Directory.systemTemp.createTemp('cursor.');
      addTearDown(() => cursorHome.delete(recursive: true));
    });

    group('when the entries are installed,', () {
      late CursorHooksInstall result;
      late Object? installed;

      setUpAll(() async {
        result = await installCursorEventHooks(cursorHome: cursorHome.path);
        installed = jsonDecode(
          await File('${cursorHome.path}/hooks.json').readAsString(),
        );
      });

      test('then it reports installed.', () {
        expect(result, CursorHooksInstall.installed);
      });

      test(
        'then hooks.json, at Cursor\'s version 1, names the prompt and the stop, each answering as no hook would.',
        () {
          expect(installed, {
            'version': 1,
            'hooks': {
              'beforeSubmitPrompt': [
                {'command': "cat >/dev/null; echo '{\"continue\":true}'"},
              ],
              'stop': [
                {'command': "cat >/dev/null; echo '{}'"},
              ],
            },
          });
        },
      );
    });
  });

  group('Given a hooks.json holding Orca\'s stop and tool entries,', () {
    late Directory cursorHome;

    setUpAll(() async {
      cursorHome = await Directory.systemTemp.createTemp('cursor.');
      addTearDown(() => cursorHome.delete(recursive: true));
      await File('${cursorHome.path}/hooks.json').writeAsString(othersEntries);
    });

    group('when the entries are installed at 1795764626713 ms,', () {
      late Map<String, Object?> installed;
      late String backup;

      setUpAll(() async {
        await installCursorEventHooks(
          cursorHome: cursorHome.path,
          now: () => DateTime.fromMillisecondsSinceEpoch(1795764626713),
        );
        installed =
            (jsonDecode(
                      await File(
                        '${cursorHome.path}/hooks.json',
                      ).readAsString(),
                    )
                    as Map)
                .cast();
        backup = await File(
          '${cursorHome.path}/hooks.json.bak-1795764626713',
        ).readAsString();
      });

      test(
        'then each of Ruddr\'s goes after Orca\'s, whose entries stay as they were.',
        () {
          expect(installed['hooks'], {
            'stop': [
              {'command': '/opt/orca/stop.sh', 'timeout': 5},
              {'command': "cat >/dev/null; echo '{}'"},
            ],
            'preToolUse': [
              {'command': '/opt/orca/tool.sh'},
            ],
            'beforeSubmitPrompt': [
              {'command': "cat >/dev/null; echo '{\"continue\":true}'"},
            ],
          });
        },
      );

      test('then the file as it was is kept beside it.', () {
        expect(backup, othersEntries);
      });
    });
  });

  group('Given a hooks.json that names Ruddr\'s entries already,', () {
    late Directory cursorHome;
    late String before;

    setUpAll(() async {
      cursorHome = await Directory.systemTemp.createTemp('cursor.');
      addTearDown(() => cursorHome.delete(recursive: true));
      await installCursorEventHooks(cursorHome: cursorHome.path);
      before = await File('${cursorHome.path}/hooks.json').readAsString();
    });

    group('when the entries are installed again,', () {
      late CursorHooksInstall result;

      setUpAll(() async {
        result = await installCursorEventHooks(cursorHome: cursorHome.path);
      });

      test('then it reports them there already.', () {
        expect(result, CursorHooksInstall.alreadyInstalled);
      });

      test('then the file is as it was, with no copy beside it.', () async {
        expect(
          (
            await File('${cursorHome.path}/hooks.json').readAsString() ==
                before,
            cursorHome.listSync().length,
          ),
          (true, 1),
        );
      });
    });
  });

  test(
    'Given a hooks.json whose stop isn\'t a list, '
    'when the entries are installed, '
    'then it\'s refused, the file left as it was.',
    () async {
      final cursorHome = await Directory.systemTemp.createTemp('cursor.');
      addTearDown(() => cursorHome.delete(recursive: true));
      const broken = '{"version": 1, "hooks": {"stop": "/opt/orca/stop.sh"}}';
      await File('${cursorHome.path}/hooks.json').writeAsString(broken);

      await expectLater(
        installCursorEventHooks(cursorHome: cursorHome.path),
        throwsFormatException,
      );
      expect(
        await File('${cursorHome.path}/hooks.json').readAsString(),
        broken,
      );
    },
  );
}
