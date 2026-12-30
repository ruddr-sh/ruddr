import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokUser;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeCommandCall,
        claudeCommandEnded,
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        codexCommandCall,
        codexPrompt;
import 'support/pull_world.dart';
import 'support/relaunch_fixtures.dart' show antigravityStep;

/// Ruddr's server restarts while Pause all pauses, as an install of a new
/// version does (S768; shell.md, A handbrake, not a button): the minute is
/// the pull's, whatever the server does meanwhile, so each agent stops at
/// the end of its step still, and at that minute at the latest. A pause with
/// no restart in it is pause_steps_test's, and this PC's restart
/// machine_restart_lift_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final restartedAt = DateTime.utc(2026, 12, 24, 18, 42, 10);
  final againAt = DateTime.utc(2026, 12, 24, 18, 42, 20);
  final stepOverAt = DateTime.utc(2026, 12, 24, 18, 42, 30);
  final secondBefore = DateTime.utc(2026, 12, 24, 18, 42, 59);
  final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);
  final lateAt = DateTime.utc(2026, 12, 24, 18, 44);

  /// Claude's screen as it runs a command, the same as while it thinks.
  const working = '❯ Check the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n';

  /// Claude's screen as it writes a message: its working row is gone.
  const writing = '❯ Check the parser.\n\n● The parser reads each line\n';

  /// Codex's screen as it runs a command, the same as while it thinks.
  const codexWorking = '• Weighing the ask (7s • esc to interrupt)\n';

  withServerpod(
    'A server that restarts midway in a pause',
    (builder, _) {
      late PullWorld world;

      setUp(() async => world = await PullWorld.start(builder, at: startedAt));

      group(
        'Given a Claude chat running `sleep 600` in its turn, pausing for Pause all since 18:42, the server restarted at 18:42:10,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's768-command',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              screen: working,
            );
            await world.pullAt(pulledAt);
            await world.restart(at: restartedAt);
          });

          test(
            'when it\'s 18:42:59, the command running still, '
            'then it isn\'t stopped.',
            () async {
              world.moveTo(secondBefore);
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its minute is over, the command running still, '
            'then it\'s paused at 18:43.',
            () async {
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), minuteAt);
            },
          );

          test(
            'when that command\'s result comes at 18:42:30, '
            'then it\'s paused there.',
            () async {
              await world.stopped(agent);
              world.moveTo(stepOverAt);
              await world.writes(agent, [
                claudeCommandEnded('c1', '', stepOverAt),
              ]);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), stepOverAt);
            },
          );

          test(
            'when the server restarts again at 18:42:20 and it\'s 18:42:59, '
            'then it isn\'t stopped.',
            () async {
              await world.restart(at: againAt);
              world.moveTo(secondBefore);
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when the server restarts again at 18:42:20 and its minute is over, '
            'then it\'s paused at 18:43.',
            () async {
              await world.restart(at: againAt);
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), minuteAt);
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn, pausing for Pause all since 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's768-away',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              screen: working,
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when the server stops and is back at 18:44, its minute over meanwhile, '
            'then it\'s paused as the server is back.',
            () async {
              await world.restart(at: lateAt);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), lateAt);
            },
          );

          test(
            'when that command\'s result comes while the server is stopped, back at 18:42:10, '
            'then it\'s paused as the server is back.',
            () async {
              await world.restart(
                at: restartedAt,
                last: {
                  agent: [claudeCommandEnded('c1', '', pulledAt)],
                },
              );
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), restartedAt);
            },
          );
        },
      );

      group(
        'Given a Claude chat writing a message in its turn, pausing for Pause all since 18:42, the server restarted at 18:42:10,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's768-writing',
              lines: [claudePrompt('u1', 'Check the parser.', startedAt)],
              screen: writing,
            );
            await world.pullAt(pulledAt);
            await world.restart(at: restartedAt);
          });

          test(
            'when it\'s 18:42:59, the message not whole yet, '
            'then it isn\'t stopped.',
            () async {
              world.moveTo(secondBefore);
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its message is whole at 18:42:30, '
            'then it\'s paused there.',
            () async {
              await world.stopped(agent);
              world.moveTo(stepOverAt);
              await world.writes(agent, [
                claudeReply(
                  'r1',
                  'The parser reads each line.',
                  stepOverAt,
                  tokens: 40000,
                ),
              ]);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), stepOverAt);
            },
          );

          test(
            'when its minute is over, the message not whole yet, '
            'then it\'s paused at 18:43.',
            () async {
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), minuteAt);
            },
          );
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens running `sleep 600` in its turn, pausing for Pause all since 18:42, compacting large contexts first, the server restarted at 18:42:10,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's768-compacts',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeReply('r1', 'I\'ll wait.', startedAt, tokens: 160000),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              screen: working,
            );
            await world.pullAt(pulledAt, compactFirst: true);
            await world.restart(at: restartedAt);
          });

          test(
            'when it\'s 18:42:59, the command running still, '
            'then it isn\'t stopped, nor its stop key pressed.',
            () async {
              world.moveTo(secondBefore);
              final isStopped = await world.stopped(agent);
              final pressed = await world.stopKeysInTime(agent);

              expect([isStopped, pressed], [false, 0]);
            },
          );

          test(
            'when its minute stops it there, '
            'then it compacts.',
            () async {
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.turnStops(
                agent,
                lines: [
                  claudeCommandEnded('c1', 'Stopped.', minuteAt),
                  claudeInterrupt('i1', minuteAt),
                ],
              );
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );

          test(
            'when that command\'s result comes at 18:42:30, and its turn stops there, '
            'then it compacts.',
            () async {
              await world.stopped(agent);
              world.moveTo(stepOverAt);
              await world.writes(agent, [
                claudeCommandEnded('c1', '', stepOverAt),
              ]);
              await world.turnStops(
                agent,
                lines: [claudeInterrupt('i1', stepOverAt)],
              );
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );
        },
      );

      test(
        'Given a Claude chat at 160,000 tokens running `sleep 600` in its turn, pausing for Pause all since 18:42, compacting large contexts first, '
        'when the server stops and is back at 18:44, its minute over meanwhile, and its turn stops there, '
        'then it compacts.',
        () async {
          final agent = await world.inTurn(
            's768-compacts-away',
            lines: [
              claudePrompt('u1', 'Check the parser.', startedAt),
              claudeReply('r1', 'I\'ll wait.', startedAt, tokens: 160000),
              claudeCommandCall('c1', 'sleep 600', startedAt),
            ],
            screen: working,
          );
          await world.pullAt(pulledAt, compactFirst: true);

          await world.restart(at: lateAt);
          await world.turnStops(
            agent,
            lines: [
              claudeCommandEnded('c1', 'Stopped.', lateAt),
              claudeInterrupt('i1', lateAt),
            ],
          );
          final told = await world.told(agent, count: 1);

          expect(told, ['/compact']);
        },
      );

      test(
        'Given a Claude chat at 160,000 tokens running `sleep 600` in its turn, pausing for Pause all since 18:42, compacting large contexts first, '
        'when the server stops and is back at 18:44, its minute over meanwhile, hc\'s word in before the chats\' rows, and its turn stops there, '
        'then it compacts.',
        () async {
          final agent = await world.inTurn(
            's768-compacts-before-rows',
            lines: [
              claudePrompt('u1', 'Check the parser.', startedAt),
              claudeReply('r1', 'I\'ll wait.', startedAt, tokens: 160000),
              claudeCommandCall('c1', 'sleep 600', startedAt),
            ],
            screen: working,
          );
          await world.pullAt(pulledAt, compactFirst: true);

          await world.restart(at: lateAt, rowsAfterHc: true);
          await world.turnStops(
            agent,
            lines: [
              claudeCommandEnded('c1', 'Stopped.', lateAt),
              claudeInterrupt('i1', lateAt),
            ],
          );
          final told = await world.told(agent, count: 1);

          expect(told, ['/compact']);
        },
      );

      test(
        'Given a Codex chat running `sleep 600` in its turn, pausing for Pause all since 18:42, '
        'when the server restarts at 18:42:10 and it\'s 18:42:59, the command running still, '
        'then it isn\'t stopped.',
        () async {
          final agent = await world.inTurn(
            's768-codex',
            kind: AgentKind.codex,
            lines: [
              codexPrompt('u1', 'Check the parser.', startedAt),
              codexCommandCall('c1', 'sleep 600', startedAt),
            ],
            screen: codexWorking,
          );
          await world.pullAt(pulledAt);

          await world.restart(at: restartedAt);
          world.moveTo(secondBefore);
          final isStopped = await world.stopped(agent);

          expect(isStopped, false);
        },
      );

      test(
        'Given a Grok chat whose words are "Sleep 600", the command it runs in its turn, pausing for Pause all since 18:42, '
        'when the server restarts at 18:42:10 and it\'s 18:42:59, the command running still, '
        'then it isn\'t stopped.',
        () async {
          final agent = await world.inTurn(
            's768-grok',
            kind: AgentKind.grok,
            lines: [grokUser('s768-grok', 0, 'Check it.', startedAt)],
            words: 'Sleep 600',
          );
          await world.pullAt(pulledAt);

          await world.restart(at: restartedAt);
          world.moveTo(secondBefore);
          final isStopped = await world.stopped(agent);

          expect(isStopped, false);
        },
      );

      test(
        'Given an Antigravity chat running `sleep 600` in its turn, pausing for Pause all since 18:42, '
        'when the server restarts at 18:42:10 and it\'s 18:42:59, the command running still, '
        'then it isn\'t stopped.',
        () async {
          final agent = await world.inTurn(
            's768-agy',
            kind: AgentKind.antigravity,
            lines: [
              antigravityStep(0, 'USER_INPUT', startedAt, content: 'Check it.'),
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

          await world.restart(at: restartedAt);
          world.moveTo(secondBefore);
          final isStopped = await world.stopped(agent);

          expect(isStopped, false);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
