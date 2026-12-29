import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../grok/support/grok_kit.dart' show grokModelsHome;
import '../hc/support/waits.dart';
import '../support/looks.dart';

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
      'then each goes by its listed model\'s name, but gpt-6-terra, a version before terra\'s gpt-6.1-terra, and one no model is go by themselves.',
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
          [
            'Opus',
            'Opus',
            'Haiku',
            'terra',
            'gpt-6-terra',
            'claude-unknown-9',
          ],
        );
      },
    );

    test(
      'when the models opus, claude-opus-5-5 and Opus, as a session, a launch and a card name them, and gpt-6-terra are asked their ids, '
      'then the first three are one model, Opus\'s, by its listed id, opus, and gpt-6-terra, a version before terra\'s, is its own (L428).',
      () {
        expect(
          [
            lists.modelIdOf(AgentKind.claude, 'opus'),
            lists.modelIdOf(AgentKind.claude, 'claude-opus-5-5'),
            lists.modelIdOf(AgentKind.claude, 'Opus'),
            lists.modelIdOf(AgentKind.codex, 'gpt-6-terra'),
          ],
          ['opus', 'opus', 'opus', 'gpt-6-terra'],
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

  group(
    'Given settings listing Claude\'s Haiku and Opus and Codex\'s terra, and a role on terra, followed, and read once,',
    () {
      late ModelLists lists;

      setUp(() async {
        final roles = rolesWith({'reviewer': ('codex', 'terra')});
        lists = ModelLists(path: settings(twoAgents), roles: roles);
        await lists.start();
        addTearDown(lists.close);
        addTearDown(roles.close);
        await lists.lists();
      });

      test(
        'when a card reads the lists again, '
        'then no file is looked at.',
        () async {
          final looks = Looks();

          await looks.during(lists.lists);

          expect(looks.paths, isEmpty);
        },
      );

      test(
        'when the settings are written again with Sonnet added, '
        'then the lists have it, with no restart.',
        () async {
          settings(
            twoAgents.replaceFirst(
              '    Haiku: haiku\n',
              '    Haiku: haiku\n    Sonnet: sonnet\n',
            ),
          );

          late List<String> claudes;
          await until(() async {
            claudes = (await lists.lists()).first.models;
            return claudes.length == 3;
          }, what: 'Sonnet listed');

          expect(claudes, ['Haiku', 'Sonnet', 'Opus']);
        },
      );
    },
  );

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
    'then they name Claude\'s main models Haiku, Sonnet, Opus and Fable, Codex\'s luna, terra, sol and astra, Antigravity\'s Hydrogen and Helium, and Grok\'s Composer, each by its family alone (L521), and Grok 4.7 at its 256k and at its 500k, named 4.7 256k and 4.7 500k, each by its id with its context (S499), in the owner\'s order (L383), and no efforts, which each agent lists itself (L274).',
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
            'Haiku: claude-haiku-*',
            'Sonnet: claude-sonnet-*',
            'Opus: claude-opus-*',
            'Fable: claude-fable-*',
            '',
          ],
          [
            'codex',
            'luna: gpt-*-luna',
            'terra: gpt-*-terra',
            'sol: gpt-*-sol',
            'astra: gpt-*-astra',
            '',
          ],
          [
            'antigravity',
            'Hydrogen: gemini-*-hydrogen',
            'Helium: gemini-helium',
            '',
          ],
          [
            'grok',
            'Composer: composer-*',
            '4.7 256k: grok-4.7[context=256k]',
            '4.7 500k: grok-4.7[context=500k]',
            '',
          ],
        ],
      );
    },
  );

  group(
    'Given the checkout\'s settings, and each agent\'s list kept, naming two versions of each of their families and Antigravity\'s Helium,',
    () {
      late ModelLists lists;

      setUp(() {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.claude: [
              for (final id in [
                'claude-haiku-5-5',
                'claude-haiku-5-6',
                'claude-sonnet-5-5',
                'claude-sonnet-5-6',
                'claude-opus-5-6',
                'claude-opus-5-5',
                'claude-fable-5-2',
                'claude-fable-5-3',
              ])
                (id: id, name: id, efforts: const ['high']),
            ],
            AgentKind.codex: [
              for (final id in [
                'gpt-6-luna',
                'gpt-6.1-luna',
                'gpt-6.1-terra',
                'gpt-6.2-terra',
                'gpt-6.2-sol',
                'gpt-6.3-sol',
                'gpt-6.4-astra',
                'gpt-6.3-astra',
              ])
                (id: id, name: id, efforts: const ['high']),
            ],
            AgentKind.antigravity: [
              for (final id in [
                'gemini-4-hydrogen',
                'gemini-4.1-hydrogen',
                'gemini-helium',
              ])
                (id: id, name: id, efforts: const ['high']),
            ],
            AgentKind.grok: [
              for (final id in [
                'composer-2.5',
                'composer-2.6',
                'grok-4.7[context=256k]',
                'grok-4.7[context=500k]',
              ])
                (id: id, name: id, efforts: const ['high']),
            ],
          }),
        );
        final reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        lists = ModelLists(path: 'config/models.yaml', reads: reads);
      });

      test(
        'when each agent\'s tabs are read, '
        'then each is on the latest its agent lists of its family, Grok 4.7\'s tabs on the contexts they name.',
        () {
          expect(
            [
              for (final agent in [
                AgentKind.claude,
                AgentKind.codex,
                AgentKind.antigravity,
                AgentKind.grok,
              ])
                for (final tab in lists.mainOf(agent)) '${tab.name}: ${tab.id}',
            ],
            [
              'Haiku: claude-haiku-5-6',
              'Sonnet: claude-sonnet-5-6',
              'Opus: claude-opus-5-6',
              'Fable: claude-fable-5-3',
              'luna: gpt-6.1-luna',
              'terra: gpt-6.2-terra',
              'sol: gpt-6.3-sol',
              'astra: gpt-6.4-astra',
              'Hydrogen: gemini-4.1-hydrogen',
              'Helium: gemini-helium',
              'Composer: composer-2.6',
              '4.7 256k: grok-4.7[context=256k]',
              '4.7 500k: grok-4.7[context=500k]',
            ],
          );
        },
      );
    },
  );

  group(
    'Given the checkout\'s settings, no agent\'s list ever read, and Codex\'s list readable as recorded,',
    () {
      late ModelLists lists;

      setUp(() {
        final reads = ModelReads(
          programs: {
            AgentKind.codex: Player(
              Kit.named('codex'),
            ).programTaking('models.jsonl'),
          },
        );
        addTearDown(reads.close);
        lists = ModelLists(path: 'config/models.yaml', reads: reads);
      });

      test(
        'when a launch from each of Claude\'s tabs asks for its model, '
        'then each is the name Claude takes for its latest by itself, none waiting for its list.',
        () async {
          await lists.settled(AgentKind.claude);

          expect(
            [
              for (final tab in ['Haiku', 'Sonnet', 'Opus', 'Fable'])
                await lists.idOf(AgentKind.claude, tab),
            ],
            ['haiku', 'sonnet', 'opus', 'fable'],
          );
        },
      );

      test(
        'when a launch from astra asks for its model before Codex\'s list is read, '
        'then there is none to launch.',
        () async {
          expect(await lists.idOf(AgentKind.codex, 'astra'), isNull);
        },
      );

      test(
        'when a launch from astra waits for Codex\'s list, '
        'then astra is the latest astra Codex lists, gpt-6.3-astra.',
        () async {
          await lists.settled(AgentKind.codex);

          expect(
            await lists.idOf(AgentKind.codex, 'astra'),
            'gpt-6.3-astra',
          );
        },
      );

      test(
        'when a card\'s pick carries astra\'s family, as its tab showed it, and the launch waits for Codex\'s list, '
        'then it launches gpt-6.3-astra.',
        () async {
          await lists.settled(AgentKind.codex);

          expect(
            await lists.idOf(AgentKind.codex, 'gpt-*-astra'),
            'gpt-6.3-astra',
          );
        },
      );
    },
  );

  group(
    'Given a person\'s own settings naming Claude\'s Opus by a version, claude-opus-5-5, and its Opus 5.5 by the same,',
    () {
      late String path;

      setUp(() {
        path = settings('''
claude:
  models:
    Opus: claude-opus-5-5
    Opus 5.5: claude-opus-5-5
''');
      });

      test(
        'when Claude\'s list was never read, '
        'then Opus launches claude-opus-5-5.',
        () async {
          final lists = ModelLists(path: path, reads: ModelReads());
          addTearDown(lists.reads!.close);

          expect(await lists.idOf(AgentKind.claude, 'Opus'), 'claude-opus-5-5');
        },
      );

      test(
        'when Claude lists Opus 5.6 too, '
        'then Opus launches claude-opus-5-6, and Opus 5.5 claude-opus-5-5.',
        () async {
          final kept = '${folder.path}/models.json';
          File(kept).writeAsStringSync(
            keptModelsText({
              AgentKind.claude: [
                (id: 'claude-opus-5-5', name: 'Opus 5.5', efforts: ['high']),
                (id: 'claude-opus-5-6', name: 'Opus 5.6', efforts: ['high']),
              ],
            }),
          );
          final lists = ModelLists(
            path: path,
            reads: ModelReads(keptAt: kept),
          );
          addTearDown(lists.reads!.close);

          expect(
            [
              await lists.idOf(AgentKind.claude, 'Opus'),
              await lists.idOf(AgentKind.claude, 'Opus 5.5'),
            ],
            ['claude-opus-5-6', 'claude-opus-5-5'],
          );
        },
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

      const naming = '''
grok:
  models:
    Composer: composer-2.5
    Grok 4.6: grok-4.6
    Grok 4.7: grok-4.7[context=256k]
    Grok 4.3: grok-4.3
''';

      test(
        'when the card\'s lists are read, '
        'then its tabs are Composer, Grok 4.6 and Grok 4.7, in that order, the one it no longer lists left out.',
        () async {
          final lists = await ModelLists(
            path: settings(naming),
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

      test(
        'when a chat from before S499 names its bare grok-4.7, and one names Grok 4.7\'s 500k, and their models are asked their ids, '
        'then the first is its default context\'s, grok-4.7[context=256k], and the second its own (S499; L428).',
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
              lists.modelIdOf(AgentKind.grok, 'grok-4.7'),
              lists.modelIdOf(AgentKind.grok, 'grok-4.7[context=500k]'),
            ],
            ['grok-4.7[context=256k]', 'grok-4.7[context=500k]'],
          );
        },
      );

      test(
        'when its tab Grok 4.6 is launched, '
        'then it launches grok-4.6, its name\'s version, though Grok lists grok-4.7.',
        () async {
          final lists = ModelLists(path: settings(naming), reads: reads);

          expect(await lists.idOf(AgentKind.grok, 'Grok 4.6'), 'grok-4.6');
        },
      );
    },
  );

  group(
    'Given Claude\'s list kept from when it listed claude-haiku-4-5-20251001, then claude-haiku-5-5, and settings naming its Haiku as claude-haiku-4-5-20251001,',
    () {
      late ModelLists lists;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.claude: [
              (
                id: 'claude-haiku-4-5-20251001',
                name: 'Haiku 4.5',
                efforts: const <String>[],
              ),
              (id: 'claude-haiku-5-5', name: 'Haiku 5.5', efforts: ['high']),
            ],
          }),
        );
        final reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        lists = ModelLists(
          path: settings('''
claude:
  models:
    Haiku: claude-haiku-4-5-20251001
'''),
          reads: reads,
        );
      });

      test(
        'when its tab Haiku is launched, '
        'then it launches claude-haiku-5-5, whose 5.5 passes 4.5.20251001 number by number.',
        () async {
          expect(
            await lists.idOf(AgentKind.claude, 'Haiku'),
            'claude-haiku-5-5',
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s list kept from when it listed gpt-6.2-astra, at low, and gpt-6.3-astra, at high, and settings naming its astra as gpt-6.2-astra and hiding gpt-6.3-astra,',
    () {
      late ModelLists lists;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.codex: [
              (id: 'gpt-6.2-astra', name: 'GPT-6.2-Astra', efforts: ['low']),
              (id: 'gpt-6.3-astra', name: 'GPT-6.3-Astra', efforts: ['high']),
            ],
          }),
        );
        final reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        lists = ModelLists(
          path: settings('''
codex:
  models:
    astra: gpt-6.2-astra
  hide: [gpt-6.3-astra]
'''),
          reads: reads,
        );
      });

      test(
        'when the card\'s lists are read, '
        'then its tab astra stays on gpt-6.2-astra, at low, as you never pick the one hidden.',
        () async {
          final codex = (await lists.lists()).singleWhere(
            (each) => each.agent == AgentKind.codex,
          );

          expect(
            [
              await lists.idOf(AgentKind.codex, 'astra'),
              codex.models,
              codex.efforts,
            ],
            [
              'gpt-6.2-astra',
              ['astra'],
              ['low'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s list kept from when it listed gpt-6.3-astra and gpt-6.2-astra, and settings naming its astra as gpt-6.2-astra,',
    () {
      late ModelLists lists;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.codex: [
              (id: 'gpt-6.3-astra', name: 'GPT-6.3-Astra', efforts: ['high']),
              (id: 'gpt-6.2-astra', name: 'GPT-6.2-Astra', efforts: ['high']),
            ],
          }),
        );
        final reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        lists = ModelLists(
          path: settings('''
codex:
  models:
    astra: gpt-6.2-astra
'''),
          reads: reads,
        );
      });

      test(
        'when its tab astra is launched, '
        'then it launches gpt-6.3-astra, its family\'s latest.',
        () async {
          expect(await lists.idOf(AgentKind.codex, 'astra'), 'gpt-6.3-astra');
        },
      );

      test(
        'when the card\'s lists are read, '
        'then its one tab is astra, and its list holds astra and GPT-6.2-Astra, by its own name, for ⋯.',
        () async {
          final codex = (await lists.lists()).singleWhere(
            (each) => each.agent == AgentKind.codex,
          );

          expect(
            [
              codex.models,
              [for (final model in codex.listed!) model.name],
            ],
            [
              ['astra'],
              ['astra', 'GPT-6.2-Astra'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s list kept from when it listed gpt-6.2-astra alone, and settings naming its astra as gpt-6.1-astra,',
    () {
      late ModelLists lists;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.codex: [
              (id: 'gpt-6.2-astra', name: 'GPT-6.2-Astra', efforts: ['high']),
            ],
          }),
        );
        final reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        lists = ModelLists(
          path: settings('''
codex:
  models:
    astra: gpt-6.1-astra
'''),
          reads: reads,
        );
      });

      test(
        'when gpt-6.1-astra, which Codex no longer lists, is named, '
        'then it goes by itself, as astra is gpt-6.2-astra.',
        () {
          expect(
            lists.nameOf(AgentKind.codex, 'gpt-6.1-astra'),
            'gpt-6.1-astra',
          );
        },
      );

      test(
        'when gpt-6.2-astra is named, '
        'then it goes by astra.',
        () {
          expect(lists.nameOf(AgentKind.codex, 'gpt-6.2-astra'), 'astra');
        },
      );

      test(
        'when the models gpt-6.1-astra and astra are asked their ids, '
        'then gpt-6.1-astra is its own, and astra is gpt-6.2-astra (L428).',
        () {
          expect(
            [
              lists.modelIdOf(AgentKind.codex, 'gpt-6.1-astra'),
              lists.modelIdOf(AgentKind.codex, 'astra'),
            ],
            ['gpt-6.1-astra', 'gpt-6.2-astra'],
          );
        },
      );

      test(
        'when gpt-6.2-astra, by its id, is launched, '
        'then it launches gpt-6.2-astra, its id taken as it is (L428).',
        () async {
          expect(
            await lists.idOf(AgentKind.codex, 'gpt-6.2-astra'),
            'gpt-6.2-astra',
          );
        },
      );

      test(
        'when the card\'s lists are read, as JSON, '
        'then its tabs name astra, as an app before L428 reads them, and give gpt-6.2-astra\'s id beside it, as its listed astra does.',
        () async {
          final codex = (await lists.lists())
              .singleWhere((each) => each.agent == AgentKind.codex)
              .toJson();

          expect(
            [
              codex['models'],
              codex['ids'],
              [
                for (final model in codex['listed'] as List<Object?>)
                  [
                    (model as Map<String, Object?>)['name'],
                    model['id'],
                  ],
              ],
            ],
            [
              ['astra'],
              ['gpt-6.2-astra'],
              [
                ['astra', 'gpt-6.2-astra'],
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s list kept listing gpt-6.3-astra and gpt-6.2-astra, named GPT-6.2-Astra, and settings naming its astra as gpt-6.3-astra,',
    () {
      late ModelReads reads;
      late String astra;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.codex: [
              (id: 'gpt-6.3-astra', name: 'GPT-6.3-Astra', efforts: ['high']),
              (id: 'gpt-6.2-astra', name: 'GPT-6.2-Astra', efforts: ['high']),
            ],
          }),
        );
        reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        astra = settings('''
codex:
  models:
    astra: gpt-6.3-astra
''');
      });

      test(
        'and a role naming GPT-6.2-Astra, as a file keeps a model by its name, '
        'when the card\'s lists are read, '
        'then the role\'s tab, GPT-6.2-Astra, gives gpt-6.2-astra beside it, the id Codex lists it by (A350).',
        () async {
          final lists = ModelLists(
            path: astra,
            reads: reads,
            roles: rolesWith({'navigator': ('codex', 'GPT-6.2-Astra')}),
          );

          final codex = (await lists.lists()).singleWhere(
            (each) => each.agent == AgentKind.codex,
          );

          expect(
            [codex.models, codex.ids],
            [
              ['astra', 'GPT-6.2-Astra'],
              ['gpt-6.3-astra', 'gpt-6.2-astra'],
            ],
          );
        },
      );

      test(
        'and a role naming gpt-5-codex, which Codex doesn\'t list, '
        'when the card\'s lists are read, '
        'then the role\'s tab, gpt-5-codex, gives gpt-5-codex beside it, its name as its id (A350).',
        () async {
          final lists = ModelLists(
            path: astra,
            reads: reads,
            roles: rolesWith({'reviewer': ('codex', 'gpt-5-codex')}),
          );

          final codex = (await lists.lists()).singleWhere(
            (each) => each.agent == AgentKind.codex,
          );

          expect(
            [codex.models, codex.ids],
            [
              ['astra', 'gpt-5-codex'],
              ['gpt-6.3-astra', 'gpt-5-codex'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s list kept listing gpt-6.3-astra and gpt-6.2-astra, named GPT-6.2-Astra, settings naming its astra as gpt-6.3-astra and hiding gpt-6.2-astra, and a role naming GPT-6.2-Astra,',
    () {
      late ModelLists lists;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.codex: [
              (id: 'gpt-6.3-astra', name: 'GPT-6.3-Astra', efforts: ['high']),
              (id: 'gpt-6.2-astra', name: 'GPT-6.2-Astra', efforts: ['high']),
            ],
          }),
        );
        final reads = ModelReads(keptAt: kept);
        addTearDown(reads.close);
        lists = ModelLists(
          path: settings('''
codex:
  models:
    astra: gpt-6.3-astra
  hide: [gpt-6.2-astra]
'''),
          reads: reads,
          roles: rolesWith({'navigator': ('codex', 'GPT-6.2-Astra')}),
        );
      });

      test(
        'when the card\'s lists are read, '
        'then the role\'s tab, GPT-6.2-Astra, gives gpt-6.2-astra beside it, the id Codex lists it by, hidden from the picker as it is (A350).',
        () async {
          final codex = (await lists.lists()).singleWhere(
            (each) => each.agent == AgentKind.codex,
          );

          expect(
            [codex.models, codex.ids],
            [
              ['astra', 'GPT-6.2-Astra'],
              ['gpt-6.3-astra', 'gpt-6.2-astra'],
            ],
          );
        },
      );

      test(
        'when the id the role\'s tab gives, gpt-6.2-astra, is launched, '
        'then it launches gpt-6.2-astra (A350).',
        () async {
          expect(
            await lists.idOf(AgentKind.codex, 'gpt-6.2-astra'),
            'gpt-6.2-astra',
          );
        },
      );

      test(
        'when the role\'s model is launched by its name, GPT-6.2-Astra, as the file keeps it, '
        'then it launches gpt-6.2-astra, the id Codex lists it by (A350).',
        () async {
          expect(
            await lists.idOf(AgentKind.codex, 'GPT-6.2-Astra'),
            'gpt-6.2-astra',
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s list kept from when it listed gpt-6-astra alone, and settings naming its astra as gpt-6-astra,',
    () {
      late ModelLists lists;
      late ModelReads reads;

      setUp(() async {
        final kept = '${folder.path}/models.json';
        File(kept).writeAsStringSync(
          keptModelsText({
            AgentKind.codex: [
              (id: 'gpt-6-astra', name: 'GPT-6-Astra', efforts: ['high']),
            ],
          }),
        );
        reads = ModelReads(
          programs: {
            AgentKind.codex: Player(
              Kit.named('codex'),
            ).programTaking('models.jsonl'),
          },
          keptAt: kept,
        );
        addTearDown(reads.close);
        lists = ModelLists(
          path: settings('''
codex:
  models:
    astra: gpt-6-astra
'''),
          reads: reads,
        );
      });

      test(
        'when Codex lists its models again, gpt-6.3-astra among them, as recorded, '
        'then its tab astra launches gpt-6.3-astra, its settings as they were.',
        () async {
          await reads.read(AgentKind.codex);

          expect(await lists.idOf(AgentKind.codex, 'astra'), 'gpt-6.3-astra');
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
    luna 6.1: gpt-6.1-luna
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
              [
                'GPT-6.3-Astra',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
                'ultra',
                'persistent',
              ],
              [
                'GPT-6.2-Astra',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
                'ultra',
              ],
              ['sol', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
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
            ],
          );
        },
      );
    },
  );
}
