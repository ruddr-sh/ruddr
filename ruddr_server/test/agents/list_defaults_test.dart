import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/listed_models.dart' show recordedLists, replayedClaude;
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// What a card marks for an agent you never used here (S743; picker.md, *A
/// new chat*): the model and the effort it starts on with nothing named, as
/// its own settings name them, else as its latest session told them, else as
/// its own list says: Codex's names its default model and each model's
/// effort, Claude's and Grok's their default model alone, and Antigravity's
/// neither. What none says stays unmarked.
void main() {
  /// The server's lists over [reads], on the checkout's models.yaml, or on
  /// [yaml]; and [kind]'s own default as [settings], its home's files by
  /// their names, say it, as its program reads them (mechanics only).
  Future<ModelLists> listsOver(
    ModelReads reads,
    AgentKind kind, {
    Map<String, String> settings = const {},
    String? yaml,
  }) async {
    final folder = (await scratchFolder()).path;
    for (final MapEntry(key: name, value: text) in settings.entries) {
      await File('$folder/$name').writeAsString(text);
    }
    if (yaml != null) await File('$folder/models.yaml').writeAsString(yaml);
    return ModelLists(
      path: yaml == null ? 'config/models.yaml' : '$folder/models.yaml',
      reads: reads,
      own: OwnDefaults(
        settings: {kind: programOf(kind)!.settingsIn(folder)},
      ),
    );
  }

  /// A file of [text], as the server keeps the agents' lists: its path.
  Future<String> keptAs(String text) async {
    final path = '${(await scratchFolder()).path}/models.json';
    await File(path).writeAsString(text);
    return path;
  }

  /// What the wire has a card mark for [kind] with nothing picked, its model
  /// by its name and its id, and its effort, each null where it marks none.
  Future<({String? model, String? id, String? effort})> markedFor(
    ModelLists lists,
    AgentKind kind,
  ) async {
    final card = (await lists.lists()).singleWhere(
      (each) => each.agent == kind,
    );
    return (
      model: card.ownModel,
      id: card.ownModelId,
      effort: card.own?.effort,
    );
  }

  test(
    'Given Codex, never used here, its settings naming nothing, '
    'when the server reads its recorded list, which marks gpt-6.3-astra its default, at medium, '
    'then its card marks astra at medium.',
    () async {
      final reads = await recordedLists([AgentKind.codex]);
      final lists = await listsOver(reads, AgentKind.codex);

      await reads.read(AgentKind.codex);

      expect(
        await markedFor(lists, AgentKind.codex),
        (model: 'astra', id: 'gpt-6.3-astra', effort: 'medium'),
      );
    },
  );

  test(
    'Given Claude, never used here, its settings naming nothing, '
    'when the server reads its recorded list, whose default is claude-opus-5-6, with no effort named for it, '
    'then its card marks Opus, and no effort.',
    () async {
      final reads = await recordedLists([AgentKind.claude]);
      final lists = await listsOver(reads, AgentKind.claude);

      await reads.read(AgentKind.claude);

      expect(
        await markedFor(lists, AgentKind.claude),
        (model: 'Opus', id: 'claude-opus-5-6', effort: null),
      );
    },
  );

  test(
    'Given Claude, never used here, its settings naming nothing, '
    'when the server reads a list whose default names no model it resolves to, '
    'then its card marks no model and no effort, never the word "default".',
    () async {
      final answers = '${(await scratchFolder()).path}/models.jsonl';
      await File(answers).writeAsString(
        (await File(
          'test/contract/kits/claude/models.jsonl',
        ).readAsString()).replaceFirst(
          r'\"value\":\"default\",\"resolvedModel\":\"claude-opus-5-6\"',
          r'\"value\":\"default\"',
        ),
      );
      final reads = replayedClaude(answers);

      await reads.read(AgentKind.claude);

      expect(
        await markedFor(
          await listsOver(reads, AgentKind.claude),
          AgentKind.claude,
        ),
        (model: null, id: null, effort: null),
      );
    },
  );

  test(
    'Given Grok, never used here, its settings naming nothing, '
    'when the server reads its recorded list, which marks grok-4.7 its default, with no effort named for it, '
    'then its card marks 4.7 256k, Grok 4.7 at its first context, and no effort.',
    () async {
      final reads = await recordedLists([AgentKind.grok]);
      final lists = await listsOver(reads, AgentKind.grok);

      await reads.read(AgentKind.grok);

      expect(
        await markedFor(lists, AgentKind.grok),
        (model: '4.7 256k', id: 'grok-4.7[context=256k]', effort: null),
      );
    },
  );

  test(
    'Given Antigravity, never used here, its settings naming nothing, '
    'when the server reads its recorded list, which marks no default, '
    'then its card marks no model and no effort.',
    () async {
      final reads = await recordedLists([AgentKind.antigravity]);
      final lists = await listsOver(reads, AgentKind.antigravity);

      await reads.read(AgentKind.antigravity);

      expect(
        await markedFor(lists, AgentKind.antigravity),
        (model: null, id: null, effort: null),
      );
    },
  );

  group(
    'Given Codex\'s recorded list, which marks gpt-6.3-astra its default, at medium, and has gpt-6.1-terra start at low,',
    () {
      late ModelReads reads;

      setUp(() async {
        reads = await recordedLists([AgentKind.codex]);
        await reads.read(AgentKind.codex);
      });

      test(
        'when its config names gpt-6.1-terra at xhigh, '
        'then its card marks terra at xhigh.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.codex,
            settings: {
              'config.toml':
                  'model = "gpt-6.1-terra"\nmodel_reasoning_effort = "xhigh"\n',
            },
          );

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: 'terra', id: 'gpt-6.1-terra', effort: 'xhigh'),
          );
        },
      );

      test(
        'when its config names gpt-6.1-terra, with no effort, '
        'then its card marks terra at low, the effort its list has it start at.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.codex,
            settings: {'config.toml': 'model = "gpt-6.1-terra"\n'},
          );

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: 'terra', id: 'gpt-6.1-terra', effort: 'low'),
          );
        },
      );

      test(
        'when its config names high, with no model, '
        'then its card marks astra, its list\'s default, at high.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.codex,
            settings: {'config.toml': 'model_reasoning_effort = "high"\n'},
          );

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: 'astra', id: 'gpt-6.3-astra', effort: 'high'),
          );
        },
      );

      test(
        'when a session started with nothing named tells gpt-6-luna at high, '
        'then its card marks luna at high.',
        () async {
          final lists = await listsOver(reads, AgentKind.codex);

          lists.own!.told(AgentKind.codex, model: 'gpt-6-luna', effort: 'high');

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: 'luna', id: 'gpt-6-luna', effort: 'high'),
          );
        },
      );

      test(
        'when models.yaml hides gpt-6.3-astra, '
        'then its card marks no model and no effort.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.codex,
            yaml:
                'codex:\n  models:\n    astra: gpt-*-astra\n'
                '  hide: [gpt-6.3-astra]\n',
          );

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: null, id: null, effort: null),
          );
        },
      );

      test(
        'when its config names gpt-6.1-terra at xhigh, and models.yaml hides it, '
        'then its card marks no model and no effort, never its list\'s default in its place.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.codex,
            settings: {
              'config.toml':
                  'model = "gpt-6.1-terra"\nmodel_reasoning_effort = "xhigh"\n',
            },
            yaml:
                'codex:\n  models:\n    astra: gpt-*-astra\n'
                '  hide: [gpt-6.1-terra]\n',
          );

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: null, id: null, effort: null),
          );
        },
      );
    },
  );

  group(
    'Given Claude\'s recorded list, whose default is claude-opus-5-6, with no effort named for it,',
    () {
      late ModelReads reads;

      setUp(() async {
        reads = await recordedLists([AgentKind.claude]);
        await reads.read(AgentKind.claude);
      });

      test(
        'when its settings name sonnet, with high saved for claude-sonnet-5-6, '
        'then its card marks Sonnet at high.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.claude,
            settings: {
              'settings.json':
                  '{"model": "sonnet", '
                  '"modelSettings": {"claude-sonnet-5-6": {"effortLevel": "high"}}}',
            },
          );

          expect(
            await markedFor(lists, AgentKind.claude),
            (model: 'Sonnet', id: 'claude-sonnet-5-6', effort: 'high'),
          );
        },
      );

      test(
        'when its settings name no model, with xhigh saved for claude-opus-5-6, '
        'then its card marks Opus, its list\'s default, at xhigh.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.claude,
            settings: {
              'settings.json':
                  '{"modelSettings": {"claude-opus-5-6": {"effortLevel": "xhigh"}}}',
            },
          );

          expect(
            await markedFor(lists, AgentKind.claude),
            (model: 'Opus', id: 'claude-opus-5-6', effort: 'xhigh'),
          );
        },
      );

      test(
        'when its settings name claude-haiku-4-5-20251001, which its list says takes no effort, '
        'then its card marks Haiku 4.5, at none.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.claude,
            settings: {
              'settings.json': '{"model": "claude-haiku-4-5-20251001"}',
            },
          );

          expect(
            await markedFor(lists, AgentKind.claude),
            (model: 'Haiku 4.5', id: 'claude-haiku-4-5-20251001', effort: ''),
          );
        },
      );
    },
  );

  group(
    'Given Grok\'s recorded list, which marks grok-4.7 its default, with no effort named for it,',
    () {
      late ModelReads reads;

      setUp(() async {
        reads = await recordedLists([AgentKind.grok]);
        await reads.read(AgentKind.grok);
      });

      test(
        'when its config names Grok 4.7 at its 500k, at medium, '
        'then its card marks 4.7 500k at medium.',
        () async {
          final lists = await listsOver(
            reads,
            AgentKind.grok,
            settings: {
              'config.toml':
                  '[models]\ndefault = "grok-4.7[context=500k,fast=false]"\n'
                  'default_reasoning_effort = "medium"\n',
            },
          );

          expect(
            await markedFor(lists, AgentKind.grok),
            (model: '4.7 500k', id: 'grok-4.7[context=500k]', effort: 'medium'),
          );
        },
      );
    },
  );

  test(
    'Given Antigravity\'s recorded list, which marks no default, '
    'when its settings name Gemini 4 Hydrogen (High), a name no launch takes, '
    'then its card marks no model and no effort.',
    () async {
      final reads = await recordedLists([AgentKind.antigravity]);
      await reads.read(AgentKind.antigravity);

      final lists = await listsOver(
        reads,
        AgentKind.antigravity,
        settings: {
          'settings.json': '{"model": "Gemini 4 Hydrogen (High)"}',
        },
      );

      expect(
        await markedFor(lists, AgentKind.antigravity),
        (model: null, id: null, effort: null),
      );
    },
  );

  group(
    'Given a server that runs on lists it read before: Codex\'s marking gpt-6.2-astra its default, at low, Claude\'s claude-sonnet-5-6, and Grok\'s composer-2.5,',
    () {
      late String kept;

      setUp(() async {
        kept = await keptAs(
          keptModelsText(
            {
              AgentKind.codex: [
                (id: 'gpt-6.2-astra', name: 'GPT-6.2-Astra', efforts: ['low']),
              ],
              AgentKind.claude: [
                (id: 'claude-sonnet-5-6', name: 'Sonnet 5.6', efforts: ['low']),
              ],
              AgentKind.grok: [
                (id: 'composer-2.5', name: 'Composer 2.5', efforts: []),
              ],
            },
            defaults: {
              AgentKind.codex: (
                model: 'gpt-6.2-astra',
                efforts: {'gpt-6.2-astra': 'low'},
              ),
              AgentKind.claude: (model: 'claude-sonnet-5-6', efforts: {}),
              AgentKind.grok: (model: 'composer-2.5', efforts: {}),
            },
          ),
        );
      });

      test(
        'when Codex lists its models again, now marking gpt-6.3-astra its default, at medium, '
        'then its card, which marked astra on gpt-6.2-astra at low, marks it on gpt-6.3-astra at medium.',
        () async {
          final reads = await recordedLists([AgentKind.codex], keptAt: kept);
          final lists = await listsOver(reads, AgentKind.codex);
          final before = await markedFor(lists, AgentKind.codex);

          await reads.read(AgentKind.codex);

          expect(
            [before, await markedFor(lists, AgentKind.codex)],
            [
              (model: 'astra', id: 'gpt-6.2-astra', effort: 'low'),
              (model: 'astra', id: 'gpt-6.3-astra', effort: 'medium'),
            ],
          );
        },
      );

      test(
        'when Claude lists its models again, its default now claude-opus-5-6, '
        'then its card, which marked Sonnet, marks Opus.',
        () async {
          final reads = await recordedLists([AgentKind.claude], keptAt: kept);
          final lists = await listsOver(reads, AgentKind.claude);
          final before = await markedFor(lists, AgentKind.claude);

          await reads.read(AgentKind.claude);

          expect(
            [before.model, (await markedFor(lists, AgentKind.claude)).model],
            ['Sonnet', 'Opus'],
          );
        },
      );

      test(
        'when Grok lists its models again, now marking grok-4.7 its default, '
        'then its card, which marked Composer, at none as it takes no effort, marks 4.7 256k, and no effort.',
        () async {
          final reads = await recordedLists([AgentKind.grok], keptAt: kept);
          final lists = await listsOver(reads, AgentKind.grok);
          final before = await markedFor(lists, AgentKind.grok);

          await reads.read(AgentKind.grok);

          expect(
            [before, await markedFor(lists, AgentKind.grok)],
            [
              (model: 'Composer', id: 'composer-2.5', effort: ''),
              (model: '4.7 256k', id: 'grok-4.7[context=256k]', effort: null),
            ],
          );
        },
      );
    },
  );

  test(
    'Given a server that read Codex\'s recorded list and stopped, '
    'when it starts again with Codex unreachable, '
    'then Codex\'s card marks astra at medium, as the list it kept says.',
    () async {
      final kept = '${(await scratchFolder()).path}/models.json';
      final before = await recordedLists([AgentKind.codex], keptAt: kept);
      await before.read(AgentKind.codex);
      await before.close();

      final again = ModelReads(
        programs: {
          AgentKind.codex: ['/bin/false'],
        },
        keptAt: kept,
      );
      addTearDown(again.close);
      await again.read(AgentKind.codex);

      expect(
        await markedFor(
          await listsOver(again, AgentKind.codex),
          AgentKind.codex,
        ),
        (model: 'astra', id: 'gpt-6.3-astra', effort: 'medium'),
      );
    },
  );

  group(
    'Given Codex\'s list as a server from before S743 kept it, which says nothing of its default,',
    () {
      late ModelReads reads;
      late ModelLists lists;

      setUp(() async {
        reads = await recordedLists(
          [AgentKind.codex],
          keptAt: await keptAs(
            '{"codex": [{"id": "gpt-6.3-astra", "name": "GPT-6.3-Astra", '
            '"efforts": ["low", "medium"]}]}',
          ),
        );
        lists = await listsOver(reads, AgentKind.codex);
      });

      test(
        'when the server starts with it, '
        'then Codex\'s card marks no model and no effort.',
        () async {
          expect(
            await markedFor(lists, AgentKind.codex),
            (model: null, id: null, effort: null),
          );
        },
      );

      test(
        'when Codex lists its models again, marking gpt-6.3-astra its default, at medium, '
        'then its card marks astra at medium.',
        () async {
          await reads.read(AgentKind.codex);

          expect(
            await markedFor(lists, AgentKind.codex),
            (model: 'astra', id: 'gpt-6.3-astra', effort: 'medium'),
          );
        },
      );
    },
  );
}
