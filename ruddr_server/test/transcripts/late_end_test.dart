import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/calls/your_turn.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show chatItem, resumeNote;
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/pager.dart' show TranscriptFile;
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:ruddr_server/src/transcripts/thread_routing.dart'
    show TaggedThread, ThreadsMarked;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart';
import 'support/fixtures.dart';

/// A turn's end that Grok's transcript holds late, below what came in the turn
/// after it (S873): it's a line in the turn that goes on, never its end, as
/// its lines come and as they're read back alike. What it ends is the turn
/// before: that one's answer, its calls and its words.
void main() {
  const grok = GrokAdapter();
  final at = DateTime.utc(2026, 12, 28, 12);
  DateTime second(int n) => at.add(Duration(seconds: n));

  /// The end of Grok's turn [turn] at [ended], read once [before] messages
  /// more had come.
  String lateEnd(int turn, DateTime ended, {int before = 1}) => jsonEncode({
    ...jsonDecode(grokTurn('late', turn, ended)) as Map<String, Object?>,
    'before': before,
  });

  /// Grok's thinking of [text] at [at], its line [item].
  String thinking(int item, String text, DateTime at) => jsonEncode({
    'type': 'thinking',
    'id': 'late:$item',
    'at': at.toIso8601String(),
    'text': text,
  });

  /// Your "Look at the parser." of 12:00:01, answered at 12:00:02, and your
  /// "Look at the tests." of 12:00:03.
  final parserThenTests = [
    grokUser('late', 1, 'Look at the parser.', second(1)),
    grokReply('late', 2, 'It holds.', second(2)),
    grokUser('late', 3, 'Look at the tests.', second(3)),
  ];

  /// Grok's call of `dart test` at 12:00:04.
  final dartTest = grokCall('late', 4, 'shellToolCall', {
    'command': 'dart test',
  }, second(4));

  /// A tail of an empty transcript of Grok's, your messages marked with the
  /// chat's [threads] as the server's own tail has them, and where that is
  /// (mechanics only).
  Future<({ChatTail tail, String path, List<TailEvent> events})> tailing({
    TaggedThread? Function(int number)? threads,
  }) async {
    final path = '${(await scratchFolder()).path}/late.jsonl';
    await writeLines(path, const []);
    final tail = ChatTail(
      adapter: threads == null ? grok : ThreadsMarked(grok, threads),
      key: 'late',
      path: path,
      threadOf: threads,
    );
    final events = tailEventsOf(tail);
    await tail.ready;
    return (tail: tail, path: path, events: events);
  }

  /// When each turn [events] told ended, and whether it answered you, in
  /// order.
  List<(DateTime, bool)> ends(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailTurnFinished) (event.at, event.answered),
  ];

  group(
    'Given Grok at work on your "Look at the tests.", its turn on your message before answered and its end not read yet,',
    () {
      late ChatTail tail;
      late String path;
      late List<TailEvent> events;

      setUp(() async {
        (:tail, :path, :events) = await tailing();
        await appendLines(path, parserThenTests);
        await tail.caughtUp();
      });

      test(
        'when it calls `dart test`, and the end of the turn before comes then, '
        'then its line still names `dart test` (S873).',
        () async {
          await appendLines(path, [dartTest, lateEnd(1, second(2))]);
          await tail.caughtUp();

          expect(tail.step?.text, 'dart test');
        },
      );

      test(
        'when it thinks, and the end of the turn before comes then, '
        'then its line still says it thinks (S873).',
        () async {
          await appendLines(path, [
            thinking(4, 'Which tests cover it?', second(4)),
            lateEnd(1, second(2)),
          ]);
          await tail.caughtUp();

          expect(tail.step?.kind, ChatStepKind.thinking);
        },
      );

      test(
        'when it writes its answer, and the end of the turn before comes then, '
        'then its line still says it works (S873).',
        () async {
          await appendLines(path, [
            grokReply('late', 4, 'They pass.', second(4)),
            lateEnd(1, second(2)),
          ]);
          await tail.caughtUp();

          expect(tail.step?.kind, ChatStepKind.working);
        },
      );

      test(
        'when it writes its answer, the end of the turn before comes then, and its own at 12:00:05, '
        'then each turn ended once, and each answered you (S873).',
        () async {
          await appendLines(path, [
            grokReply('late', 4, 'They pass.', second(4)),
            lateEnd(1, second(2)),
            grokTurn('late', 2, second(5)),
          ]);
          await tail.caughtUp();

          expect(ends(events), [(second(2), true), (second(5), true)]);
        },
      );

      test(
        'when the end of the turn before comes, then its answer, and its own end at 12:00:05, '
        'then each turn ended once, and each answered you (S873).',
        () async {
          await appendLines(path, [
            lateEnd(1, second(2)),
            grokReply('late', 4, 'They pass.', second(4)),
            grokTurn('late', 2, second(5)),
          ]);
          await tail.caughtUp();

          expect(ends(events), [(second(2), true), (second(5), true)]);
        },
      );

      test(
        'when it calls `dart test`, the end of the turn before comes then, and it ends with no answer at 12:00:05, '
        'then the turn before answered you, and this one didn\'t (S873).',
        () async {
          await appendLines(path, [
            dartTest,
            lateEnd(1, second(2)),
            grokTurn('late', 2, second(5)),
          ]);
          await tail.caughtUp();

          expect(ends(events), [(second(2), true), (second(5), false)]);
        },
      );
    },
  );

  test(
    'Given Grok\'s turn on your "Look at the parser." that ended with no answer, '
    'when it answers your next message, and the end of the turn before comes then, '
    'then the turn before didn\'t answer you (S873).',
    () async {
      final (:tail, :path, :events) = await tailing();

      await appendLines(path, [
        grokUser('late', 1, 'Look at the parser.', second(1)),
        grokUser('late', 3, 'Look at the tests.', second(3)),
        grokReply('late', 4, 'They pass.', second(4)),
        lateEnd(1, second(2)),
      ]);
      await tail.caughtUp();

      expect(ends(events), [(second(2), false)]);
    },
  );

  group(
    'Given Grok\'s transcript of your "Look at the tests." under way, its `dart test` called, its answer written, and the end of the turn before below them,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/late.jsonl';
        await writeLines(path, [
          ...parserThenTests,
          dartTest,
          grokReply('late', 5, 'They pass.', second(5)),
          lateEnd(1, second(2)),
        ]);
      });

      test(
        'when the server starts there, and the turn ends at 12:00:06, '
        'then that turn answered you, as it does live (S873).',
        () async {
          final tail = ChatTail(adapter: grok, key: 'late', path: path);
          final events = tailEventsOf(tail);
          await tail.ready;
          await appendLines(path, [grokTurn('late', 2, second(6))]);
          await tail.caughtUp();

          expect(ends(events), [(second(6), true)]);
        },
      );

      test(
        'when the turn ends at 12:00:06, and the transcript is read back, '
        'then you were last answered at 12:00:06, and no more at the end read late (S873).',
        () async {
          await appendLines(path, [grokTurn('late', 2, second(6))]);

          final summary = await summarize(
            [TranscriptFile(key: 'late', path: path)],
            grok,
          );

          expect(summary.answeredAt, second(6));
        },
      );

      test(
        'when the transcript is read back with that turn under way, '
        'then you were last answered at 12:00:02, as the turn before ended (S873).',
        () async {
          final summary = await summarize(
            [TranscriptFile(key: 'late', path: path)],
            grok,
          );

          expect(summary.answeredAt, second(2));
        },
      );
    },
  );

  test(
    'Given two turns of Grok\'s whose ends, at 12:00:02 and 12:00:04, came together once it was at work on your third message, '
    'when the transcript is read back, '
    'then the newest turn that ended stands where it does live (S873).',
    () async {
      final (:tail, :path, :events) = await tailing();
      await appendLines(path, [
        ...parserThenTests,
        grokReply('late', 4, 'They pass.', second(4)),
        grokUser('late', 5, 'Look at the docs.', second(5)),
        lateEnd(1, second(2), before: 2),
        lateEnd(2, second(4)),
      ]);
      await tail.caughtUp();

      final summary = await summarize(
        [TranscriptFile(key: 'late', path: path)],
        grok,
      );

      final live = events.whereType<TailTurnFinished>().last;
      final kept = summary.places[SummaryPart.ended];
      expect(
        (kept?.at, '${kept?.place}'),
        (second(4), '${live.place}'),
      );
    },
  );

  test(
    'Given Grok\'s turn on your message under way since the one its own background command\'s end began, that one\'s end read late below it, '
    'when whether the turn that ended was yours is read back, '
    'then it wasn\'t (S873).',
    () async {
      final path = '${(await scratchFolder()).path}/late.jsonl';
      await writeLines(path, [
        grokUser('late', 1, 'Look at the parser.', second(-9)),
        grokTurn('late', 1, second(-8)),
        grokNotice('late', 2, 'Parser tests', second(1)),
        grokReply('late', 3, 'They pass.', second(2)),
        grokUser('late', 4, 'Look at the tests.', second(3)),
        lateEnd(2, second(2)),
      ]);

      final yours = await yourTurnEndingAt(
        [TranscriptFile(key: 'late', path: path)],
        grok,
        second(2),
      );

      expect(yours, isFalse);
    },
  );

  test(
    'Given Grok\'s answer in your thread t4, and your next message there under way, '
    'when the end of the turn before comes, and then its answer, '
    'then that answer goes to the thread (S873).',
    () async {
      final (:tail, :path, :events) = await tailing(
        threads: (number) => number == 4 ? (id: 44, words: null) : null,
      );

      await appendLines(path, [
        grokUser('late', 1, '[thread t4 · Parser] Does it hold?', second(1)),
        grokReply('late', 2, 'It holds.', second(2)),
        grokUser('late', 3, '[thread t4 · Parser] And its tests?', second(3)),
        lateEnd(1, second(2)),
        grokReply('late', 4, 'They pass.', second(4)),
      ]);
      await tail.caughtUp();

      final answer = [
        for (final event in events)
          if (event is TailItems) ...event.items,
      ].singleWhere((item) => item.text == 'They pass.');
      expect(answer.threadId, 44);
    },
  );

  group(
    'Given Grok\'s answer in your thread t4, and its own background command\'s end, which began its next turn, answered at 12:00:04,',
    () {
      late ChatTail tail;
      late String path;
      late List<TailEvent> events;

      final above = [
        grokUser('late', 1, '[thread t4 · Parser] Does it hold?', second(1)),
        grokReply('late', 2, 'It holds.', second(2)),
      ];
      // Where the line of its command's end starts.
      final noticeAt = utf8
          .encode([for (final line in above) '$line\n'].join())
          .length;

      setUp(() async {
        (:tail, :path, :events) = await tailing(
          threads: (number) => number == 4 ? (id: 44, words: null) : null,
        );
        await appendLines(path, [
          ...above,
          grokNotice('late', 3, 'Parser tests', second(3)),
          grokReply('late', 4, 'They pass.', second(4)),
        ]);
        await tail.caughtUp();
      });

      group('when the end of the turn before comes then,', () {
        setUp(() async {
          await appendLines(path, [lateEnd(1, second(2))]);
          await tail.caughtUp();
        });

        test(
          'then the second answer is in the chat, the first alone in the thread (S873).',
          () {
            expect(
              [
                for (final event in events)
                  if (event is TailItems)
                    for (final item in event.items)
                      if (item.kind == ChatItemKind.assistantText)
                        (item.text, item.threadId),
              ],
              [('It holds.', 44), ('They pass.', null)],
            );
          },
        );

        test(
          'then the thread\'s turn ended where the next one begins (S873).',
          () {
            expect(events.whereType<TailThreadSpan>().last.end, noticeAt);
          },
        );
      });
    },
  );

  group(
    'Given Grok\'s answer of 12:00:02 with a link to http://localhost:5173/tide, and its own background command\'s end, which began its next turn, answered at 12:00:04 with a link to http://localhost:5173/harbor,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/late.jsonl';
        await writeLines(path, [
          grokUser('late', 1, 'Where does it run?', second(1)),
          grokReply('late', 2, 'At http://localhost:5173/tide.', second(2)),
          grokNotice('late', 3, 'Parser tests', second(3)),
          grokReply('late', 4, 'See http://localhost:5173/harbor.', second(4)),
        ]);
      });

      test(
        'when the end of the turn before comes then, and its chat\'s links are read, '
        'then they hold the first answer\'s, and not yet the second\'s (S873).',
        () async {
          await appendLines(path, [lateEnd(1, second(2))]);

          final read = await ChatLinkReader().read(1, AgentKind.grok, [path]);

          expect(
            [for (final link in read.links) link.url],
            ['http://localhost:5173/tide'],
          );
        },
      );

      test(
        'when a server from before S873 read its chat\'s links and kept them, the end of the turn before comes, and this one reads them, '
        'then they hold the first answer\'s, and not yet the second\'s (S873).',
        () async {
          final kept = (await scratchFolder()).path;
          await File('$kept/1.json').writeAsString(
            jsonEncode({
              'transcripts': {
                path: {
                  'rule': 2,
                  'readTo': await File(path).length(),
                  'links': <String, Object?>{},
                  'artifacts': <String, Object?>{},
                  'last': {
                    'at': second(4).toIso8601String(),
                    'message': 'late:4',
                    'links': [
                      {'url': 'http://localhost:5173/harbor', 'words': null},
                    ],
                  },
                },
              },
            }),
          );
          await appendLines(path, [lateEnd(1, second(2))]);

          final read = await ChatLinkReader(
            directory: kept,
          ).read(1, AgentKind.grok, [path]);

          expect(
            [for (final link in read.links) link.url],
            ['http://localhost:5173/tide'],
          );
        },
      );

      test(
        'when its chat\'s links are read and kept, the end of the turn before comes, and a server started since reads them, '
        'then they hold the first answer\'s, and not yet the second\'s (S873).',
        () async {
          final kept = (await scratchFolder()).path;
          await ChatLinkReader(directory: kept).read(1, AgentKind.grok, [path]);
          await appendLines(path, [lateEnd(1, second(2))]);

          final read = await ChatLinkReader(
            directory: kept,
          ).read(1, AgentKind.grok, [path]);

          expect(
            [for (final link in read.links) link.url],
            ['http://localhost:5173/tide'],
          );
        },
      );
    },
  );

  group(
    'Given Grok\'s answer of 12:00:02 to your message, with a link to http://localhost:5173/tide, and its own background command\'s end, whose turn called `dart test` and stopped on its login at 12:00:05,',
    () {
      late ChatTail tail;
      late String path;
      late List<TailEvent> events;

      setUp(() async {
        (:tail, :path, :events) = await tailing();
        await appendLines(path, [
          grokUser('late', 1, 'Where does it run?', second(1)),
          grokReply('late', 2, 'At http://localhost:5173/tide.', second(2)),
          grokNotice('late', 3, 'Parser tests', second(3)),
          dartTest,
          jsonEncode({
            'grok': 'stop',
            'id': 'grok:late:stop:1',
            'cause': 'login',
            'at': second(5).toIso8601String(),
          }),
        ]);
        await tail.caughtUp();
      });

      test(
        'when the end of the turn before comes then, and its chat\'s links are read, '
        'then they hold that answer\'s (S873).',
        () async {
          await appendLines(path, [lateEnd(1, second(2))]);

          final read = await ChatLinkReader().read(1, AgentKind.grok, [path]);

          expect(
            [for (final link in read.links) link.url],
            ['http://localhost:5173/tide'],
          );
        },
      );

      group(
        'when the end of the turn before comes then, and Ruddr\'s resume goes on with the turn the login stopped, its words at 12:00:07 and its end at 12:00:08,',
        () {
          late TranscriptSummary readBack;

          setUp(() async {
            await appendLines(path, [
              lateEnd(1, second(2)),
              grokUser('late', 5, resumeNote, second(6)),
              grokReply('late', 6, 'They pass.', second(7)),
              grokTurn('late', 3, second(8)),
            ]);
            await tail.caughtUp();
            readBack = await summarize(
              [TranscriptFile(key: 'late', path: path)],
              grok,
            );
          });

          test(
            'then that turn, which you didn\'t ask for, doesn\'t answer you (S873).',
            () {
              expect(ends(events).last, (second(8), false));
            },
          );

          test(
            'then the transcript read back says you were last answered at 12:00:02 (S873).',
            () {
              expect(readBack.answeredAt, second(2));
            },
          );
        },
      );
    },
  );

  // Grok's transcript holds a call once it ended, so none of its shows
  // running: what a late end leaves running is told of entries as an agent
  // that writes a call as it starts would have them.
  group(
    'Given a call running in the turn before, one running in the turn under way since your message, and the end of the turn before, read late, below them,',
    () {
      ItemEntry callOf(String id, DateTime at) => ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.toolCall,
          at: at,
          toolCallId: id,
          running: true,
        ),
      );
      final before = callOf('before', second(1));
      final message = ItemEntry(
        chatItem(
          id: 'message',
          kind: ChatItemKind.userText,
          at: second(3),
          text: 'Look at the tests.',
        ),
        typedIn: true,
      );
      final since = callOf('since', second(4));
      final end = TurnFinished(at: second(2), before: 1);

      test(
        'when they are read as they come, '
        'then the call of the turn under way runs on alone (S873).',
        () {
          final calls = RunningCalls()
            ..take(before, at: 0)
            ..take(message, at: 100)
            ..take(since, at: 200)
            ..take(end, at: 300)
            ..turnEndedAt(99);

          expect([for (final call in calls.running) call.id], ['since']);
        },
      );

      test(
        'when they are read back, '
        'then the call of the turn under way runs on alone (S873).',
        () {
          final calls = RunningCalls();
          final running = <String>[];
          for (final (at, entry) in [
            (300, end),
            (200, since),
            (100, message),
            (0, before),
          ]) {
            calls.takeNewer(entry, at: at);
            if (entry case ItemEntry(
              :final item,
            ) when RunningCalls.runs(calls.of(item))) {
              running.add(item.id);
            }
          }

          expect(running, ['since']);
        },
      );
    },
  );
}
