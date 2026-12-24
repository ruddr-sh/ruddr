import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show CompactWindows;
import 'package:ruddr_server/src/claude/claude_settings.dart';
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

      test(
        'when every window they save is read, '
        'then claude-haiku-5-5\'s is its own, and any other model\'s the top-level one.',
        () {
          expect(
            windows.saved,
            const CompactWindows({'claude-haiku-5-5': 200000}, other: 400000),
          );
        },
      );

      test(
        'when claude-haiku-5-5\'s own window is read as /autocompact takes it, '
        'then it is 200000.',
        () {
          expect(windows.ownSettingOf('claude-haiku-5-5'), '200000');
        },
      );

      test(
        'when the own window of claude-opus-5-5, whose settings set none, is read as /autocompact takes it, '
        'then there is none: the top-level one isn\'t its own (S596, round 1, 1 A).',
        () {
          expect(windows.ownSettingOf('claude-opus-5-5'), isNull);
        },
      );
    },
  );

  group(
    'Given Claude\'s settings with claude-opus-5-6\'s window set to auto, as /autocompact auto saves it, and a top-level one of 200000,',
    () {
      late ClaudeWindows windows;

      setUp(() async {
        windows = ClaudeWindows(
          settings: claudeSettingsFile(
            await claudeSettings({
              'autoCompactWindow': 200000,
              'modelSettings': {
                'claude-opus-5-6': {'autoCompactWindow': 'auto'},
              },
            }),
          ),
        );
      });

      test(
        'when claude-opus-5-6\'s window is read, '
        'then it is Claude\'s auto, 400000 tokens, over the top-level one.',
        () {
          expect(windows.of('claude-opus-5-6'), 400000);
        },
      );

      test(
        'when claude-opus-5-6\'s own window is read as /autocompact takes it, '
        'then it is auto.',
        () {
          expect(windows.ownSettingOf('claude-opus-5-6'), 'auto');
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

      test(
        'when another model\'s window is read, '
        'then it is Claude\'s auto, 400000 tokens, as nothing saved one for it.',
        () {
          expect(windows.of('claude-opus-5-5'), 400000);
        },
      );

      test(
        'when the window of claude-opus-4-6, which saves none, is read, '
        'then it is Claude\'s auto on Opus 4.6 without its 1M window, 200000 tokens.',
        () {
          expect(windows.of('claude-opus-4-6'), 200000);
        },
      );

      test(
        'when every window they save is read, '
        'then claude-haiku-5-5\'s is its own, and none is saved for every model.',
        () {
          expect(
            windows.saved,
            const CompactWindows({'claude-haiku-5-5': 200000}),
          );
        },
      );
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

    test(
      'when a window is read, '
      'then it is Claude\'s auto, 400000 tokens.',
      () {
        expect(windows.of('claude-haiku-5-5'), 400000);
      },
    );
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

    test(
      'when a window is read, '
      'then it is Claude\'s auto, 400000 tokens, and it says why.',
      () {
        expect(windows.of('claude-haiku-5-5'), 400000);
        expect(logged, [startsWith('could not read ')]);
      },
    );

    test(
      'when every window they save is read, '
      'then there are none: a file half written tells none.',
      () {
        expect(windows.saved, isNull);
      },
    );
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
      'then the next read gives Claude\'s auto, 400000 tokens.',
      () async {
        await File(path).delete();

        expect(windows.of('claude-haiku-5-5'), 400000);
      },
    );
  });
}
