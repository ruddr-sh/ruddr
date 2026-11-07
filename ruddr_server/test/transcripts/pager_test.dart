import 'dart:convert';
import 'dart:io';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/codex_adapter.dart';
import 'package:command_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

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
