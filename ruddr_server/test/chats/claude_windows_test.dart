import 'dart:io';

import 'package:ruddr_server/src/agents/settings_file.dart';
import 'package:ruddr_server/src/chats/claude_windows.dart';
import 'package:test/test.dart';

import 'support/compaction_world.dart';

void main() {
  group(
    'Given Claude\'s settings with a window for claude-haiku-5-5 and a top-level one,',
    () {
      late ClaudeWindows windows;

      setUp(() async {
        windows = ClaudeWindows(
          settings: claudeSettingsFile(
            await claudeSettings({
              'autoCompactWindow': 400000,
              'modelSettings': {
                'claude-haiku-5-5': {'autoCompactWindow': 200000},
                'claude-opus-5-5': {'effort': 'max'},
              },
            }),
          ),
        );
      });

      test('when claude-haiku-5-5\'s window is read, '
          'then it is its own.', () {
        expect(windows.of('claude-haiku-5-5'), 200000);
      });

      test(
        'when the window of claude-opus-5-5, whose settings set none, is read, '
        'then it is the top-level one.',
        () {
          expect(windows.of('claude-opus-5-5'), 400000);
        },
      );

      test(
        'when the window of a reading that names no model is read, '
        'then it is the top-level one.',
        () {
          expect(windows.of(null), 400000);
        },
      );
    },
  );

  group(
    'Given Claude\'s settings with a window for claude-haiku-5-5 only,',
    () {
      late ClaudeWindows windows;

      setUp(() async {
        windows = ClaudeWindows(
          settings: claudeSettingsFile(
            await claudeSettings({
              'modelSettings': {
                'claude-haiku-5-5': {'autoCompactWindow': 200000},
              },
            }),
          ),
        );
      });

      test('when another model\'s window is read, '
          'then there is none.', () {
        expect(windows.of('claude-opus-5-5'), isNull);
      });
    },
  );

  group('Given no settings file for Claude,', () {
    late ClaudeWindows windows;

    setUp(() async {
      final folder = await Directory.systemTemp.createTemp('claude.');
      addTearDown(() => folder.delete(recursive: true));
      windows = ClaudeWindows(
        settings: claudeSettingsFile('${folder.path}/settings.json'),
      );
    });

    test('when a window is read, '
        'then there is none.', () {
      expect(windows.of('claude-haiku-5-5'), isNull);
    });
  });

  group('Given Claude\'s settings that are not JSON,', () {
    late ClaudeWindows windows;
    late List<String> logged;

    setUp(() async {
      final path = await claudeSettings({});
      await File(path).writeAsString('{"autoCompactWindow": 4');
      logged = [];
      windows = ClaudeWindows(
        settings: claudeSettingsFile(path, log: logged.add),
      );
    });

    test('when a window is read, '
        'then there is none, and it says why.', () {
      expect(windows.of('claude-haiku-5-5'), isNull);
      expect(logged, [startsWith('could not read ')]);
    });
  });

  group('Given a window read from Claude\'s settings,', () {
    late String path;
    late ClaudeWindows windows;

    setUp(() async {
      path = await claudeSettings({'autoCompactWindow': 400000});
      windows = ClaudeWindows(settings: claudeSettingsFile(path));
      windows.of('claude-haiku-5-5');
    });

    test(
      'when the owner changes the window in the settings, '
      'then the next read gives the new one.',
      () async {
        await File(path).writeAsString('{"autoCompactWindow": 1000000}');

        expect(windows.of('claude-haiku-5-5'), 1000000);
      },
    );

    test(
      'when the owner deletes the settings, '
      'then the next read gives none.',
      () async {
        await File(path).delete();

        expect(windows.of('claude-haiku-5-5'), isNull);
      },
    );
  });
}
