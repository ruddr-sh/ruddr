import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:test/test.dart';

/// What the thread draws of a chat's items, counted as the app's
/// `entriesOf` folds them (S119; thread.dart), for the chat's map: the
/// rules its tests through a chat's sessions don't reach
/// (test/chats/chat_map_test.dart).
void main() {
  /// [kind]'s item [id] at [minute] past 10:00 on 16 November, with
  /// [toolCallId], [messageId] and [threadId], a message to you where [toYou].
  ChatItem item(
    ChatItemKind kind,
    String id,
    int minute, {
    String? toolCallId,
    String? messageId,
    int? threadId,
    bool? toYou,
  }) => ChatItem(
    id: id,
    kind: kind,
    toolCallId: toolCallId,
    messageId: messageId,
    threadId: threadId,
    toYou: toYou,
    truncated: false,
    running: false,
    queued: false,
    at: DateTime.utc(2026, 11, 16, 10, minute),
  );

  /// What [items], the chat's whole, folded from its start for a chat made
  /// at [createdAt], counts: (bubbles, runs, lines alone).
  (int, int, int) countsOf(List<ChatItem> items, {DateTime? createdAt}) {
    final counts = (ThreadFold(createdAt: createdAt)..takeAll(items)).cut();
    return (counts.messages, counts.runs, counts.lines);
  }

  test(
    'Given your message, then the agent\'s reply in two blocks of one message, '
    'when they are folded, '
    'then they are two bubbles: the blocks are one.',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.assistantText, 'r1a', 1, messageId: 'msg_1'),
        item(ChatItemKind.assistantText, 'r1b', 1, messageId: 'msg_1'),
      ]);

      expect(counts, (2, 0, 0));
    },
  );

  test(
    'Given your message, a call that left a job running, the agent\'s words ending its turn, then the job\'s notice and the agent\'s reply, '
    'when they are folded, '
    'then the notice starts a turn of yours, its reply a bubble: two bubbles before it and one after, the call and the notice two runs.',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'job'),
        item(ChatItemKind.assistantText, 'r1', 2, messageId: 'msg_1'),
        item(ChatItemKind.notice, 'n1', 3, toolCallId: 'job'),
        item(ChatItemKind.assistantText, 'r2', 4, messageId: 'msg_2'),
      ]);

      expect(counts, (3, 2, 0));
    },
  );

  test(
    'Given another agent\'s mail, a call and the agent\'s words, then a call, words to you in two blocks of one message, as your note\'s turn ends, and another mail with the agent\'s words, '
    'when they are folded, '
    'then the words to you are one bubble between the run before them and the run after (S941).',
    () {
      final counts = countsOf([
        item(ChatItemKind.fromAgent, 'm1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'look'),
        item(ChatItemKind.assistantText, 'r1', 2, messageId: 'msg_1'),
        item(ChatItemKind.toolCall, 'c2', 3, toolCallId: 'read'),
        item(
          ChatItemKind.assistantText,
          'r2a',
          4,
          messageId: 'msg_2',
          toYou: true,
        ),
        item(
          ChatItemKind.assistantText,
          'r2b',
          4,
          messageId: 'msg_2',
          toYou: true,
        ),
        item(ChatItemKind.fromAgent, 'm2', 5),
        item(ChatItemKind.assistantText, 'r3', 6, messageId: 'msg_3'),
      ]);

      expect(counts, (1, 2, 0));
    },
  );

  test(
    'Given your message, a call and a lone `·`, then another agent\'s mail, a call and the agent\'s answer to it, '
    'when they are folded, '
    'then your message is the only bubble, and all the rest one run (S966).',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'publish'),
        item(ChatItemKind.quietEnd, 'q1', 2),
        item(ChatItemKind.fromAgent, 'm1', 3),
        item(ChatItemKind.toolCall, 'c2', 4, toolCallId: 'look'),
        item(ChatItemKind.assistantText, 'r1', 5, messageId: 'msg_1'),
      ]);

      expect(counts, (1, 1, 0));
    },
  );

  test(
    'Given your message, a call that left a job running and a lone `·`, another agent\'s mail and a lone `·`, then the job\'s notice and the agent\'s words, '
    'when they are folded, '
    'then the notice starts a turn of yours, its words a bubble (S966).',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'job'),
        item(ChatItemKind.quietEnd, 'q1', 2),
        item(ChatItemKind.fromAgent, 'm1', 3),
        item(ChatItemKind.quietEnd, 'q2', 4),
        item(ChatItemKind.notice, 'n1', 5, toolCallId: 'job'),
        item(ChatItemKind.assistantText, 'r1', 6, messageId: 'msg_1'),
      ]);

      expect(counts, (2, 1, 0));
    },
  );

  test(
    'Given your message, a call and the agent\'s answer, then a unit\'s step that Ruddr typed in, a call and the agent\'s words on it, '
    'when they are folded, '
    'then your message and its answer are the only bubbles, and the words on the step are in its run (S966).',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'publish'),
        item(ChatItemKind.assistantText, 'r1', 2, messageId: 'msg_1'),
        item(ChatItemKind.quietStart, 'w1', 3),
        item(ChatItemKind.toolCall, 'c2', 4, toolCallId: 'look'),
        item(ChatItemKind.assistantText, 'r2', 5, messageId: 'msg_2'),
      ]);

      expect(counts, (2, 2, 0));
    },
  );

  test(
    'Given another agent\'s mail and the agent\'s words, then an ask you sent as its box came, a call and the agent\'s reply, '
    'when they are folded, '
    'then the ask draws nothing and opens a turn of yours: the mail\'s run, the call\'s, and the reply a bubble (S900).',
    () {
      final counts = countsOf([
        item(ChatItemKind.fromAgent, 'm1', 0),
        item(ChatItemKind.assistantText, 'r1', 1, messageId: 'msg_1'),
        item(ChatItemKind.yourAsk, 'a1', 2),
        item(ChatItemKind.toolCall, 'c1', 3, toolCallId: 'read'),
        item(ChatItemKind.assistantText, 'r2', 4, messageId: 'msg_2'),
      ]);

      expect(counts, (1, 2, 0));
    },
  );

  test(
    'Given another agent\'s mail that came before the chat was made, then the agent\'s reply, '
    'when they are folded for a chat made at 10:05, '
    'then the turn is yours, the reply a bubble after the mail\'s run.',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.assistantText, 'r1', 1, messageId: 'msg_1'),
        item(ChatItemKind.fromAgent, 'm1', 2),
        item(ChatItemKind.assistantText, 'r2', 3, messageId: 'msg_2'),
      ], createdAt: DateTime.utc(2026, 11, 16, 10, 5));

      expect(counts, (3, 1, 0));
    },
  );

  test(
    'Given your message, then your message in a thread, its turn\'s reply there, and the agent\'s reply in the chat, '
    'when they are folded, '
    'then the thread\'s are left out: two bubbles.',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.userText, 't1', 1, threadId: 4),
        item(
          ChatItemKind.assistantText,
          't1r',
          2,
          messageId: 'msg_t',
          threadId: 4,
        ),
        item(ChatItemKind.assistantText, 'r1', 3, messageId: 'msg_1'),
      ]);

      expect(counts, (2, 0, 0));
    },
  );

  test(
    'Given your message, a thinking, a call and its result, a compaction, then the agent\'s reply, '
    'when they are folded, '
    'then the thinking and the result draw nothing, and the call and the compaction are one run between two bubbles (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.thinking, 'h1', 1),
        item(ChatItemKind.toolCall, 'c1', 2, toolCallId: 'call'),
        item(ChatItemKind.toolResult, 'o1', 3, toolCallId: 'call'),
        item(ChatItemKind.compaction, 'k1', 4),
        item(ChatItemKind.assistantText, 'r1', 5, messageId: 'msg_1'),
      ]);

      expect(counts, (2, 1, 0));
    },
  );

  test(
    'Given two compactions among three calls, '
    'when they are folded, '
    'then all five are one run (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.toolCall, 'c1', 0, toolCallId: 'ls'),
        item(ChatItemKind.compaction, 'k1', 1),
        item(ChatItemKind.toolCall, 'c2', 2, toolCallId: 'send'),
        item(ChatItemKind.compaction, 'k2', 3),
        item(ChatItemKind.toolCall, 'c3', 4, toolCallId: 'status'),
      ]);

      expect(counts, (0, 1, 0));
    },
  );

  test(
    'Given your message, two compactions in a row and a call, '
    'when they are folded, '
    'then the three are one run after your message (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.compaction, 'k1', 1),
        item(ChatItemKind.compaction, 'k2', 2),
        item(ChatItemKind.toolCall, 'c1', 3, toolCallId: 'ls'),
      ]);

      expect(counts, (1, 1, 0));
    },
  );

  test(
    'Given a compaction at rest between the agent\'s reply and your message, '
    'when they are folded, '
    'then it is a run of its own between two bubbles (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.assistantText, 'r1', 0, messageId: 'msg_1'),
        item(ChatItemKind.compaction, 'k1', 1),
        item(ChatItemKind.userText, 'p1', 2),
      ]);

      expect(counts, (2, 1, 0));
    },
  );

  test(
    'Given the agent\'s reply, then a compaction at rest, another agent\'s mail and the agent\'s words, '
    'when they are folded, '
    'then the reply is the only bubble, and the rest one run: the compaction starts no turn (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.assistantText, 'r1', 0, messageId: 'msg_1'),
        item(ChatItemKind.compaction, 'k1', 1),
        item(ChatItemKind.fromAgent, 'm1', 2),
        item(ChatItemKind.assistantText, 'r2', 3, messageId: 'msg_2'),
      ]);

      expect(counts, (1, 1, 0));
    },
  );

  test(
    'Given your message, a call and a compaction, then another agent\'s mail and the agent\'s words, '
    'when they are folded, '
    'then the words are a bubble: the compaction ends no turn of yours (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'ls'),
        item(ChatItemKind.compaction, 'k1', 2),
        item(ChatItemKind.fromAgent, 'm1', 3),
        item(ChatItemKind.assistantText, 'r1', 4, messageId: 'msg_1'),
      ]);

      expect(counts, (2, 1, 0));
    },
  );

  test(
    'Given a call, the chat\'s move to another agent, a compaction and a call, '
    'when they are folded, '
    'then the move stands alone, and the compaction is in the run after it (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.toolCall, 'c1', 0, toolCallId: 'ls'),
        item(ChatItemKind.switchedAgent, 'move', 1),
        item(ChatItemKind.compaction, 'k1', 2),
        item(ChatItemKind.toolCall, 'c2', 3, toolCallId: 'send'),
      ]);

      expect(counts, (0, 2, 1));
    },
  );

  test(
    'Given the agent\'s reply and a compaction at rest that resumes it, then Ruddr\'s resume and a call, '
    'when they are folded, '
    'then the three are one run (S1032).',
    () {
      final counts = countsOf([
        item(ChatItemKind.assistantText, 'r1', 0, messageId: 'msg_1'),
        item(ChatItemKind.compaction, 'k1', 1),
        item(ChatItemKind.notice, 'resume', 2).copyWith(ruddrResume: true),
        item(ChatItemKind.toolCall, 'c1', 3, toolCallId: 'ls'),
      ]);

      expect(counts, (1, 1, 0));
    },
  );

  test(
    'Given a call cut short and a compaction that resumes its agent, then Ruddr\'s resume and a call, '
    'when they are folded, '
    'then the resume starts a run of its own after the cut one (A165).',
    () {
      final counts = countsOf([
        item(ChatItemKind.toolCall, 'c1', 0, toolCallId: 'cut'),
        item(ChatItemKind.compaction, 'k1', 1),
        item(ChatItemKind.notice, 'resume', 2).copyWith(ruddrResume: true),
        item(ChatItemKind.toolCall, 'c2', 3, toolCallId: 'ls'),
      ]);

      expect(counts, (0, 2, 0));
    },
  );

  group(
    'Given a fold that took the agent\'s reply and a compaction at rest,',
    () {
      late ThreadFold fold;

      setUp(() {
        fold = ThreadFold()
          ..takeAll([
            item(ChatItemKind.assistantText, 'r1', 0, messageId: 'msg_1'),
            item(ChatItemKind.compaction, 'k1', 1),
          ]);
      });

      test(
        'when it is cut, kept and read back, and Ruddr\'s resume comes, '
        'then it joins the compaction\'s run before the cut: the next stretch starts nothing (S1032).',
        () {
          fold.cut();
          final kept = ThreadFold.fromJson(fold.toJson())!
            ..take(
              item(ChatItemKind.notice, 'resume', 2).copyWith(
                ruddrResume: true,
              ),
            );

          final next = kept.cut();

          expect((next.messages, next.runs, next.lines), (0, 0, 0));
        },
      );
    },
  );

  test(
    'Given your message and a call its limit cut short, then Ruddr\'s resume, a call and the agent\'s report, '
    'when they are folded, '
    'then the resume starts a run of its own with the call, and the report is a bubble in your turn: two bubbles and two runs.',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'failed'),
        item(ChatItemKind.notice, 'resume', 2).copyWith(ruddrResume: true),
        item(ChatItemKind.toolCall, 'c2', 3, toolCallId: 'check'),
        item(ChatItemKind.assistantText, 'r1', 4, messageId: 'msg_1'),
      ]);

      expect(counts, (2, 2, 0));
    },
  );

  test(
    'Given your message and the agent\'s answer, then a member\'s mail and a call its limit cut short, then Ruddr\'s resume and the agent\'s words, '
    'when they are folded, '
    'then the words are a line of the resume\'s run, in the mail\'s turn: two bubbles and two runs.',
    () {
      final counts = countsOf([
        item(ChatItemKind.userText, 'p1', 0),
        item(ChatItemKind.assistantText, 'r1', 1, messageId: 'msg_1'),
        item(ChatItemKind.fromAgent, 'mail', 2),
        item(ChatItemKind.toolCall, 'c1', 3, toolCallId: 'failed'),
        item(ChatItemKind.notice, 'resume', 4).copyWith(ruddrResume: true),
        item(ChatItemKind.assistantText, 'r2', 5, messageId: 'msg_2'),
      ]);

      expect(counts, (2, 2, 0));
    },
  );

  test(
    'Given your message and a call its limit cut short, then Ruddr\'s resume and a call, '
    'when they are folded, '
    'then the turn they leave is yours and started by your message, as a page\'s cursor names it.',
    () {
      final fold = ThreadFold()
        ..takeAll([
          item(ChatItemKind.userText, 'p1', 0),
          item(ChatItemKind.toolCall, 'c1', 1, toolCallId: 'failed'),
          item(ChatItemKind.notice, 'resume', 2).copyWith(ruddrResume: true),
          item(ChatItemKind.toolCall, 'c2', 3, toolCallId: 'check'),
        ]);

      expect((fold.yours, fold.turnStart), (true, 'p1'));
    },
  );

  group(
    'Given a fold that took your message and the agent\'s first block of its reply,',
    () {
      late ThreadFold fold;

      setUp(() {
        fold = ThreadFold()
          ..takeAll([
            item(ChatItemKind.userText, 'p1', 0),
            item(ChatItemKind.assistantText, 'r1a', 1, messageId: 'msg_1'),
          ]);
      });

      test(
        'when it is cut, kept and read back, and the reply\'s second block comes, '
        'then the block joins the bubble before the cut: the next stretch starts nothing.',
        () {
          fold.cut();
          final kept = ThreadFold.fromJson(fold.toJson())!
            ..take(
              item(ChatItemKind.assistantText, 'r1b', 2, messageId: 'msg_1'),
            );

          final next = kept.cut();

          expect((next.messages, next.runs, next.lines), (0, 0, 0));
        },
      );
    },
  );
}
