import 'dart:convert';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeImagePrompt, claudeInterrupt;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A queued line is yours only when Ruddr typed it (S220): Claude's own
/// commands and scheduled tasks, and words typed into its terminal, never
/// show queued as yours, whatever their words; each message leaves the
/// queue by its `remove` or `popAll`, by the line it turns into, which is
/// its words, however Claude laid their white space out (S340), once
/// Claude's `dequeue`s, which name none, took as many as it holds, or by
/// the turn's end; and a tail that starts reads them the same way.
void main() {
  const claude = ClaudeAdapter();

  /// Claude's line queueing [text] at [at].
  String enqueue(String text, DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'enqueue',
    'timestamp': at.toIso8601String(),
    'content': text,
  });

  /// Claude's line taking a message from its queue at [at], naming none.
  String dequeue(DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'dequeue',
    'timestamp': at.toIso8601String(),
  });

  /// Claude's line of [text] going in at [at], its origin [kind], a line
  /// Claude marks as its own with [meta].
  String wentIn(
    String id,
    String text,
    DateTime at, {
    required String kind,
    bool meta = false,
  }) => jsonEncode({
    'type': 'user',
    'uuid': id,
    'timestamp': at.toIso8601String(),
    if (meta) 'isMeta': true,
    'origin': {'kind': kind},
    'message': {'content': text},
  });

  /// The end of Claude's turn at [at].
  String turnEnd(String id, DateTime at) => jsonEncode({
    'type': 'system',
    'subtype': 'turn_duration',
    'durationMs': 1000,
    'uuid': id,
    'timestamp': at.toIso8601String(),
  });

  /// A background task's notice of [status], as Claude Code writes one.
  String taskNotice(String status) =>
      '<task-notification>\n'
      '<task-id>task-7</task-id>\n'
      '<status>$status</status>\n'
      '<summary>Background command "sleep 30" $status</summary>\n'
      '</task-notification>';

  /// A tail following [path] that knows Ruddr typed [typed], and its
  /// events; it closes after the test or group that made it.
  Future<(ChatTail, List<TailEvent>)> follow(
    String path, {
    required Set<String> typed,
  }) async {
    final tail = ChatTail(
      adapter: claude,
      key: 'own',
      path: path,
      typedByRuddr: typedByRuddr(typed),
    );
    final events = tailEventsOf(tail);
    await tail.ready;
    return (tail, events);
  }

  /// Appends [lines] to [path] and waits until [events] tell [tail] read
  /// them (mechanics only).
  Future<void> write(
    String path,
    List<TailEvent> events,
    List<String> lines,
  ) async {
    final wrote = events.whereType<TailWrote>().length;
    await appendLines(path, lines);
    await until(() => events.whereType<TailWrote>().length > wrote);
  }

  List<ChatItem> itemsIn(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.items,
  ];

  List<String> queuedIn(List<TailEvent> events) => [
    for (final item in itemsIn(events))
      if (item.queued) item.text ?? '',
  ];

  List<String> removedIn(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.removedIds,
  ];

  const yours = 'Fix the parser';
  const limitMenu = '/rate-limit-options';
  final at = DateTime.utc(2026, 11, 27, 14, 11, 16);
  DateTime later(int ms) => at.add(Duration(milliseconds: ms));
  final yoursId = 'live:q:${at.millisecondsSinceEpoch}';

  group(
    'Given a tail following a Claude transcript in which Ruddr typed "Fix the parser" while the agent worked, Claude queueing it, then its own "/rate-limit-options",',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/limit.jsonl';
        await writeLines(path, []);
        (tail, events) = await follow(path, typed: {yours});
        await write(path, events, [
          enqueue(yours, at),
          enqueue(limitMenu, later(230)),
        ]);
      });

      test('when nothing has left the queue, '
          'then only Ruddr\'s message shows queued.', () {
        expect(queuedIn(events), [yours]);
      });

      group(
        'when the turn ends, Claude taking both, and Ruddr\'s message then goes in as its line says, human,',
        () {
          setUp(() async {
            await write(path, events, [
              dequeue(later(400)),
              dequeue(later(410)),
              turnEnd('end-1', later(420)),
              wentIn('in-1', yours, later(500), kind: 'human'),
            ]);
          });

          test('then nothing stays queued.', () {
            expect(tail.queueEmpty, isTrue);
          });

          test('then Ruddr\'s message left the queue, its line drawn.', () {
            expect(removedIn(events), [yoursId]);
            expect(
              [
                for (final item in itemsIn(events))
                  if (!item.queued && item.kind == ChatItemKind.userText)
                    item.text,
              ],
              [yours],
            );
          });
        },
      );

      group(
        'when Claude takes one of them, runs its own command and the turn is interrupted, with no turn end,',
        () {
          setUp(() async {
            await write(path, events, [
              dequeue(later(400)),
              claudeInterrupt('interrupt-1', later(410)),
            ]);
          });

          test('then Ruddr\'s message still shows queued.', () {
            expect([for (final item in tail.queued) item.text], [yours]);
          });
        },
      );

      group(
        'when Claude takes one of them, runs its own command and the turn is interrupted, with no turn end, and Claude then takes the other,',
        () {
          setUp(() async {
            await write(path, events, [
              dequeue(later(400)),
              claudeInterrupt('interrupt-1', later(410)),
              dequeue(later(500)),
            ]);
          });

          test('then nothing stays queued.', () {
            expect(tail.queueEmpty, isTrue);
          });

          test('then Ruddr\'s message left the queue.', () {
            expect(removedIn(events), [yoursId]);
          });
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript in which Claude queued its own "/rate-limit-options" while the agent worked, Ruddr typing none,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/menu.jsonl';
        await writeLines(path, []);
        (tail, events) = await follow(path, typed: {});
        await write(path, events, [enqueue(limitMenu, at)]);
      });

      group(
        'when Claude takes it, runs it as its own command and the turn is interrupted, with no turn end,',
        () {
          setUpAll(() async {
            await write(path, events, [
              dequeue(later(100)),
              claudeInterrupt('interrupt-1', later(110)),
            ]);
          });

          test('then nothing stays queued: it holds no rest.', () {
            expect(tail.queueEmpty, isTrue);
          });
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript in which a command\'s notice came into its queue while the agent worked,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/killed.jsonl';
        await writeLines(path, []);
        (tail, events) = await follow(path, typed: {});
      });

      test(
        'when an interrupt killed that command with the turn, '
        'then nothing waits to go in: Claude keeps that notice for your next message.',
        () async {
          await write(path, events, [
            enqueue(taskNotice('killed'), at),
            claudeInterrupt('interrupt-1', later(60)),
          ]);

          expect(tail.queueEmpty, isTrue);
        },
      );

      test(
        'when that command had finished, and the turn is interrupted, '
        'then it waits to go in: Claude begins a turn with it.',
        () async {
          await write(path, events, [
            enqueue(taskNotice('completed'), at),
            claudeInterrupt('interrupt-1', later(60)),
          ]);

          expect(tail.queueEmpty, isFalse);
        },
      );
    },
  );

  group(
    'Given a tail following an empty Claude transcript, Ruddr typing none of its messages,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/scheduled.jsonl';
        await writeLines(path, []);
        (tail, events) = await follow(path, typed: {});
      });

      group(
        'when the agent writes the probe session in which two of its own scheduled tasks fired, one at rest and one as a turn ended,',
        () {
          setUpAll(() async {
            final lines = fixtureLines('claude/scheduled_task.jsonl');
            await write(path, events, lines);
            await until(
              () =>
                  events.whereType<TailTurnFinished>().length ==
                  lines.where((line) => line.contains('turn_duration')).length,
            );
          });

          test('then nothing came as queued.', () {
            expect(queuedIn(events), isEmpty);
          });

          test('then nothing is queued at the end.', () {
            expect(tail.queueEmpty, isTrue);
          });
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript in which "Fix the parser" was typed into the agent\'s terminal while it worked, Ruddr typing none of it, Claude queueing it,',
    () {
      late String path;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/terminal.jsonl';
        await writeLines(path, []);
        (_, events) = await follow(path, typed: {});
        await write(path, events, [enqueue(yours, at)]);
      });

      test('when nothing has left the queue, '
          'then it shows nowhere.', () {
        expect(itemsIn(events), isEmpty);
      });

      group(
        'when the turn ends, Claude taking it, and the line it turns into says human,',
        () {
          setUp(() async {
            await write(path, events, [
              dequeue(later(400)),
              turnEnd('end-1', later(420)),
              wentIn('in-1', yours, later(500), kind: 'human'),
            ]);
          });

          test('then it comes as your message there, never queued.', () {
            expect(
              [
                for (final item in itemsIn(events))
                  (item.kind, item.text, item.queued),
              ],
              [(ChatItemKind.userText, yours, false)],
            );
          });
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript in which a background task\'s killed notice and then its stopped one were queued at rest, Claude taking the stopped one alone, as it replaces the first,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/replaced.jsonl';
        await writeLines(path, []);
        (tail, events) = await follow(path, typed: {yours});
        await write(path, events, [
          enqueue(taskNotice('killed'), at),
          enqueue(taskNotice('stopped'), later(10)),
          dequeue(later(20)),
          wentIn(
            'notice-1',
            taskNotice('stopped'),
            later(30),
            kind: 'task-notification',
          ),
        ]);
      });

      group(
        'when Ruddr types "Fix the parser" while that turn works, Claude queueing it, and the turn then ends, Claude taking it,',
        () {
          late List<String> queued;

          setUpAll(() async {
            await write(path, events, [enqueue(yours, later(1000))]);
            queued = [for (final item in tail.queued) item.text ?? ''];
            await write(path, events, [
              dequeue(later(2000)),
              turnEnd('end-1', later(2010)),
            ]);
          });

          test('then it showed queued.', () {
            expect(queued, [yours]);
          });

          test('then it leaves the queue as the turn ends.', () {
            expect(removedIn(events), [
              'live:q:${later(1000).millisecondsSinceEpoch}',
            ]);
          });

          test('then nothing stays queued.', () {
            expect(tail.queueEmpty, isTrue);
          });
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript in which a background task\'s killed notice and then its stopped one were queued at rest, Claude taking the stopped one alone, as it replaces the first, and Claude then queued its own continuation while that turn worked, Ruddr typing none,',
    () {
      const continuation = 'Continue from where you left off.';
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/continuation.jsonl';
        await writeLines(path, []);
        (tail, events) = await follow(path, typed: {});
        await write(path, events, [
          enqueue(taskNotice('killed'), at),
          enqueue(taskNotice('stopped'), later(10)),
          dequeue(later(20)),
          wentIn(
            'notice-1',
            taskNotice('stopped'),
            later(30),
            kind: 'task-notification',
          ),
          enqueue(continuation, later(1000)),
        ]);
      });

      test('when nothing more has left the queue, '
          'then it shows nowhere.', () {
        expect(queuedIn(events), isEmpty);
      });

      group(
        'when the turn ends, Claude taking it into a turn of its own, its line saying auto-continuation,',
        () {
          setUp(() async {
            await write(path, events, [
              dequeue(later(2000)),
              turnEnd('end-1', later(2010)),
              wentIn(
                'in-1',
                continuation,
                later(2100),
                kind: 'auto-continuation',
                meta: true,
              ),
            ]);
          });

          test('then nothing stays queued: it holds no rest.', () {
            expect(tail.queueEmpty, isTrue);
          });
        },
      );
    },
  );

  group(
    'Given a Claude transcript that ends with Ruddr\'s "Fix the parser" queued, then Claude\'s own "/rate-limit-options" and words typed into its terminal,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/started.jsonl';
        await writeLines(path, [
          enqueue(yours, at),
          enqueue(limitMenu, later(230)),
          enqueue('Also check the lexer', later(460)),
        ]);
      });

      test('when a tail starts at its end, '
          'then only Ruddr\'s message counts as queued.', () async {
        final (tail, _) = await follow(path, typed: {yours});

        expect(
          [for (final item in tail.queued) (item.id, item.text)],
          [(yoursId, yours)],
        );
      });
    },
  );

  group(
    'Given a Claude transcript that ends with Claude\'s own "/rate-limit-options" queued, taken, and the turn interrupted as it ran, with no turn end,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/menu_ran.jsonl';
        await writeLines(path, [
          enqueue(limitMenu, at),
          dequeue(later(100)),
          claudeInterrupt('interrupt-1', later(110)),
        ]);
      });

      test('when a tail starts at its end, '
          'then nothing counts as queued.', () async {
        final (tail, _) = await follow(path, typed: {});

        expect(tail.queueEmpty, isTrue);
      });
    },
  );

  group(
    'Given the probe session in which another Claude session\'s message went in at rest, written up to its line, with Ruddr\'s "Probe ping.", that message\'s opening words, queued just before it,',
    () {
      const ping = 'Probe ping.';
      final pingAt = DateTime.utc(2026, 11, 10, 4, 28, 1);
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/peer.jsonl';
        final lines = fixtureLines('claude/peer_receiver.jsonl');
        final queued = lines.indexWhere(
          (line) => line.contains('"operation":"enqueue"'),
        );
        final wentIn = lines.indexWhere(
          (line) => line.contains('"kind":"peer"'),
        );
        await writeLines(path, [
          ...lines.take(queued),
          enqueue(ping, pingAt),
          ...lines.sublist(queued, wentIn + 1),
        ]);
      });

      test('when a tail starts at its end, '
          'then Ruddr\'s message alone counts as queued.', () async {
        final (tail, _) = await follow(path, typed: {ping});

        expect(
          [for (final message in tail.queuedMessages) message.text],
          [ping],
        );
      });
    },
  );

  group(
    'Given a Claude transcript in which Ruddr\'s "Fix the parser" and then Claude\'s own "/rate-limit-options" were queued, and the turn then ended, Claude taking both,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/ended.jsonl';
        await writeLines(path, [
          enqueue(yours, at),
          enqueue(limitMenu, later(230)),
          dequeue(later(400)),
          dequeue(later(410)),
          turnEnd('end-1', later(420)),
        ]);
      });

      test('when a tail starts at its end, '
          'then nothing counts as queued.', () async {
        final (tail, _) = await follow(path, typed: {yours});

        expect(tail.queueEmpty, isTrue);
      });
    },
  );

  group(
    'Given a Claude transcript in which Ruddr\'s image message "Look at this.", a blank line, then "It is blue." and then its "Check the tests." were queued, and Claude took the first by a dequeue, writing its line without that blank line,',
    () {
      const image = '[Image #1]Look at this.\n\nIt is blue.';
      const next = 'Check the tests.';
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/image-queue.jsonl';
        await writeLines(path, [
          enqueue(image, at),
          enqueue(next, later(1000)),
          dequeue(later(2000)),
          claudeImagePrompt(
            'image-line',
            '[Image #1]Look at this.\nIt is blue.',
            later(3000),
            images: 1,
          ),
        ]);
      });

      test('when a tail starts at its end, '
          'then only "Check the tests." counts as queued.', () async {
        final (tail, _) = await follow(path, typed: {image, next});

        expect(
          [for (final message in tail.queuedMessages) message.text],
          [next],
        );
      });
    },
  );
}
