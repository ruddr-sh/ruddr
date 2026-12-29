import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/listed_models.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A chat of an agent you never used here, new or moved to it, by what its
/// own list says it starts on (S743; picker.md, *A new chat*;
/// other-agents.md, *A chat moves to another agent*): the card marks its
/// list's default, and what a pick leaves out is filled in from it. A pick of
/// yours on that default never makes it the agent's own.
void main() {
  withServerpod(
    'An agent never used here, by its own list',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// What [chatId]'s row says its next agent starts on, its model by its
      /// name and its id, and its effort, each null where it names none.
      ({String? model, String? id, String? effort}) startsOn(
        PauseWorld world,
        int chatId,
      ) => switch (world.list.rowOf(chatId)!.nextAgent) {
        NextAgent(runsOn: final on?) => (
          model: on.model,
          id: on.id,
          effort: on.effort,
        ),
        final next => (
          model: next?.model,
          id: next?.modelId,
          effort: next?.effort,
        ),
      };

      /// What the wire has a new chat's card mark for [agent] with nothing
      /// picked, likewise.
      Future<({String? model, String? id, String? effort})> markedFor(
        ModelLists lists,
        AgentKind agent,
      ) async {
        final card = (await lists.lists()).singleWhere(
          (each) => each.agent == agent,
        );
        return (
          model: card.ownModel,
          id: card.ownModelId,
          effort: card.own?.effort,
        );
      }

      group(
        'Given Claude in a chat, at rest, on a server whose Codex, Grok and Antigravity were never used, their recorded lists read: Codex\'s marks gpt-6.3-astra its default, at medium, Grok\'s grok-4.7 alone, and Antigravity\'s none,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            final reads = await recordedLists([
              AgentKind.codex,
              AgentKind.grok,
              AgentKind.antigravity,
            ]);
            await Future.wait([
              reads.read(AgentKind.codex),
              reads.read(AgentKind.grok),
              reads.read(AgentKind.antigravity),
            ]);
            world = await PauseWorld.start(
              builder,
              models: ModelLists(path: 'config/models.yaml', reads: reads),
            );
            claude = await claudeIn(world, session: 's743-a', state: 'idle');
          });

          test(
            'when Codex is picked, with no model or effort, '
            'then its row names Codex on astra at medium.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'astra', id: 'gpt-6.3-astra', effort: 'medium'),
              );
            },
          );

          test(
            'when Codex is picked on luna alone, '
            'then its row names Codex on luna at medium, the effort its card showed.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'luna'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'luna', id: 'gpt-6-luna', effort: 'medium'),
              );
            },
          );

          test(
            'when Codex is picked at high alone, '
            'then its row names Codex on astra, its list\'s default, at high.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, effort: 'high'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'astra', id: 'gpt-6.3-astra', effort: 'high'),
              );
            },
          );

          test(
            'when Grok is picked, with no model or effort, '
            'then its row names Grok on 4.7 256k, with no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.grok),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: '4.7 256k', id: 'grok-4.7[context=256k]', effort: null),
              );
            },
          );

          test(
            'when Antigravity is picked, with no model or effort, '
            'then its row names no model and no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.antigravity),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: null, id: null, effort: null),
              );
            },
          );
        },
      );

      group(
        'Given Claude in a chat, at rest, with Codex, never used here, picked to take it over, its list marking gpt-6.2-astra its default, at low,',
        () {
          late ModelReads reads;
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            final kept = '${(await scratchFolder()).path}/models.json';
            await File(kept).writeAsString(
              keptModelsText(
                {
                  AgentKind.codex: [
                    (
                      id: 'gpt-6.2-astra',
                      name: 'GPT-6.2-Astra',
                      efforts: ['low'],
                    ),
                  ],
                },
                defaults: {
                  AgentKind.codex: (
                    model: 'gpt-6.2-astra',
                    efforts: {'gpt-6.2-astra': 'low'},
                  ),
                },
              ),
            );
            reads = await recordedLists([AgentKind.codex], keptAt: kept);
            world = await PauseWorld.start(
              builder,
              models: ModelLists(path: 'config/models.yaml', reads: reads),
            );
            claude = await claudeIn(world, session: 's743-b', state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
          });

          test(
            'when Codex lists its models again, now marking gpt-6.3-astra its default, at medium, '
            'then its row, which named astra on gpt-6.2-astra at low, names it on gpt-6.3-astra at medium.',
            () async {
              final before = startsOn(world, claude.chatId);

              await reads.read(AgentKind.codex);

              expect(
                [before, startsOn(world, claude.chatId)],
                [
                  (model: 'astra', id: 'gpt-6.2-astra', effort: 'low'),
                  (model: 'astra', id: 'gpt-6.3-astra', effort: 'medium'),
                ],
              );
            },
          );
        },
      );

      group(
        'Given Codex in a chat, at rest, on a server whose Claude was never used, its recorded list\'s default claude-opus-5-6, with no effort named for it,',
        () {
          late PauseWorld world;
          late AgentView codex;

          setUp(() async {
            final reads = await recordedLists([AgentKind.claude]);
            await reads.read(AgentKind.claude);
            world = await PauseWorld.start(
              builder,
              models: ModelLists(path: 'config/models.yaml', reads: reads),
            );
            codex = await codexIn(world, session: 's743-c', state: 'idle');
          });

          test(
            'when Claude is picked, with no model or effort, '
            'then its row names Claude on Opus, with no effort.',
            () async {
              await world.agents.pickAgent(
                codex.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );

              expect(
                startsOn(world, codex.chatId),
                (model: 'Opus', id: 'claude-opus-5-6', effort: null),
              );
            },
          );
        },
      );

      group(
        'Given a server whose Claude was never used, its recorded list\'s default claude-opus-5-6, with no effort named for it,',
        () {
          late ModelLists lists;
          late PauseWorld world;

          setUp(() async {
            final reads = await recordedLists([AgentKind.claude]);
            await reads.read(AgentKind.claude);
            final folder = (await scratchFolder()).path;
            lists = ModelLists(
              path: 'config/models.yaml',
              reads: reads,
              own: OwnDefaults(
                settings: {
                  AgentKind.claude: ClaudeSettings(
                    claudeSettingsFile('$folder/settings.json'),
                  ),
                },
              ),
            );
            world = await PauseWorld.start(builder, models: lists);
          });

          test(
            'when a new chat of Claude starts with nothing named, '
            'then it launches naming neither, for its session to tell both.',
            () async {
              final chat = await world.launch();

              expect(
                world.runsOf(chat.chatId).single,
                allOf(isNot(contains('--model')), isNot(contains('--effort'))),
              );
            },
          );

          test(
            'when a new chat of Claude starts with nothing named, and its session names claude-opus-5-6 at high, '
            'then a new chat\'s card marks Opus at high from then on.',
            () async {
              final chat = await world.launch();
              world.terminals.label(chat.id, {
                'ruddr.model': 'claude-opus-5-6',
                'ruddr.effort': 'high',
              });
              await until(
                () => world.chatOf(chat.chatId).effort != null,
                what: 'its row at the effort its session named',
              );

              expect(
                await markedFor(lists, AgentKind.claude),
                (model: 'Opus', id: 'claude-opus-5-6', effort: 'high'),
              );
            },
          );
        },
      );

      group(
        'Given a server whose Claude\'s list marks claude-sonnet-5-6 its default, and a chat you started on Sonnet by its name, with no effort, its session naming high,',
        () {
          late ModelReads reads;
          late ModelLists lists;

          setUp(() async {
            final kept = '${(await scratchFolder()).path}/models.json';
            await File(kept).writeAsString(
              keptModelsText(
                {
                  AgentKind.claude: [
                    (
                      id: 'claude-sonnet-5-6',
                      name: 'Sonnet',
                      efforts: ['high'],
                    ),
                  ],
                },
                defaults: {
                  AgentKind.claude: (model: 'claude-sonnet-5-6', efforts: {}),
                },
              ),
            );
            reads = await recordedLists([AgentKind.claude], keptAt: kept);
            lists = ModelLists(
              path: 'config/models.yaml',
              reads: reads,
              own: OwnDefaults(settings: const {}),
            );
            final world = await PauseWorld.start(builder, models: lists);
            final chat = await world.launch(model: 'claude-sonnet-5-6');
            world.terminals.label(chat.id, {
              'ruddr.model': 'claude-sonnet-5-6',
              'ruddr.effort': 'high',
            });
            await until(
              () => world.chatOf(chat.chatId).effort == 'high',
              what: 'its row at the effort its session named',
            );
          });

          test(
            'when Claude lists its models again, its default now claude-opus-5-6, '
            'then a new chat\'s card, which marked Sonnet, marks Opus: your pick was never Claude\'s own.',
            () async {
              final before = await markedFor(lists, AgentKind.claude);

              await reads.read(AgentKind.claude);

              expect(
                [before, await markedFor(lists, AgentKind.claude)],
                [
                  (model: 'Sonnet', id: 'claude-sonnet-5-6', effort: null),
                  (model: 'Opus', id: 'claude-opus-5-6', effort: null),
                ],
              );
            },
          );
        },
      );
    },
  );
}
