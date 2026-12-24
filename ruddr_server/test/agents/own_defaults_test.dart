import 'dart:io';

import 'package:ruddr_server/src/codex/codex_settings.dart';
import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// Each agent's own default, as its own settings name it (S98; picker.md,
/// A new chat, p2): Claude's `model` in its settings.json and the effort
/// they save for that model, `modelSettings.<model>.effortLevel`, else the
/// top-level `effortLevel` for a model before Opus 5.5, Sonnet 5.5, Haiku
/// 5.5 and Fable 5.2, as Claude reads them (S716); Codex's top-level
/// `model` and `model_reasoning_effort` in its config.toml. They're read
/// again whenever they change, each model by its name in the server's lists;
/// none while neither says.
void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('own.');
    addTearDown(() => folder.delete(recursive: true));
  });

  /// Writes [text] as [name] in the test's folder, and returns its path.
  String fileOf(String name, String text) {
    final path = '${folder.path}/$name';
    File(path).writeAsStringSync(text);
    return path;
  }

  /// The server's lists as [models], its models.yaml, names them, with
  /// each agent's own default read from [claude] and [codex], paths that
  /// need not exist, logging to [log].
  ModelLists listsReading({
    required String models,
    required String claude,
    required String codex,
    void Function(String message)? log,
  }) => ModelLists(
    path: fileOf('models.yaml', models),
    own: OwnDefaults(
      settings: {
        AgentKind.claude: ClaudeSettings(claudeSettingsFile(claude, log: log)),
        AgentKind.codex: CodexSettings(codexConfigFile(codex, log: log)),
      },
    ),
  );

  /// The own default [lists] give [agent], as (model, effort).
  Future<(String, String)?> ownOf(ModelLists lists, AgentKind agent) async {
    final own = (await lists.lists())
        .where((each) => each.agent == agent)
        .single
        .own;
    return own == null ? null : (own.model, own.effort);
  }

  test(
    'Given the lists naming claude-opus-5-5 Opus, and Claude\'s settings naming opus, with xhigh saved for claude-opus-5-5 and low at their top, '
    'when the lists are read, '
    'then Claude\'s own is Opus at xhigh, by its name in the lists, the effort saved for it.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [low, xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "opus", "effortLevel": "low", "theme": "dark", '
              '"modelSettings": {"claude-opus-5-5": {"effortLevel": "xhigh"}}}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), ('Opus', 'xhigh'));
    },
  );

  test(
    'Given the lists naming claude-opus-5-5 Opus, and Claude\'s settings naming claude-opus-5-5[1m], with xhigh saved for claude-opus-5-5, '
    'when the lists are read, '
    'then Claude\'s own is Opus at xhigh, its context no part of its name.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "claude-opus-5-5[1m]", '
              '"modelSettings": {"claude-opus-5-5": {"effortLevel": "xhigh"}}}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), ('Opus', 'xhigh'));
    },
  );

  test(
    'Given the lists naming claude-opus-5-5 Opus and claude-sonnet-5-5 Sonnet, and Claude\'s settings naming opus, with low saved for claude-sonnet-5-5 alone, '
    'when the lists are read, '
    'then Claude has no own, no effort saved for the model it starts on.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
    Sonnet: claude-sonnet-5-5
  efforts: [low, xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "opus", '
              '"modelSettings": {"claude-sonnet-5-5": {"effortLevel": "low"}}}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), isNull);
    },
  );

  test(
    'Given the lists naming claude-opus-5-5 Opus, and Claude\'s settings naming opus, with xhigh at their top alone, '
    'when the lists are read, '
    'then Claude has no own, as Claude takes no effort at their top for Opus 5.5.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "opus", "effortLevel": "xhigh"}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), isNull);
    },
  );

  test(
    'Given the lists naming claude-opus-5-5 Opus, and Claude\'s settings naming best, its newest whichever it is, with xhigh at their top alone, '
    'when the lists are read, '
    'then Claude has no own, as Claude takes no effort at their top for its newest.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "best", "effortLevel": "xhigh"}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), isNull);
    },
  );

  test(
    'Given the lists naming claude-fable-5-2 Fable, and Claude\'s settings naming fable, with xhigh at their top alone, '
    'when the lists are read, '
    'then Claude has no own, as Claude takes no effort at their top for Fable 5.2.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Fable: claude-fable-5-2
  efforts: [xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "fable", "effortLevel": "xhigh"}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), isNull);
    },
  );

  test(
    'Given the lists naming claude-fable-5-1 Fable, a version before Fable 5.2, and Claude\'s settings naming fable, with xhigh at their top alone, '
    'when the lists are read, '
    'then Claude\'s own is Fable at xhigh, the effort at their top.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Fable: claude-fable-5-1
  efforts: [xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "fable", "effortLevel": "xhigh"}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), ('Fable', 'xhigh'));
    },
  );

  test(
    'Given the lists naming claude-opus-5 Opus, a version before Opus 5.5, and Claude\'s settings naming claude-opus-5, with xhigh at their top and high saved for claude-opus-5, '
    'when the lists are read, '
    'then Claude\'s own is Opus at high, the effort saved for it over the one at their top.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5
  efforts: [high, xhigh]
''',
        claude: fileOf(
          'settings.json',
          '{"model": "claude-opus-5", "effortLevel": "xhigh", '
              '"modelSettings": {"claude-opus-5": {"effortLevel": "high"}}}',
        ),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), ('Opus', 'high'));
    },
  );

  test(
    'Given the lists naming gpt-6.1-terra terra, and Codex\'s config naming gpt-6.1-terra at xhigh at its top, and a profile naming gpt-6.1-luna, '
    'when the lists are read, '
    'then Codex\'s own is terra at xhigh.',
    () async {
      final lists = listsReading(
        models: '''
codex:
  models:
    luna: gpt-6.1-luna
    terra: gpt-6.1-terra
  efforts: [high, xhigh]
''',
        claude: '${folder.path}/settings.json',
        codex: fileOf('config.toml', '''
model = "gpt-6.1-terra" # the default
model_reasoning_effort = 'xhigh'
approvals_reviewer = "user"

[profiles.fast]
model = "gpt-6.1-luna"
'''),
      );

      expect(await ownOf(lists, AgentKind.codex), ('terra', 'xhigh'));
    },
  );

  test(
    'Given the lists naming gpt-6.1-terra terra, and Codex\'s config naming gpt-6.1-terra at high, followed by instructions in a multiline string holding a config that names gpt-6.1-luna at low, '
    'when the lists are read, '
    'then Codex\'s own is terra at high.',
    () async {
      final lists = listsReading(
        models: '''
codex:
  models:
    luna: gpt-6.1-luna
    terra: gpt-6.1-terra
  efforts: [low, high]
''',
        claude: '${folder.path}/settings.json',
        codex: fileOf('config.toml', '''
model = "gpt-6.1-terra"
model_reasoning_effort = "high"
developer_instructions = """
When writing example config, use:
model = "gpt-6.1-luna"
model_reasoning_effort = "low"
"""
'''),
      );

      expect(await ownOf(lists, AgentKind.codex), ('terra', 'high'));
    },
  );

  test(
    'Given the lists naming gpt-6.1-terra terra, and Codex\'s config naming gpt-6.1-terra at high by quoted keys, '
    'when the lists are read, '
    'then Codex\'s own is terra at high.',
    () async {
      final lists = listsReading(
        models: '''
codex:
  models:
    terra: gpt-6.1-terra
  efforts: [high]
''',
        claude: '${folder.path}/settings.json',
        codex: fileOf('config.toml', '''
"model" = "gpt-6.1-terra"
'model_reasoning_effort' = 'high'
'''),
      );

      expect(await ownOf(lists, AgentKind.codex), ('terra', 'high'));
    },
  );

  group(
    'Given the lists naming gpt-6.1-terra terra, and Codex\'s config naming gpt-6.1-terra at high, followed by a table\'s header left unfinished, holding a private value, as a file being written,',
    () {
      late List<String> logged;
      late ModelLists lists;

      setUp(() {
        logged = [];
        lists = listsReading(
          models: '''
codex:
  models:
    terra: gpt-6.1-terra
  efforts: [high]
''',
          claude: '${folder.path}/settings.json',
          codex: fileOf('config.toml', '''
model = "gpt-6.1-terra"
model_reasoning_effort = "high"
[profiles.made-up-private-value
'''),
          log: logged.add,
        );
      });

      test(
        'when the lists are read, '
        'then Codex has no own, and the log says why without the value.',
        () async {
          final own = await ownOf(lists, AgentKind.codex);

          expect(own, isNull);
          expect(logged, [startsWith('could not read ')]);
          expect(logged.single, isNot(contains('made-up-private-value')));
        },
      );
    },
  );

  group(
    'Given the lists naming claude-haiku-5-5 Haiku and claude-opus-5-5 Opus, and Claude\'s settings naming opus, with xhigh saved for claude-opus-5-5, read once,',
    () {
      late String settings;
      late ModelLists lists;

      setUp(() async {
        settings = fileOf(
          'settings.json',
          '{"model": "opus", '
              '"modelSettings": {"claude-opus-5-5": {"effortLevel": "xhigh"}}}',
        );
        lists = listsReading(
          models: '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, xhigh]
''',
          claude: settings,
          codex: '${folder.path}/config.toml',
        );
        await lists.lists();
      });

      test(
        'when the owner changes them to haiku, with low saved for claude-haiku-5-5, '
        'then the next read gives Haiku at low, with no restart.',
        () async {
          await File(
            settings,
          ).writeAsString(
            '{"model": "haiku", '
            '"modelSettings": {"claude-haiku-5-5": {"effortLevel": "low"}}}',
          );

          expect(await ownOf(lists, AgentKind.claude), ('Haiku', 'low'));
        },
      );
    },
  );

  test(
    'Given the lists naming Opus for Claude and terra for Codex, no settings for either agent and no session told, '
    'when the lists are read, '
    'then neither agent has its own.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [max]
codex:
  models:
    terra: gpt-6.1-terra
  efforts: [xhigh]
''',
        claude: '${folder.path}/settings.json',
        codex: '${folder.path}/config.toml',
      );

      expect(
        (
          await ownOf(lists, AgentKind.claude),
          await ownOf(lists, AgentKind.codex),
        ),
        (null, null),
      );
    },
  );

  test(
    'Given the lists naming claude-opus-5-5 Opus, and Claude\'s settings naming opus and no effort, '
    'when the lists are read, '
    'then Claude has no own, its effort unknown.',
    () async {
      final lists = listsReading(
        models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [max]
''',
        claude: fileOf('settings.json', '{"model": "opus"}'),
        codex: '${folder.path}/config.toml',
      );

      expect(await ownOf(lists, AgentKind.claude), isNull);
    },
  );

  group(
    'Given the lists naming claude-opus-5-5 Opus, and Claude\'s settings that aren\'t JSON, holding a private value,',
    () {
      late List<String> logged;
      late ModelLists lists;

      setUp(() {
        logged = [];
        lists = listsReading(
          models: '''
claude:
  models:
    Opus: claude-opus-5-5
  efforts: [max]
''',
          claude: fileOf(
            'settings.json',
            '{"token": "made-up-private-value", ',
          ),
          codex: '${folder.path}/config.toml',
          log: logged.add,
        );
      });

      test(
        'when the lists are read, '
        'then Claude has no own, and the log says why without the value.',
        () async {
          final own = await ownOf(lists, AgentKind.claude);

          expect(own, isNull);
          expect(logged, [startsWith('could not read ')]);
          expect(logged.single, isNot(contains('made-up-private-value')));
        },
      );
    },
  );

  test(
    'Given a TOML text with a top-level string in each quoting, a number, and one after a table, '
    'when its top-level strings are read, '
    'then each string before the table is read, its escapes and comment aside.',
    () {
      final read = codexTopStrings(r'''
# a comment
model = "gpt-6.1-\"terra\""
model_reasoning_effort = 'high' # inline
retries = 3
[tui]
theme = "dark"
''');

      expect(read, {
        'model': 'gpt-6.1-"terra"',
        'model_reasoning_effort': 'high',
      });
    },
  );
}
