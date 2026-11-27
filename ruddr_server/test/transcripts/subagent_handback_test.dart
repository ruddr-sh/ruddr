import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A background sub-agent's hand-back is never your message, even for a
/// moment (L176): Claude queues it as `<agent-message from="…">`, which
/// names no origin, before the line where it goes in names it as another
/// agent's. L176's probe (fixtures/README.md) took two, one at rest and
/// one mid-turn.
void main() {
  const claude = ClaudeAdapter();
  const handBack = '[Subagent hand-back]';
  const session = 'claude/subagent_handback.jsonl';

  /// Whether [item] is a message of yours holding a hand-back.
  bool yoursWithHandBack(ChatItem item) =>
      item.kind == ChatItemKind.userText &&
      (item.text ?? '').contains(handBack);

  group(
    "Given a tail following an empty transcript, and L176's probe session,",
    () {
      late ChatTail tail;
      late String path;
      late List<TailEvent> events;
      late List<String> lines;
      // Your queued messages after each line the tail read, as it read them.
      late List<List<ChatItem>> queuedAfter;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/handback.jsonl';
        await File(path).writeAsString('');
        tail = ChatTail(
          adapter: claude,
          key: 'handback',
          path: path,
          typedByRuddr: typedThroughHc,
        );
        events = <TailEvent>[];
        final subscription = tail.events.listen(events.add);
        addTearDown(() async {
          await subscription.cancel();
          await tail.close();
        });
        await tail.ready;
        lines = fixtureLines(session);
      });

      group(
        'when its lines are written one at a time, each read before the next,',
        () {
          setUpAll(() async {
            queuedAfter = [];
            for (final (index, line) in lines.indexed) {
              await appendLines(path, [line]);
              await until(
                () => events.whereType<TailWrote>().length > index,
                what: 'line ${index + 1} read',
              );
              queuedAfter.add(tail.queued);
            }
          });

          test('then no hand-back is ever queued as yours.', () {
            final queuedHandBacks = [
              for (final (index, queued) in queuedAfter.indexed)
                for (final item in queued)
                  if (yoursWithHandBack(item)) 'after line ${index + 1}',
            ];

            expect(queuedHandBacks, isEmpty);
          });

          test('then no hand-back ever comes as a message of yours.', () {
            final yours = [
              for (final event in events)
                if (event is TailItems)
                  for (final item in event.items)
                    if (yoursWithHandBack(item)) item.id,
            ];

            expect(yours, isEmpty);
          });

          test(
            'then each hand-back comes once, as general-purpose\'s message, its report its text.',
            () {
              final fromAgents = [
                for (final event in events)
                  if (event is TailItems)
                    for (final item in event.items)
                      if (item.kind == ChatItemKind.fromAgent) item,
              ];

              expect(
                [
                  for (final item in fromAgents)
                    (item.fromName, item.text!.startsWith(handBack)),
                ],
                [('general-purpose', true), ('general-purpose', true)],
              );
            },
          );

          test(
            "then your messages sent while it worked still show queued.",
            () {
              final queuedTexts = {
                for (final queued in queuedAfter)
                  for (final item in queued) item.text,
              };

              expect(queuedTexts, {
                'Also end your reply with the word blue.',
                'Reply with one word: second.',
                'Reply with one word: third.',
                'Reply with one word: fourth.',
              });
            },
          );
        },
      );
    },
  );

  group(
    "Given L176's probe session written up to its first hand-back's enqueue,",
    () {
      late String path;

      setUp(() async {
        final lines = fixtureLines(session);
        final enqueued = lines.indexWhere(
          (line) =>
              line.contains('"queue-operation"') &&
              line.contains('<agent-message'),
        );
        path = '${(await scratchFolder()).path}/handback.jsonl';
        await writeLines(path, lines.take(enqueued + 1));
      });

      test(
        'when a tail starts at its end, '
        'then nothing of yours is queued, though the agent\'s queue holds the hand-back.',
        () async {
          final tail = ChatTail(
            adapter: claude,
            key: 'handback',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          final subscription = tail.events.listen((_) {});
          addTearDown(() async {
            await subscription.cancel();
            await tail.close();
          });
          await tail.ready;

          expect(tail.queued, isEmpty);
          expect(tail.queueEmpty, isFalse);
        },
      );
    },
  );

  test(
    "Given the enqueue of L176's first hand-back, "
    'when it is read, '
    'then it is another agent\'s, never yours.',
    () {
      final line = fixtureLines(session).firstWhere(
        (line) =>
            line.contains('"queue-operation"') &&
            line.contains('<agent-message'),
      );

      final entry = claude.parse(line);

      expect(
        entry,
        isA<Enqueued>()
            .having((each) => each.fromAgent, 'fromAgent', true)
            .having((each) => each.yours, 'yours', false),
      );
    },
  );
}
