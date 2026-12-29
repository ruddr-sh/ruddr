import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/agents/settings_file.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/listed_models.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// What an agent starts on with nothing named, told to every device as it
/// changes (S743; picker.md, *A new chat*): a new chat's card open on your
/// phone marks what a pick on your PC just saved, never what the agent
/// started on before.
void main() {
  withServerpod(
    'What an agent starts on, as it changes',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// [agent]'s own settings in [home], as its program reads them.
      AgentSettings settingsOf(AgentKind agent, String home) =>
          programOf(agent)!.settingsIn(home);

      /// The server's lists, beside what [reads] read of the agents' own,
      /// each agent's default as [settings] and the sessions say it.
      ModelLists listsWith(
        Map<AgentKind, AgentSettings> settings, {
        ModelReads? reads,
      }) => ModelLists(
        path: 'config/models.yaml',
        reads: reads,
        own: OwnDefaults(settings: settings),
      );

      /// What a phone following [world]'s chats finds [agent] starts on in
      /// [lists] each time it's told the agents changed, from now on: a list
      /// that grows as it's told.
      Future<List<(String?, String?)>> phoneTold(
        PauseWorld world,
        ModelLists lists,
        AgentKind agent,
      ) async {
        final found = <(String?, String?)>[];
        var follows = false;
        final following = world.list.watchList().listen((event) {
          follows = true;
          if (event.kind != ChatListEventKind.agents) return;
          final starts = lists.startsOnOf(agent);
          found.add((starts?.id, starts?.effort));
        });
        addTearDown(following.cancel);
        await until(() => follows, what: 'the phone following the chats');
        return found;
      }

      group(
        'Given Claude\'s settings naming claude-haiku-5-5 at low, a Claude chat at rest, and your phone following your chats,',
        () {
          late File settings;
          late PauseWorld world;
          late AgentView agent;
          late List<(String?, String?)> found;

          setUp(() async {
            final home = (await scratchFolder()).path;
            settings = File('$home/settings.json');
            await settings.writeAsString(
              jsonEncode({'model': 'claude-haiku-5-5', 'effortLevel': 'low'}),
            );
            final own = {AgentKind.claude: settingsOf(AgentKind.claude, home)};
            final claude = await ClaudeListing.start();
            final lists = listsWith(own, reads: claude.reads);
            world = await PauseWorld.start(
              builder,
              models: lists,
              agentSettings: own,
              picking: unhurried,
            );
            agent = await claudeIn(
              world,
              session: 's743-pick',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            found = await phoneTold(world, lists, AgentKind.claude);
          });

          test(
            'when you pick claude-opus-5-6 at high in that chat on your PC, which Claude saves for its new sessions, '
            'then your phone is told, and finds Claude starts on claude-opus-5-6 at high.',
            () async {
              takesPicks(world, agent);
              final answers = world.terminals.answeringSend!;
              world.terminals.answeringSend = (terminal, text) {
                answers(terminal, text);
                if (text != '/effort high') return;
                settings.writeAsStringSync(
                  jsonEncode({
                    'model': 'claude-opus-5-6',
                    'modelSettings': {
                      'claude-opus-5-6': {'effortLevel': 'high'},
                    },
                  }),
                );
              };

              await world.picks!.pick(
                agent.chatId,
                model: 'claude-opus-5-6',
                effort: 'high',
              );
              await until(() => found.isNotEmpty, what: 'the phone told');

              expect(found, [('claude-opus-5-6', 'high')]);
            },
          );
        },
      );

      group(
        'Given Claude\'s settings naming claude-haiku-5-5 at low, a paused Claude chat, and your phone following your chats,',
        () {
          late File settings;
          late PauseWorld world;
          late AgentView agent;
          late List<(String?, String?)> found;

          setUp(() async {
            final home = (await scratchFolder()).path;
            settings = File('$home/settings.json');
            await settings.writeAsString(
              jsonEncode({'model': 'claude-haiku-5-5', 'effortLevel': 'low'}),
            );
            final own = {AgentKind.claude: settingsOf(AgentKind.claude, home)};
            final claude = await ClaudeListing.start();
            final lists = listsWith(own, reads: claude.reads);
            world = await PauseWorld.start(
              builder,
              models: lists,
              agentSettings: own,
            );
            (agent, _) = await world.pausedChat('s743-same');
            found = await phoneTold(world, lists, AgentKind.claude);
          });

          test(
            'when Claude saves the same default again beside a window of 100000 tokens, which the chat\'s row takes, and then claude-sonnet-5-6, '
            'then your phone is told once, for claude-sonnet-5-6.',
            () async {
              await settings.writeAsString(
                jsonEncode({
                  'model': 'claude-haiku-5-5',
                  'effortLevel': 'low',
                  'autoCompactWindow': 100000,
                }),
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.contextWindow == 100000,
                what: 'the chat\'s row at the window saved',
              );

              await settings.writeAsString(
                jsonEncode({
                  'model': 'claude-sonnet-5-6',
                  'modelSettings': {
                    'claude-sonnet-5-6': {'effortLevel': 'medium'},
                  },
                  'autoCompactWindow': 100000,
                }),
              );
              await until(() => found.isNotEmpty, what: 'the phone told');

              expect(found, [('claude-sonnet-5-6', 'medium')]);
            },
          );
        },
      );

      group(
        'Given Codex\'s config naming gpt-6-luna at low, and your phone following your chats,',
        () {
          late File config;
          late List<(String?, String?)> found;

          setUp(() async {
            final home = (await scratchFolder()).path;
            config = File('$home/config.toml');
            await config.writeAsString(
              'model = "gpt-6-luna"\nmodel_reasoning_effort = "low"\n',
            );
            final own = {AgentKind.codex: settingsOf(AgentKind.codex, home)};
            final lists = listsWith(own);
            final world = await PauseWorld.start(
              builder,
              models: lists,
              agentSettings: own,
            );
            found = await phoneTold(world, lists, AgentKind.codex);
          });

          test(
            'when Codex, in its terminal, saves gpt-6.1-terra at high, '
            'then your phone is told, and finds Codex starts on gpt-6.1-terra at high.',
            () async {
              await config.writeAsString(
                'model = "gpt-6.1-terra"\nmodel_reasoning_effort = "high"\n',
              );
              await until(() => found.isNotEmpty, what: 'the phone told');

              expect(found, [('gpt-6.1-terra', 'high')]);
            },
          );
        },
      );

      group(
        'Given Grok\'s config naming grok-4.7 at low, and your phone following your chats,',
        () {
          late File config;
          late List<(String?, String?)> found;

          setUp(() async {
            final home = (await scratchFolder()).path;
            config = File('$home/config.toml');
            await config.writeAsString(
              '[models]\ndefault = "grok-4.7"\ndefault_reasoning_effort = "low"\n',
            );
            final own = {AgentKind.grok: settingsOf(AgentKind.grok, home)};
            final lists = listsWith(own);
            final world = await PauseWorld.start(
              builder,
              models: lists,
              agentSettings: own,
            );
            found = await phoneTold(world, lists, AgentKind.grok);
          });

          test(
            'when a launch of Grok\'s saves gpt-6-luna at high, '
            'then your phone is told, and finds Grok starts on gpt-6-luna at high.',
            () async {
              await config.writeAsString(
                '[models]\ndefault = "gpt-6-luna"\ndefault_reasoning_effort = "high"\n',
              );
              await until(() => found.isNotEmpty, what: 'the phone told');

              expect(found, [('gpt-6-luna', 'high')]);
            },
          );
        },
      );

      group(
        'Given Claude\'s list naming claude-opus-5-6 its default, at no effort, no session of it yet, and your phone following your chats,',
        () {
          late PauseWorld world;
          late List<(String?, String?)> found;

          setUp(() async {
            final claude = await ClaudeListing.start();
            final lists = listsWith(const {}, reads: claude.reads);
            world = await PauseWorld.start(builder, models: lists);
            found = await phoneTold(world, lists, AgentKind.claude);
          });

          test(
            'when two chats of Claude start with nothing named, each session naming claude-opus-5-6 at high, '
            'then your phone is told once, and finds Claude starts on claude-opus-5-6 at high.',
            () async {
              for (final _ in [1, 2]) {
                final chat = await world.launch();
                world.terminals.label(chat.id, {
                  'ruddr.model': 'claude-opus-5-6',
                  'ruddr.effort': 'high',
                });
                await until(
                  () => world.chatOf(chat.chatId).effort == 'high',
                  what: 'the chat at the effort its session named',
                );
              }
              await until(() => found.isNotEmpty, what: 'the phone told');

              expect(found, [('claude-opus-5-6', 'high')]);
            },
          );
        },
      );
    },
  );
}
