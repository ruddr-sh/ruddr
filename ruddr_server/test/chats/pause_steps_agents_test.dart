import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart'
    show grokCall, grokReply, grokTurn, grokUser;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        codexCommandCall,
        codexCommandOutput,
        codexNote,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import 'support/pull_world.dart';
import 'support/relaunch_fixtures.dart' show antigravityStep;

/// Where a Codex, a Grok and an Antigravity stand as Pause all is pulled
/// (S699; other-agents.md, part 4), as pause_steps_test has Claude's: each
/// stops at the end of its step, a minute after the pull at the latest, and
/// one line tells it, back, where it was paused. Codex's screen tells its
/// messages, Grok's words to hc each of its steps; nothing known tells
/// Antigravity's messages, so with no command running it stops at once, and
/// writes what it was writing again.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);
  final backAt = DateTime.utc(2026, 12, 24, 20, 5);

  const inItsTurn =
      'You were paused at 18:42, ending your turn: continue where you '
      'stopped.';
  const withItsCommand =
      'You were paused at 18:43, ending your turn and the command you had '
      'running, `sleep 600`: run again what was in flight, then continue '
      'where you stopped.';

  /// Codex's screen as it thinks: its working row stands.
  const codexThinks = '• Weighing the ask (7s • esc to interrupt)\n';

  /// Codex's screen as it writes: that row is gone.
  const codexWrites = '• The parser reads each line\n';

  withServerpod(
    'A pause at a step of each agent',
    (builder, _) {
      late PullWorld world;

      setUp(() async => world = await PullWorld.start(builder, at: startedAt));

      group(
        'Given a Codex chat running `sleep 600` in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-codex-command',
              kind: AgentKind.codex,
              lines: [
                codexPrompt('u1', 'Check the parser.', startedAt),
                codexCommandCall('c1', 'sleep 600', startedAt),
              ],
              screen: codexThinks,
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when that command runs still, '
            'then it isn\'t stopped.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its output comes and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:42 in its turn.',
            () async {
              await world.writes(agent, [
                codexCommandOutput('c1', 'Exit code: 0', pulledAt),
              ]);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [inItsTurn]);
            },
          );

          test(
            'when its minute is over and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43, and `sleep 600` with it.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [withItsCommand]);
            },
          );
        },
      );

      group(
        'Given a Codex chat writing a message in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-codex-writing',
              kind: AgentKind.codex,
              lines: [codexPrompt('u1', 'Check the parser.', startedAt)],
              screen: codexWrites,
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when it writes still, '
            'then it isn\'t stopped.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its message is whole and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:42 in its turn.',
            () async {
              await world.writes(agent, [
                codexNote('n1', 'The parser reads each line.', pulledAt),
              ]);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [inItsTurn]);
            },
          );
        },
      );

      test(
        'Given a Codex chat thinking in its turn, '
        'when Pause all is pulled at 18:42 and Resume all brings it back, at rest, '
        'then one line tells it that it was paused at 18:42 in its turn.',
        () async {
          final agent = await world.inTurn(
            's699-codex-thinking',
            kind: AgentKind.codex,
            lines: [codexPrompt('u1', 'Check the parser.', startedAt)],
            screen: codexThinks,
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final told = await world.toldBack(agent, count: 1);

          expect(told, [inItsTurn]);
        },
      );

      test(
        'Given a Codex chat at rest, '
        'when Pause all is pulled at 18:42 and then Resume all, '
        'then it reads at rest without another process or a pause line.',
        () async {
          final agent = await world.atRest(
            's699-codex-rest',
            kind: AgentKind.codex,
            lines: [
              codexPrompt('u1', 'Check the parser.', startedAt),
              codexReply('r1', 'It reads each line.', startedAt),
              codexTurnEnd(startedAt),
            ],
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final row = await world.rowOf(agent, (row) => row.asleep == true);
          final runs = await world.runsInTime(agent);
          final lines = await world.pauseLinesOf(agent);

          expect((row.asleep, runs, lines.length), (true, 1, 0));
        },
      );

      group(
        'Given a Grok chat whose words are "Sleep 600", the command it runs in its turn, as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-grok-command',
              kind: AgentKind.grok,
              lines: [
                grokUser('s699-grok-command', 0, 'Check it.', startedAt),
              ],
              words: 'Sleep 600',
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when its words are "Thinking" next and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:42 in its turn, no command with it.',
            () async {
              await world.writes(agent, [
                grokCall('s699-grok-command', 1, 'shellToolCall', {
                  'command': 'sleep 600',
                }, pulledAt),
              ]);
              await world.says(agent, 'Thinking');
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [inItsTurn]);
            },
          );

          test(
            'when its minute cuts that command, its store holding it as its newest step, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43, and `sleep 600` with it.',
            () async {
              await world.writes(agent, [
                grokCall('s699-grok-command', 1, 'shellToolCall', {
                  'command': 'sleep 600',
                }, pulledAt),
              ]);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [withItsCommand]);
            },
          );
        },
      );

      group(
        'Given a Grok chat whose words are "Responding" in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-grok-writing',
              kind: AgentKind.grok,
              lines: [grokUser('s699-grok-writing', 0, 'Check it.', startedAt)],
              words: 'Responding',
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when it writes still, '
            'then it isn\'t stopped.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its words are "Waiting for response…" next, and its message comes to its store after them, '
            'then it\'s paused there, before its minute.',
            () async {
              // The pause has read that it writes by then.
              await world.stopped(agent);
              await world.says(agent, 'Waiting for response…');
              await world.writes(agent, [
                grokReply('s699-grok-writing', 1, 'It reads.', pulledAt),
              ]);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), pulledAt);
            },
          );
        },
      );

      test(
        'Given a Grok chat at rest, '
        'when Pause all is pulled at 18:42 and then Resume all, '
        'then it reads at rest without another process or a pause line.',
        () async {
          final agent = await world.atRest(
            's699-grok-rest',
            kind: AgentKind.grok,
            lines: [
              grokUser('s699-grok-rest', 0, 'Check it.', startedAt),
              grokReply('s699-grok-rest', 1, 'It reads.', startedAt),
              grokTurn('s699-grok-rest', 1, startedAt),
            ],
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final row = await world.rowOf(agent, (row) => row.asleep == true);
          final runs = await world.runsInTime(agent);
          final lines = await world.pauseLinesOf(agent);

          expect((row.asleep, runs, lines.length), (true, 1, 0));
        },
      );

      group(
        'Given an Antigravity chat running `sleep 600` in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-agy-command',
              kind: AgentKind.antigravity,
              lines: [
                antigravityStep(
                  0,
                  'USER_INPUT',
                  startedAt,
                  content: 'Check it.',
                ),
                jsonEncode({
                  'step_index': 1,
                  'source': 'MODEL',
                  'type': 'PLANNER_RESPONSE',
                  'status': 'DONE',
                  'created_at': '2026-12-24T18:40:00Z',
                  'model': 'gemini-3.8-flash-low',
                  'tool_calls': [
                    {
                      'name': 'run_command',
                      'args': {
                        'CommandLine': 'sleep 600',
                        'WaitMsBeforeAsync': 5000,
                      },
                    },
                  ],
                }),
              ],
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when that command runs still, '
            'then it isn\'t stopped.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its minute is over and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43, and `sleep 600` with it.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [withItsCommand]);
            },
          );
        },
      );

      test(
        'Given an Antigravity chat in its turn with no command running, '
        'when Pause all is pulled at 18:42 and Resume all brings it back, at rest, '
        'then one line tells it that it was paused at 18:42 in its turn.',
        () async {
          final agent = await world.inTurn(
            's699-agy-thinking',
            kind: AgentKind.antigravity,
            lines: [
              antigravityStep(
                0,
                'USER_INPUT',
                startedAt,
                content: 'Check it.',
              ),
            ],
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final told = await world.toldBack(agent, count: 1);

          expect(told, [inItsTurn]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
