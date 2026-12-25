import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudePrompt,
        claudeTurnEnd,
        codexCompaction,
        codexPrompt,
        codexTokenCount,
        codexTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/counted_parses.dart';
import 'support/counted_reads.dart';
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

  group(
    'Given a Claude transcript of your message "Run these checks.", its call toolu_far, 120 calls of yours each with its output, then toolu_far\'s output, '
    'and a pager reading 64-byte windows into pages of one item, looking 4 KiB ahead, and its pages as that pager reads each alone,',
    () {
      late TranscriptFile file;
      late List<String> lines;
      late List<TranscriptPage> alone;
      const pager = TranscriptPager(
        adapter: claude,
        window: 64,
        minItems: 1,
        lookAhead: 4096,
      );

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'far', path: '${folder.path}/far.jsonl');
        DateTime at(int seconds) => DateTime.utc(2026, 12, 15, 9, 0, seconds);
        lines = [
          claudePrompt('yours', 'Run these checks.', at(0)),
          claudeToolUse('toolu_far', 'Bash', {'command': 'sleep 9'}, at(1)),
          for (var n = 0; n < 120; n++) ...[
            claudeToolUse('toolu_$n', 'Bash', {'command': 'echo $n'}, at(2)),
            claudeOutput('out-$n', 'toolu_$n', '$n', at(3)),
          ],
          claudeOutput('far-out', 'toolu_far', 'slept', at(4)),
        ];
        await writeLines(file.path, lines);
        alone = [
          await pager.page([file]),
        ];
        while (alone.last.before != null) {
          alone.add(await pager.page([file], before: alone.last.before));
        }
      });

      group(
        'when it is paged from its end to its start through one pass, as a chat\'s map reads it, its lines counted as they are parsed,',
        () {
          late CountedParses counted;
          late List<TranscriptPage> together;

          setUpAll(() async {
            counted = CountedParses(claude);
            final pass = PagesPass();
            final through = TranscriptPager(
              adapter: pass.over(counted),
              window: pager.window,
              minItems: pager.minItems,
              lookAhead: pager.lookAhead,
            );
            together = [
              await through.page([file], pass: pass),
            ];
            while (together.last.before != null) {
              together.add(
                await through.page(
                  [file],
                  before: together.last.before,
                  pass: pass,
                ),
              );
            }
          });

          test('then each of its lines was parsed once (S475).', () {
            expect(
              [counted.parses.length, counted.parses.values.toSet()],
              [
                lines.length,
                {1},
              ],
            );
          });

          test(
            'then its pages are those read alone, item for item, each ending where that one ends (S475).',
            () {
              expect(_shown(together), _shown(alone));
            },
          );

          test(
            'then toolu_far is drawn running on its page, as its output lies past the look-ahead, as it is alone.',
            () {
              final far = [
                for (final page in together)
                  for (final item in page.items)
                    if (item.toolCallId == 'toolu_far' &&
                        item.kind == ChatItemKind.toolCall)
                      item,
              ];
              expect(far.map((item) => item.running), [true]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a Codex transcript of a reading at 25,000 tokens, 120 messages of yours, a compaction, then 10 more of yours, '
    'and a pager reading 4 KiB windows into pages of at least 50 items, looking 4 KiB ahead, so the reading lies further before the compaction\'s page than its look-ahead, '
    'and its pages as that pager reads each alone,',
    () {
      late TranscriptFile file;
      late List<String> lines;
      late List<TranscriptPage> alone;
      const pager = TranscriptPager(
        adapter: codex,
        window: 4096,
        minItems: 50,
        lookAhead: 4096,
      );

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'codex', path: '${folder.path}/codex.jsonl');
        DateTime at(int seconds) => DateTime.utc(2026, 12, 15, 9, 0, seconds);
        lines = [
          codexTokenCount(25000, at(0)),
          for (var n = 0; n < 120; n++)
            codexPrompt('before-$n', 'Check case $n.', at(1)),
          codexCompaction('compacted', at(2)),
          for (var n = 0; n < 10; n++)
            codexPrompt('after-$n', 'Check case $n again.', at(3)),
        ];
        await writeLines(file.path, lines);
        alone = [
          await pager.page([file]),
        ];
        while (alone.last.before != null) {
          alone.add(await pager.page([file], before: alone.last.before));
        }
      });

      group(
        'when it is paged from its end to its start through one pass, as a chat\'s map reads it, its lines counted as they are parsed and its file\'s reads as they are made,',
        () {
          late CountedParses counted;
          late CountedReads reads;
          late List<TranscriptPage> together;

          setUpAll(() async {
            counted = CountedParses(codex);
            reads = CountedReads(only: (path) => path == file.path);
            final pass = PagesPass();
            final through = TranscriptPager(
              adapter: pass.over(counted),
              window: pager.window,
              minItems: pager.minItems,
              lookAhead: pager.lookAhead,
            );
            await reads.run(() async {
              together = [
                await through.page([file], pass: pass),
              ];
              while (together.last.before != null) {
                together.add(
                  await through.page(
                    [file],
                    before: together.last.before,
                    pass: pass,
                  ),
                );
              }
            });
          });

          test(
            'then the reading\'s line was read from the file once: no page read it for its compaction\'s context (S475).',
            () {
              final readingEnd = utf8.encode(lines.first).length + 1;
              expect(
                [
                  for (final range in reads.ranges)
                    if (range.start == 0 && range.end >= readingEnd) range,
                ],
                hasLength(1),
              );
            },
          );

          test(
            'then each of its lines was parsed once (S475).',
            () {
              expect(
                [counted.parses.length, counted.parses.values.toSet()],
                [
                  lines.length,
                  {1},
                ],
              );
            },
          );

          test(
            'then its pages are those read alone, item for item, each ending where that one ends (S475).',
            () {
              expect(_shown(together), _shown(alone));
            },
          );

          test(
            'then its compaction, on a page before the reading\'s, tells the 25,000 tokens before it, which the pages after it read.',
            () {
              expect(
                [
                  for (final (index, page) in together.indexed)
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.compaction)
                        (index, item.contextBefore),
                ],
                [(0, 25000)],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a chat\'s two Codex transcripts, the earlier holding a reading at 25,000 tokens, the later 120 messages of yours then a compaction, '
    'and a pager reading 4 KiB windows into pages of at least 50 items, so the compaction\'s page ends inside the later,',
    () {
      late List<TranscriptFile> files;
      late List<String> lines;
      const pager = TranscriptPager(adapter: codex, window: 4096, minItems: 50);

      setUpAll(() async {
        final folder = await scratchFolder();
        files = [
          TranscriptFile(key: 'earlier', path: '${folder.path}/earlier.jsonl'),
          TranscriptFile(key: 'later', path: '${folder.path}/later.jsonl'),
        ];
        DateTime at(int seconds) => DateTime.utc(2026, 12, 15, 9, 0, seconds);
        final earlier = [codexTokenCount(25000, at(0))];
        final later = [
          for (var n = 0; n < 120; n++)
            codexPrompt('later-$n', 'Check case $n.', at(1)),
          codexCompaction('compacted', at(2)),
        ];
        lines = [...earlier, ...later];
        await writeLines(files.first.path, earlier);
        await writeLines(files.last.path, later);
      });

      group(
        'when it is paged from its end to its start through one pass, as a chat\'s map reads it, its lines counted as they are parsed,',
        () {
          late CountedParses counted;
          late List<TranscriptPage> together;

          setUpAll(() async {
            counted = CountedParses(codex);
            final pass = PagesPass();
            final through = TranscriptPager(
              adapter: pass.over(counted),
              window: pager.window,
              minItems: pager.minItems,
            );
            together = [
              await through.page(files, pass: pass),
            ];
            while (together.last.before != null) {
              together.add(
                await through.page(
                  files,
                  before: together.last.before,
                  pass: pass,
                ),
              );
            }
          });

          test(
            'then each line of both was parsed once (S475).',
            () {
              expect(
                [for (final line in lines) counted.parses[line]],
                [for (final _ in lines) 1],
              );
            },
          );

          test(
            'then its compaction, on the later\'s page, tells the 25,000 tokens of the earlier\'s reading, which the pages after it read.',
            () {
              expect(
                [
                  for (final (index, page) in together.indexed)
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.compaction)
                        (index, item.contextBefore),
                ],
                [(0, 25000)],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a Codex transcript of a reading at 25,000 tokens in a thread\'s message, which its chat\'s pages leave out, 120 messages of yours, a compaction, then 10 more of yours, '
    'and a pager reading 4 KiB windows into pages of at least 50 items, and its pages as that pager reads each alone,',
    () {
      late TranscriptFile file;
      late List<TranscriptPage> alone;
      const pager = TranscriptPager(adapter: codex, window: 4096, minItems: 50);

      setUpAll(() async {
        final folder = await scratchFolder();
        DateTime at(int seconds) => DateTime.utc(2026, 12, 15, 9, 0, seconds);
        final reading = codexTokenCount(25000, at(0));
        final readingEnd = utf8.encode(reading).length + 1;
        file = TranscriptFile(
          key: 'codex',
          path: '${folder.path}/codex.jsonl',
          leftOut: [(start: 0, end: readingEnd, run: null)],
        );
        await writeLines(file.path, [
          reading,
          for (var n = 0; n < 120; n++)
            codexPrompt('before-$n', 'Check case $n.', at(1)),
          codexCompaction('compacted', at(2)),
          for (var n = 0; n < 10; n++)
            codexPrompt('after-$n', 'Check case $n again.', at(3)),
        ]);
        alone = [
          await pager.page([file]),
        ];
        while (alone.last.before != null) {
          alone.add(await pager.page([file], before: alone.last.before));
        }
      });

      group(
        'when it is paged from its end to its start through one pass, as a chat\'s map reads it,',
        () {
          late List<TranscriptPage> together;

          setUpAll(() async {
            final pass = PagesPass();
            final through = TranscriptPager(
              adapter: pass.over(codex),
              window: pager.window,
              minItems: pager.minItems,
            );
            together = [
              await through.page([file], pass: pass),
            ];
            while (together.last.before != null) {
              together.add(
                await through.page(
                  [file],
                  before: together.last.before,
                  pass: pass,
                ),
              );
            }
          });

          test(
            'then its pages are those read alone, item for item, each ending where that one ends (S475).',
            () {
              expect(_shown(together), _shown(alone));
            },
          );

          test(
            'then its compaction, on a page before the reading\'s, tells the 25,000 tokens of the reading its pages leave out, as its page alone finds them.',
            () {
              expect(
                [
                  for (final (index, page) in together.indexed)
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.compaction)
                        (index, item.contextBefore),
                ],
                [(0, 25000)],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a Claude transcript of your message "Run these checks.", 30 calls of yours each with its output, toolu_long\'s call and its output, a line 80 bytes short of 32 KiB, then 30 more calls with their outputs, '
    'and a pager reading 64-byte windows into pages of one item, looking 4 KiB ahead, so the window that reads that output holds it alone,',
    () {
      late TranscriptFile file;
      late int longAt;
      const pager = TranscriptPager(
        adapter: claude,
        window: 64,
        minItems: 1,
        lookAhead: 4096,
      );

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'long', path: '${folder.path}/long.jsonl');
        DateTime at(int seconds) => DateTime.utc(2026, 12, 15, 9, 0, seconds);
        String longOutput(int bytes) =>
            claudeOutput('out-long', 'toolu_long', 'x' * bytes, at(2));
        final long = longOutput(
          32 * 1024 - 80 - utf8.encode(longOutput(0)).length,
        );
        final lines = [
          claudePrompt('yours', 'Run these checks.', at(0)),
          for (var n = 0; n < 30; n++) ...[
            claudeToolUse('toolu_$n', 'Bash', {'command': 'echo $n'}, at(1)),
            claudeOutput('out-$n', 'toolu_$n', '$n', at(1)),
          ],
          claudeToolUse('toolu_long', 'Bash', {'command': 'cat log'}, at(2)),
          long,
          for (var n = 30; n < 60; n++) ...[
            claudeToolUse('toolu_$n', 'Bash', {'command': 'echo $n'}, at(3)),
            claudeOutput('out-$n', 'toolu_$n', '$n', at(3)),
          ],
        ];
        await writeLines(file.path, lines);
        final before = lines.takeWhile((line) => line != long);
        longAt = before.fold(
          0,
          (at, line) => at + utf8.encode(line).length + 1,
        );
      });

      test(
        'when it is paged from its end to its start through one pass, as a chat\'s map reads it, its file\'s reads counted, '
        'then no read starts at the long output\'s line: none reads it again for the pages whose look-ahead ends in it (S475).',
        () async {
          final reads = CountedReads(only: (path) => path == file.path);
          final pass = PagesPass();
          final through = TranscriptPager(
            adapter: pass.over(claude),
            window: pager.window,
            minItems: pager.minItems,
            lookAhead: pager.lookAhead,
          );
          await reads.run(() async {
            var page = await through.page([file], pass: pass);
            while (page.before != null) {
              page = await through.page(
                [file],
                before: page.before,
                pass: pass,
              );
            }
          });

          expect(
            [
              for (final range in reads.ranges)
                if (range.start == longAt) range,
            ],
            isEmpty,
          );
        },
      );
    },
  );

  group(
    'Given a Claude transcript of your message "Run these checks.", its call toolu_far, 200 calls of yours each with its output, then toolu_far\'s output, '
    'and a pager looking 4 KiB ahead,',
    () {
      late TranscriptFile file;
      late List<String> lines;
      late List<int> starts;
      const pager = TranscriptPager(adapter: claude, lookAhead: 4096);

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'far', path: '${folder.path}/far.jsonl');
        DateTime at(int seconds) => DateTime.utc(2026, 12, 24, 9, 0, seconds);
        lines = [
          claudePrompt('yours', 'Run these checks.', at(0)),
          claudeToolUse('toolu_far', 'Bash', {'command': 'sleep 9'}, at(1)),
          for (var n = 0; n < 200; n++) ...[
            claudeToolUse('toolu_$n', 'Bash', {'command': 'echo $n'}, at(2)),
            claudeOutput('out-$n', 'toolu_$n', '$n', at(3)),
          ],
          claudeOutput('far-out', 'toolu_far', 'slept', at(4)),
        ];
        await writeLines(file.path, lines);
        var start = 0;
        starts = [
          for (final line in lines)
            (start += utf8.encode(line).length + 1) -
                utf8.encode(line).length -
                1,
          start,
        ];
      });

      group(
        'when its last 20 lines are read, then 10 lines that end 5 before them, then its first 10, as one page\'s stretches through one pass, its lines counted as they are parsed,',
        () {
          late CountedParses counted;
          late List<TranscriptPage> stretches;

          setUpAll(() async {
            counted = CountedParses(claude);
            final pass = PagesPass.ofOnePage();
            final through = TranscriptPager(
              adapter: pass.over(counted),
              minItems: 1 << 30,
              lookAhead: pager.lookAhead,
            );
            Future<TranscriptPage> stretch(int from, int to) => through.page(
              [file],
              before: PagePosition(0, starts[to]),
              until: PagePosition(0, starts[from]),
              pass: pass,
            );
            stretches = [
              await stretch(lines.length - 20, lines.length),
              await stretch(lines.length - 35, lines.length - 25),
              await stretch(0, 10),
            ];
          });

          test(
            'then each line it parsed was parsed once, those between the stretches it looks ahead at among them (S727).',
            () {
              expect(counted.parses.values.toSet(), {1});
            },
          );

          test(
            'then the lines further between them than it looks ahead were never parsed (S727).',
            () {
              expect(counted.parses.containsKey(lines[200]), isFalse);
            },
          );

          test(
            'then toolu_far is drawn ended, as its output was read on the newest stretch (S727).',
            () {
              final far = [
                for (final stretch in stretches)
                  for (final item in stretch.items)
                    if (item.toolCallId == 'toolu_far' &&
                        item.kind == ChatItemKind.toolCall)
                      item,
              ];
              expect(far.map((item) => item.running), [false]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a Codex transcript of a message of yours, a reading at 25,000 tokens, 120 messages of yours, then a compaction,',
    () {
      late TranscriptFile file;
      late int secondAt;
      late int compactionAt;
      late int end;

      setUpAll(() async {
        final folder = await scratchFolder();
        file = TranscriptFile(key: 'codex', path: '${folder.path}/codex.jsonl');
        DateTime at(int seconds) => DateTime.utc(2026, 12, 24, 9, 0, seconds);
        final first = codexPrompt('first', 'Check every case.', at(0));
        final before = [
          first,
          codexTokenCount(25000, at(1)),
          for (var n = 0; n < 120; n++)
            codexPrompt('before-$n', 'Check case $n.', at(2)),
        ];
        final compaction = codexCompaction('compacted', at(3));
        await writeLines(file.path, [...before, compaction]);
        int bytesOf(Iterable<String> lines) =>
            lines.fold(0, (sum, line) => sum + utf8.encode(line).length + 1);
        secondAt = bytesOf([first]);
        compactionAt = bytesOf(before);
        end = bytesOf([...before, compaction]);
      });

      test(
        'when its compaction is read, then its first line, as one page\'s stretches through one pass, '
        'then the compaction tells the 25,000 tokens before it, of a line between the stretches (S727).',
        () async {
          final pass = PagesPass.ofOnePage();
          final pager = TranscriptPager(
            adapter: pass.over(codex),
            minItems: 1 << 30,
          );
          final newest = await pager.page(
            [file],
            before: PagePosition(0, end),
            until: PagePosition(0, compactionAt),
            pass: pass,
          );
          await pager.page(
            [file],
            before: PagePosition(0, secondAt),
            until: const PagePosition(0, 0),
            pass: pass,
          );

          expect(newest.items.single.contextBefore, 25000);
        },
      );

      test(
        'when its compaction alone is read, as one page\'s stretch, and its pass ends, '
        'then the compaction tells the 25,000 tokens before it (S727).',
        () async {
          final pass = PagesPass.ofOnePage();
          final pager = TranscriptPager(
            adapter: pass.over(codex),
            minItems: 1 << 30,
          );
          final newest = await pager.page(
            [file],
            before: PagePosition(0, end),
            until: PagePosition(0, compactionAt),
            pass: pass,
          );
          await pager.endPass([file], pass);

          expect(newest.items.single.contextBefore, 25000);
        },
      );
    },
  );
}

/// [pages] as they draw: each item whole, and where each ends.
List<Object?> _shown(List<TranscriptPage> pages) => [
  for (final page in pages)
    [
      [for (final item in page.items) item.toJson()],
      page.before?.index,
      page.before?.offset,
    ],
];
