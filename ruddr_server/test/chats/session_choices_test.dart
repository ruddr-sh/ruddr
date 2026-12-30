import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePermissionMode, claudePrompt, claudeReply, claudeTurnEnd;
import 'support/held_sessions.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart' show listing;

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
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == ended,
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
            await hcHolds(
              world.agents.gateway,
              address: agent.id,
              shows: (terminal) => terminal.labels['ruddr.effort'] == 'high',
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
        'Given a Claude chat its row keeps in plan mode, resumed so, then cleared to session "c-long", whose transcript names acceptEdits at its start alone, 10 MiB of replies before its end, and paused,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String? kept;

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
              session: 'c-plan',
              lines: [
                claudePermissionMode('plan'),
                claudeReply(
                  'planned',
                  'Planned.',
                  ended.subtract(const Duration(minutes: 1)),
                  tokens: 30000,
                  requestedModel: 'claude-haiku-5-5',
                  effort: 'low',
                ),
                claudeTurnEnd(
                  'planned-end',
                  ended.subtract(const Duration(minutes: 1)),
                ),
              ],
              ended: ended.subtract(const Duration(minutes: 1)),
            );
            await world.pauses.pause(agent.chatId);
            kept = world.agents.chat(agent.chatId)!.permissionMode;
            final back = await world.agents.resume(agent.chatId);
            final path = '${(await scratchFolder()).path}/c-long.jsonl';
            await writeLines(path, [
              claudePermissionMode('acceptEdits'),
              for (var n = 0; n < 160; n++)
                claudeReply(
                  'long-$n',
                  'tide ' * (64 * 1024 ~/ 5),
                  ended,
                  tokens: 40000,
                  requestedModel: 'claude-haiku-5-5',
                  effort: 'low',
                ),
              claudeTurnEnd('long-end', ended),
            ]);
            await world.labelSession(
              back.id,
              sessionId: 'c-long',
              path: path,
              source: 'clear',
              at: ended,
            );
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == ended,
            );
            await world.status(back.id, 'idle');
            await world.pauses.pause(agent.chatId);
          });

          test(
            'when you resume it, '
            'then hc runs Claude in the plan mode its row keeps, its transcript\'s start never read (S840).',
            () async {
              await world.agents.resume(agent.chatId);
              final argv = world.runsOf(agent.chatId).last;

              expect(
                (kept, argv.sublist(argv.indexOf('--model')).join(' ')),
                (
                  'plan',
                  '--model claude-haiku-5-5 --effort low --permission-mode plan --resume c-long',
                ),
              );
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
        'and paused on its own as the server started again on an hc that ran nothing, as after WSL restarts, '
        'and its read of that reply taking until you resume it,',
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
            final resumed = Completer<void>();
            addTearDown(() {
              if (!resumed.isCompleted) resumed.complete();
            });
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              waitForCore: false,
              launchReadWait: () => resumed.future,
            );
            _onResume(after, agent.chatId, resumed);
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
        'and paused on its own as the server started again on an hc that kept its terminal finished for the reason stopped_by_restart, as after WSL restarts, '
        'and its read of that reply taking until you resume it,',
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
            final resumed = Completer<void>();
            addTearDown(() {
              if (!resumed.isCompleted) resumed.complete();
            });
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              waitForCore: false,
              launchReadWait: () => resumed.future,
            );
            _onResume(after, agent.chatId, resumed);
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

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-stop", '
        'and its status line\'s labels since, after /model and /effort, claude-haiku-4-5 at high, '
        'and its row\'s write of them landing only as the server is all but stopped,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final writes = HeldSessions(builder);
            addTearDown(writes.release);
            world = await PauseWorld.start(builder, agentSessions: writes.call);
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-stop',
              lines: [
                claudeReply('reply', 'Ready.', ended, tokens: 40000),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            writes.hold(
              picks: () => world.agents.chat(agent.chatId)?.effort == 'high',
            );
            world.terminals.label(agent.id, {
              'ruddr.model': 'claude-haiku-4-5',
              'ruddr.effort': 'high',
            });
            await writes.held;
            // It lands once the server's fleet has ended, the last of what
            // its stop ends.
            final fleet = world.agents.watchFleet().listen(
              null,
              onDone: writes.release,
            );
            addTearDown(fleet.cancel);
          });

          test(
            'when the server stops, '
            'then its row names claude-haiku-4-5 at high as its stop ends.',
            () async {
              await world.close();
              final stored = await Chat.db.findById(
                builder.build(),
                agent.chatId,
              );

              expect(
                (stored?.model, stored?.effort),
                ('claude-haiku-4-5', 'high'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat launched with --model haiku --effort low, reporting session "c-order", '
        'and its status line\'s labels since claude-haiku-4-5 at high, its row\'s write of them slow, '
        'and at medium after that,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final writes = HeldSessions(builder);
            addTearDown(writes.release);
            world = await PauseWorld.start(builder, agentSessions: writes.call);
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'haiku',
                effort: 'low',
              ),
              session: 'c-order',
              lines: [
                claudeReply('reply', 'Ready.', ended, tokens: 40000),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            writes.hold(
              picks: () => world.agents.chat(agent.chatId)?.effort == 'high',
            );
            world.terminals.label(agent.id, {
              'ruddr.model': 'claude-haiku-4-5',
              'ruddr.effort': 'high',
            });
            await writes.held;
            world.terminals.label(agent.id, {'ruddr.effort': 'medium'});
            // Every write asked of it but the slow one is over.
            await until(
              () =>
                  world.agents.chat(agent.chatId)?.effort == 'medium' &&
                  writes.running == 1,
            );
            // The slow one lands once the server's fleet has ended, the
            // last of what its stop ends.
            final fleet = world.agents.watchFleet().listen(
              null,
              onDone: writes.release,
            );
            addTearDown(fleet.cancel);
          });

          test(
            'when the server stops, '
            'then its row names claude-haiku-4-5 at medium as its stop ends.',
            () async {
              await world.close();
              final stored = await Chat.db.findById(
                builder.build(),
                agent.chatId,
              );

              expect(
                (stored?.model, stored?.effort),
                ('claude-haiku-4-5', 'medium'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat launched on Haiku at low, as the server\'s list names its models, reporting session "c-pick", '
        'and its status line\'s labels since claude-haiku-4-5 at high, its row\'s write of them slow, '
        'and paused,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late HeldSessions writes;

          setUpAll(() async {
            writes = HeldSessions(builder);
            addTearDown(writes.release);
            world = await PauseWorld.start(
              builder,
              agentSessions: writes.call,
              models: await listing(
                'claude:\n  models:\n    Haiku: claude-haiku-4-5\n    Opus: claude-opus-4-5\n'
                '  efforts: [low, medium, high]\n',
              ),
            );
            agent = await idleChat(
              world,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await workFolder(),
                model: 'Haiku',
                effort: 'low',
              ),
              session: 'c-pick',
              lines: [
                claudeReply('reply', 'Ready.', ended, tokens: 40000),
                claudeTurnEnd('end', ended),
              ],
              ended: ended,
            );
            writes.hold(
              picks: () => world.agents.chat(agent.chatId)?.effort == 'high',
            );
            world.terminals.label(agent.id, {
              'ruddr.model': 'claude-haiku-4-5',
              'ruddr.effort': 'high',
            });
            await writes.held;
            await world.pauses.pause(agent.chatId);
          });

          test(
            'when you pick Opus at medium and resume it, and the server stops, the slow write landing as its stop ends, '
            'then its row names claude-opus-4-5 at medium, what its session resumed on.',
            () async {
              await world.agents.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'medium',
              );
              await world.agents.resume(agent.chatId);
              final fleet = world.agents.watchFleet().listen(
                null,
                onDone: writes.release,
              );
              addTearDown(fleet.cancel);
              await world.close();
              final stored = await Chat.db.findById(
                builder.build(),
                agent.chatId,
              );

              expect(
                (stored?.model, stored?.effort),
                ('claude-opus-4-5', 'medium'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Completes [resumed] once chat [chatId]'s record in [world] takes your
/// resume, before its launch runs.
void _onResume(PauseWorld world, int chatId, Completer<void> resumed) {
  final moves = world.agents.moved.listen((event) {
    if (event.chatId == chatId &&
        event.move is m.Resume &&
        !resumed.isCompleted) {
      resumed.complete();
    }
  });
  addTearDown(moves.cancel);
}
