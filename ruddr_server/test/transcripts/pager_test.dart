import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeTurnEnd, codexTurnEnd;
import '../chats/support/link_lines.dart' show claudeToolUse;
import 'support/fixtures.dart';

void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();

  group(
    'Given the main Claude transcript and a pager reading 512-byte windows into pages of at least 3 items,',
    () {
      late TranscriptFile file;

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'main', path: '${folder.path}/main.jsonl');
        await File(fixture('claude/main.jsonl')).copy(file.path);
      });

      group('when it is paged from its end to its start,', () {
        late List<TranscriptPage> pages;

        setUpAll(() async {
          const pager = TranscriptPager(
            adapter: claude,
            window: 512,
            minItems: 3,
          );
          pages = [
            await pager.page([file]),
          ];
          while (pages.last.before != null) {
            pages.add(await pager.page([file], before: pages.last.before));
          }
        });

        test(
          'then the pages, oldest first, hold every item of it once, in order.',
          () {
            expect(
              [
                for (final page in pages.reversed)
                  for (final item in page.items) item.id,
              ],
              [
                for (final item in itemsOf(
                  entriesOf(claude, 'claude/main.jsonl'),
                ))
                  item.id,
              ],
            );
          },
        );

        test(
          'then it takes several pages, each with at least 3 items but the oldest.',
          () {
            expect(
              (
                pages.length > 2,
                pages
                    .take(pages.length - 1)
                    .every((page) => page.items.length >= 3),
              ),
              (true, true),
            );
          },
        );
      });
    },
  );

  group('Given a transcript whose last line is still being written,', () {
    late TranscriptFile file;
    late List<String> lines;

    setUpAll(() async {
      final folder = await scratchFolder();
      file = TranscriptFile(key: 'live', path: '${folder.path}/live.jsonl');
      lines = fixtureLines('claude/cleared.jsonl');
      final last = lines.lastWhere((line) => line.contains('"assistant"'));
      final cut = lines.indexOf(last);
      await File(file.path).writeAsString(
        '${lines.take(cut).join('\n')}\n${last.substring(0, last.length ~/ 2)}',
      );
    });

    test(
      'when its newest page is read, '
      'then it leaves the partial line for the live tail.',
      () async {
        final page = await const TranscriptPager(adapter: claude).page([file]);

        expect(
          [for (final item in page.items) item.text],
          ['Reply with one word: cleared.'],
        );
      },
    );
  });

  group(
    'Given a chat whose /clear started a second transcript after the main one,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final folder = await scratchFolder();
        files = [
          TranscriptFile(key: 'main', path: '${folder.path}/main.jsonl'),
          TranscriptFile(key: 'cleared', path: '${folder.path}/cleared.jsonl'),
        ];
        await File(fixture('claude/main.jsonl')).copy(files[0].path);
        await File(fixture('claude/cleared.jsonl')).copy(files[1].path);
      });

      test(
        'when its newest page is read, '
        'then it goes on into the earlier transcript, oldest first, and reaches the chat\'s start.',
        () async {
          final page = await const TranscriptPager(adapter: claude).page(files);

          expect(
            (
              page.items.length,
              page.items.first.text,
              page.items.last.text,
              page.before,
            ),
            (
              itemsOf(entriesOf(claude, 'claude/main.jsonl')).length + 2,
              'Run `ls command_server/hooks` with the Bash tool, then reply '
                  'with how many files it lists.',
              'cleared.',
              null,
            ),
          );
        },
      );

      group('when its newest page of at least one item is read,', () {
        late TranscriptPage page;

        setUpAll(() async {
          page = await const TranscriptPager(
            adapter: claude,
            minItems: 1,
          ).page(files);
        });

        test('then it holds the second transcript\'s items.', () {
          expect(
            [for (final item in page.items) item.text],
            ['Reply with one word: cleared.', 'cleared.'],
          );
        });

        test('then the next page starts at the end of the earlier one.', () {
          expect(
            (page.before?.index, page.before?.offset),
            (0, null),
          );
        });
      });
    },
  );

  group(
    'Given a transcript with a line longer than the largest window between two short ones,',
    () {
      late TranscriptFile file;
      late int bigStart;

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 's-9', path: '${folder.path}/s-9.jsonl');
        String prompt(String id, String text) => jsonEncode({
          'type': 'user',
          'uuid': id,
          'timestamp': '2026-11-07T08:00:00.000Z',
          'message': {'role': 'user', 'content': text},
        });
        final first = prompt('u-1', 'Before');
        bigStart = utf8.encode(first).length + 1;
        await writeLines(file.path, [
          first,
          prompt('u-2', 'x' * 5000),
          prompt('u-3', 'After'),
        ]);
      });

      test(
        'when it is paged, '
        'then the long line is a tooLarge stub named by its offset, between the others.',
        () async {
          final page = await const TranscriptPager(
            adapter: claude,
            window: 256,
            maxWindow: 1024,
          ).page([file]);

          expect(
            [for (final item in page.items) (item.kind, item.id)],
            [
              (ChatItemKind.userText, 'u-1'),
              (ChatItemKind.tooLarge, 's-9@$bigStart'),
              (ChatItemKind.userText, 'u-3'),
            ],
          );
        },
      );
    },
  );

  group(
    'Given the main Claude transcript and a page ending between its tool call and the call\'s result,',
    () {
      late TranscriptFile file;
      late PagePosition between;

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'main', path: '${folder.path}/main.jsonl');
        await File(fixture('claude/main.jsonl')).copy(file.path);
        final lines = fixtureLines('claude/main.jsonl');
        final result = lines.indexWhere(
          (line) => line.contains('"tool_result"'),
        );
        between = PagePosition(
          0,
          [
            for (final line in lines.take(result)) utf8.encode(line).length + 1,
          ].fold<int>(0, (sum, length) => sum + length),
        );
      });

      test(
        'when that page is read, '
        'then the call is not drawn running, its result being just past the page.',
        () async {
          final page = await const TranscriptPager(
            adapter: claude,
          ).page([file], before: between);

          expect(
            (page.items.last.kind, page.items.last.running),
            (ChatItemKind.toolCall, false),
          );
        },
      );

      test(
        'when that page is read without looking past it, '
        'then the call is drawn running.',
        () async {
          final page = await const TranscriptPager(
            adapter: claude,
            lookAhead: 0,
          ).page([file], before: between);

          expect(
            (page.items.last.kind, page.items.last.running),
            (ChatItemKind.toolCall, true),
          );
        },
      );
    },
  );

  group('Given a Claude transcript that ends at a tool call,', () {
    late TranscriptFile file;

    setUpAll(() async {
      final folder = await scratchFolder();
      file = TranscriptFile(key: 'main', path: '${folder.path}/main.jsonl');
      final lines = fixtureLines('claude/main.jsonl');
      final call = lines.indexWhere((line) => line.contains('"tool_use"'));
      await writeLines(file.path, lines.take(call + 1));
    });

    test(
      'when its newest page is read, '
      'then the call is drawn running.',
      () async {
        final page = await const TranscriptPager(adapter: claude).page([file]);

        expect(
          (page.items.last.kind, page.items.last.running),
          (ChatItemKind.toolCall, true),
        );
      },
    );
  });

  group(
    'Given a Claude transcript whose call of `sleep 10` is its chat\'s, and whose turn\'s end, after it, lies in a thread\'s span its chat\'s pages leave out,',
    () {
      late TranscriptFile file;

      setUpAll(() async {
        final at = DateTime.utc(2026, 12, 2, 9);
        final path = '${(await scratchFolder()).path}/main.jsonl';
        final lines = [
          claudePrompt('p1', 'Wait ten seconds.', at),
          claudeToolUse('c1', 'Bash', {'command': 'sleep 10'}, at),
        ];
        await writeLines(path, [...lines, claudeTurnEnd('e1', at)]);
        final turnEnd = [
          for (final line in lines) utf8.encode(line).length + 1,
        ].reduce((a, b) => a + b);
        file = TranscriptFile(
          key: 'main',
          path: path,
          leftOut: [(start: turnEnd, end: null, run: 4)],
        );
      });

      test(
        'when its chat\'s newest page is read, '
        'then the call is drawn ended: its turn\'s end counts, though the page leaves out its line.',
        () async {
          final page = await const TranscriptPager(
            adapter: claude,
          ).page([file]);

          expect(
            [
              for (final item in page.items)
                if (item.kind == ChatItemKind.toolCall) item.running,
            ],
            [false],
          );
        },
      );
    },
  );

  group(
    'Given a chat\'s two Claude transcripts, the first ending at its call of `sleep 10`, the second its newer, as after a /clear,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final at = DateTime.utc(2026, 12, 2, 9);
        final folder = (await scratchFolder()).path;
        files = [
          TranscriptFile(key: 'first', path: '$folder/first.jsonl'),
          TranscriptFile(key: 'second', path: '$folder/second.jsonl'),
        ];
        await writeLines(files[0].path, [
          claudePrompt('p1', 'Wait ten seconds.', at),
          claudeToolUse('c1', 'Bash', {'command': 'sleep 10'}, at),
        ]);
        await writeLines(files[1].path, [
          claudePrompt('p2', 'Reply with one word.', at),
        ]);
      });

      test(
        'when its newest page reads both, '
        'then the first\'s call is drawn ended: the chat moved past it.',
        () async {
          final page = await const TranscriptPager(adapter: claude).page(files);

          expect(
            [
              for (final item in page.items)
                if (item.kind == ChatItemKind.toolCall) item.running,
            ],
            [false],
          );
        },
      );
    },
  );

  group(
    'Given a Claude transcript read as a thread\'s two spans, the first your message and its call of `sleep 10`, which nothing ends after it, the second your next message,',
    () {
      late List<TranscriptFile> spans;

      setUpAll(() async {
        final at = DateTime.utc(2026, 12, 2, 9);
        final path = '${(await scratchFolder()).path}/threaded.jsonl';
        final first = [
          claudePrompt('p1', 'Wait ten seconds.', at),
          claudeToolUse('c1', 'Bash', {'command': 'sleep 10'}, at),
        ];
        await writeLines(path, [
          ...first,
          claudePrompt('p2', 'Then reply with one word.', at),
        ]);
        final split = [
          for (final line in first) utf8.encode(line).length + 1,
        ].reduce((a, b) => a + b);
        spans = [
          TranscriptFile(key: 'main', path: path, to: split),
          TranscriptFile(key: 'main', path: path, from: split),
        ];
      });

      test(
        'when its page reads both spans, '
        'then the call is drawn running: its chat never moved past that transcript.',
        () async {
          final page = await const TranscriptPager(adapter: claude).page(spans);

          expect(
            [
              for (final item in page.items)
                if (item.kind == ChatItemKind.toolCall) item.running,
            ],
            [true],
          );
        },
      );
    },
  );

  group(
    'Given S58\'s Codex probe up to its write_stdin poll (codex/background_commands.jsonl, lines 1 to 45), then its turn\'s end, then the poll\'s output (line 48),',
    () {
      late TranscriptFile file;

      setUpAll(() async {
        final lines = fixtureLines('codex/background_commands.jsonl');
        final path = '${(await scratchFolder()).path}/polled.jsonl';
        await writeLines(path, [
          ...lines.sublist(0, 45),
          codexTurnEnd(DateTime.utc(2026, 11, 10, 21, 6, 55)),
          lines[47],
        ]);
        file = TranscriptFile(key: 'polled', path: path);
      });

      test(
        'when its newest page is read, '
        'then the poll\'s line is gone: its output takes it, after its turn\'s end too.',
        () async {
          final page = await const TranscriptPager(adapter: codex).page([file]);

          expect(
            [
              for (final item in page.items)
                if (item.id == 'call_54b03d5297bd43f1a482c53df0164abf') item,
            ],
            isEmpty,
          );
        },
      );
    },
  );

  group('Given the Codex transcript,', () {
    late TranscriptFile file;

    setUpAll(() async {
      final folder = await scratchFolder();
      file = TranscriptFile(key: 'codex', path: '${folder.path}/codex.jsonl');
      await File(fixture('codex/main.jsonl')).copy(file.path);
    });

    test(
      'when its newest page is read, '
      'then its ended calls are not drawn, only their commands.',
      () async {
        final page = await const TranscriptPager(adapter: codex).page([file]);

        expect(
          (
            page.items.where((item) => item.id.startsWith('call_')).length,
            page.items.where((item) => item.toolName == 'command').length,
          ),
          (0, 5),
        );
      },
    );
  });

  group('Given a Codex transcript that ends at a call with no output yet,', () {
    late TranscriptFile file;

    setUpAll(() async {
      final folder = await scratchFolder();
      file = TranscriptFile(key: 'codex', path: '${folder.path}/codex.jsonl');
      final lines = fixtureLines('codex/main.jsonl');
      final call = lines.indexWhere(
        (line) => line.contains('"custom_tool_call"'),
      );
      await writeLines(file.path, lines.take(call + 1));
    });

    test(
      'when its newest page is read, '
      'then the call is drawn running.',
      () async {
        final page = await const TranscriptPager(adapter: codex).page([file]);

        expect(
          (page.items.last.id, page.items.last.running),
          ('call_828082383cd042b5911e45c067835a7f', true),
        );
      },
    );
  });
}
