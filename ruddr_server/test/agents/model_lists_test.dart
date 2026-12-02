import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

/// The models and efforts a chat's card lists to pick (S85; picker.md, The
/// lists): the server's settings, each model by its name and its id, and
/// any model a role names that none of them is.
void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('models.');
    addTearDown(() => folder.delete(recursive: true));
  });

  /// Writes [text] as the settings, and returns their path.
  String settings(String text) {
    final path = '${folder.path}/models.yaml';
    File(path).writeAsStringSync(text);
    return path;
  }

  /// Writes a file for each of [roles], by name, on its agent with its
  /// model, and returns them.
  Roles rolesWith(Map<String, (String, String)> roles) {
    final directory = Directory('${folder.path}/roles')..createSync();
    for (final MapEntry(key: name, value: (agent, model)) in roles.entries) {
      File(
        '${directory.path}/$name.md',
      ).writeAsStringSync('---\nagent: $agent\nmodel: $model\n---\nWork.\n');
    }
    return Roles(directory: directory.path);
  }

  const twoAgents = '''
claude:
  models:
    Haiku: haiku
    Opus: opus
  efforts: [low, high, max]
codex:
  models:
    terra: gpt-6.1-terra
  efforts: [low, xhigh]
''';

  test(
    'Given settings listing Claude\'s Haiku and Opus and Codex\'s terra, '
    'and roles naming Claude\'s opus and Codex\'s gpt-5-codex, '
    'when the lists are read, '
    'then each agent lists its models by name, the role\'s model none of them is after them, and its efforts.',
    () async {
      final lists = ModelLists(
        path: settings(twoAgents),
        roles: rolesWith({
          'coordinator': ('claude', 'opus'),
          'reviewer': ('codex', 'gpt-5-codex'),
        }),
      );

      expect(await lists.lists(), [
        isA<AgentModels>()
            .having((each) => each.agent, 'agent', AgentKind.claude)
            .having((each) => each.models, 'models', ['Haiku', 'Opus'])
            .having((each) => each.efforts, 'efforts', ['low', 'high', 'max']),
        isA<AgentModels>()
            .having((each) => each.agent, 'agent', AgentKind.codex)
            .having((each) => each.models, 'models', ['terra', 'gpt-5-codex'])
            .having((each) => each.efforts, 'efforts', ['low', 'xhigh']),
      ]);
    },
  );

  group('Given settings listing Claude\'s Haiku and Opus and Codex\'s terra,', () {
    late ModelLists lists;

    setUp(() {
      lists = ModelLists(path: settings(twoAgents));
    });

    test(
      'when the ids a launch, a status line and an older version give are named, '
      'then each goes by its listed model\'s name, and one no model is by itself.',
      () {
        expect(
          [
            lists.nameOf(AgentKind.claude, 'opus'),
            lists.nameOf(AgentKind.claude, 'claude-opus-5-5'),
            lists.nameOf(AgentKind.claude, 'claude-haiku-4-5'),
            lists.nameOf(AgentKind.codex, 'gpt-6.1-terra'),
            lists.nameOf(AgentKind.codex, 'gpt-6-terra'),
            lists.nameOf(AgentKind.claude, 'claude-unknown-9'),
          ],
          ['Opus', 'Opus', 'Haiku', 'terra', 'terra', 'claude-unknown-9'],
        );
      },
    );

    test(
      'when the ids its launch passes for the names Opus, terra and Sonnet are asked, '
      'then Opus\'s and terra\'s are their listed ids, and Sonnet, unlisted, has none.',
      () async {
        expect(
          [
            await lists.idOf(AgentKind.claude, 'Opus'),
            await lists.idOf(AgentKind.codex, 'terra'),
            await lists.idOf(AgentKind.claude, 'Sonnet'),
          ],
          ['opus', 'gpt-6.1-terra', null],
        );
      },
    );

    test(
      'when the settings are written again with Sonnet added, '
      'then the next read lists it, with no restart.',
      () async {
        await lists.lists();
        settings(
          twoAgents.replaceFirst(
            '    Opus: opus\n',
            '    Opus: opus\n    Sonnet: sonnet\n',
          ),
        );

        expect((await lists.lists()).first.models, ['Haiku', 'Opus', 'Sonnet']);
      },
    );
  });

  test(
    'Given no settings file and no roles, '
    'when the lists are read, '
    'then there are none.',
    () async {
      final lists = ModelLists(path: '${folder.path}/models.yaml');

      expect(await lists.lists(), isEmpty);
    },
  );

  test(
    'Given the checkout\'s settings, config/models.yaml, '
    'when they are read, '
    'then Claude lists Haiku, Sonnet, Opus and Fable, low to max, Codex luna, terra, sol and astra at their latest versions, low to xhigh, Cursor Luna, Sol, Sonnet and Opus by their slugs without an effort, low to max, and Antigravity Flash and Hydrogen by theirs, low to high.',
    () {
      final lists = ModelLists(path: 'config/models.yaml').current;

      expect(
        [
          for (final MapEntry(key: agent, value: list) in lists.entries)
            [
              agent.name,
              for (final model in list.models) '${model.name}: ${model.id}',
              list.efforts.join(' '),
            ],
        ],
        [
          [
            'claude',
            'Haiku: claude-haiku-5-5',
            'Sonnet: claude-sonnet-5-5',
            'Opus: claude-opus-5-5',
            'Fable: claude-fable-5-2',
            'low medium high xhigh max',
          ],
          [
            'codex',
            'luna: gpt-6-luna',
            'terra: gpt-6.1-terra',
            'sol: gpt-6.2-sol',
            'astra: gpt-6.2-astra',
            'low medium high xhigh',
          ],
          [
            'cursor',
            'Luna: gpt-5.6-luna',
            'Sol: gpt-5.6-sol',
            'Sonnet: claude-sonnet-5-5',
            'Opus: claude-opus-5-5',
            'low medium high xhigh max',
          ],
          [
            'antigravity',
            'Flash: gemini-3.8-flash',
            'Hydrogen: gemini-4-hydrogen',
            'low medium high',
          ],
        ],
      );
    },
  );
}
