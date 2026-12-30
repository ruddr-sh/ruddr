import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../grok/support/grok_lines.dart' show grokCall, grokUser;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeCommandCall,
        claudeCommandEnded,
        claudePrompt,
        codexCommandCall,
        codexPrompt;
import 'support/pull_world.dart';
import 'support/relaunch_fixtures.dart' show antigravityStep;

/// An agent a pause takes as it waits on your Allow? (S744; handbrake/p1 A,
/// "resumes from that step"): back, one line tells it when it was paused and
/// what it waited for, so that it asks again; what you had answered by then
/// it isn't told to wait for; and one a restart alone took there is told
/// nothing (startup.md). Each agent asks as its adapter reads it: Claude and
/// Codex by their hook, Grok and Antigravity by their own dialog.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);
  final backAt = DateTime.utc(2026, 12, 24, 20, 5);

  const beforeThePush =
      'You were paused at 18:43, before `git push` was allowed: continue '
      'where you stopped.';

  const beforeThePushAt1842 =
      'You were paused at 18:42, before `git push` was allowed: continue '
      'where you stopped.';

  /// The label of a hook's ask [id] to run [command].
  Map<String, String> askOf(String id, String command) => {
    'ruddr.ask.$id': jsonEncode({
      'tool_name': 'Bash',
      'tool_input': {'command': command},
    }),
  };

  /// Claude's call [id] of [command], under a [description] of its own.
  String describedCall(String id, String command, String description) =>
      jsonEncode({
        'type': 'assistant',
        'uuid': 'call-$id',
        'timestamp': startedAt.toIso8601String(),
        'message': {
          'id': 'msg_$id',
          'content': [
            {
              'type': 'tool_use',
              'id': 'toolu_$id',
              'name': 'Bash',
              'input': {'command': command, 'description': description},
            },
          ],
        },
      });

  /// Antigravity's call of [command], at its step 1.
  String antigravityRuns(String command) => jsonEncode({
    'step_index': 1,
    'source': 'MODEL',
    'type': 'PLANNER_RESPONSE',
    'status': 'DONE',
    'created_at': '2026-12-24T18:40:00Z',
    'model': 'gemini-3.8-flash-low',
    'tool_calls': [
      {
        'name': 'run_command',
        'args': {'CommandLine': command, 'WaitMsBeforeAsync': 5000},
      },
    ],
  });

  const turnEnded =
      'You were paused at 18:43, ending your turn: continue where you stopped.';

  const pushEnded =
      'You were paused at 18:43, ending your turn and the command you had '
      'running, `git push`: look at what it had done before you run it again, '
      'then continue where you stopped.';

  withServerpod(
    'A pause of an agent that waits on you',
    (builder, _) {
      late PullWorld world;

      setUp(() async => world = await PullWorld.start(builder, at: startedAt));

      /// [agent] back at 20:05 by Resume all, at rest, and what it's told
      /// there, at least [count] of it.
      Future<List<String>> resumedAll(
        PulledAgent agent, {
        int count = 1,
      }) async {
        world.moveTo(backAt);
        await world.resumeAll();
        return world.toldBack(agent, count: count);
      }

      group(
        'Given a Claude chat waiting on your Allow? for `git push` in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-claude',
              lines: [
                claudePrompt('u1', 'Push it.', startedAt),
                claudeCommandCall('c1', 'git push', startedAt),
              ],
            );
            await world.waitsOnYou(
              agent,
              summary: 'git push',
              state: 'blocked',
              kind: 'permission',
              labels: askOf('a1766601600p7', 'git push'),
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when its minute is over and Resume all brings it back, at rest, '
            'then one line tells it that it was paused before `git push` was allowed (handbrake/p1 A).',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [beforeThePush]);
            },
          );

          test(
            'when Pause now takes it at 18:42, and Resume all brings it back, at rest, '
            'then its stop key was never pressed, and one line tells it that it was paused before `git push` was allowed.',
            () async {
              await world.pauseNowAt(pulledAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(
                [world.stopKeys(agent), told],
                [
                  0,
                  [beforeThePushAt1842],
                ],
              );
            },
          );

          test(
            'when its minute is over and you resume it, at rest, '
            'then one line tells it that it was paused before `git push` was allowed.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [beforeThePush]);
            },
          );

          test(
            'when its minute is over and you write "Where were we?" to it, at rest, '
            'then your message goes in right after that line.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 2);

              expect(told, [beforeThePush, 'Where were we?']);
            },
          );

          test(
            'when its minute is over, the server restarts, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused before `git push` was allowed.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              await world.restart();
              final told = await resumedAll(agent);

              expect(told, [beforeThePush]);
            },
          );

          test(
            'when your Allow goes in as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that `git push` ran as it was paused.',
            () async {
              await world.hookTakes(
                agent,
                id: 'a1766601600p7',
                answer: 'allow',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:43, ending your turn and the '
                    'command you had running, `git push`: look at what it had '
                    'done before you run it again, then continue where you '
                    'stopped.',
              ]);
            },
          );

          test(
            'when your Deny goes in as its minute ends, its call\'s result not written, and Resume all brings it back, at rest, '
            'then one line tells it that its turn ended, and names no `git push`.',
            () async {
              await world.hookTakes(agent, id: 'a1766601600p7', answer: 'deny');
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:43, ending your turn: continue where '
                    'you stopped.',
              ]);
            },
          );
        },
      );

      test(
        'Given a Claude chat waiting on your Allow? for `git push` in its turn, '
        'when you press Pause now on its chat alone at 18:42 and resume it, at rest, '
        'then its stop key was never pressed, and one line tells it that it was paused before `git push` was allowed.',
        () async {
          final agent = await world.inTurn(
            's751-claude-now',
            lines: [
              claudePrompt('u1', 'Push it.', startedAt),
              claudeCommandCall('c1', 'git push', startedAt),
            ],
          );
          await world.waitsOnYou(
            agent,
            summary: 'git push',
            state: 'blocked',
            kind: 'permission',
            labels: askOf('a1766601600p7', 'git push'),
          );
          world.moveTo(pulledAt);
          await world.pause(agent, now: true);
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resume(agent);
          final told = await world.toldBack(agent, count: 1);

          expect(
            [world.stopKeys(agent), told],
            [
              0,
              [beforeThePushAt1842],
            ],
          );
        },
      );

      group(
        'Given a Claude chat running `dart analyze` in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-claude-later',
              lines: [
                claudePrompt('u1', 'Check it, then push.', startedAt),
                claudeCommandCall('c1', 'dart analyze', startedAt),
                claudeCommandCall('c2', 'git push', startedAt),
              ],
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when that ends and it waits on your Allow? for `git push`, its minute is over, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused before `git push` was allowed.',
            () async {
              await world.writes(agent, [
                claudeCommandEnded('c1', 'No issues found!', pulledAt),
              ]);
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'blocked',
                kind: 'permission',
                labels: askOf('a1766601600p7', 'git push'),
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [beforeThePush]);
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` beside a `git push` it describes as "Push the branch", which waits on your Allow? as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-beside',
              lines: [
                claudePrompt('u1', 'Wait, and push it.', startedAt),
                claudeCommandCall('c1', 'sleep 600', startedAt),
                describedCall('c2', 'git push', 'Push the branch'),
              ],
            );
            await world.waitsOnYou(
              agent,
              summary: 'git push',
              state: 'blocked',
              kind: 'permission',
              labels: {
                'ruddr.ask.a1766601600p7': jsonEncode({
                  'tool_name': 'Bash',
                  'tool_input': {
                    'command': 'git push',
                    'description': 'Push the branch',
                  },
                }),
              },
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when its minute is over and Resume all brings it back, at rest, '
            'then one line tells it that `sleep 600` ended, before `git push` was allowed.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:43, ending the command you had '
                    'running, `sleep 600`, before `git push` was allowed: '
                    'look at what that command had done before you run it '
                    'again, then continue where you stopped.',
              ]);
            },
          );

          test(
            'when your Deny goes in and its call\'s result is written as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that `sleep 600` ended.',
            () async {
              await world.hookTakes(agent, id: 'a1766601600p7', answer: 'deny');
              await world.writes(agent, [
                claudeCommandEnded('c2', 'Denied.', pulledAt),
              ]);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:43, ending your turn and the '
                    'command you had running, `sleep 600`: look at what it '
                    'had done before you run it again, then continue where '
                    'you stopped.',
              ]);
            },
          );
        },
      );

      test(
        'Given a Claude chat waiting on your Allow? to edit lib/parser.dart, '
        'when Pause all is pulled at 18:42, its minute is over, and Resume all brings it back, at rest, '
        'then one line tells it that it was paused before its edit of that file was allowed.',
        () async {
          final agent = await world.inTurn(
            's744-edit',
            lines: [claudePrompt('u1', 'Fix the parser.', startedAt)],
          );
          await world.waitsOnYou(
            agent,
            summary: 'lib/parser.dart',
            state: 'blocked',
            kind: 'permission',
            labels: {
              'ruddr.ask.a1766601600p7': jsonEncode({
                'tool_name': 'Edit',
                'tool_input': {'file_path': 'lib/parser.dart'},
              }),
            },
          );
          await world.pullAt(pulledAt);
          world.moveTo(minuteAt);
          await world.untilPaused(agent);
          final told = await resumedAll(agent);

          expect(told, [
            'You were paused at 18:43, before your edit of `lib/parser.dart` '
                'was allowed: continue where you stopped.',
          ]);
        },
      );

      test(
        'Given a Codex chat whose hook waits on your Allow? for `git push`, hc saying it works, '
        'when Pause all is pulled at 18:42, its minute is over, and Resume all brings it back, at rest, '
        'then one line tells it that it was paused before `git push` was allowed.',
        () async {
          final agent = await world.inTurn(
            's744-codex',
            kind: AgentKind.codex,
            lines: [
              codexPrompt('u1', 'Push it.', startedAt),
              codexCommandCall('c1', 'git push', startedAt),
            ],
          );
          await world.waitsOnYou(
            agent,
            summary: 'git push',
            state: 'working',
            labels: askOf('a1766601600p7', 'git push'),
          );
          await world.pullAt(pulledAt);
          world.moveTo(minuteAt);
          await world.untilPaused(agent);
          final told = await resumedAll(agent);

          expect(told, [beforeThePush]);
        },
      );

      test(
        'Given a Grok chat whose own dialog, which the server found as it started, asks to run `printf probe > notes.txt`, '
        'when Pause all is pulled at 18:42, its minute is over, and Resume all brings it back, at rest, '
        'then one line tells it that it was paused before that command was allowed.',
        () async {
          final agent = await world.inTurn(
            's744-grok',
            kind: AgentKind.grok,
            lines: [grokUser('s744-grok', 0, 'Write the probe.', startedAt)],
            words: 'Thinking',
          );
          await world.waitsOnYou(
            agent,
            summary: 'printf probe > notes.txt',
            state: 'blocked',
            kind: 'permission',
            words: 'Write probe text to notes.txt',
            since: startedAt.subtract(const Duration(minutes: 1)),
            screen:
                Kit.named('grok').json('screens/command.json')['text']!
                    as String,
            foundAtStart: true,
          );
          await world.pullAt(pulledAt);
          world.moveTo(minuteAt);
          await world.untilPaused(agent);
          final told = await resumedAll(agent);

          expect(told, [
            'You were paused at 18:43, before `printf probe > notes.txt` was '
                'allowed: continue where you stopped.',
          ]);
        },
      );

      test(
        'Given an Antigravity chat whose own dialog asks to run `git push`, '
        'when Pause all is pulled at 18:42, its minute is over, and Resume all brings it back, at rest, '
        'then one line tells it that it was paused before `git push` was allowed.',
        () async {
          final agent = await world.inTurn(
            's744-agy',
            kind: AgentKind.antigravity,
            lines: [
              antigravityStep(0, 'USER_INPUT', startedAt, content: 'Push it.'),
              antigravityRuns('git push'),
            ],
          );
          await world.waitsOnYou(
            agent,
            summary: 'git push',
            state: 'blocked',
            kind: 'permission',
            words: 'approve run_command: git push',
          );
          await world.pullAt(pulledAt);
          world.moveTo(minuteAt);
          await world.untilPaused(agent);
          final told = await resumedAll(agent);

          expect(told, [beforeThePush]);
        },
      );

      group(
        'Given a Codex chat about to run `git push` in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-codex-later',
              kind: AgentKind.codex,
              lines: [
                codexPrompt('u1', 'Push it.', startedAt),
                codexCommandCall('c1', 'git push', startedAt),
              ],
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when it waits on your Allow? for `git push`, its minute is over, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused before that was allowed.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'working',
                labels: askOf('a1766601600p7', 'git push'),
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [beforeThePush]);
            },
          );

          test(
            'when you allow it that as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that `git push` ran as it was paused.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'working',
                labels: askOf('a1766601600p7', 'git push'),
              );
              await world.hookTakes(
                agent,
                id: 'a1766601600p7',
                answer: 'allow',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [pushEnded]);
            },
          );

          test(
            'when you deny it that as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that its turn ended, and names no command.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'working',
                labels: askOf('a1766601600p7', 'git push'),
              );
              await world.hookTakes(
                agent,
                id: 'a1766601600p7',
                answer: 'deny',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [turnEnded]);
            },
          );
        },
      );

      group(
        'Given a Grok chat running a command in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-grok-later',
              kind: AgentKind.grok,
              lines: [
                grokUser('s744-grok-later', 0, 'Write the probe.', startedAt),
              ],
              words: 'Sleep 600',
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when it waits on your Allow? for `printf probe > notes.txt`, its minute is over, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused before that was allowed.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'printf probe > notes.txt',
                state: 'blocked',
                kind: 'permission',
                words: 'Write probe text to notes.txt',
                since: startedAt.subtract(const Duration(minutes: 1)),
                screen:
                    Kit.named('grok').json('screens/command.json')['text']!
                        as String,
                foundAtStart: true,
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:43, before `printf probe > notes.txt` '
                    'was allowed: continue where you stopped.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Grok chat waiting on your Allow? for `printf probe > notes.txt` as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-grok-answered',
              kind: AgentKind.grok,
              lines: [
                grokUser(
                  's744-grok-answered',
                  0,
                  'Write the probe.',
                  startedAt,
                ),
              ],
              words: 'Thinking',
            );
            await world.waitsOnYou(
              agent,
              summary: 'printf probe > notes.txt',
              state: 'blocked',
              kind: 'permission',
              words: 'Write probe text to notes.txt',
              since: startedAt.subtract(const Duration(minutes: 1)),
              screen:
                  Kit.named('grok').json('screens/command.json')['text']!
                      as String,
              foundAtStart: true,
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when you allow it as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that its turn ended.',
            () async {
              await world.dialogTakes(
                agent,
                answer: 'allow',
                words: 'Write probe text to notes.txt',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [turnEnded]);
            },
          );

          test(
            'when you deny it and it runs `sleep 600` in its place as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that `sleep 600` ended.',
            () async {
              await world.dialogTakes(
                agent,
                answer: 'deny',
                words: 'Sleep 600',
              );
              await world.writes(agent, [
                grokCall('s744-grok-answered', 1, 'shellToolCall', {
                  'command': 'sleep 600',
                }, pulledAt),
              ]);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:43, ending your turn and the '
                    'command you had running, `sleep 600`: look at what it '
                    'had done before you run it again, then continue where '
                    'you stopped.',
              ]);
            },
          );

          test(
            'when you deny it and it thinks on, and Resume all brings it back, at rest, '
            'then one line tells it that its turn ended, and names no command.',
            () async {
              await world.dialogTakes(
                agent,
                answer: 'deny',
                words: 'Thinking',
              );
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [
                'You were paused at 18:42, ending your turn: continue where '
                    'you stopped.',
              ]);
            },
          );
        },
      );

      group(
        'Given an Antigravity chat about to run `git push` in its turn as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's744-agy-later',
              kind: AgentKind.antigravity,
              lines: [
                antigravityStep(
                  0,
                  'USER_INPUT',
                  startedAt,
                  content: 'Push it.',
                ),
                antigravityRuns('git push'),
              ],
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when it waits on your Allow? for `git push`, its minute is over, and Resume all brings it back, at rest, '
            'then one line tells it that it was paused before that was allowed.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'blocked',
                kind: 'permission',
                words: 'approve run_command: git push',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [beforeThePush]);
            },
          );

          test(
            'when you allow it that as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that `git push` ran as it was paused.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'blocked',
                kind: 'permission',
                words: 'approve run_command: git push',
              );
              await world.dialogTakes(
                agent,
                answer: 'allow',
                words: 'Running git push',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [pushEnded]);
            },
          );

          test(
            'when you deny it that as its minute ends, and Resume all brings it back, at rest, '
            'then one line tells it that its turn ended, and names no command.',
            () async {
              await world.waitsOnYou(
                agent,
                summary: 'git push',
                state: 'blocked',
                kind: 'permission',
                words: 'approve run_command: git push',
              );
              await world.dialogTakes(
                agent,
                answer: 'deny',
                words: 'What should I do instead?',
              );
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await resumedAll(agent);

              expect(told, [turnEnded]);
            },
          );
        },
      );

      test(
        'Given a Claude chat blocked on a question of its own in its turn, '
        'when Pause all is pulled at 18:42, its minute is over, and Resume all brings it back, at rest, '
        'then one line tells it that its turn ended, to continue there.',
        () async {
          final agent = await world.inTurn(
            's744-question',
            lines: [claudePrompt('u1', 'Which one?', startedAt)],
          );
          await world.waitsOnYou(
            agent,
            summary: '',
            state: 'blocked',
            kind: 'question',
          );
          await world.pullAt(pulledAt);
          world.moveTo(minuteAt);
          await world.untilPaused(agent);
          final told = await resumedAll(agent);

          expect(told, [
            'You were paused at 18:43, ending your turn: continue where you '
                'stopped.',
          ]);
        },
      );

      test(
        'Given a Claude chat waiting on your Allow? for `git push` that a restart alone stopped, '
        'when you resume it, at rest, '
        'then no line of Ruddr\'s goes in there.',
        () async {
          final agent = await world.inTurn(
            's744-restart',
            lines: [
              claudePrompt('u1', 'Push it.', startedAt),
              claudeCommandCall('c1', 'git push', startedAt),
            ],
          );
          await world.waitsOnYou(
            agent,
            summary: 'git push',
            state: 'blocked',
            kind: 'permission',
            labels: askOf('a1766601600p7', 'git push'),
          );
          await world.loses(agent);
          await world.untilPaused(agent);
          await world.resume(agent);
          final told = await world.toldBack(agent, count: 0);

          expect(told, isEmpty);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
