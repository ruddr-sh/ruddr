import 'dart:io';

import 'package:ruddr_server/src/codex/codex_settings.dart';
import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show codexSettings;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';

/// An agent's own default as its sessions tell it (S98; picker.md, A new
/// chat, p2), where its own settings name none: what a session started with
/// its model or its effort unnamed first names it runs on, Claude's status
/// line's labels, Codex's thread settings (S85), the latest such session's,
/// kept across a restart. A session launched on a model it was given tells
/// nothing of the default.
///
/// The server's lists here: Claude's Haiku and Opus, Codex's luna and
/// terra, each by its id.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high, max]
codex:
  models:
    luna: gpt-6.1-luna
    terra: gpt-6.1-terra
  efforts: [low, high, xhigh]
''';

void main() {
  withServerpod(
    'An agent\'s own default, as its sessions tell it',
    (builder, _) {
      Future<T> withSession<T>(Future<T> Function(Session) action) =>
          action(builder.build());

      /// The server's lists, [text], each agent's own read from its
      /// settings, Claude's [claude], or those at [settings], and else none,
      /// and from what its sessions told, none before (mechanics only).
      Future<(ModelLists, OwnDefaults)> listsTold(
        String text, {
        String? claude,
        String? settings,
      }) async {
        final folder = await Directory.systemTemp.createTemp('own.');
        addTearDown(() => folder.delete(recursive: true));
        await File('${folder.path}/models.yaml').writeAsString(text);
        if (claude != null) {
          await File('${folder.path}/settings.json').writeAsString(claude);
        }
        await SessionDefault.db.deleteWhere(
          builder.build(),
          where: (t) => t.id.notEquals(null),
        );
        final own = OwnDefaults(
          settings: {
            AgentKind.claude: ClaudeSettings(
              claudeSettingsFile(settings ?? '${folder.path}/settings.json'),
            ),
            AgentKind.codex: CodexSettings(
              codexConfigFile('${folder.path}/config.toml'),
            ),
          },
          withSession: withSession,
        );
        await own.start();
        return (
          ModelLists(path: '${folder.path}/models.yaml', own: own),
          own,
        );
      }

      /// The own default [lists] give [agent], as (model, effort).
      Future<(String, String)?> ownOf(ModelLists lists, AgentKind agent) async {
        final own = (await lists.lists())
            .where((each) => each.agent == agent)
            .single
            .own;
        return own == null ? null : (own.model, own.effort);
      }

      /// Labels [agent]'s terminal as Claude's status line does, [model] at
      /// [effort], and waits for its chat to keep them.
      Future<void> statusLine(
        PauseWorld world,
        AgentView agent, {
        required String model,
        required String effort,
      }) async {
        world.terminals.label(agent.id, {
          'ruddr.model': model,
          'ruddr.effort': effort,
        });
        await until(() => world.chatOf(agent.chatId).model == model);
      }

      group(
        'Given a Claude chat launched with no model or effort named, on a server whose Claude settings name none and whose lists name claude-opus-5-5 Opus,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late AgentView agent;

          setUpAll(() async {
            (lists, _) = await listsTold(listed);
            world = await PauseWorld.start(builder, models: lists);
            agent = await world.launch();
          });

          group(
            'when its status line names claude-opus-5-5 at high,',
            () {
              late (String, String)? own;

              setUpAll(() async {
                await statusLine(
                  world,
                  agent,
                  model: 'claude-opus-5-5',
                  effort: 'high',
                );
                own = await ownOf(lists, AgentKind.claude);
              });

              test('then Claude\'s own is Opus at high.', () {
                expect(own, ('Opus', 'high'));
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat launched with no model or effort named, on a server whose Codex config names none and whose lists name gpt-6.1-terra terra,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late AgentView agent;

          setUpAll(() async {
            (lists, _) = await listsTold(listed);
            world = await PauseWorld.start(builder, models: lists);
            agent = await codexIn(world, session: 's98-codex', state: 'idle');
          });

          group(
            'when its transcript\'s thread settings name gpt-6.1-terra at xhigh,',
            () {
              late (String, String)? own;

              setUpAll(() async {
                await appendLines(transcriptOf(world, agent), [
                  codexSettings('gpt-6.1-terra', 'xhigh', DateTime.now()),
                ]);
                await until(
                  () => world.chatOf(agent.chatId).model == 'gpt-6.1-terra',
                );
                own = await ownOf(lists, AgentKind.codex);
              });

              test('then Codex\'s own is terra at xhigh.', () {
                expect(own, ('terra', 'xhigh'));
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat launched on claude-haiku-5-5 at low, on a server whose Claude settings name none,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late AgentView agent;

          setUpAll(() async {
            (lists, _) = await listsTold(listed);
            world = await PauseWorld.start(builder, models: lists);
            agent = await claudeIn(
              world,
              session: 's98-claude-named',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
          });

          group(
            'when its status line names claude-opus-5-5 at high, as after a pick,',
            () {
              late (String, String)? own;

              setUpAll(() async {
                await statusLine(
                  world,
                  agent,
                  model: 'claude-opus-5-5',
                  effort: 'high',
                );
                own = await ownOf(lists, AgentKind.claude);
              });

              test('then Claude has no own: its launch named its model.', () {
                expect(own, isNull);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat launched with no model or effort named, on a server whose lists name claude-opus-5-5 Opus and whose Claude settings name it, with xhigh at their top alone, which Claude takes none of for Opus 5.5,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late AgentView agent;

          setUpAll(() async {
            (lists, _) = await listsTold(
              listed,
              claude: '{"model": "claude-opus-5-5", "effortLevel": "xhigh"}',
            );
            world = await PauseWorld.start(builder, models: lists);
            agent = await world.launch();
          });

          group(
            'when its status line names claude-opus-5-5 at medium,',
            () {
              late (String, String)? own;

              setUpAll(() async {
                await statusLine(
                  world,
                  agent,
                  model: 'claude-opus-5-5',
                  effort: 'medium',
                );
                own = await ownOf(lists, AgentKind.claude);
              });

              test(
                'then Claude\'s own is Opus at medium, as it starts, never the xhigh at their top.',
                () {
                  expect(own, ('Opus', 'medium'));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat launched on claude-haiku-5-5 with no effort named, as an app from before S716 sends a pick, on a server whose lists name claude-opus-5-5 Opus and whose Claude settings name it, with no effort,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late AgentView agent;

          setUpAll(() async {
            (lists, _) = await listsTold(
              listed,
              claude: '{"model": "claude-opus-5-5"}',
            );
            world = await PauseWorld.start(builder, models: lists);
            agent = await claudeIn(
              world,
              session: 's716-picked',
              model: 'claude-haiku-5-5',
              state: 'idle',
            );
          });

          group(
            'when its status line names claude-haiku-5-5 at medium, the effort Claude keeps for it,',
            () {
              late (String, String)? own;
              late String? runsAt;

              setUpAll(() async {
                world.terminals.label(agent.id, {
                  'ruddr.model': 'claude-haiku-5-5',
                  'ruddr.effort': 'medium',
                });
                await until(
                  () => world.chatOf(agent.chatId).effort != null,
                  what: 'its row at the effort its session named',
                );
                runsAt = world.chatOf(agent.chatId).effort;
                own = await ownOf(lists, AgentKind.claude);
              });

              test('then its row runs at medium.', () {
                expect(runsAt, 'medium');
              });

              test(
                'then Claude has no own still: medium is Haiku\'s, never Opus\'s.',
                () {
                  expect(own, isNull);
                },
              );
            },
          );
        },
      );

      group(
        'Given a server whose lists name claude-opus-5-5 Opus and whose Claude settings name it, with no effort, where a session started with none named told medium, '
        'and a second Claude chat started so, launched on Opus\'s tab, the one it starts on by itself,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late AgentView second;

          setUpAll(() async {
            (lists, _) = await listsTold(
              listed,
              claude: '{"model": "claude-opus-5-5"}',
            );
            world = await PauseWorld.start(builder, models: lists);
            final first = await world.launch();
            await statusLine(
              world,
              first,
              model: 'claude-opus-5-5',
              effort: 'medium',
            );
            second = await world.launch();
          });

          group('when its status line names claude-opus-5-5 at high,', () {
            late (String, String)? own;

            setUpAll(() async {
              world.terminals.label(second.id, {
                'ruddr.model': 'claude-opus-5-5',
                'ruddr.effort': 'high',
              });
              await until(
                () => world.chatOf(second.chatId).effort != null,
                what: 'its row at the effort its session named',
              );
              own = await ownOf(lists, AgentKind.claude);
            });

            test('then Claude\'s own is Opus at high, as it starts now.', () {
              expect(own, ('Opus', 'high'));
            });
          });
        },
      );

      group(
        'Given a server whose lists name claude-haiku-5-5 Haiku and claude-opus-5-5 Opus, whose Claude settings name opus, with no effort, and a session started with none named that told claude-opus-5-5 at high,',
        () {
          late PauseWorld world;
          late ModelLists lists;
          late File settings;

          setUp(() async {
            final folder = await Directory.systemTemp.createTemp('own.');
            addTearDown(() => folder.delete(recursive: true));
            settings = File('${folder.path}/settings.json');
            await settings.writeAsString('{"model": "opus"}');
            (lists, _) = await listsTold(listed, settings: settings.path);
            world = await PauseWorld.start(builder, models: lists);
            await statusLine(
              world,
              await world.launch(),
              model: 'claude-opus-5-5',
              effort: 'high',
            );
          });

          test(
            'when you change Claude\'s settings to haiku, with no effort saved for it, '
            'then Claude has no own: high is Opus\'s, and Haiku starts at its own.',
            () async {
              await settings.writeAsString('{"model": "haiku"}');

              expect(await ownOf(lists, AgentKind.claude), isNull);
            },
          );

          test(
            'when you change Claude\'s settings to haiku, with no effort saved for it, and a session started with none named tells claude-haiku-5-5 at low, '
            'then Claude\'s own is Haiku at low.',
            () async {
              await settings.writeAsString('{"model": "haiku"}');
              await statusLine(
                world,
                await world.launch(),
                model: 'claude-haiku-5-5',
                effort: 'low',
              );

              expect(await ownOf(lists, AgentKind.claude), ('Haiku', 'low'));
            },
          );
        },
      );

      group(
        'Given Claude\'s own told by a session started with none named, as claude-opus-5-5 at high,',
        () {
          setUpAll(() async {
            final (lists, own) = await listsTold(listed);
            final world = await PauseWorld.start(builder, models: lists);
            final agent = await world.launch();
            await statusLine(
              world,
              agent,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            await own.close();
          });

          group('when the server starts again on the same database,', () {
            late (String, String)? own;

            setUpAll(() async {
              final folder = await Directory.systemTemp.createTemp('own.');
              addTearDown(() => folder.delete(recursive: true));
              await File('${folder.path}/models.yaml').writeAsString(
                'claude:\n  models:\n    Opus: claude-opus-5-5\n  efforts: '
                '[high]\n',
              );
              final again = OwnDefaults(
                settings: {
                  AgentKind.claude: ClaudeSettings(
                    claudeSettingsFile('${folder.path}/settings.json'),
                  ),
                  AgentKind.codex: CodexSettings(
                    codexConfigFile('${folder.path}/config.toml'),
                  ),
                },
                withSession: withSession,
              );
              await again.start();
              own = await ownOf(
                ModelLists(path: '${folder.path}/models.yaml', own: again),
                AgentKind.claude,
              );
            });

            test('then Claude\'s own is still Opus at high.', () {
              expect(own, ('Opus', 'high'));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
