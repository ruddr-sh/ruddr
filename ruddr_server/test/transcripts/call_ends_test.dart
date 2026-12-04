import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeTurnEnd, codexTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A call stops running by one rule, which the tail follows as it reads on
/// (S279; RunningCalls): at its result, at its turn's end, or as the chat
/// moves past its transcript, whichever comes first; and it tells each
/// end as the call's own item, no longer running, for each reader to
/// settle where it holds it.
void main() {
  const claude = ClaudeAdapter();
  final at = DateTime.utc(2026, 12, 2, 9);

  /// The calls [events] told stopped, each by its id and whether it runs.
  List<(String, bool)> endedIn(List<TailEvent> events) => [
    for (final event in events)
      if (event case TailItems(:final ended))
        for (final call in ended) (call.id, call.running),
  ];

  group(
    'Given a tail at the end of a Claude turn that runs its call of `sleep 10`,',
    () {
      late String folder;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        folder = (await scratchFolder()).path;
        await writeLines('$folder/main.jsonl', [
          claudePrompt('p1', 'Wait ten seconds.', at),
          claudeToolUse('c1', 'Bash', {'command': 'sleep 10'}, at),
        ]);
        tail = ChatTail(
          adapter: claude,
          key: 'main',
          path: '$folder/main.jsonl',
        );
        events = tailEventsOf(tail);
        await tail.ready;
      });

      test(
        'when its result is written, '
        'then the tail tells the call ended, by its id.',
        () async {
          await appendLines('$folder/main.jsonl', [
            claudeOutput('r1', 'c1', 'done', at),
          ]);
          await until(() => endedIn(events).isNotEmpty, what: 'its end');

          expect(endedIn(events), [('c1-call', false)]);
        },
      );

      test(
        'when its turn\'s end is written, with no result, '
        'then the tail tells the call ended before the turn\'s end.',
        () async {
          await appendLines('$folder/main.jsonl', [claudeTurnEnd('e1', at)]);
          await until(
            () => events.whereType<TailTurnFinished>().isNotEmpty,
            what: 'its turn\'s end',
          );

          expect(
            [
              for (final event in events)
                if (event case TailItems(:final ended) when ended.isNotEmpty)
                  'ended ${[for (final call in ended) call.id]}'
                else if (event is TailTurnFinished)
                  'turn finished',
            ],
            ['ended [c1-call]', 'turn finished'],
          );
        },
      );

      test(
        'when /clear starts a new transcript, '
        'then the tail tells the call ended before the switch.',
        () async {
          await tail.switchTo(key: 'cleared', path: '$folder/cleared.jsonl');

          expect(
            [
              for (final event in events)
                if (event case TailItems(:final ended) when ended.isNotEmpty)
                  'ended ${[for (final call in ended) call.id]}'
                else if (event is TailSwitched)
                  'switched',
            ],
            ['ended [c1-call]', 'switched'],
          );
        },
      );
    },
  );

  group(
    'Given a tail at the end of a finished Claude turn, and an earlier transcript whose open turn runs its call of `sleep 10`,',
    () {
      late String folder;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        await writeLines('$folder/new.jsonl', [
          claudePrompt('p2', 'Reply with one word.', at),
          claudeTurnEnd('e2', at),
        ]);
        await writeLines('$folder/earlier.jsonl', [
          claudePrompt('p1', 'Wait ten seconds.', at),
          claudeToolUse('c1', 'Bash', {'command': 'sleep 10'}, at),
        ]);
        tail = ChatTail(adapter: claude, key: 'new', path: '$folder/new.jsonl');
        events = tailEventsOf(tail);
        await tail.ready;
      });

      group(
        'when a resume switches the tail to that transcript, and its agent writes a line there,',
        () {
          late List<String> told;

          setUpAll(() async {
            final from = events.length;
            await tail.switchTo(key: 'earlier', path: '$folder/earlier.jsonl');
            await appendLines('$folder/earlier.jsonl', [
              claudeOutput('r1', 'c1', 'done', at),
            ]);
            await until(
              () => events.skip(from).whereType<TailItems>().isNotEmpty,
              what: 'its line told',
            );
            told = [
              for (final event in events.skip(from))
                switch (event) {
                  TailSwitched() => 'switched',
                  TailCallsRunning(:final calls) =>
                    'running ${[for (final call in calls) call.id]}',
                  TailItems(:final items, :final ended) =>
                    'items ${[for (final item in items) item.id]}, '
                        'ended ${[for (final call in ended) call.id]}',
                  _ => null,
                },
            ].nonNulls.toList();
          });

          test(
            'then the tail tells the call running after the switch, before the line, which ends it.',
            () {
              expect(told, [
                'switched',
                'running [c1-call]',
                'items [r1], ended [c1-call]',
              ]);
            },
          );
        },
      );
    },
  );

  test(
    'Given a tail at the end of S58\'s Codex probe up to its write_stdin poll (codex/background_commands.jsonl, lines 1 to 45), then its turn\'s end, '
    'when the poll\'s output (line 48) is written, '
    'then the tail tells the poll\'s line gone, after its turn\'s end too.',
    () async {
      final lines = fixtureLines('codex/background_commands.jsonl');
      final path = '${(await scratchFolder()).path}/polled.jsonl';
      await writeLines(path, [
        ...lines.sublist(0, 45),
        codexTurnEnd(DateTime.utc(2026, 11, 10, 21, 6, 55)),
      ]);
      final tail = ChatTail(
        adapter: const CodexAdapter(),
        key: 'polled',
        path: path,
      );
      final events = tailEventsOf(tail);
      await tail.ready;

      await appendLines(path, [lines[47]]);
      await until(
        () => events.whereType<TailItems>().any(
          (event) => event.removedIds.isNotEmpty,
        ),
        what: 'the poll gone',
      );

      expect(
        [
          for (final event in events.whereType<TailItems>())
            ...event.removedIds,
        ],
        ['call_54b03d5297bd43f1a482c53df0164abf'],
      );
    },
  );

  test(
    'Given S259\'s Antigravity turn as far as its call of `ls`, whose ids its transcript keys, '
    'when one tail starts at its end and another reads it from its start, '
    'then both have the call by the same id, call id and place.',
    () async {
      final path = '${(await scratchFolder()).path}/turn.jsonl';
      await writeLines(
        path,
        Kit.named('antigravity').lines('transcripts/turn.jsonl').take(2),
      );

      final seeded = await callsRunningAtStart(
        const AntigravityAdapter(),
        path,
        key: 'turn',
      );
      final fromStart = ChatTail(adapter: const AntigravityAdapter());
      final live = tailEventsOf(fromStart);
      await fromStart.switchTo(key: 'turn', path: path);
      await until(
        () => live.whereType<TailItems>().any(
          (event) =>
              event.items.any((item) => item.kind == ChatItemKind.toolCall),
        ),
        what: 'its call told',
      );

      expect(
        [for (final call in seeded) (call.id, call.toolCallId, call.wholeAt)],
        [
          for (final event in live.whereType<TailItems>())
            for (final item in event.items)
              if (item.kind == ChatItemKind.toolCall)
                (item.id, item.toolCallId, item.wholeAt),
        ],
      );
    },
  );
}
