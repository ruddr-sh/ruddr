import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart';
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
/// messages, Grok's words to hc each of its steps, and Antigravity's screen its
/// messages, as S732's probe saw them.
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
      'running, `sleep 600`: look at what it had done before you run it '
      'again, then continue where you stopped.';

  /// Codex's screen as it thinks: its working row stands.
  const codexThinks = '• Weighing the ask (7s • esc to interrupt)\n';

  /// Codex's screen as it writes: that row is gone.
  const codexWrites = '• The parser reads each line\n';

  /// Antigravity's screens (S732's probe, on 1.6.4): its call's row as it
  /// runs, its words above the row it works under as it writes, and what it
  /// thinks of on that row as it thinks.
  const agyRuns =
      '> Check it.\n\n● Running (sleep 600) (ctrl+o to expand)\n'
      '⡿ Running command... 2s\n────\n>\n────\n';
  const agyWrites =
      '> Describe a small harbor.\n\n  The harbor sits in\n'
      '⣷ Generating...\n└ Tip: Use /settings.\n────\n>\n────\n';
  const agyThinks =
      '> Check it.\n⣷ Weighing the ask against the files at hand\n'
      '────\n>\n────\n';
  const agyWaits =
      '● Running (sleep 600) (ctrl+o to expand)\n\n'
      '  Waiting for the command to finish.\n────\n>\n────\n'
      '  ● [02:50:59] sleep 600 running\n';

  /// Your message to Antigravity, its conversation's first step.
  String asks(String text) =>
      antigravityStep(0, 'USER_INPUT', startedAt, content: text);

  /// Antigravity's reply [text], its step [index], which ends its turn.
  String says(int index, String text, DateTime at) => antigravityStep(
    index,
    'PLANNER_RESPONSE',
    at,
    content: text,
    model: 'gemini-4-hydrogen-low',
  );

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
        'Given an Antigravity chat running `sleep 600` in its turn,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's732-agy-command',
              kind: AgentKind.antigravity,
              lines: [
                asks('Check it.'),
                antigravityRuns(1, 'sleep 600', startedAt),
              ],
              screen: agyRuns,
            );
          });

          test(
            'when Pause all is pulled at 18:42 while the command runs, '
            'then it isn\'t stopped.',
            () async {
              await world.pullAt(pulledAt);
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when Pause all is pulled at 18:42 and its result comes and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:42 in its turn.',
            () async {
              await world.pullAt(pulledAt);
              await world.writes(agent, [antigravityResult(2, pulledAt)]);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [inItsTurn]);
            },
          );

          test(
            'when Pause all is pulled at 18:42 and its minute is over, agy writing that command canceled as its terminal ends, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43, and `sleep 600` with it.',
            () async {
              await world.pullAt(pulledAt);
              world
                ..writesAsItEnds(agent, [antigravityCutResult(2, minuteAt)])
                ..moveTo(minuteAt);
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
        'Given an Antigravity chat between two calls after `sleep 600` finished, '
        'when you pause that chat alone at 18:42 and resume it, '
        'then its resume line names only the turn it was paused in at 18:42.',
        () async {
          final agent = await world.inTurn(
            's732-agy-between-calls',
            kind: AgentKind.antigravity,
            lines: [
              asks('Check it.'),
              antigravityRuns(1, 'sleep 600', startedAt),
              antigravityResult(2, startedAt),
            ],
            screen:
                '> Check it.\n\n● Ran (sleep 600) (ctrl+o to expand)\n'
                '⣷ Choosing the next check\n────\n>\n────\n',
          );

          world.moveTo(pulledAt);
          await world.pause(agent);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resume(agent);
          final told = await world.toldBack(agent, count: 1);

          expect(told, [inItsTurn]);
        },
      );

      test(
        'Given an Antigravity chat that ended its turn waiting for `sleep 600`, which runs on as a task past its call\'s wait, '
        'when Pause all is pulled at 18:42 and Resume all brings it back, at rest, '
        'then one line tells it that `sleep 600` ended with it at 18:42.',
        () async {
          final agent = await world.atRest(
            's732-agy-task',
            kind: AgentKind.antigravity,
            lines: [
              asks('Check it.'),
              antigravityRuns(1, 'sleep 600', startedAt),
              antigravityGoesOn(2, 'sleep 600', startedAt, task: 'c1/task-2'),
              says(3, 'Waiting for the command to finish.', startedAt),
            ],
            leftRunning: 1,
          );
          await world.shows(agent, agyWaits);
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final told = await world.toldBack(agent, count: 1);

          expect(told, [
            'You were paused at 18:42, ending the command you had '
                'running, `sleep 600`: look at what it had done before you '
                'run it again, and go on from there.',
          ]);
        },
      );

      group(
        'Given an Antigravity chat writing a message in its turn,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's732-agy-writing',
              kind: AgentKind.antigravity,
              lines: [asks('Describe a small harbor.')],
              screen: agyWrites,
            );
          });

          test(
            'when Pause all is pulled at 18:42 while it writes, '
            'then it isn\'t stopped.',
            () async {
              await world.pullAt(pulledAt);
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when Pause all is pulled at 18:42 and its message is whole, the reply its turn ends in, and then Resume all is pulled, '
            'then it isn\'t started again, with nothing to go on with.',
            () async {
              await world.pullAt(pulledAt);
              await world.writes(agent, [
                says(1, 'The harbor sits inside a crescent.', pulledAt),
              ]);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final runs = await world.runsInTime(agent);

              expect(runs, 1);
            },
          );

          test(
            'when Pause all is pulled at 18:42 and its minute is over, agy writing the half it had as its terminal ends, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43 in its turn.',
            () async {
              await world.pullAt(pulledAt);
              world
                ..writesAsItEnds(agent, [
                  antigravityCutStep(1, minuteAt, words: 'The harbor sits in'),
                ])
                ..moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [
                'You were paused at 18:43, ending your turn: continue where '
                    'you stopped.',
              ]);
            },
          );
        },
      );

      test(
        'Given an Antigravity chat waiting for its model\'s first word on your message of two paragraphs, '
        'when Pause all is pulled at 18:42, '
        'then it\'s stopped at once.',
        () async {
          final agent = await world.inTurn(
            's732-agy-paragraphs',
            kind: AgentKind.antigravity,
            lines: [asks('Take the harbor.\n\nDescribe it.')],
            screen:
                '> Take the harbor.\n\n  Describe it.\n⣷ Generating...\n'
                '────\n>\n────\n',
          );
          await world.pullAt(pulledAt);
          final isStopped = await world.stopped(agent);

          expect(isStopped, true);
        },
      );

      test(
        'Given an Antigravity chat thinking in its turn, '
        'when Pause all is pulled at 18:42, agy writing a step with no words as its terminal ends, and Resume all brings it back, at rest, '
        'then one line tells it that it was paused at 18:42 in its turn.',
        () async {
          final agent = await world.inTurn(
            's732-agy-thinking',
            kind: AgentKind.antigravity,
            lines: [asks('Check it.')],
            screen: agyThinks,
          );
          world.writesAsItEnds(agent, [
            antigravityCutStep(1, pulledAt, words: null),
          ]);
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final told = await world.toldBack(agent, count: 1);

          expect(told, [inItsTurn]);
        },
      );

      test(
        'Given an Antigravity chat at rest since your Esc stopped its message half written, '
        'when Pause all is pulled at 18:42 and then Resume all, '
        'then it isn\'t started again.',
        () async {
          final agent = await world.inTurn(
            's732-agy-stopped',
            kind: AgentKind.antigravity,
            lines: [asks('Describe a small harbor.')],
            screen: agyWrites,
          );
          await world.interrupted(agent, [
            antigravityCutStep(1, startedAt, words: 'The harbor sits in'),
          ]);
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final runs = await world.runsInTime(agent);

          expect(runs, 1);
        },
      );

      test(
        'Given an Antigravity chat writing a reply that opens with the last paragraph of your message, '
        'when Pause all is pulled at 18:42, '
        'then its reply goes on.',
        () async {
          final agent = await world.inTurn(
            's732-agy-repeats',
            kind: AgentKind.antigravity,
            lines: [
              asks(
                'Copy this line, then explain it.\n\nThe tide is coming in.',
              ),
            ],
            screen:
                '> Copy this line, then explain it.\n\n'
                '  The tide is coming in.\n\n▸ Thought for 3s\n\n'
                '  The tide is coming in.\n⣷ Generating...\n────\n>\n────\n',
          );
          await world.pullAt(pulledAt);
          final stopped = await world.stopped(agent);

          expect(stopped, isFalse);
        },
      );

      group(
        'Given an Antigravity chat at rest since your Esc stopped its message half written, its `sleep 25` still running as a task,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's732-agy-esc-task',
              kind: AgentKind.antigravity,
              lines: [
                asks('Run it, then describe a small harbor.'),
                antigravityRuns(1, 'sleep 25', startedAt),
                antigravityGoesOn(2, 'sleep 25', startedAt, task: 'c1/task-2'),
              ],
              screen: agyWrites,
              leftRunning: 1,
            );
            await world.interrupted(agent, [
              antigravityCutStep(3, startedAt, words: 'The harbor sits in'),
            ]);
          });

          test(
            'when this PC restarts, '
            'then one line tells its agent that `sleep 25` ended.',
            () async {
              await world.restartPc(at: backAt);
              await world.triedBack(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [
                'hc restarted at 20:05, ending the command you had '
                    'running, `sleep 25`: look at what it had done before you '
                    'run it again, and go on from there.',
              ]);
            },
          );

          test(
            'when that task ends with the server down, and this PC\'s restart cuts the turn it began, '
            'then its agent is started again.',
            () async {
              await world.restartPc(
                at: backAt,
                last: {
                  agent: [
                    antigravityTaskTold(
                      4,
                      pulledAt,
                      task: 'c1/task-2',
                      ended: 'finished',
                    ),
                    antigravityCutStep(5, minuteAt, words: 'The command'),
                  ],
                },
              );
              await world.triedBack(agent);
              final runs = await world.runsInTime(agent);

              expect(runs, 2);
            },
          );
        },
      );

      test(
        'Given an Antigravity chat running `sleep 600` in its turn, your "And the lexer." on its screen alone until that turn is over, '
        'when Pause all\'s minute cuts it at 18:43 and Resume all brings it back, at rest, '
        'then your message goes in once, right after its line.',
        () async {
          final agent = await world.inTurn(
            's732-agy-queued',
            kind: AgentKind.antigravity,
            lines: [
              asks('Check it.'),
              antigravityRuns(1, 'sleep 600', startedAt),
            ],
            screen: agyRuns,
          );
          await world.write(agent, 'And the lexer.');
          await world.typedInto(agent, count: 1);
          await world.pullAt(pulledAt);
          world
            ..writesAsItEnds(agent, [antigravityCutResult(2, minuteAt)])
            ..moveTo(minuteAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final told = await world.toldBack(agent, count: 2);

          expect(told, [withItsCommand, 'And the lexer.']);
        },
      );

      test(
        'Given an Antigravity chat running `sleep 600` in its turn, "And the lexer." from another chat\'s agent on its screen alone until that turn is over, '
        'when Pause all\'s minute cuts it at 18:43, Resume all brings it back, at rest, and you send "Then stop.", '
        'then that agent\'s message goes in once, between its line and yours (S853).',
        () async {
          final other = await world.atRest(
            's853-agy-other',
            kind: AgentKind.codex,
            lines: [
              codexPrompt('u1', 'Check the parser.', startedAt),
              codexReply('r1', 'It reads each line.', startedAt),
              codexTurnEnd(startedAt),
            ],
          );
          final agent = await world.inTurn(
            's853-agy-mail',
            kind: AgentKind.antigravity,
            lines: [
              asks('Check it.'),
              antigravityRuns(1, 'sleep 600', startedAt),
            ],
            screen: agyRuns,
          );
          await world.write(agent, 'And the lexer.', from: other);
          await world.typedInto(agent, count: 1);
          await world.pullAt(pulledAt);
          world
            ..writesAsItEnds(agent, [antigravityCutResult(2, minuteAt)])
            ..moveTo(minuteAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          await world.write(agent, 'Then stop.');
          final told = await world.toldBack(agent, count: 3);

          expect(
            [
              for (final it in told)
                it.contains('And the lexer.') ? 'the message' : it,
            ],
            [withItsCommand, 'the message', 'Then stop.'],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
