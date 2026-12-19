import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeInterrupt, claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/resume_world.dart' show claudeApiError;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

// Claude Code writes a reply of its own, its model `<synthetic>`, as a
// session it resumes after an interrupt starts: "No response requested."
// (S529, D4; claude/transcripts/goal.jsonl:95). Nobody wrote it, so the
// Claude adapter reads it as nothing (L463): a history page draws no item
// for it, the live tail adds none, and the turn before it reads as it did,
// interrupted. Its API error lines, `<synthetic>` too, still draw their
// words and tell their failure (S146).
void main() {
  const claude = ClaudeAdapter();

  /// A time on 19 December 2026, in UTC.
  DateTime at(int hour, int minute, [int second = 0]) =>
      DateTime.utc(2026, 12, 19, hour, minute, second);

  /// What each item in [items] is and says.
  List<(ChatItemKind, String?)> drawn(Iterable<ChatItem> items) => [
    for (final item in items) (item.kind, item.text),
  ];

  group(
    'Given a Claude transcript where your message at 10:00 was answered by its turn end at 10:00:06, '
    'and your next at 10:10 you interrupted at 10:11, '
    'and Claude, resumed, wrote "No response requested." of its own at 10:20,',
    () {
      final lines = [
        claudePrompt('p1', 'Is the parser done?', at(10, 0)),
        claudeReply('r1', 'Yes, merged.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt('p2', 'Now the lexer.', at(10, 10)),
        claudeInterrupt('i1', at(10, 11)),
        claudeReply(
          'made-up',
          'No response requested.',
          at(10, 20),
          tokens: 0,
          model: '<synthetic>',
        ),
      ];

      test(
        'when a history page of it is read, '
        'then it draws your messages, the reply and the interrupt, and no item for Claude\'s own line.',
        () async {
          final path = '${(await scratchFolder()).path}/paged.jsonl';
          await writeLines(path, lines);

          final page = await const TranscriptPager(
            adapter: claude,
          ).page([TranscriptFile(key: 'paged', path: path)]);

          expect(drawn(page.items), [
            (ChatItemKind.userText, 'Is the parser done?'),
            (ChatItemKind.assistantText, 'Yes, merged.'),
            (ChatItemKind.userText, 'Now the lexer.'),
            (ChatItemKind.notice, 'Request interrupted by user'),
          ]);
        },
      );

      test(
        'when the live tail reads it as it is written, with a turn\'s end at 11:00 after it, '
        'then it adds your messages, the reply and the interrupt, and no item for Claude\'s own line.',
        () async {
          final path = '${(await scratchFolder()).path}/tailed.jsonl';
          await File(path).writeAsString('');
          final tail = ChatTail(
            adapter: claude,
            key: 'tailed',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          final events = tailEventsOf(tail);
          await tail.ready;
          await appendLines(path, [
            ...lines,
            claudeTurnEnd('marker', at(11, 0)),
          ]);
          await until(
            () => events.whereType<TailTurnFinished>().length == 2,
            what: 'the tail to end the turns at 10:00:06 and 11:00',
          );

          expect(
            drawn([
              for (final event in events.whereType<TailItems>()) ...event.items,
            ]),
            [
              (ChatItemKind.userText, 'Is the parser done?'),
              (ChatItemKind.assistantText, 'Yes, merged.'),
              (ChatItemKind.userText, 'Now the lexer.'),
              (ChatItemKind.notice, 'Request interrupted by user'),
            ],
          );
        },
      );

      test(
        'when its summary is read, '
        'then its latest words are your "Now the lexer.", its turn interrupted at 10:11, as without Claude\'s own line.',
        () async {
          final path = '${(await scratchFolder()).path}/summarized.jsonl';
          await writeLines(path, lines);

          final summary = await summarize([
            TranscriptFile(key: 'summarized', path: path),
          ], claude);

          expect(
            (
              summary.latestWords?.text,
              summary.lastTurnEnding?.kind,
              summary.lastTurnEnding?.at,
              summary.answeredAt,
            ),
            (
              'Now the lexer.',
              TurnEndKind.interrupted,
              at(10, 11),
              at(10, 0, 6),
            ),
          );
        },
      );
    },
  );

  test(
    'Given Claude\'s API error line of its own, its model <synthetic>, for a refused connection at 10:11, '
    'when the Claude adapter reads it, '
    'then it draws its words, and tells its turn failed on a lost connection, as before.',
    () {
      final entry = claude.parse(
        claudeApiError(
          'refused',
          'API Error: Connection refused',
          at(10, 11),
          error: 'server_error',
          apiError: 'connection_failed',
        ),
      );

      expect(
        switch (entry) {
          ItemEntry(:final item, :final failure?) => (
            item.kind,
            item.text,
            failure.cause,
          ),
          _ => null,
        },
        (
          ChatItemKind.assistantText,
          'API Error: Connection refused',
          InterruptionCause.connection,
        ),
      );
    },
  );
}
