import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudeCommandOutput,
        claudePrompt,
        claudeReply,
        claudeSettings,
        claudeTurnEnd;
import 'support/pause_world.dart';

/// The auto-compact window you save for Claude reaches the chats already
/// running, and each one's row says the window its session runs with
/// (S596; docs/probes/s596-probe.md): a running Claude takes the windows
/// its settings save as it starts and keeps them, but by its own
/// `/autocompact`, which the server types at its rest as a pick's commands
/// go, never into a box with your words in it; one that resumes starts
/// with it already. Until its output says the new one, its row says the
/// one it runs with; with nothing saved, Claude's `auto`, 400,000 tokens.
void main() {
  const opus = 'claude-opus-5-6';
  const haiku = 'claude-haiku-5-5';

  /// Claude's settings saving [windows], each model's auto-compact window
  /// by its id, and [every] for every model where given, written over the
  /// file at [path] as Claude writes it.
  Future<void> save(String path, Map<String, int> windows, {int? every}) =>
      File(path).writeAsString(
        jsonEncode({
          'autoCompactWindow': ?every,
          'modelSettings': {
            for (final MapEntry(key: model, value: tokens) in windows.entries)
              model: {'autoCompactWindow': tokens},
          },
        }),
      );

  /// Claude's screen at rest with [words] in its box, between its rules.
  String screenWith(String words) {
    final rule = '─' * 40;
    return ['✻ Baked for 2s', '', rule, '❯ $words', rule, '  Opus'].join('\n');
  }

  /// A Claude chat launched on [model], reporting [session], whose
  /// transcript holds one turn on [model] that ended 5 seconds ago, its
  /// agent [state], its screen showing its box empty, as at rest; with its
  /// transcript's path (mechanics only).
  Future<(AgentView, String)> claudeChat(
    PauseWorld world, {
    required String session,
    required String model,
    String state = 'idle',
  }) async {
    final agent = await world.launch(model: model);
    final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, [
      claudeReply('reply-$session', 'Ready.', at, tokens: 40000, model: model),
      claudeTurnEnd('end-$session', at),
    ]);
    await world.labelSession(agent.id, sessionId: session, path: path);
    world.terminals.screens[agent.id] = screenWith('');
    await world.status(agent.id, state);
    await rowRead(world.list, agent.chatId, (row) => row.lastTurnEndedAt == at);
    return (agent, path);
  }

  /// Claude's screen with its `/model` panel open where its box stands, as
  /// one left open in its terminal leaves it: no box.
  const panelScreen =
      '  Select model\n'
      '  Switch between Claude models.\n'
      '\n'
      '  ❯ 1. Default (recommended)\n'
      '    2. Opus\n'
      '    3. Haiku\n'
      '\n'
      '  Enter to confirm · Esc to exit';

  /// Whether [world]'s record of [chatId] holds a window typing that
  /// didn't go in (mechanics only).
  bool windowRefused(PauseWorld world, int chatId) =>
      world.agents
          .recordOf(chatId)
          ?.asks
          .any(
            (it) =>
                it.what == m.Typing.window && it.phase == m.AskPhase.refused,
          ) ??
      false;

  withServerpod(
    'A running Claude\'s auto-compact window',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-rest", its turn ended, idle, launched while Claude\'s settings saved 600000 for claude-opus-5-6,',
        () {
          late String settings;
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            settings = await claudeSettings({
              'modelSettings': {
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (agent, _) = await claudeChat(
              world,
              session: 's596-rest',
              model: opus,
            );
          });

          group('when Claude\'s settings save 100000 for claude-opus-5-6,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await save(settings, {opus: 100000});
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'its window typed',
              );
              row = world.list.rowOf(agent.chatId);
            });

            test('then /autocompact 100000 is typed into its agent.', () {
              expect(world.typedInto(agent.id), ['/autocompact 100000']);
            });

            test(
              'then its row still says 600000, the window its session runs with until its output says another.',
              () {
                expect(row?.contextWindow, 600000);
              },
            );
          });
        },
      );

      test(
        'Given a Claude chat on claude-opus-5-6, reporting session "s853-window", idle, launched while Claude\'s settings saved 600000 for claude-opus-5-6, whose box keeps what Ruddr types until another Enter comes, '
        'when they save 100000, '
        'then the Enter of /autocompact 100000 goes again (S853).',
        () async {
          final settings = await claudeSettings({
            'modelSettings': {
              opus: {'autoCompactWindow': 600000},
            },
          });
          final world = await PauseWorld.start(
            builder,
            claudeSettings: settings,
          );
          final (agent, _) = await claudeChat(
            world,
            session: 's853-window',
            model: opus,
          );
          world.terminals
            ..answeringSend = (terminal, text) {
              world.terminals.screens[terminal] = screenWith(text);
            }
            ..onKeys = (terminal, keys) {
              world.terminals.screens[terminal] = screenWith('');
            };
          await save(settings, {opus: 100000});
          await until(
            () => world.terminals.pressed.isNotEmpty,
            what: 'its Enter',
          );

          expect(
            [...world.typedInto(agent.id), ...world.terminals.pressed],
            ['/autocompact 100000', '${agent.id} enter'],
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-set", idle, launched while Claude\'s settings saved 600000 for claude-opus-5-6, whose /autocompact 100000 was typed into its agent once they saved 100000,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            final settings = await claudeSettings({
              'modelSettings': {
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (agent, path) = await claudeChat(
              world,
              session: 's596-set',
              model: opus,
            );
            await save(settings, {opus: 100000});
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'its window typed',
            );
          });

          group(
            'when its agent writes its output, "Auto-compact window for Opus 5.6 set to 100k tokens",',
            () {
              late ChatListRow? row;

              setUpAll(() async {
                await writeLines(path, [
                  claudeCommandOutput(
                    'out-s596-set',
                    'Auto-compact window for Opus 5.6 set to 100k tokens',
                    DateTime.now().toUtc(),
                  ),
                ]);
                await until(
                  () => world.list.rowOf(agent.chatId)?.contextWindow != 600000,
                  what: 'its row to say another window',
                );
                row = world.list.rowOf(agent.chatId);
              });

              test(
                'then its row says 100000, the window its session runs with now.',
                () {
                  expect(row?.contextWindow, 100000);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-none", its turn ended at 40000 tokens, idle, launched while Claude\'s settings saved no window,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              claudeSettings: await claudeSettings(const {}),
            );
            (agent, _) = await claudeChat(
              world,
              session: 's596-none',
              model: opus,
            );
          });

          test(
            'when its row is read, '
            'then it says 40000 against 400000, Claude\'s auto, the window its session runs with.',
            () {
              final row = world.list.rowOf(agent.chatId);

              expect((row?.contextTokens, row?.contextWindow), (40000, 400000));
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-paused", launched while Claude\'s settings saved 600000 for claude-opus-5-6, paused,',
        () {
          late String settings;
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            settings = await claudeSettings({
              'modelSettings': {
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (paused, _) = await claudeChat(
              world,
              session: 's596-paused',
              model: opus,
            );
            await world.pauses.pause(paused.chatId);
          });

          group(
            'when Claude\'s settings save 100000 for claude-opus-5-6, and your message "Look again." resumes it,',
            () {
              late List<String> typed;
              late ChatListRow? row;

              setUpAll(() async {
                await save(settings, {opus: 100000});
                await world.agents.sendToChat(paused.chatId, 'Look again.');
                final resumed = await world.readyResumed(paused);
                await until(
                  () => world.typedInto(resumed.id).isNotEmpty,
                  what: 'your message',
                );
                typed = world.typedInto(resumed.id);
                row = world.list.rowOf(paused.chatId);
              });

              test(
                'then your message alone is typed into its resumed agent: it started with 100000.',
                () {
                  expect(typed, ['Look again.']);
                },
              );

              test('then its row says 100000.', () {
                expect(row?.contextWindow, 100000);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-haiku-5-5, reporting session "s596-haiku", and one on claude-opus-5-6, reporting session "s596-opus", both idle, launched while Claude\'s settings saved 600000 for each,',
        () {
          late String settings;
          late PauseWorld world;
          late AgentView onHaiku;
          late AgentView onOpus;

          setUpAll(() async {
            settings = await claudeSettings({
              'modelSettings': {
                haiku: {'autoCompactWindow': 600000},
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (onHaiku, _) = await claudeChat(
              world,
              session: 's596-haiku',
              model: haiku,
            );
            (onOpus, _) = await claudeChat(
              world,
              session: 's596-opus',
              model: opus,
            );
          });

          group(
            'when Claude\'s settings save 100000 for claude-opus-5-6, and its chat\'s window goes in,',
            () {
              setUpAll(() async {
                await save(settings, {haiku: 600000, opus: 100000});
                await until(
                  () => world.typedInto(onOpus.id).isNotEmpty,
                  what: 'the window typed on claude-opus-5-6',
                );
                await world.agents.recordHeard(onHaiku.chatId);
              });

              test(
                'then nothing is typed into the agent on claude-haiku-5-5, whose window is the same.',
                () {
                  expect(world.typedInto(onHaiku.id), isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-box", idle, launched while Claude\'s settings saved 600000 for claude-opus-5-6, with your words "A draft of mine" in its box, as its screen shows,',
        () {
          late String settings;
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            settings = await claudeSettings({
              'modelSettings': {
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (agent, _) = await claudeChat(
              world,
              session: 's596-box',
              model: opus,
            );
            world.terminals.screens[agent.id] = screenWith('A draft of mine');
          });

          group(
            'when Claude\'s settings save 100000 for claude-opus-5-6, and its window\'s typing finds your words there,',
            () {
              setUpAll(() async {
                await save(settings, {opus: 100000});
                await until(
                  () => windowRefused(world, agent.chatId),
                  what: 'its window held back',
                );
              });

              test(
                'then nothing is typed into its agent: it would join your words.',
                () {
                  expect(world.typedInto(agent.id), isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-panel", idle, launched while Claude\'s settings saved 600000 for claude-opus-5-6, with its /model panel open in its terminal where its box stands,',
        () {
          late String settings;
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            settings = await claudeSettings({
              'modelSettings': {
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (agent, _) = await claudeChat(
              world,
              session: 's596-panel',
              model: opus,
            );
            world.terminals.screens[agent.id] = panelScreen;
          });

          group(
            'when Claude\'s settings save 100000 for claude-opus-5-6, and its window\'s typing finds no box on its screen,',
            () {
              setUpAll(() async {
                await save(settings, {opus: 100000});
                await until(
                  () => windowRefused(world, agent.chatId),
                  what: 'its window held back',
                );
              });

              test(
                'then nothing is typed into its agent: its Enter would take the option under the cursor.',
                () {
                  expect(world.typedInto(agent.id), isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-every", and one on claude-haiku-5-5, reporting session "s596-own", both idle, '
        'and launched while Claude\'s settings saved 200000 for every model and 600000 for claude-haiku-5-5 itself,',
        () {
          late String settings;
          late PauseWorld world;
          late AgentView onOpus;
          late AgentView onHaiku;

          setUpAll(() async {
            settings = await claudeSettings({
              'autoCompactWindow': 200000,
              'modelSettings': {
                haiku: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (onOpus, _) = await claudeChat(
              world,
              session: 's596-every',
              model: opus,
            );
            (onHaiku, _) = await claudeChat(
              world,
              session: 's596-own',
              model: haiku,
            );
          });

          group(
            'when Claude\'s settings save 300000 for every model and 100000 for claude-haiku-5-5, and claude-haiku-5-5\'s window goes in,',
            () {
              late ChatListRow? row;

              setUpAll(() async {
                await save(settings, {haiku: 100000}, every: 300000);
                await until(
                  () => world.typedInto(onHaiku.id).isNotEmpty,
                  what: "claude-haiku-5-5's window typed",
                );
                row = world.list.rowOf(onOpus.chatId);
              });

              test(
                'then nothing is typed into the agent on claude-opus-5-6, whose window isn\'t its own (S596, round 1, 1 A).',
                () {
                  expect(world.typedInto(onOpus.id), isEmpty);
                },
              );

              test(
                'then the row of claude-opus-5-6\'s chat still says 200000, the window its session runs with.',
                () {
                  expect(row?.contextWindow, 200000);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on claude-opus-5-6, reporting session "s596-sent", idle, launched while Claude\'s settings saved 600000 for claude-opus-5-6, whose window held back from your words "A draft of mine" in its box once they saved 100000,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            final settings = await claudeSettings({
              'modelSettings': {
                opus: {'autoCompactWindow': 600000},
              },
            });
            world = await PauseWorld.start(builder, claudeSettings: settings);
            (agent, path) = await claudeChat(
              world,
              session: 's596-sent',
              model: opus,
            );
            world.terminals.screens[agent.id] = screenWith('A draft of mine');
            await save(settings, {opus: 100000});
            await until(
              () => windowRefused(world, agent.chatId),
              what: 'its window held back',
            );
          });

          group(
            'when your words go in, its box is empty again, and the turn they start ends,',
            () {
              setUpAll(() async {
                world.terminals.screens[agent.id] = screenWith('');
                final at = DateTime.now().toUtc();
                await world.status(agent.id, 'working');
                await writeLines(path, [
                  claudePrompt('draft-s596-sent', 'A draft of mine', at),
                  claudeReply(
                    'answer-s596-sent',
                    'Done.',
                    at,
                    tokens: 41000,
                    model: opus,
                  ),
                  claudeTurnEnd('answer-end-s596-sent', at),
                ]);
                await world.status(agent.id, 'idle');
                await until(
                  () => world.typedInto(agent.id).isNotEmpty,
                  what: 'its window typed',
                );
              });

              test(
                'then /autocompact 100000 is typed into its agent, at that rest.',
                () {
                  expect(world.typedInto(agent.id), ['/autocompact 100000']);
                },
              );
            },
          );
        },
      );
    },
  );
}
