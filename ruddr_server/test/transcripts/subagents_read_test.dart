import 'dart:io';

import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/codex/codex_reads.dart' show CodexCommands;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart';
import 'support/subagent_sessions.dart';

/// The subagents at work under an agent, as its own transcript tells them
/// (S975; chat.md, *What runs under its agent*): from its start to its end,
/// whether a turn waits for it or not, beside the commands it left running. On
/// S974's and S975's probes of Claude Code 2.1.358 and Codex 0.180.0
/// (test/contract/kits/README.md). Grok's are in `grok_background_test.dart`.
void main() {
  /// What the first [count] lines of fixture [name] tell runs, read by the
  /// reader [readerOf] makes of their transcript.
  Future<LeftRunning> readOf(
    BackgroundReader Function(String path) readerOf,
    String name,
    int count,
  ) async {
    final path = '${(await scratchFolder()).path}/session.jsonl';
    await writeLines(path, fixtureLines(name).take(count));
    return readerOf(path).left();
  }

  Future<LeftRunning> claude(String name, int count) =>
      readOf(BackgroundTasks.new, 'claude/$name', count);

  Future<LeftRunning> codex(String name, int count) =>
      readOf(CodexCommands.new, 'codex/$name', count);

  /// Each of [left]'s runs, by its kind and its words.
  List<(BackgroundRunKind, String?)> wordsOf(LeftRunning left) => [
    for (final run in left.runs) (run.kind, run.words),
  ];

  const command = BackgroundRunKind.command;
  const subagent = BackgroundRunKind.subagent;

  group(
    'Given Claude\'s session with its subagent "Count the notes" and the command "Tick three times" in the background, and its turn waiting for its subagent "Read one note" (lines 1 to 53),',
    () {
      group('when what runs is read,', () {
        late LeftRunning left;

        setUpAll(() async => left = await claude('subagents.jsonl', 53));

        test('then all three run, the one its turn waits for too.', () {
          expect(
            wordsOf(left),
            unorderedEquals([
              (subagent, 'Count the notes'),
              (command, 'Tick three times'),
              (subagent, 'Read one note'),
            ]),
          );
        });

        test(
          'then the one in the background has its own id, its kind, the model it got and its call\'s time.',
          () {
            final run = left.runs.singleWhere(
              (run) => run.words == 'Count the notes',
            );
            expect(
              (run.id, run.agentType, run.model, run.since),
              (
                'aa6c4256a683a5907',
                'general-purpose',
                'claude-haiku-5-5',
                DateTime.utc(2026, 12, 29, 18, 6, 32, 957),
              ),
            );
          },
        );

        test(
          'then the one its turn waits for has no id yet, as nothing told it.',
          () {
            final run = left.runs.singleWhere(
              (run) => run.words == 'Read one note',
            );
            expect((run.id, run.agentType), (null, 'general-purpose'));
          },
        );

        test(
          'then its chat\'s record counts the two in the background alone.',
          () {
            expect(
              [for (final each in left.commands) each.command],
              unorderedEquals(['Count the notes', 'Tick three times']),
            );
          },
        );
      });
    },
  );

  test(
    'Given Claude\'s session whose turn waited for "Read one note" beside two in the background, '
    'when the call\'s result came (line 59), '
    'then that subagent runs no more.',
    () async {
      expect(
        wordsOf(await claude('subagents.jsonl', 59)),
        unorderedEquals([
          (subagent, 'Count the notes'),
          (command, 'Tick three times'),
        ]),
      );
    },
  );

  test(
    'Given Claude\'s session with "Count the notes" and "Tick three times" in the background, '
    'when it took the subagent\'s notice (line 71), '
    'then the command runs alone.',
    () async {
      expect(wordsOf(await claude('subagents.jsonl', 71)), [
        (command, 'Tick three times'),
      ]);
    },
  );

  test(
    'Given Claude\'s session with its subagents "Wait a long while" and "Stop me" and a command in the background, '
    'when it stopped "Stop me" (line 121), '
    'then the other two run on.',
    () async {
      expect(
        wordsOf(await claude('subagents.jsonl', 121)),
        unorderedEquals([
          (subagent, 'Wait a long while'),
          (command, 'Sleep in the background'),
        ]),
      );
    },
  );

  test(
    'Given Claude\'s session whose turn waits for "Wait here", '
    'when you interrupted it (line 110), '
    'then no subagent runs.',
    () async {
      expect((await claude('subagent_again.jsonl', 110)).runs, isEmpty);
    },
  );

  group(
    'Given Claude\'s session whose subagent "Read one note" ended,',
    () {
      group('when a message of its agent\'s started it again (line 83),', () {
        late LeftRunning left;

        setUpAll(() async => left = await claude('subagent_again.jsonl', 83));

        test('then it runs again under the id it had, since then.', () {
          final run = left.runs.single;
          expect(
            (run.kind, run.id, run.since),
            (
              subagent,
              'aa56a5110ce0cde86',
              DateTime.utc(2026, 12, 29, 18, 28, 45, 482),
            ),
          );
        });

        test('then its chat\'s record counts it (S977).', () {
          expect(left.commands.single.command, 'Read one note');
        });
      });

      test(
        'when it ended a second time (line 97), '
        'then no subagent runs.',
        () async {
          expect((await claude('subagent_again.jsonl', 97)).runs, isEmpty);
        },
      );
    },
  );

  group(
    'Given Codex\'s session with its subagent count_txt at work and its command in session 45693 left running (lines 1 to 27),',
    () {
      group('when what runs is read,', () {
        late LeftRunning left;

        setUpAll(() async => left = await codex('subagents.jsonl', 27));

        test(
          'then the subagent runs by its thread and its short name, its task being encrypted, on the model it got.',
          () {
            final run = left.runs.singleWhere((run) => run.isSubagent);
            expect(
              (run.id, run.words, run.model, run.since),
              (
                '01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3',
                'count_txt',
                'gpt-6-luna',
                DateTime.utc(2026, 12, 29, 18, 7, 14, 806),
              ),
            );
          },
        );

        test('then the command runs beside it, by its session.', () {
          final run = left.runs.singleWhere((run) => !run.isSubagent);
          expect((run.id, run.kind), ('45693', command));
        });

        test('then its chat\'s record counts both (S977).', () {
          expect(left.commands, hasLength(2));
        });
      });
    },
  );

  test(
    'Given Codex\'s session with count_txt at work and a command left running, '
    'when count_txt completed (line 33), '
    'then the command runs alone.',
    () async {
      expect(
        [
          for (final run in (await codex('subagents.jsonl', 33)).runs) run.kind,
        ],
        [command],
      );
    },
  );

  group('A live Codex tail sharing its background reader', () {
    final rollout = fixtureLines('codex/subagents.jsonl');
    late String path;
    late CodexCommands reader;
    late ChatTail tail;

    Future<void> followRolloutThrough(int line) async {
      path = '${(await scratchFolder()).path}/session.jsonl';
      await writeLines(path, rollout.take(line));
      reader = CodexCommands(path);
      tail = ChatTail(
        adapter: const CodexAdapter(),
        key: 'codex',
        path: path,
        ledgerOf: (_) => reader.ledger(),
      );
      tailEventsOf(tail);
      await tail.ready;
      await tail.caughtUp();
    }

    Future<List<String?>> subagentsAfterTailReads(int from, int through) async {
      await appendLines(path, rollout.sublist(from - 1, through));
      await tail.caughtUp();
      final end = await File(path).length();
      await until(
        () => tail.readTo == end,
        what: 'the live tail to read the appended activity',
      );
      return [
        for (final run in (await reader.left()).runs)
          if (run.kind == subagent) run.words,
      ];
    }

    group('Given a live Codex rollout just before count_txt starts,', () {
      setUp(() => followRolloutThrough(20));

      test(
        'when the live tail reads count_txt starting before the background reader reads on, '
        'then the background reader lists count_txt.',
        () async {
          final running = await subagentsAfterTailReads(21, 22);

          expect(running, ['count_txt']);
        },
      );
    });

    group('Given a live Codex rollout with count_txt already at work,', () {
      setUp(() => followRolloutThrough(27));

      test(
        'when the live tail reads count_txt completing before the background reader reads on, '
        'then the background reader lists no subagent.',
        () async {
          final running = await subagentsAfterTailReads(28, 33);

          expect(running, isEmpty);
        },
      );
    });
  });

  group(
    'Given Codex\'s session whose subagent count_txt completed its task,',
    () {
      test(
        'when its agent gave it another (line 33), '
        'then it runs again under the thread it had, since then.',
        () async {
          final run = (await codex('subagent_again.jsonl', 33)).runs.single;

          expect(
            (run.id, run.words, run.since),
            (
              '01a2c310-d9b3-7cb0-917d-ab21cac536d9',
              'count_txt',
              DateTime.utc(2026, 12, 29, 18, 29, 56, 672),
            ),
          );
        },
      );

      test(
        'when its agent sent it a message alone (line 59), '
        'then no subagent runs, as it starts no turn of its.',
        () async {
          expect((await codex('subagent_again.jsonl', 59)).runs, isEmpty);
        },
      );

      test(
        'when its agent gave it another and interrupted it (line 79), '
        'then no subagent runs.',
        () async {
          expect((await codex('subagent_again.jsonl', 79)).runs, isEmpty);
        },
      );
    },
  );

  group(
    'Given the rollout of Codex\'s subagent count_txt, which begins with a copy of its agent\'s, count_txt\'s own start in it, and started ls_count,',
    () {
      const own =
          'subagents/rollout-2026-12-29T18-07-14-01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3.jsonl';

      test(
        'when ls_count is at work (line 30), '
        'then ls_count runs alone.',
        () async {
          expect(wordsOf(await codex(own, 30)), [(subagent, 'ls_count')]);
        },
      );

      test(
        'when what runs is read with the copy alone there (line 19), and again once ls_count started (line 30), '
        'then nothing runs at first, and ls_count alone after.',
        () async {
          final path = '${(await scratchFolder()).path}/rollout.jsonl';
          final lines = fixtureLines('codex/$own');
          final reader = CodexCommands(path);

          await writeLines(path, lines.take(19));
          final first = wordsOf(await reader.left());
          await appendLines(path, lines.sublist(19, 30));
          final then = wordsOf(await reader.left());

          expect((first.length, then.single), (0, (subagent, 'ls_count')));
        },
      );
    },
  );

  group(
    'Given the rollout of Codex\'s subagent count_txt that started ls_count, the copy of its agent\'s history before that 200 lines of 4 KB,',
    () {
      group('when what runs is read,', () {
        late int copied;
        late CountedReads reads;
        late LeftRunning left;

        setUpAll(() async {
          final path = '${(await scratchFolder()).path}/rollout.jsonl';
          final (:lines, :own) = withLongCopy(
            codexCounts,
            30,
            quiet: 200,
            bytes: 4096,
          );
          await writeLines(path, lines.take(own));
          copied = File(path).lengthSync();
          await appendLines(path, lines.skip(own));
          reads = CountedReads();
          left = await reads.run(() => CodexCommands(path).left());
        });

        test('then ls_count runs alone.', () {
          expect(wordsOf(left), [(subagent, 'ls_count')]);
        });

        test('then most of the copy isn\'t read.', () {
          expect(reads.bytes, lessThan(copied ~/ 2));
        });
      });
    },
  );
}
