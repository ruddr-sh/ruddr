import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../grok/support/grok_kit.dart' show grokModelsHome;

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
    'then they name Claude\'s main models Haiku, Sonnet, Opus and Fable, Codex\'s luna, terra, sol and astra at their latest versions, Antigravity\'s Hydrogen by its, and Grok\'s Composer 2.5, named Composer, and Grok 4.7 at its 256k and at its 500k, named 4.7 256k and 4.7 500k, each by its id with its context (S499), in the owner\'s order (L383), and no efforts, which each agent lists itself (L274).',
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
            '',
          ],
          [
            'codex',
            'luna: gpt-6-luna',
            'terra: gpt-6.1-terra',
            'sol: gpt-6.2-sol',
            'astra: gpt-6.3-astra',
            '',
          ],
          [
            'antigravity',
            'Hydrogen: gemini-4-hydrogen',
            '',
          ],
          [
            'grok',
            'Composer: composer-2.5',
            '4.7 256k: grok-4.7[context=256k]',
            '4.7 500k: grok-4.7[context=500k]',
            '',
          ],
        ],
      );
    },
  );

  test(
    'Given settings naming Grok\'s GPT-6 Luna by its bare id, gpt-6-luna, and no list of Grok\'s read, which tells none of its contexts apart, '
    'when its session names it by its context, gpt-6-luna[context=272k], as Grok\'s does, '
    'then it goes by GPT-6 Luna (S499).',
    () {
      final lists = ModelLists(
        path: settings('''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
'''),
      );

      expect(
        lists.nameOf(AgentKind.grok, 'gpt-6-luna[context=272k]'),
        'GPT-6 Luna',
      );
    },
  );

  test(
    'Given Grok\'s list kept from before S499, naming Composer 2.5 and Grok 4.7 by its bare id, grok-4.7, Grok\'s read failing since, and settings naming the tabs 4.7 256k and 4.7 500k by their contexts, '
    'when the card\'s lists are read, '
    'then its tabs are 4.7 256k and 4.7 500k, Grok 4.7 at each of its contexts (S499).',
    () async {
      final kept = File('${folder.path}/last-models.json')
        ..writeAsStringSync(
          keptModelsText({
            AgentKind.grok: [
              (id: 'composer-2.5', name: 'Composer 2.5', efforts: <String>[]),
              (id: 'grok-4.7', name: 'Grok 4.7', efforts: ['low', 'high']),
            ],
          }),
        );
      final reads = ModelReads(
        keptAt: kept.path,
        programs: {
          AgentKind.grok: ['sh', '-c', 'exit 1'],
        },
      );
      addTearDown(reads.close);
      final lists = ModelLists(
        path: settings('''
grok:
  models:
    4.7 256k: grok-4.7[context=256k]
    4.7 500k: grok-4.7[context=500k]
'''),
        reads: reads,
      );
      await reads.read(AgentKind.grok);

      expect(
        (await lists.lists())
            .singleWhere((list) => list.agent == AgentKind.grok)
            .models,
        ['4.7 256k', '4.7 500k'],
      );
    },
  );

  group(
    'Given Grok\'s recorded models list and model cache, and settings naming its Composer, Grok 4.6 and Grok 4.7 at its 256k, and Grok 4.3, which it no longer lists,',
    () {
      late ModelReads reads;

      setUp(() async {
        reads = ModelReads(
          programs: {
            AgentKind.grok: Player(
              Kit.named('grok'),
            ).programTaking('models.jsonl'),
          },
          homes: {AgentKind.grok: await grokModelsHome()},
        );
        addTearDown(reads.close);
        await reads.read(AgentKind.grok);
      });

      test(
        'when the card\'s lists are read, '
        'then its tabs are Composer, Grok 4.6 and Grok 4.7, in that order, the one it no longer lists left out.',
        () async {
          final lists = await ModelLists(
            path: settings('''
grok:
  models:
    Composer: composer-2.5
    Grok 4.6: grok-4.6
    Grok 4.7: grok-4.7[context=256k]
    Grok 4.3: grok-4.3
'''),
            reads: reads,
          ).lists();

          expect(
            lists.singleWhere((each) => each.agent == AgentKind.grok).models,
            ['Composer', 'Grok 4.6', 'Grok 4.7'],
          );
        },
      );

      test(
        'when a chat from before S499 names its bare grok-4.7, and one names Grok 4.7\'s 500k, '
        'then the first goes by its default context\'s name, Grok 4.7, and the second by Grok 4.7 500k (S499).',
        () {
          final lists = ModelLists(
            path: settings('''
grok:
  models:
    Composer: composer-2.5
    Grok 4.6: grok-4.6
    Grok 4.7: grok-4.7[context=256k]
    Grok 4.3: grok-4.3
'''),
            reads: reads,
          );

          expect(
            [
              lists.nameOf(AgentKind.grok, 'grok-4.7'),
              lists.nameOf(AgentKind.grok, 'grok-4.7[context=500k]'),
            ],
            ['Grok 4.7', 'Grok 4.7 500k'],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s recorded models list, and settings naming its luna, sol and gpt-6.1-luna, which it no longer lists, and hiding gpt-5.6-luna,',
    () {
      late ModelReads reads;

      setUp(() async {
        reads = ModelReads(
          programs: {
            AgentKind.codex: Player(
              Kit.named('codex'),
            ).programTaking('models.jsonl'),
          },
        );
        addTearDown(reads.close);
        await reads.read(AgentKind.codex);
      });

      /// The card's lists for Codex, of the settings [text].
      Future<AgentModels> codexOf(String text) async => (await ModelLists(
        path: settings(text),
        reads: reads,
      ).lists()).singleWhere((lists) => lists.agent == AgentKind.codex);

      const naming = '''
codex:
  models:
    luna: gpt-6-luna
    sol: gpt-6.2-sol
    old luna: gpt-6.1-luna
  hide: [gpt-5.6-luna]
''';

      test(
        'when the card\'s lists are read, '
        'then its tabs are luna and sol, the one it no longer lists left out.',
        () async {
          expect((await codexOf(naming)).models, ['luna', 'sol']);
        },
      );

      test(
        'when the card\'s lists are read, '
        'then its efforts are luna\'s and sol\'s together, max and ultra among them.',
        () async {
          expect((await codexOf(naming)).efforts, [
            'low',
            'medium',
            'high',
            'xhigh',
            'max',
            'ultra',
          ]);
        },
      );

      test(
        'when the card\'s lists are read, '
        'then every model it lists is listed in its order, by the settings\' names where they name it, each with its own efforts, gpt-5.6-luna hidden.',
        () async {
          expect(
            [
              for (final model in (await codexOf(naming)).listed!)
                [model.name, ...model.efforts],
            ],
            [
              ['sol', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
              [
                'GPT-6.2-Astra',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
                'ultra',
              ],
              [
                'GPT-6.1 Terra',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
                'ultra',
              ],
              ['GPT-6.1-Sol', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
              ['GPT-6-Astra', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
              ['GPT-6-Sol', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
              ['luna', 'low', 'medium', 'high', 'xhigh', 'max'],
              ['GPT-5.6-Sol', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
              [
                'GPT-5.6-Terra',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
                'ultra',
              ],
            ],
          );
        },
      );
    },
  );
}
