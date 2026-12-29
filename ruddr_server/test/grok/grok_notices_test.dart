import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/grok/grok_reads.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/chat_tokens.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../transcripts/support/fixtures.dart';
import 'support/grok_kit.dart';
import 'support/grok_lines.dart';

/// The messages Grok writes itself are never yours (S429): its store marks
/// each `isSimulatedMsg`, and none you typed. Each reads as a notice, tied
/// to the call that started its task, and begins a turn of its own: a
/// background task's end as Claude's line for the same end reads, a match
/// of a command's output as Claude's monitor event, any other by its
/// reason, else as Claude's plain notice. On S429's probe of Grok 2.0.15
/// (grok-4.7): its kit's stores (history/notices, history/notices-failed),
/// through Grok's reader, and their transcripts as the reader wrote them
/// (notices.jsonl, notices-failed.jsonl).
void main() {
  const grok = GrokAdapter();
  const notices = '2c217070-d26e-4b03-8120-0cc0de1d631e';
  const failed = '22204711-a17f-4c8c-a9fb-0784e4abd253';

  /// Grok's own tags, which only its own messages hold.
  const grokTags = [
    '<system-reminder>',
    '<system_notification>',
    '<timestamp>',
    '<user_query>',
  ];

  group(
    'Given the store of Grok\'s recorded session (history/notices), where you ran three background commands, a subagent and a watched command, and asked two plus two while a command\'s end was pending,',
    () {
      group('when Grok\'s reader reads it,', () {
        late List<Map<String, Object?>> lines;

        setUpAll(() async {
          lines = await GrokReader(
            node: grokNode(),
            sessions: await sessionsAt('notices', notices),
          ).read(notices);
        });

        test(
          'then what went in reads as your six messages and Grok\'s seven notices, in the order they went in.',
          () {
            expect(
              [
                for (final line in lines)
                  if (line['type'] case 'userText' || 'notice') line['type'],
              ],
              [
                'userText',
                'notice',
                'userText',
                'notice',
                'userText',
                'userText',
                'notice',
                'userText',
                'notice',
                'userText',
                'notice',
                'notice',
                'notice',
              ],
            );
          },
        );

        test(
          'then each task\'s end tells its title, its call\'s line and what ended, and each match of the watched command\'s output its title, its call\'s line and that it is a match.',
          () {
            const shellEnd = {
              'kind': 'shell',
              'status': 'completed',
              'exitCode': 0,
            };
            expect(
              [
                for (final line in lines)
                  if (line['type'] == 'notice')
                    [
                      line['title'],
                      line['call'],
                      line['ended'] ?? (line['event'] == true ? 'event' : null),
                    ],
              ],
              [
                [
                  'Background sleep then echo alpha',
                  'c7d891bd-1864-4c9e-9a9a-7bcd729df665:2',
                  shellEnd,
                ],
                [
                  'Background sleep then echo bravo',
                  'aeeec961-f742-4700-9961-ba578430d577:2',
                  shellEnd,
                ],
                [
                  'Background sleep then echo charlie',
                  '1d804840-4049-4400-8940-e989a8b7c7ec:2',
                  shellEnd,
                ],
                [
                  'Reply with the word hello and nothing else.',
                  'b13e775c-4c3e-405a-bac7-bad66e48c67b:4',
                  {'kind': 'subagent', 'status': 'success'},
                ],
                [
                  'tick output',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                  'event',
                ],
                [
                  'tick output',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                  'event',
                ],
                ['ticks', 'ab23e757-8352-40ee-b493-4464fbf62ca0:2', shellEnd],
              ],
            );
          },
        );

        test(
          'then no line holds a tag of Grok\'s own, a system reminder, a notification, a timestamp or a user query.',
          () {
            expect(
              [
                for (final line in lines)
                  for (final tag in grokTags)
                    if ('${line['text'] ?? ''}'.contains(tag))
                      '${line['id']}: $tag',
              ],
              isEmpty,
            );
          },
        );
      });
    },
  );

  test(
    'Given the store of Grok\'s recorded session (history/notices-failed), where a background command ran `sleep 2; exit 3`, '
    'when Grok\'s reader reads it, '
    'then its end\'s notice tells the command\'s exit code, 3.',
    () async {
      final reader = GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('notices-failed', failed),
      );

      final lines = await reader.read(failed);

      expect(
        [
          for (final line in lines)
            if (line['type'] == 'notice') [line['title'], line['ended']],
        ],
        [
          [
            'Sleep then exit 3',
            {'kind': 'shell', 'status': 'completed', 'exitCode': 3},
          ],
        ],
      );
    },
  );

  group(
    'Given Grok\'s recorded session as its reader wrote it (notices.jsonl), five tasks ending and the watched command\'s output matching twice,',
    () {
      group('when the Grok adapter reads its lines,', () {
        late List<TranscriptEntry> entries;
        late List<TranscriptEntry> ofNotices;

        setUpAll(() {
          entries = entriesOf(grok, 'grok/notices.jsonl');
          ofNotices = [
            for (final line in fixtureLines('grok/notices.jsonl'))
              if (line.contains('"type":"notice"')) grok.parse(line),
          ];
        });

        test(
          'then each of Grok\'s seven messages draws one notice, a task\'s end as Claude\'s line for the same end reads and a match of the output as Claude\'s monitor event, each tied to the call that started its task.',
          () {
            expect(
              [
                for (final item in itemsOf(entries))
                  if (item.kind == ChatItemKind.notice)
                    (item.text, item.toolCallId),
              ],
              [
                (
                  'Background command "Background sleep then echo alpha" completed (exit code 0)',
                  'c7d891bd-1864-4c9e-9a9a-7bcd729df665:2',
                ),
                (
                  'Background command "Background sleep then echo bravo" completed (exit code 0)',
                  'aeeec961-f742-4700-9961-ba578430d577:2',
                ),
                (
                  'Background command "Background sleep then echo charlie" completed (exit code 0)',
                  '1d804840-4049-4400-8940-e989a8b7c7ec:2',
                ),
                (
                  'Background agent "Reply with the word hello and nothing else." completed',
                  'b13e775c-4c3e-405a-bac7-bad66e48c67b:4',
                ),
                (
                  'Monitor event: "tick output"',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
                (
                  'Monitor event: "tick output"',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
                (
                  'Background command "ticks" completed (exit code 0)',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
              ],
            );
          },
        );

        test(
          'then your messages are the six you typed, each your words alone, the one you typed while charlie\'s end was pending among them.',
          () {
            expect(
              [
                for (final item in itemsOf(entries))
                  if (item.kind == ChatItemKind.userText) item.text,
              ],
              [
                'Run `sleep 20; echo alpha` in the background with your terminal tool, block_until_ms 0, then reply with the word started and end your turn.',
                'Run `sleep 3; echo bravo` in the background with your terminal tool, block_until_ms 0. Then, in the same turn, run `sleep 15` in the foreground with your terminal tool. Then reply with the word done.',
                'Run `sleep 3; echo charlie` in the background with your terminal tool, block_until_ms 0. Then, in the same turn, run `sleep 25` in the foreground with your terminal tool. Then reply with the word done.',
                'What is two plus two? Reply with the number.',
                'Start one subagent in the background, asking it to reply with the word hello and nothing else. Do not wait for it: reply with the word launched and end your turn.',
                'Use your monitor tool on the command `for i in 1 2; do echo tick\$i; sleep 4; done` with the description ticks. Reply with the word watching and end your turn.',
              ],
            );
          },
        );

        test(
          'then each of Grok\'s seven messages begins a turn nothing typed at its own time.',
          () {
            expect(
              [
                for (final entry in ofNotices)
                  switch (entry) {
                    ItemEntry(:final item, startsTurn: true) => item.at,
                    _ => '$entry',
                  },
              ],
              [
                DateTime.utc(2026, 12, 11, 13, 27, 50, 664),
                DateTime.utc(2026, 12, 11, 13, 28, 47, 32),
                DateTime.utc(2026, 12, 11, 13, 29, 35, 92),
                DateTime.utc(2026, 12, 11, 13, 34, 16, 922),
                DateTime.utc(2026, 12, 11, 13, 36, 49, 972),
                DateTime.utc(2026, 12, 11, 13, 36, 56, 184),
                DateTime.utc(2026, 12, 11, 13, 37, 0, 636),
              ],
            );
          },
        );
      });
    },
  );

  test(
    'Given Grok\'s recorded session where `sleep 2; exit 3` ran in the background, as its reader wrote it (notices-failed.jsonl), '
    'when the Grok adapter reads its lines, '
    'then its end draws the notice Claude\'s failure line reads, Background command "Sleep then exit 3" failed with exit code 3.',
    () {
      final entries = entriesOf(grok, 'grok/notices-failed.jsonl');

      expect(
        [
          for (final item in itemsOf(entries))
            if (item.kind == ChatItemKind.notice) item.text,
        ],
        ['Background command "Sleep then exit 3" failed with exit code 3'],
      );
    },
  );

  /// What the Grok adapter draws of its reader's notice line, shaped on
  /// notices.jsonl's, of a message titled [title], where it has one, whose
  /// kind its reader tells as [kind]'s fields (mechanics only).
  String? drawnOf(String? title, Map<String, Object?> kind) =>
      switch (grok.parse(
        jsonEncode({
          'type': 'notice',
          'id': '7c43d569-0000-4000-8000-000000000001',
          'at': '2026-12-11T13:34:16.922Z',
          'title': ?title,
          'call': 'b13e775c-0000-4000-8000-000000000001:4',
          ...kind,
        }),
      )) {
        ItemEntry(:final item) => item.text,
        _ => null,
      };

  test(
    'Given a subagent titled Check the build whose end Grok\'s reader tells as status error, '
    'when the Grok adapter reads its notice, '
    'then it reads Background agent "Check the build" failed.',
    () {
      expect(
        drawnOf('Check the build', {
          'ended': {'kind': 'subagent', 'status': 'error'},
        }),
        'Background agent "Check the build" failed',
      );
    },
  );

  test(
    'Given a command titled Run the tests whose end Grok\'s reader tells as status error, with no exit code, '
    'when the Grok adapter reads its notice, '
    'then it reads Background command "Run the tests" failed.',
    () {
      expect(
        drawnOf('Run the tests', {
          'ended': {'kind': 'shell', 'status': 'error'},
        }),
        'Background command "Run the tests" failed',
      );
    },
  );

  test(
    'Given a command titled Run the tests whose end Grok\'s reader tells as status aborted, '
    'when the Grok adapter reads its notice, '
    'then it reads Background command "Run the tests" was stopped.',
    () {
      expect(
        drawnOf('Run the tests', {
          'ended': {'kind': 'shell', 'status': 'aborted'},
        }),
        'Background command "Run the tests" was stopped',
      );
    },
  );

  test(
    'Given a worker titled Check the build whose message Grok\'s reader tells by its task\'s reason worker_message, '
    'when the Grok adapter reads its notice, '
    'then it reads Background agent "Check the build" sent a message.',
    () {
      expect(
        drawnOf('Check the build', {'taskReason': 'worker_message'}),
        'Background agent "Check the build" sent a message',
      );
    },
  );

  test(
    'Given a worker titled Check the build whose message Grok\'s reader tells by its task\'s reason worker_needs_attention, '
    'when the Grok adapter reads its notice, '
    'then it reads Background agent "Check the build" needs you.',
    () {
      expect(
        drawnOf('Check the build', {'taskReason': 'worker_needs_attention'}),
        'Background agent "Check the build" needs you',
      );
    },
  );

  test(
    'Given another agent\'s message of Grok\'s project, which Grok\'s reader tells by its task\'s reason project_session_message, '
    'when the Grok adapter reads its notice, '
    'then it reads Another agent of the project sent a message.',
    () {
      expect(
        drawnOf(null, {'taskReason': 'project_session_message'}),
        'Another agent of the project sent a message',
      );
    },
  );

  test(
    'Given Grok\'s next step toward its goal, which its reader tells by its store\'s reason GOAL_CONTINUATION, '
    'when the Grok adapter reads its notice, '
    'then it reads Grok continues toward its goal.',
    () {
      expect(
        drawnOf(null, {'reason': 'GOAL_CONTINUATION'}),
        'Grok continues toward its goal',
      );
    },
  );

  test(
    'Given Grok\'s start on its plan, which its reader tells by its store\'s reason PLAN_EXECUTION, '
    'when the Grok adapter reads its notice, '
    'then it reads Grok carries out its plan.',
    () {
      expect(
        drawnOf(null, {'reason': 'PLAN_EXECUTION'}),
        'Grok carries out its plan',
      );
    },
  );

  test(
    'Given a message Grok wrote itself that its reader tells by its store\'s reason SUBSCRIPTION, which no notice words, '
    'when the Grok adapter reads its notice, '
    'then it reads as Claude\'s plain notice, A background task ended.',
    () {
      expect(
        drawnOf(null, {'reason': 'SUBSCRIPTION'}),
        'A background task ended',
      );
    },
  );

  test(
    'Given the line of alpha\'s end in Grok\'s recorded session as its reader wrote it (notices.jsonl), '
    'when its tokens are read, '
    'then it is a message that went in at 13:27:50.664, as each of Grok\'s own begins a turn of its store\'s whose tokens a turn\'s line sums.',
    () {
      final line =
          fixtureLines(
            'grok/notices.jsonl',
          ).singleWhere(
            (line) => line.contains('1e7eda7c-1531-4179-8e11-d8d9285d1ff7"'),
          );

      expect(
        switch (grokTokens(line)) {
          MessageIn(:final at) => at,
          final other => other,
        },
        DateTime.utc(2026, 12, 11, 13, 27, 50, 664),
      );
    },
  );

  group('Given an empty Grok mirror, followed by a tail,', () {
    late String path;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/watched.jsonl';
      await writeLines(path, const []);
      final tail = ChatTail(adapter: grok, key: 'watched', path: path);
      events = tailEventsOf(tail);
      await tail.ready;
    });

    group(
      'when the lines of notices.jsonl from your message asking to watch a command on are appended,',
      () {
        setUpAll(() async {
          const name = 'grok/notices.jsonl';
          final before = linesThrough(name, 'Use your monitor tool').length - 1;
          await appendLines(path, fixtureLines(name).skip(before));
          await until(
            () => events.any(
              (event) =>
                  event is TailItems &&
                  event.items.any(
                    (item) =>
                        item.text == 'Output was `tick1` and `tick2`, exit 0.',
                  ),
            ),
            what: 'the tail reads Grok\'s last reply',
          );
        });

        test(
          'then it brings each of Grok\'s three messages as its notice, the output\'s two matches as Claude\'s monitor event and the command\'s end, each tied to the watched command\'s call.',
          () {
            expect(
              [
                for (final event in events)
                  if (event is TailItems)
                    for (final item in event.items)
                      if (item.kind == ChatItemKind.notice)
                        (item.text, item.toolCallId),
              ],
              [
                (
                  'Monitor event: "tick output"',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
                (
                  'Monitor event: "tick output"',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
                (
                  'Background command "ticks" completed (exit code 0)',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
              ],
            );
          },
        );

        test(
          'then it tells a turn nothing typed at each of Grok\'s three messages, the output\'s two matches and the command\'s end.',
          () {
            expect(
              [
                for (final event in events)
                  if (event case TailTurnStarted(:final at)) at,
              ],
              [
                DateTime.utc(2026, 12, 11, 13, 36, 49, 972),
                DateTime.utc(2026, 12, 11, 13, 36, 56, 184),
                DateTime.utc(2026, 12, 11, 13, 37, 0, 636),
              ],
            );
          },
        );
      },
    );
  });

  test(
    'Given Grok\'s recorded watched command (notices.jsonl), its turn telling you watching and its rest at 13:36:49.700, '
    'when the output\'s first match and Grok\'s report on it are written and a page of it is read, '
    'then the page draws the match as Claude\'s monitor event, tied to the watched command\'s call, before Grok\'s report, with no notice or words of Grok\'s between.',
    () async {
      const name = 'grok/notices.jsonl';
      final path = '${(await scratchFolder()).path}/watch.jsonl';
      final watching = linesThrough(name, 'Use your monitor tool');
      final told = linesThrough(
        name,
        '"id":"32b142c2-b353-40e9-9520-bc152d61f118"',
      );
      final report = linesThrough(name, 'and is still running.');
      await writeLines(path, [
        ...told.skip(watching.length - 1).take(told.length - watching.length),
        grokTurn(notices, 10, DateTime.utc(2026, 12, 11, 13, 36, 49, 700)),
        ...report.skip(told.length - 1),
      ]);

      final page = await const TranscriptPager(
        adapter: grok,
      ).page([TranscriptFile(key: notices, path: path)]);

      final drawn = [
        for (final item in page.items)
          if (item.kind case ChatItemKind.notice || ChatItemKind.assistantText)
            (item.kind, item.text, item.toolCallId),
      ];
      expect(
        drawn.skip(drawn.length - 2),
        [
          (
            ChatItemKind.notice,
            'Monitor event: "tick output"',
            'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
          ),
          (
            ChatItemKind.assistantText,
            'The ticks command printed `tick1` and `tick2` and is still running.',
            null,
          ),
        ],
      );
    },
  );

  test(
    'Given Grok\'s mirror through alpha\'s end (notices.jsonl), your message, Grok\'s started, its rest at 13:27:34, and the notice of alpha\'s end at 13:27:50 that Grok hasn\'t answered yet, '
    'when the rail reads its summary, '
    'then its latest message and words are Grok\'s started before the notice.',
    () async {
      final path = '${(await scratchFolder()).path}/alpha-notice.jsonl';
      final yourTurn = linesThrough(
        'grok/notices.jsonl',
        'c7d891bd-1864-4c9e-9a9a-7bcd729df665:end',
      );
      final notice = linesThrough(
        'grok/notices.jsonl',
        '"id":"1e7eda7c-1531-4179-8e11-d8d9285d1ff7"',
      ).skip(yourTurn.length);
      await writeLines(path, [
        ...yourTurn,
        grokTurn(notices, 1, DateTime.utc(2026, 12, 11, 13, 27, 34)),
        ...notice,
      ]);

      final read = await summarize([
        TranscriptFile(key: 'alpha-notice', path: path),
      ], grok);

      expect(
        [
          (read.latestMessage?.kind, read.latestMessage?.text),
          (read.latestWords?.kind, read.latestWords?.text),
        ],
        [
          (ChatItemKind.assistantText, 'started'),
          (ChatItemKind.assistantText, 'started'),
        ],
      );
    },
  );

  test(
    'Given Grok\'s mirror through its answer to alpha\'s end (notices.jsonl), your message, Grok\'s started, its rest at 13:27:34, the notice\'s turn and its rest at 13:27:58, '
    'when the rail reads its summary, '
    'then Grok last answered you at 13:27:34, the end of your turn, never at the notice\'s.',
    () async {
      final path = '${(await scratchFolder()).path}/alpha-answer.jsonl';
      final yourTurn = linesThrough(
        'grok/notices.jsonl',
        'c7d891bd-1864-4c9e-9a9a-7bcd729df665:end',
      );
      final noticeTurn = linesThrough(
        'grok/notices.jsonl',
        'alpha finished, exit 0.',
      ).skip(yourTurn.length);
      await writeLines(path, [
        ...yourTurn,
        grokTurn(notices, 1, DateTime.utc(2026, 12, 11, 13, 27, 34)),
        ...noticeTurn,
        grokTurn(notices, 2, DateTime.utc(2026, 12, 11, 13, 27, 58)),
      ]);

      final read = await summarize([
        TranscriptFile(key: 'alpha-answer', path: path),
      ], grok);

      expect(read.answeredAt, DateTime.utc(2026, 12, 11, 13, 27, 34));
    },
  );
}
