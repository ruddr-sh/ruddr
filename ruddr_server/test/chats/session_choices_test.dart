import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePermissionMode, claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

/// A chat keeps what its session last ran with, read at each handover
/// (S48; machine.md, S48's rule and answers): Claude's model and effort
/// from its terminal's status line labels, else its transcript's last
/// reply, its permission mode from its transcript; Codex's from its
/// rollout's last turn context. A choice no source names stays as kept,
/// and the resume passes what the row holds.
void main() {
  withServerpod(
    'A session\'s choices, kept at its handover',
    (builder, _) {
      /// A folder of its own for a chat, gone after the test or group.
      Future<String> workFolder() async {
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        return folder.path;
      }

      /// Launches [request] in [world], reporting [session] at a transcript
      /// of [lines], idle, its last turn ended at [ended]. Returns its agent.
      Future<AgentView> idleChat(
        PauseWorld world,
        LaunchRequest request, {
        required String session,
        required List<String> lines,
        required DateTime ended,
      }) async {
        final agent = await world.agents.launch(request);
        await until(() => world.agents.agents.containsKey(agent.id));
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, lines);
        await world.labelSession(agent.id, sessionId: session, path: path);
        if (request.kind == AgentKind.claude) {
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == ended,
          );
        }
        await world.status(agent.id, 'idle');
        return agent;
      }

      /// Codex's line of a turn's context, [model] at [effort] on [approval].
      String codexTurn(
        String model,
        String effort,
        String approval,
        DateTime at,
      ) => jsonEncode({
        'timestamp': at.toIso8601String(),
        'type': 'turn_context',
        'payload': {
          'cwd': '/work',
          'approval_policy': approval,
          'model': model,
          'effort': effort,
          'summary': 'none',
        },
      });

      final ended = DateTime.now().toUtc().subtract(const Duration(seconds: 5));

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-labels", '
        'its transcript\'s last reply asked for claude-haiku-5-5 at low in permission mode acceptEdits, '
        'and its status line\'s labels since, after /model and /effort, claude-haiku-4-5 at high, paused,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-labels',
              lines: [
                claudePermissionMode('acceptEdits'),
                claudeReply(
                  'reply',
                  'Ready.',
                  ended,
                  tokens: 40000,
                  requestedModel: 'claude-haiku-5-5',
                  effort: 'low',
                ),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            world.terminals.label(agent.id, {
              'ruddr.model': 'claude-haiku-4-5',
              'ruddr.effort': 'high',
            });
            await until(
              () =>
                  world
                      .agents
                      .gateway
                      .terminals[agent.id]
                      ?.labels['ruddr.effort'] ==
                  'high',
            );
            await world.pauses.pause(agent.chatId);
          });

          group('when you resume it,', () {
            late List<String> argv;
            late Chat row;

            setUpAll(() async {
              await world.agents.resume(agent.chatId);
              argv = world.runsOf(agent.chatId).last;
              row = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test(
              'then hc runs Claude on the labels\' claude-haiku-4-5 at high, in permission mode acceptEdits, on its session.',
              () {
                expect(argv.sublist(argv.indexOf('--model')), [
                  '--model',
                  'claude-haiku-4-5',
                  '--effort',
                  'high',
                  '--permission-mode',
                  'acceptEdits',
                  '--resume',
                  'c-labels',
                ]);
              },
            );

            test('then its chat keeps them on disk.', () {
              expect(
                (row.model, row.effort, row.permissionMode, row.launchKept),
                ('claude-haiku-4-5', 'high', 'acceptEdits', true),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-reply", with no status line labels, '
        'as one launched before launch 3, its transcript\'s last reply asked for claude-sonnet-5-5 at medium in permission mode plan, paused,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-reply',
              lines: [
                claudeReply(
                  'first',
                  'Hello.',
                  ended.subtract(const Duration(minutes: 1)),
                  tokens: 30000,
                  requestedModel: 'claude-haiku-5-5',
                  effort: 'low',
                ),
                claudeTurnEnd(
                  'first-end',
                  ended.subtract(const Duration(minutes: 1)),
                ),
                claudePermissionMode('plan'),
                claudeReply(
                  'second',
                  'Ready.',
                  ended,
                  tokens: 40000,
                  model: 'claude-sonnet-5-5',
                  requestedModel: 'claude-sonnet-5-5',
                  effort: 'medium',
                ),
                claudeTurnEnd('second-end', ended),
              ],
              ended: ended,
            );
            await world.pauses.pause(agent.chatId);
          });

          test(
            'when you resume it, '
            'then hc runs Claude on claude-sonnet-5-5 at medium, in permission mode plan, on its session.',
            () async {
              await world.agents.resume(agent.chatId);
              final argv = world.runsOf(agent.chatId).last;

              expect(argv.sublist(argv.indexOf('--model')), [
                '--model',
                'claude-sonnet-5-5',
                '--effort',
                'medium',
                '--permission-mode',
                'plan',
                '--resume',
                'c-reply',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-none", '
        'whose transcript names no model, effort or permission mode, and no status line labels, paused,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-none',
              lines: [
                claudePrompt('ask', 'Hello', ended),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            await world.pauses.pause(agent.chatId);
          });

          test(
            'when you resume it, '
            'then hc runs Claude with its launch\'s --model haiku --effort low on its session.',
            () async {
              await world.agents.resume(agent.chatId);
              final argv = world.runsOf(agent.chatId).last;

              expect(argv.sublist(argv.indexOf('--model')), [
                '--model',
                'haiku',
                '--effort',
                'low',
                '--resume',
                'c-none',
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat launched with -m gpt-6 at effort low, reporting thread "c-codex", '
        'whose rollout\'s turns ran gpt-6 at low on never, then gpt-6-luna at high on on-request, paused,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: await workFolder(),
                model: 'gpt-6',
                effort: 'low',
              ),
              session: 'c-codex',
              lines: [
                codexTurn(
                  'gpt-6',
                  'low',
                  'never',
                  ended.subtract(const Duration(minutes: 1)),
                ),
                codexTurn('gpt-6-luna', 'high', 'on-request', ended),
              ],
              ended: ended,
            );
            await world.pauses.pause(agent.chatId);
          });

          test(
            'when you resume it, '
            'then hc runs Codex on gpt-6-luna at high, on on-request, on its thread in its folder.',
            () async {
              await world.agents.resume(agent.chatId);
              final argv = world.runsOf(agent.chatId).last;

              expect(argv.sublist(argv.indexOf('-m')), [
                '-m',
                'gpt-6-luna',
                '-c',
                'model_reasoning_effort=high',
                '-a',
                'on-request',
                '-C',
                world.chatOf(agent.chatId).cwd,
                'resume',
                'c-codex',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-wsl", '
        'its transcript\'s last reply asked for claude-haiku-4-5 at high, '
        'paused on its own as the server started again on an hc that ran nothing, as after WSL restarts,',
        () {
          late PauseWorld after;
          late AgentView agent;

          setUpAll(() async {
            final before = await PauseWorld.start(builder);
            agent = await idleChat(
              before,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-wsl',
              lines: [
                claudeReply(
                  'reply',
                  'Ready.',
                  ended,
                  tokens: 40000,
                  model: 'claude-haiku-4-5-20251001',
                  requestedModel: 'claude-haiku-4-5',
                  effort: 'high',
                ),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            await before.close();
            before.terminals.records.clear();
            before.core.terminals = [];
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.stateOf(agent.chatId).pausedAt != null);
          });

          test(
            'when you resume it, '
            'then hc runs Claude on claude-haiku-4-5 at high on its session.',
            () async {
              await after.agents.resume(agent.chatId);
              final argv = after.runsOf(agent.chatId).last;

              expect(argv.sublist(argv.indexOf('--model')), [
                '--model',
                'claude-haiku-4-5',
                '--effort',
                'high',
                '--resume',
                'c-wsl',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-restart", '
        'its transcript\'s last reply asked for claude-haiku-4-5 at high, '
        'paused on its own as the server started again on an hc that kept its terminal finished for the reason stopped_by_restart, as after WSL restarts,',
        () {
          late PauseWorld after;
          late AgentView agent;

          setUpAll(() async {
            final before = await PauseWorld.start(builder);
            agent = await idleChat(
              before,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-restart',
              lines: [
                claudeReply(
                  'reply',
                  'Ready.',
                  ended,
                  tokens: 40000,
                  model: 'claude-haiku-4-5-20251001',
                  requestedModel: 'claude-haiku-4-5',
                  effort: 'high',
                ),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            await before.close();
            before.terminals.finishedAway(
              agent.id,
              reason: 'stopped_by_restart',
            );
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() {
              final state = after.stateOf(agent.chatId);
              return state.pausedAt != null || state.endedAt != null;
            });
          });

          test(
            'when you resume it, '
            'then hc runs Claude on claude-haiku-4-5 at high on its session.',
            () async {
              await after.agents.resume(agent.chatId);
              final argv = after.runsOf(agent.chatId).last;

              expect(argv.sublist(argv.indexOf('--model')), [
                '--model',
                'claude-haiku-4-5',
                '--effort',
                'high',
                '--resume',
                'c-restart',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
