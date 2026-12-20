import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/goal_reader.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/grok_kit.dart';

/// What Grok's reader tells of a loop's end (S541; goals.md, A pause, a
/// resume, a clear or a stop shows as a line of its own): the loops a
/// resume's reminder names killed with the process before it, on the
/// first message after it (`ends`); the await that saw a loop's command
/// end, its stop (`stopsLoop`), and no other await; the notice of the end
/// of a loop's command that stood, one Grok killed with no await after,
/// which is that loop's stop too; and the end of a wake that came, which
/// is no firing and no stop. On S541's probe of Grok 2.0.25: its kit's
/// stores (history/loop-again, history/wake-again); S429's, where Grok
/// killed a command that was no loop's and then awaited it
/// (history/notices-failed); and a conversation made up around the loop
/// command S541's probe recorded, for an end its kit holds none of.
void main() {
  const loopAgain = '21d1d55d-8cda-4d21-9dff-3acd32ffbcce';
  const wakeAgain = 'b1f73918-fc3a-414e-952b-b607409f7d8d';
  const failed = '22204711-a17f-4c8c-a9fb-0784e4abd253';

  group(
    'Given the store of S541\'s probe session (history/loop-again), where you set a loop every minute, the session was resumed, you set it again, and your Stop stopped it,',
    () {
      group('when Grok\'s reader reads it,', () {
        late List<Map<String, Object?>> read;

        setUpAll(() async {
          read = await GrokReader(
            node: grokNode(),
            sessions: await sessionsAt('loop-again', loopAgain),
          ).read(loopAgain);
        });

        test(
          'then the first message after the resume names the first loop\'s task, 26025, killed, and no other line names one.',
          () {
            expect(
              [
                for (final line in read)
                  if (line['type'] != 'toolCall' && line['ends'] != null)
                    [line['at'], line['ends']],
              ],
              [
                [
                  '2026-12-20T07:42:47.969Z',
                  ['26025'],
                ],
              ],
            );
          },
        );

        test(
          'then the await after your Stop, which saw the new loop\'s task, 659545, end, is the loop\'s stop, and no other call is one.',
          () {
            expect(
              [
                for (final line in read)
                  if (line['stopsLoop'] == true) [line['tool'], line['ends']],
              ],
              [
                [
                  'awaitToolCall',
                  ['659545'],
                ],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given the store of S541\'s probe session (history/wake-again), where you set a loop at its own pace, the session was resumed, you set it again, its wake came, its turn armed the next, and the notice of the spent wake\'s end came after it,',
    () {
      group('when Grok\'s reader reads it,', () {
        late List<Map<String, Object?>> read;

        setUpAll(() async {
          read = await GrokReader(
            node: grokNode(),
            sessions: await sessionsAt('wake-again', wakeAgain),
          ).read(wakeAgain);
        });

        test(
          'then of its notices only the wake, at 07:46:07, is a loop\'s firing, and the spent wake\'s end, at 07:46:15, is neither a firing nor a stop: its next wake stands.',
          () {
            expect(
              [
                for (final line in read)
                  if (line['type'] == 'notice')
                    (line['at'], line['loop'], line['stopsLoop']),
              ],
              [
                ('2026-12-20T07:46:07.418Z', true, null),
                ('2026-12-20T07:46:15.333Z', null, null),
              ],
            );
          },
        );

        test(
          'then the await after your Stop, which saw the newest wake\'s task, 741328, end, is the loop\'s stop.',
          () {
            expect(
              [
                for (final line in read)
                  if (line['stopsLoop'] == true) [line['tool'], line['ends']],
              ],
              [
                [
                  'awaitToolCall',
                  ['741328'],
                ],
              ],
            );
          },
        );
      });
    },
  );

  test(
    'Given the store of S429\'s probe session (history/notices-failed), where Grok ran `sleep 60` in the background, no loop\'s, killed it with its shell\'s `kill` and then awaited it, '
    'when Grok\'s reader reads it, '
    'then the await that saw it end is no loop\'s stop.',
    () async {
      final read = await GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('notices-failed', failed),
      ).read(failed);

      expect(
        [
          for (final line in read)
            if (line['tool'] == 'awaitToolCall')
              [line['ends'], line['stopsLoop']],
        ],
        [
          [
            ['365413'],
            null,
          ],
        ],
      );
    },
  );

  group(
    'Given a conversation whose loop every minute, task 26025, your /loop set with the command S541\'s probe recorded for it, then Grok\'s notice that the command completed, no await before it, as Grok\'s reader gives it,',
    () {
      late List<Map<String, Object?>> read;

      setUpAll(() async {
        final call =
            jsonDecode(
                  linesThrough(
                    'grok/loop-again.jsonl',
                    '"background":"26025"',
                  ).last,
                )
                as Map<String, Object?>;
        read = await grokLinesOfTurns([
          {
            'agentConversationTurn': {
              'userMessage': {
                'messageId': 'set',
                'startedAtMs': '1797752549561',
                'text':
                    '/builtin:loop 1m run the shell command `echo tick`, then reply with the word tick',
              },
              'steps': [
                {
                  'toolCall': {
                    'toolCallId': 'call-loop',
                    'startedAtMs': '1797752556334',
                    'shellToolCall': {
                      'args': call['args'],
                      'result': {
                        'success': {
                          'shellId': '26025',
                          'backgroundReason':
                              'SHELL_BACKGROUND_REASON_USER_REQUEST',
                        },
                      },
                    },
                  },
                },
              ],
            },
          },
          {
            'agentConversationTurn': {
              'userMessage': {
                'messageId': 'ended',
                'startedAtMs': '1797752700000',
                'isSimulatedMsg': true,
                'simulatedMsgReason':
                    'SIMULATED_MSG_REASON_BACKGROUND_TASK_COMPLETION',
                'simulatedMessageMetadata': {
                  'taskId': '26025',
                  'toolCallId': 'call-loop',
                },
                'text':
                    '<system-reminder>\nBackground task "26025" completed (exit code: 0).\n</system-reminder>',
              },
            },
          },
        ]);
      });

      test(
        'when its lines are read, '
        'then that notice is the loop\'s stop, naming task 26025 ended.',
        () {
          expect(
            [
              for (final line in read)
                if (line['id'] == 'ended')
                  [line['type'], line['stopsLoop'], line['ends']],
            ],
            [
              [
                'notice',
                true,
                ['26025'],
              ],
            ],
          );
        },
      );

      test(
        'when the Grok adapter reads its lines, '
        'then it draws one stop line of the loop, by its agent, in that notice\'s place.',
        () {
          expect(
            [
              for (final line in read)
                if (const GrokAdapter().parse(jsonEncode(line)) case ItemEntry(
                  :final item,
                ) when item.goalLine?.step == GoalStep.stopped)
                  (item.id, item.goalLine?.loop, item.goalLine?.by),
            ],
            [('ended', true, GoalActor.agent)],
          );
        },
      );

      test(
        'when its lines are read for the chat\'s goal and loop, '
        'then no loop stands.',
        () async {
          final path = '${(await scratchFolder()).path}/ended.jsonl';
          await writeLines(path, [for (final line in read) jsonEncode(line)]);

          final stand = await ChatGoalReader().read(1, AgentKind.grok, [path]);

          expect(stand.loop, isNull);
        },
      );
    },
  );
}
