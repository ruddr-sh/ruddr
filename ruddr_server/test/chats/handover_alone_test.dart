import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/codex/codex_settings.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A model, or an effort, picked alone for the agent that takes a chat over
/// (A526; other-agents.md, *A chat moves to another agent*): what the pick
/// leaves out is what that agent kept, its role's or its own default, and
/// while nobody knows it, its launch leaves it out too, as a new chat's
/// does. Antigravity, whose launch names both in one word, starts a model at
/// its lowest effort, and an effort on the first main model that takes it.
void main() {
  withServerpod(
    'A model or an effort picked alone for the next agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A new world whose lists are [handoverModels], or [models], its
      /// roles the team's, or [roles] (mechanics only).
      Future<PauseWorld> newWorld({ModelLists? models, Roles? roles}) async =>
          PauseWorld.start(
            builder,
            roles: roles ?? await teamRoles(),
            models: models ?? await listing(handoverModels),
          );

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

      /// Sends your [message] to [first]'s chat, which moves it, and waits
      /// for hc to be asked for the next agent's launch: its command line.
      Future<List<String>> movedBy(
        PauseWorld world,
        AgentView first,
        String message,
      ) async {
        final before = world.runsOf(first.chatId).length;
        await world.agents.sendToChat(first.chatId, message);
        await until(
          () => world.runsOf(first.chatId).length > before,
          what: 'the next agent\'s launch',
        );
        return world.runsOf(first.chatId).last;
      }

      group(
        'Given Claude in a chat, at rest, on a server that knows no default of Codex\'s,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            world = await newWorld();
            claude = await claudeIn(world, session: 'a526-a', state: 'idle');
          });

          test(
            'when Codex is picked on terra alone, '
            'then its row names Codex on terra, with no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'terra'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'terra', id: 'gpt-6.1-terra', effort: null),
              );
            },
          );

          test(
            'when Codex is picked on terra alone and your message goes, '
            'then Codex starts on terra, its launch naming no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'terra'),
              );
              final launch = await movedBy(world, claude, 'Look again.');

              expect(
                launch,
                allOf(
                  containsAllInOrder(['codex', '-m', 'gpt-6.1-terra']),
                  isNot(contains(contains('model_reasoning_effort'))),
                ),
              );
            },
          );

          test(
            'when Codex is picked at xhigh alone, '
            'then its row names Codex at xhigh, with no model.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, effort: 'xhigh'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: null, id: null, effort: 'xhigh'),
              );
            },
          );

          test(
            'when Codex is picked at xhigh alone and your message goes, '
            'then Codex starts at xhigh, its launch naming no model.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, effort: 'xhigh'),
              );
              final launch = await movedBy(world, claude, 'Look again.');

              expect(
                launch,
                allOf(
                  containsAllInOrder([
                    'codex',
                    '-c',
                    'model_reasoning_effort=xhigh',
                  ]),
                  isNot(contains('-m')),
                ),
              );
            },
          );

          test(
            'when Codex is picked on terra alone, then on terra at xhigh, and your message goes, '
            'then Codex starts on terra at xhigh.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'terra'),
              );
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(
                  agentKind: AgentKind.codex,
                  runsOn: RunsOn(model: 'gpt-6.1-terra', effort: 'xhigh'),
                ),
              );
              final launch = await movedBy(world, claude, 'Look again.');

              expect(
                launch,
                containsAllInOrder([
                  'codex',
                  '-m',
                  'gpt-6.1-terra',
                  '-c',
                  'model_reasoning_effort=xhigh',
                ]),
              );
            },
          );

          test(
            'when Codex is picked on terra with an empty effort, as an app from before A526 sends a model alone, '
            'then its row names Codex on terra, with no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(
                  agentKind: AgentKind.codex,
                  runsOn: RunsOn(model: 'gpt-6.1-terra', effort: ''),
                ),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'terra', id: 'gpt-6.1-terra', effort: null),
              );
            },
          );

          test(
            'when Codex is picked on terra alone, and then Claude again, '
            'then no agent waits on its row.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'terra'),
              );
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );

              expect(world.list.rowOf(claude.chatId)!.nextAgent, isNull);
            },
          );

          test(
            'when Codex is picked on Opus alone, a model of Claude\'s, '
            'then it\'s refused, naming Codex\'s models, and no agent waits.',
            () async {
              Object? refused;
              try {
                await world.agents.pickAgent(
                  claude.chatId,
                  NextAgent(agentKind: AgentKind.codex, model: 'Opus'),
                );
              } on AgentException catch (error) {
                refused = error.message;
              }

              expect(
                [refused, world.list.rowOf(claude.chatId)!.nextAgent],
                ['Opus isn\'t one of codex\'s models: luna, terra', null],
              );
            },
          );

          test(
            'when Codex is picked at max alone, an effort no model of its takes, '
            'then it\'s refused, naming Codex\'s efforts, and no agent waits.',
            () async {
              Object? refused;
              try {
                await world.agents.pickAgent(
                  claude.chatId,
                  NextAgent(agentKind: AgentKind.codex, effort: 'max'),
                );
              } on AgentException catch (error) {
                refused = error.message;
              }

              expect(
                [refused, world.list.rowOf(claude.chatId)!.nextAgent],
                [
                  'max isn\'t one of codex\'s efforts: low, high, xhigh',
                  null,
                ],
              );
            },
          );

          test(
            'when Grok is picked on grok-4.7 alone and your message goes, '
            'then Grok starts on grok-4.7, its launch naming no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.grok, model: 'grok-4.7'),
              );
              final launch = await movedBy(world, claude, 'Look again.');

              expect(
                launch,
                allOf(
                  containsAllInOrder(['-m', startsWith('grok-4.7')]),
                  isNot(contains('--effort')),
                ),
              );
            },
          );

          test(
            'when Grok is picked at high alone and your message goes, '
            'then Grok starts at high, its launch naming no model.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.grok, effort: 'high'),
              );
              final launch = await movedBy(world, claude, 'Look again.');

              expect(
                launch,
                allOf(
                  containsAllInOrder(['--effort', 'high']),
                  isNot(contains('-m')),
                ),
              );
            },
          );

          test(
            'when Antigravity is picked on flash alone, '
            'then its row names Antigravity on flash at low, its lowest.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.antigravity, model: 'flash'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'flash', id: 'gemini-4-flash', effort: 'low'),
              );
            },
          );

          test(
            'when Antigravity is picked on flash alone and your message goes, '
            'then Antigravity starts on flash at low.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.antigravity, model: 'flash'),
              );
              final launch = await movedBy(world, claude, 'Look again.');

              expect(
                launch,
                containsAllInOrder(['--model', 'gemini-4-flash-low']),
              );
            },
          );
        },
      );

      group(
        'Given Codex in a chat, at rest, on a server that knows no default of Claude\'s,',
        () {
          late PauseWorld world;
          late AgentView codex;

          setUp(() async {
            world = await newWorld();
            codex = await codexIn(world, session: 'a526-b', state: 'idle');
          });

          test(
            'when Claude is picked on Opus alone and your message goes, '
            'then Claude starts on Opus, its launch naming no effort.',
            () async {
              await world.agents.pickAgent(
                codex.chatId,
                NextAgent(agentKind: AgentKind.claude, model: 'Opus'),
              );
              final launch = await movedBy(world, codex, 'Look again.');

              expect(
                launch,
                allOf(
                  containsAllInOrder(['--model', 'claude-opus-5-5']),
                  isNot(contains('--effort')),
                ),
              );
            },
          );

          test(
            'when Claude is picked at max alone and your message goes, '
            'then Claude starts at max, its launch naming no model.',
            () async {
              await world.agents.pickAgent(
                codex.chatId,
                NextAgent(agentKind: AgentKind.claude, effort: 'max'),
              );
              final launch = await movedBy(world, codex, 'Look again.');

              expect(
                launch,
                allOf(
                  containsAllInOrder(['--effort', 'max']),
                  isNot(contains('--model')),
                ),
              );
            },
          );
        },
      );

      group(
        'Given Claude in a chat, at rest, on a server whose Antigravity has Pro, at low, then Flash, at low and high,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            final kept = '${(await scratchFolder()).path}/models.json';
            await File(kept).writeAsString(
              keptModelsText({
                AgentKind.antigravity: [
                  (id: 'gemini-4-pro', name: 'gemini-4-pro', efforts: ['low']),
                  (
                    id: 'gemini-4-flash',
                    name: 'gemini-4-flash',
                    efforts: ['low', 'high'],
                  ),
                ],
              }),
            );
            final reads = ModelReads(keptAt: kept);
            addTearDown(reads.close);
            world = await newWorld(
              models: await listing(
                'antigravity:\n  models:\n    Pro: gemini-4-pro\n'
                '    Flash: gemini-4-flash\n',
                reads: reads,
              ),
            );
            claude = await claudeIn(world, session: 'a526-c', state: 'idle');
          });

          test(
            'when Antigravity is picked at high alone, '
            'then its row names Antigravity on Flash at high, its first that takes it.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.antigravity, effort: 'high'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'Flash', id: 'gemini-4-flash', effort: 'high'),
              );
            },
          );

          test(
            'when a new Antigravity chat starts at high alone, '
            'then it starts on Flash at high.',
            () async {
              final folder = await scratchFolder();
              final agent = await world.agents.launch(
                LaunchRequest(
                  kind: AgentKind.antigravity,
                  cwd: folder.path,
                  effort: 'high',
                ),
              );

              expect(
                world.runsOf(agent.chatId).last,
                containsAllInOrder(['--model', 'gemini-4-flash-high']),
              );
            },
          );

          test(
            'when a new Antigravity chat starts on Flash alone, '
            'then it starts on Flash at low, its lowest.',
            () async {
              final folder = await scratchFolder();
              final agent = await world.agents.launch(
                LaunchRequest(
                  kind: AgentKind.antigravity,
                  cwd: folder.path,
                  model: 'Flash',
                ),
              );

              expect(
                world.runsOf(agent.chatId).last,
                containsAllInOrder(['--model', 'gemini-4-flash-low']),
              );
            },
          );
        },
      );

      group(
        'Given Claude in a chat, at rest, on a server whose Codex config names gpt-6.1-terra at xhigh,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            final folder = (await scratchFolder()).path;
            await File('$folder/models.yaml').writeAsString(handoverModels);
            await File('$folder/config.toml').writeAsString(
              'model = "gpt-6.1-terra"\nmodel_reasoning_effort = "xhigh"\n',
            );
            world = await newWorld(
              models: ModelLists(
                path: '$folder/models.yaml',
                own: OwnDefaults(
                  settings: {
                    AgentKind.codex: CodexSettings(
                      codexConfigFile('$folder/config.toml'),
                    ),
                  },
                ),
              ),
            );
            claude = await claudeIn(world, session: 'a526-d', state: 'idle');
          });

          test(
            'when Codex is picked on luna alone, '
            'then its row names Codex on luna at xhigh, its own.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'luna'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'luna', id: 'gpt-6-luna', effort: 'xhigh'),
              );
            },
          );

          test(
            'when Codex is picked at low alone, '
            'then its row names Codex on terra, its own, at low.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, effort: 'low'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'terra', id: 'gpt-6.1-terra', effort: 'low'),
              );
            },
          );
        },
      );

      group(
        'Given Claude in a chat, at rest, on a server that knows no default of Codex\'s, and a reviewer role on Codex\'s terra that names no effort,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            final folder = (await scratchFolder()).path;
            await File('$folder/reviewer.md').writeAsString(
              '---\nagent: codex\nmodel: terra\n---\nYou review the change.\n',
            );
            world = await newWorld(roles: Roles(directory: folder));
            claude = await claudeIn(world, session: 'a526-e', state: 'idle');
          });

          test(
            'when Codex is picked as reviewer, with no model or effort, '
            'then its row names Codex on terra, the role\'s, with no effort.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex, role: 'reviewer'),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'terra', id: 'gpt-6.1-terra', effort: null),
              );
            },
          );

          test(
            'when Codex is picked as reviewer at high alone, '
            'then its row names Codex on terra, the role\'s, at high.',
            () async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(
                  agentKind: AgentKind.codex,
                  effort: 'high',
                  role: 'reviewer',
                ),
              );

              expect(
                startsOn(world, claude.chatId),
                (model: 'terra', id: 'gpt-6.1-terra', effort: 'high'),
              );
            },
          );
        },
      );

      group(
        'Given a chat that Claude had on Opus at high, and Codex has now, at rest,',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await newWorld();
            final claude = await claudeIn(
              world,
              session: 'a526-f',
              model: 'claude-opus-5-5',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            chatId = claude.chatId;
            await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              session: 'a526-f-codex',
              path: await newTranscript('a526-f-codex'),
            );
          });

          test(
            'when Claude is picked on Haiku alone, '
            'then its row names Claude on Haiku at high, the effort it kept.',
            () async {
              await world.agents.pickAgent(
                chatId,
                NextAgent(agentKind: AgentKind.claude, model: 'Haiku'),
              );

              expect(
                startsOn(world, chatId),
                (model: 'Haiku', id: 'claude-haiku-5-5', effort: 'high'),
              );
            },
          );

          test(
            'when Claude is picked at low alone, '
            'then its row names Claude on Opus, the model it kept, at low.',
            () async {
              await world.agents.pickAgent(
                chatId,
                NextAgent(agentKind: AgentKind.claude, effort: 'low'),
              );

              expect(
                startsOn(world, chatId),
                (model: 'Opus', id: 'claude-opus-5-5', effort: 'low'),
              );
            },
          );
        },
      );

      group(
        'Given a chat that Codex had on luna at high, and Claude has now, at rest,',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await newWorld();
            final codex = await codexIn(
              world,
              session: 'a526-g',
              model: 'gpt-6-luna',
              effort: 'high',
              state: 'idle',
            );
            chatId = codex.chatId;
            await moveTo(
              world,
              chatId,
              left: codex,
              kind: AgentKind.claude,
              message: 'Look again.',
              session: 'a526-g-claude',
              path: await newTranscript('a526-g-claude'),
            );
          });

          test(
            'when Codex is picked on terra alone, '
            'then its row names Codex on terra at high, the effort it kept.',
            () async {
              await world.agents.pickAgent(
                chatId,
                NextAgent(agentKind: AgentKind.codex, model: 'terra'),
              );

              expect(
                startsOn(world, chatId),
                (model: 'terra', id: 'gpt-6.1-terra', effort: 'high'),
              );
            },
          );

          test(
            'when Codex is picked at low alone, '
            'then its row names Codex on luna, the model it kept, at low.',
            () async {
              await world.agents.pickAgent(
                chatId,
                NextAgent(agentKind: AgentKind.codex, effort: 'low'),
              );

              expect(
                startsOn(world, chatId),
                (model: 'luna', id: 'gpt-6-luna', effort: 'low'),
              );
            },
          );
        },
      );

      test(
        'Given a chat that Grok had on grok-4.7 at high, and Claude has now, at rest, '
        'when Grok is picked at low alone, '
        'then its row names Grok on grok-4.7, the model it kept, at low.',
        () async {
          final world = await newWorld();
          final grok = await grokIn(
            world,
            session: 'a526-h',
            model: 'grok-4.7',
            effort: 'high',
            state: 'idle',
          );
          await moveTo(
            world,
            grok.chatId,
            left: grok,
            kind: AgentKind.claude,
            message: 'Look again.',
            session: 'a526-h-claude',
            path: await newTranscript('a526-h-claude'),
          );

          await world.agents.pickAgent(
            grok.chatId,
            NextAgent(agentKind: AgentKind.grok, effort: 'low'),
          );

          expect(
            startsOn(world, grok.chatId),
            (model: 'grok-4.7', id: 'grok-4.7', effort: 'low'),
          );
        },
      );

      test(
        'Given a chat that Antigravity had on flash at high, and Claude has now, at rest, '
        'when Antigravity is picked on flash alone, '
        'then its row names Antigravity on flash at high, the effort it kept.',
        () async {
          final world = await newWorld();
          final antigravity = await antigravityIn(
            world,
            session: 'a526-i',
            model: 'gemini-4-flash',
            effort: 'high',
            state: 'idle',
          );
          await moveTo(
            world,
            antigravity.chatId,
            left: antigravity,
            kind: AgentKind.claude,
            message: 'Look again.',
            session: 'a526-i-claude',
            path: await newTranscript('a526-i-claude'),
          );

          await world.agents.pickAgent(
            antigravity.chatId,
            NextAgent(agentKind: AgentKind.antigravity, model: 'flash'),
          );

          expect(
            startsOn(world, antigravity.chatId),
            (model: 'flash', id: 'gemini-4-flash', effort: 'high'),
          );
        },
      );

      test(
        'Given a coordinator on Claude and its member implementer on Claude, at rest, on a server that knows no default of Codex\'s, '
        'when it runs `ruddr agent pick implementer --agent codex --model terra`, '
        'then its line says the implementer moves to Codex · terra with its next message.',
        () async {
          final world = await newWorld();
          final coordinator = await claudeIn(
            world,
            session: 'a526-j-lead',
            state: 'idle',
          );
          final member = await memberIn(
            world,
            coordinator,
            role: 'implementer',
            task: 'Fix the parser',
            session: 'a526-j',
          );

          final line = await world.team.pickAgent(
            tokenOf(world.core, coordinator.chatId),
            'implementer',
            'codex',
            model: 'terra',
          );

          expect(
            line,
            'implementer moves to Codex · terra with its next message, '
            'chat ${member.chatId}',
          );
        },
      );
    },
  );
}
