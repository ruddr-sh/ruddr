import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/grok/grok_mirror.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import '../transcripts/support/mirror_lists.dart';
import 'support/grok_lines.dart';

/// A Grok chat written before S429 holds each message Grok wrote itself as
/// a `userText` line, its whole text as Grok's store holds it, as a line
/// keeps the type it was first written with (S429). The Grok adapter reads
/// such a line as the notice Grok's reader writes now, with its words,
/// beginning its turn, by Grok's own blocks, as Claude's reads a message
/// that's wholly one `<task-notification>` (SPEC §9.4), tied to no call,
/// so the turn it begins is one you didn't start (S432 A); a line with
/// your words beside them stays yours, whole (S432). On S429's probe of
/// Grok 2.0.15 (grok-4.7), as the reader before S429 wrote it
/// (notices-before.jsonl, notices-failed-before.jsonl).
void main() {
  const grok = GrokAdapter();
  const notices = '2c217070-d26e-4b03-8120-0cc0de1d631e';
  const before = 'grok/notices-before.jsonl';

  /// The ids of Grok's own messages there: alpha's end, a reminder, and
  /// the subagent's end, a notification.
  const alpha = '1e7eda7c-1531-4179-8e11-d8d9285d1ff7';
  const subagent = '7c43d569-7cbd-446a-b3b6-7b8855e05f96';

  /// The whole text of message [id] of notices-before.jsonl, as Grok's
  /// store holds it (mechanics only).
  String textOf(String id) =>
      fixtureLines(before)
              .map((line) => jsonDecode(line) as Map<String, Object?>)
              .singleWhere((line) => line['id'] == id)['text']!
          as String;

  /// What the Grok adapter draws of a `userText` line holding [text], its
  /// kind and its text (mechanics only).
  (ChatItemKind, String?)? drawnOf(String text) => switch (grok.parse(
    grokUser(notices, 90, text, DateTime.utc(2026, 12, 11, 13, 40)),
  )) {
    ItemEntry(:final item) => (item.kind, item.text),
    _ => null,
  };

  group(
    'Given Grok\'s recorded session as the reader before S429 wrote it (notices-before.jsonl), each of Grok\'s seven messages a userText line holding its whole text,',
    () {
      group(
        'when the Grok adapter reads its lines and those of Grok\'s reader of today (notices.jsonl),',
        () {
          late List<TranscriptEntry> entries;
          late List<TranscriptEntry> today;

          setUpAll(() {
            entries = entriesOf(grok, before);
            today = entriesOf(grok, 'grok/notices.jsonl');
          });

          test(
            'then each of Grok\'s seven messages draws the notice Grok\'s reader writes now, a command\'s end as Claude\'s line for it, the subagent\'s end as Claude\'s and a match of the output as Claude\'s monitor event, each tied to no call (S432 A).',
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
                    null,
                  ),
                  (
                    'Background command "Background sleep then echo bravo" completed (exit code 0)',
                    null,
                  ),
                  (
                    'Background command "Background sleep then echo charlie" completed (exit code 0)',
                    null,
                  ),
                  (
                    'Background agent "Reply with the word hello and nothing else." completed',
                    null,
                  ),
                  ('Monitor event: "tick output"', null),
                  ('Monitor event: "tick output"', null),
                  ('Background command "ticks" completed (exit code 0)', null),
                ],
              );
            },
          );

          test(
            'then your messages are the six you typed, each your words alone.',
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
                  for (final entry in entries)
                    if (entry case ItemEntry(
                      :final item,
                    ) when item.kind == ChatItemKind.notice)
                      switch (entry) {
                        ItemEntry(startsTurn: true, typedIn: false) => item.at,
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

          test(
            'then each of its other lines draws as today\'s draws it.',
            () {
              List<Map<String, Object?>> others(
                Iterable<TranscriptEntry> entries,
              ) => [
                for (final item in itemsOf(entries))
                  if (item.kind != ChatItemKind.notice) item.toJson(),
              ];

              expect(others(entries), others(today));
            },
          );
        },
      );
    },
  );

  test(
    'Given Grok\'s recorded session where `sleep 2; exit 3` ran in the background, as the reader before S429 wrote it (notices-failed-before.jsonl), '
    'when the Grok adapter reads its lines, '
    'then its end draws the notice Claude\'s failure line reads, Background command "Sleep then exit 3" failed with exit code 3.',
    () {
      final entries = entriesOf(grok, 'grok/notices-failed-before.jsonl');

      expect(
        [
          for (final item in itemsOf(entries))
            if (item.kind == ChatItemKind.notice) item.text,
        ],
        ['Background command "Sleep then exit 3" failed with exit code 3'],
      );
    },
  );

  group(
    'Given alpha\'s end as Grok\'s store holds it (notices-before.jsonl), a <system-reminder> of Grok\'s,',
    () {
      late String reminder;

      setUpAll(() {
        reminder = textOf(alpha);
      });

      test(
        'when a userText line holds it with Grok\'s acknowledgement of a command\'s end after it, '
        'then it draws alpha\'s notice.',
        () {
          final drawn = drawnOf(
            '$reminder\n'
            '<user_query>Briefly inform the user about the task result and perform any follow-up actions (if needed). If there\'s no follow-ups needed, don\'t explicitly say that.</user_query>',
          );

          expect(drawn, (
            ChatItemKind.notice,
            'Background command "Background sleep then echo alpha" completed (exit code 0)',
          ));
        },
      );

      test(
        'when a userText line holds it with its exit code past what an int holds, 99999999999999999999, '
        'then it draws alpha\'s notice with no exit code, as its status reads.',
        () {
          final drawn = drawnOf(
            reminder.replaceFirst(
              '(exit code: 0)',
              '(exit code: 99999999999999999999)',
            ),
          );

          expect(drawn, (
            ChatItemKind.notice,
            'Background command "Background sleep then echo alpha" completed',
          ));
        },
      );

      test(
        'when a userText line holds your words before it, '
        'then it draws your message, its whole text.',
        () {
          final text = 'Did this one end?\n$reminder';

          final drawn = drawnOf(text);

          expect(drawn, (ChatItemKind.userText, text));
        },
      );

      test(
        'when a userText line holds your words after it, '
        'then it draws your message, its whole text.',
        () {
          final text = '$reminder\nWhat did it print?';

          final drawn = drawnOf(text);

          expect(drawn, (ChatItemKind.userText, text));
        },
      );

      test(
        'when a userText line holds it with a <user_query> of yours after it, '
        'then it draws your message, its whole text.',
        () {
          final text =
              '$reminder\n<user_query>Summarize what it printed.</user_query>';

          final drawn = drawnOf(text);

          expect(drawn, (ChatItemKind.userText, text));
        },
      );

      test(
        'when a userText line holds your words between it and the subagent\'s end, '
        'then it draws your message, its whole text.',
        () {
          final text = '$reminder\nAnd then:\n${textOf(subagent)}';

          final drawn = drawnOf(text);

          expect(drawn, (ChatItemKind.userText, text));
        },
      );
    },
  );

  group(
    'Given the subagent\'s end as Grok\'s store holds it (notices-before.jsonl), a <timestamp>, a <system_notification> and Grok\'s acknowledgement,',
    () {
      late String notification;

      setUpAll(() {
        notification = textOf(subagent);
      });

      test(
        'when a userText line holds it without its <timestamp>, as Grok\'s options for a carried task\'s end write it, '
        'then it draws the subagent\'s notice.',
        () {
          final drawn = drawnOf(
            notification.substring(
              notification.indexOf('<system_notification>'),
            ),
          );

          expect(drawn, (
            ChatItemKind.notice,
            'Background agent "Reply with the word hello and nothing else." completed',
          ));
        },
      );

      test(
        'when a userText line holds it with its title as Grok escapes it for its model, Check &lt;tag&gt; &amp; literal &amp;lt;, '
        'then it draws the subagent\'s notice with the title Grok gave it, Check <tag> & literal &lt;.',
        () {
          final drawn = drawnOf(
            notification.replaceFirst(
              'title: Reply with the word hello and nothing else.',
              'title: Check &lt;tag&gt; &amp; literal &amp;lt;',
            ),
          );

          expect(drawn, (
            ChatItemKind.notice,
            'Background agent "Check <tag> & literal &lt;" completed',
          ));
        },
      );

      test(
        'when a userText line holds your words after it, '
        'then it draws your message, its whole text.',
        () {
          final text = '$notification\nThanks, now check the logs.';

          final drawn = drawnOf(text);

          expect(drawn, (ChatItemKind.userText, text));
        },
      );
    },
  );

  test(
    'Given a <system-reminder> that tells no background task\'s end, '
    'when a userText line holds it, '
    'then it draws your message, its whole text (S432).',
    () {
      const text =
          '<system-reminder>\nRemember to run the tests.\n</system-reminder>';

      final drawn = drawnOf(text);

      expect(drawn, (ChatItemKind.userText, text));
    },
  );

  group(
    'Given Grok\'s recorded session as the reader before S429 wrote it (notices-before.jsonl),',
    () {
      group('when a page of it is read and its mirror counts what went in,', () {
        late List<ChatItem> page;
        late List<DateTime> sent;

        setUpAll(() async {
          page = (await const TranscriptPager(
            adapter: grok,
          ).page([TranscriptFile(key: notices, path: fixture(before))])).items;
          sent = const GrokMirror().sentIn(fixtureLines(before));
        });

        test(
          'then what went in on the page, your six messages and Grok\'s seven notices, went in at the thirteen times its mirror counts.',
          () {
            expect(
              [
                for (final item in page)
                  if (item.kind
                      case ChatItemKind.userText || ChatItemKind.notice)
                    item.at,
              ],
              allOf(hasLength(13), sent),
            );
          },
        );
      });

      test(
        'when a page begins at Grok\'s answer to alpha\'s end and its lead is read from the items before it, '
        'then the turn is one you didn\'t start (S432 A).',
        () async {
          final items = (await const TranscriptPager(
            adapter: grok,
          ).page([TranscriptFile(key: notices, path: fixture(before))])).items;
          final split = items.indexWhere(
            (item) => item.text == 'alpha finished, exit 0.',
          );
          final reader = LeadReader(items.sublist(split));
          ChatPageLead? lead;
          for (final item in items.take(split).toList().reversed) {
            lead = reader.take(item);
            if (lead != null) break;
          }

          expect((lead ?? reader.atStart()).yours, isFalse);
        },
      );
    },
  );

  test(
    'Given Grok\'s mirror through alpha\'s end as written before S429 (notices-before.jsonl), your message, Grok\'s started, its rest at 13:27:34, and alpha\'s end at 13:27:50 that Grok hasn\'t answered yet, '
    'when the rail reads its summary, '
    'then its latest message and words are Grok\'s started before alpha\'s end.',
    () async {
      final path = '${(await scratchFolder()).path}/alpha-notice.jsonl';
      final yourTurn = linesThrough(
        before,
        'c7d891bd-1864-4c9e-9a9a-7bcd729df665:end',
      );
      final notice = linesThrough(
        before,
        '"id":"$alpha"',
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
    'Given Grok\'s mirror through its answer to alpha\'s end as written before S429 (notices-before.jsonl), your message, Grok\'s started, its rest at 13:27:34, alpha\'s end\'s turn and its rest at 13:27:58, '
    'when the rail reads its summary, '
    'then Grok last answered you at 13:27:34, the end of your turn, never at alpha\'s end\'s.',
    () async {
      final path = '${(await scratchFolder()).path}/alpha-answer.jsonl';
      final yourTurn = linesThrough(
        before,
        'c7d891bd-1864-4c9e-9a9a-7bcd729df665:end',
      );
      final noticeTurn = linesThrough(
        before,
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
