import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeCompaction, claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart' show fixtureLines, scratchFolder;

/// A chat's map as its agent writes (S803): each read of it costs what came
/// since the one before, and gives what a read of the files themselves
/// does, stretch for stretch.
void main() {
  withServerpod(
    'A map that grows with its chat',
    (sessionBuilder, endpoints) {
      final made = DateTime.utc(2026, 10);

      /// [moment] minutes after noon on 20 December.
      DateTime at(int moment) =>
          DateTime.utc(2026, 12, 20, 12).add(Duration(minutes: moment));

      /// A chat of [agent]'s whose map a server reads and keeps, its pages
      /// of [minItems] items, read in windows of [window] bytes up to
      /// [maxWindow], looking [lookAhead] bytes ahead for its calls' ends.
      Future<AgentMoves> chatOf(
        AgentKind agent, {
        required int minItems,
        required int window,
        required int maxWindow,
        required int lookAhead,
      }) async => AgentMoves.start(
        sessionBuilder,
        agent: agent,
        createdAt: made,
        maps: (await scratchFolder()).path,
        pager: (adapter) => TranscriptPager(
          adapter: adapter,
          minItems: minItems,
          window: window,
          maxWindow: maxWindow,
          lookAhead: lookAhead,
        ),
      );

      /// [map]'s stretches and days, as text.
      List<String> partsOf(ChatMap map) => [
        for (final stretch in map.stretches) jsonEncode(stretch.toJson()),
        for (final day in map.days) jsonEncode(day.toJson()),
      ];

      /// What [map] counts in all: its messages, its runs, its lines alone,
      /// and its days, each with the item it starts at.
      List<Object?> countsOf(ChatMap map) => [
        map.stretches.fold<int>(0, (sum, stretch) => sum + stretch.messages),
        map.stretches.fold<int>(0, (sum, stretch) => sum + stretch.runs),
        map.stretches.fold<int>(0, (sum, stretch) => sum + stretch.lines),
        for (final day in map.days) '${day.day} at ${day.itemId}',
      ];

      /// Writes [lines] in [moves]' session one by one, its server's map
      /// read after each: the lines after which it differs from the one a
      /// server started then reads, and the last map.
      Future<({List<int> differing, ChatMap last})> grown(
        AgentMoves moves,
        String session,
        List<String> lines,
      ) async {
        final differing = <int>[];
        var last = await moves.service.map(moves.chat.id!);
        for (final (index, line) in lines.indexed) {
          await moves.writes(session, [line]);
          last = await moves.service.map(moves.chat.id!);
          final started = await moves.mapStartedNow(onItsMaps: true);
          if (partsOf(last).join('\n') != partsOf(started).join('\n')) {
            differing.add(index);
          }
        }
        return (differing: differing, last: last);
      }

      group(
        'Given a Claude chat on a new session, its map kept, its pages of four items,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              window: 4096,
              maxWindow: 1024 * 1024,
              lookAhead: 2048,
            );
            await moves.writes('loop', const []);
            await moves.labels(
              AgentKind.claude,
              'loop',
              source: 'startup',
              at: made,
            );
          });

          group(
            'when a recorded session of 497 lines comes line by line, its map read after each,',
            () {
              late List<int> differing;
              late ChatMap last;
              late ChatMap whole;

              setUpAll(() async {
                (:differing, :last) = await grown(
                  moves,
                  'loop',
                  fixtureLines('claude/loop.jsonl'),
                );
                whole = await moves.mapStartedNow(onItsMaps: false);
              });

              test(
                'then after each line it is the map a server started then reads.',
                () {
                  expect(differing, isEmpty);
                },
              );

              test(
                'then it counts what a map cut from the first line does.',
                () {
                  expect(countsOf(last), countsOf(whole));
                },
              );

              test('then it was cut in pages as it grew.', () {
                expect(last.stretches.length, greaterThan(2));
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat on a new session, its map kept, its pages of four items,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.codex,
              minItems: 4,
              window: 4096,
              maxWindow: 1024 * 1024,
              lookAhead: 2048,
            );
            await moves.writes('goal', const []);
            await moves.labels(
              AgentKind.codex,
              'goal',
              source: 'startup',
              at: made,
            );
          });

          group(
            'when a recorded session of 202 lines comes line by line, its map read after each,',
            () {
              late List<int> differing;
              late ChatMap last;
              late ChatMap whole;

              setUpAll(() async {
                (:differing, :last) = await grown(
                  moves,
                  'goal',
                  fixtureLines('codex/goal.jsonl'),
                );
                whole = await moves.mapStartedNow(onItsMaps: false);
              });

              test(
                'then after each line it is the map a server started then reads.',
                () {
                  expect(differing, isEmpty);
                },
              );

              test(
                'then it counts what a map cut from the first line does.',
                () {
                  expect(countsOf(last), countsOf(whole));
                },
              );

              test('then it was cut in pages as it grew.', () {
                expect(last.stretches.length, greaterThan(2));
              });
            },
          );
        },
      );

      group(
        'Given a Grok chat on a new session, its map kept, its pages of four items,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.grok,
              minItems: 4,
              window: 4096,
              maxWindow: 1024 * 1024,
              lookAhead: 2048,
            );
            await moves.writes('loop', const []);
            await moves.labels(
              AgentKind.grok,
              'loop',
              source: 'startup',
              at: made,
            );
          });

          group(
            'when a recorded session of 225 lines comes line by line, its map read after each,',
            () {
              late List<int> differing;
              late ChatMap last;
              late ChatMap whole;

              setUpAll(() async {
                (:differing, :last) = await grown(
                  moves,
                  'loop',
                  fixtureLines('grok/loop.jsonl'),
                );
                whole = await moves.mapStartedNow(onItsMaps: false);
              });

              test(
                'then after each line it is the map a server started then reads.',
                () {
                  expect(differing, isEmpty);
                },
              );

              test(
                'then it counts what a map cut from the first line does.',
                () {
                  expect(countsOf(last), countsOf(whole));
                },
              );

              test('then it was cut in pages as it grew.', () {
                expect(last.stretches.length, greaterThan(2));
              });
            },
          );
        },
      );

      group(
        'Given an Antigravity chat on a new session, its map kept, its pages of four items,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.antigravity,
              minItems: 4,
              window: 4096,
              maxWindow: 1024 * 1024,
              lookAhead: 2048,
            );
            await moves.writes('probe', const []);
            await moves.labels(
              AgentKind.antigravity,
              'probe',
              source: 'startup',
              at: made,
            );
          });

          group(
            'when a recorded session of 35 lines comes line by line, its map read after each,',
            () {
              late List<int> differing;
              late ChatMap last;
              late ChatMap whole;

              setUpAll(() async {
                (:differing, :last) = await grown(
                  moves,
                  'probe',
                  fixtureLines('antigravity/probe.jsonl'),
                );
                whole = await moves.mapStartedNow(onItsMaps: false);
              });

              test(
                'then after each line it is the map a server started then reads.',
                () {
                  expect(differing, isEmpty);
                },
              );

              test(
                'then it counts what a map cut from the first line does.',
                () {
                  expect(countsOf(last), countsOf(whole));
                },
              );

              test('then it was cut in pages as it grew.', () {
                expect(last.stretches.length, greaterThan(2));
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat with a call that still runs and ten replies after it, its map read, '
        'and its pages of four items read in windows of 4 KiB, a line over 64 KiB too long to read,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              window: 4096,
              maxWindow: 64 * 1024,
              lookAhead: 2048,
            );
            await moves.writes('job', [
              claudePrompt('p1', 'Run the long job.', at(0)),
              claudeToolUse('job', 'Bash', {'command': 'make all'}, at(1)),
              for (var n = 0; n < 10; n++)
                claudeReply('r$n', 'Part $n.', at(2 + n), tokens: 40000),
            ]);
            await moves.labels(
              AgentKind.claude,
              'job',
              source: 'startup',
              at: made,
            );
            await moves.service.map(moves.chat.id!);
          });

          group(
            'when a line of 20 KiB, a blank one, one of 200 KiB, a compaction, the job\'s end and more come one by one, its map read after each,',
            () {
              late List<int> differing;
              late ChatMap last;
              late ChatMap whole;

              setUpAll(() async {
                (:differing, :last) = await grown(moves, 'job', [
                  claudeReply('long', 'a' * 20 * 1024, at(20), tokens: 41000),
                  '',
                  claudeReply('huge', 'b' * 200 * 1024, at(21), tokens: 42000),
                  claudeCompaction(
                    'k1',
                    at(22),
                    trigger: 'manual',
                    before: 42000,
                    after: 9000,
                  ),
                  claudeOutput('o1', 'job', 'Built.', at(23)),
                  claudeReply('r10', 'It is built.', at(24), tokens: 9500),
                  claudeTurnEnd('e1', at(25)),
                  for (var n = 0; n < 9; n++) ...[
                    claudePrompt('q$n', 'And part $n?', at(30 + 2 * n)),
                    claudeReply('s$n', 'Done.', at(31 + 2 * n), tokens: 9600),
                  ],
                ]);
                whole = await moves.mapStartedNow(onItsMaps: false);
              });

              test(
                'then after each line it is the map a server started then reads.',
                () {
                  expect(differing, isEmpty);
                },
              );

              test(
                'then it counts the messages, the runs and the lines a map cut from the first line does.',
                () {
                  expect(countsOf(last).take(3), countsOf(whole).take(3));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose map, read, holds a prompt and its reply uncut,',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 50,
              window: 4096,
              maxWindow: 1024 * 1024,
              lookAhead: 2048,
            );
            await moves.writes('first', [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Planned.', at(1), tokens: 40000),
            ]);
            await moves.labels(
              AgentKind.claude,
              'first',
              source: 'startup',
              at: made,
            );
            await moves.service.map(moves.chat.id!);
          });

          test(
            'when its session\'s file is written anew, longer, with three other prompts and replies, and its map is read, '
            'then it counts those six messages alone.',
            () async {
              await File(moves.pathOf('first')).writeAsString('');
              await moves.writes('first', [
                for (var n = 0; n < 3; n++) ...[
                  claudePrompt('n$n', 'Write part $n anew.', at(10 + 2 * n)),
                  claudeReply('m$n', 'Written.', at(11 + 2 * n), tokens: 40000),
                ],
              ]);
              final map = await moves.service.map(moves.chat.id!);

              expect(countsOf(map).take(3), [6, 0, 0]);
            },
          );

          test(
            'when half of a line is written, its map read, then its other half and its map read, '
            'then it counts that line once it is whole.',
            () async {
              final line = claudePrompt('p2', 'Go on with the tests.', at(5));
              final file = File(moves.pathOf('first'));
              await file.writeAsString(
                line.substring(0, 40),
                mode: FileMode.append,
              );
              final half = await moves.service.map(moves.chat.id!);
              await file.writeAsString(
                '${line.substring(40)}\n',
                mode: FileMode.append,
              );
              final whole = await moves.service.map(moves.chat.id!);

              expect(
                [countsOf(half).first, countsOf(whole).first],
                [2, 3],
              );
            },
          );

          test(
            'when its agent starts another session after /clear, a prompt and its reply there, its map read after each, '
            'then after each it is the map a server started then reads.',
            () async {
              await moves.writes('second', const []);
              await moves.labels(
                AgentKind.claude,
                'second',
                source: 'clear',
                at: at(9),
              );
              final (:differing, :last) = await grown(moves, 'second', [
                claudePrompt('p2', 'Write its tests.', at(10)),
                claudeReply('r2', 'Written.', at(11), tokens: 40000),
              ]);

              expect(
                (
                  differing: differing.join(','),
                  messages: countsOf(last).first,
                ),
                (differing: '', messages: 4),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of twelve prompts and replies whose map, read, is cut in pages of four items,',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              window: 512,
              maxWindow: 1024 * 1024,
              lookAhead: 256,
            );
            await moves.writes('first', [
              for (var n = 0; n < 12; n++) ...[
                claudePrompt('p$n', 'Plan part $n.', at(2 * n)),
                claudeReply('r$n', 'Planned.', at(2 * n + 1), tokens: 40000),
              ],
            ]);
            await moves.labels(
              AgentKind.claude,
              'first',
              source: 'startup',
              at: made,
            );
            await moves.service.map(moves.chat.id!);
          });

          test(
            'when its session\'s file is written anew with fifteen other prompts and replies, past where its map was cut, and its map is read, '
            'then it counts those thirty messages alone.',
            () async {
              await File(moves.pathOf('first')).writeAsString('');
              await moves.writes('first', [
                for (var n = 0; n < 15; n++) ...[
                  claudePrompt('n$n', 'Write part $n anew.', at(30 + 2 * n)),
                  claudeReply('m$n', 'Written.', at(31 + 2 * n), tokens: 40000),
                ],
              ]);
              final map = await moves.service.map(moves.chat.id!);

              expect(countsOf(map).take(3), [30, 0, 0]);
            },
          );

          test(
            'when its agent writes a line and two devices ask for its map at once, '
            'then one reading of it answers both.',
            () async {
              final chat = moves.chat.id!;
              final before = moves.service.mapReadsBegun(chat);
              await moves.writes('first', [
                claudePrompt('p12', 'Plan the last part.', at(30)),
              ]);
              final maps = await Future.wait([
                moves.service.map(chat),
                moves.service.map(chat),
              ]);

              expect(
                (
                  readings: moves.service.mapReadsBegun(chat) - before,
                  messages: maps.map((map) => countsOf(map).first).join(', '),
                ),
                (readings: 1, messages: '25, 25'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose map, read, holds 31 MiB uncut, in one call\'s results,',
        () {
          late AgentMoves moves;
          late CountedReads reads;

          setUp(() async {
            reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
            moves = await chatOf(
              AgentKind.claude,
              minItems: 5000,
              window: 1024 * 1024,
              maxWindow: 32 * 1024 * 1024,
              lookAhead: 256 * 1024,
            );
            await moves.writes('big', [
              claudePrompt('p1', 'Read every part.', at(0)),
              for (var n = 0; n < 31; n++)
                claudeOutput('o$n', 'c$n', 'x' * 1024 * 1024, at(1)),
            ]);
            await moves.labels(
              AgentKind.claude,
              'big',
              source: 'startup',
              at: made,
            );
            await moves.service.map(moves.chat.id!);
          });

          test(
            'when 2 MiB more come, and its map is read, '
            'then it goes back to the file\'s first line, holding no more than 32 MiB.',
            () async {
              await moves.writes('big', [
                for (var n = 31; n < 33; n++)
                  claudeOutput('o$n', 'c$n', 'x' * 1024 * 1024, at(2)),
              ]);
              await reads.run(() => moves.service.map(moves.chat.id!));

              expect(reads.ranges.map((range) => range.start), contains(0));
            },
          );
        },
      );

      group(
        'Given a Claude chat whose map, read, holds a prompt and forty calls uncut, each with 50 KiB of output,',
        () {
          late AgentMoves moves;
          late CountedReads reads;

          setUpAll(() async {
            reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
            moves = await chatOf(
              AgentKind.claude,
              minItems: 5000,
              window: 1024 * 1024,
              maxWindow: 32 * 1024 * 1024,
              lookAhead: 256 * 1024,
            );
            await moves.writes('big', [
              claudePrompt('p1', 'Read every part.', at(0)),
              for (var n = 0; n < 40; n++) ...[
                claudeToolUse('c$n', 'Bash', {'command': 'cat $n'}, at(1)),
                claudeOutput('o$n', 'c$n', 'x' * 50 * 1024, at(1)),
              ],
            ]);
            await moves.labels(
              AgentKind.claude,
              'big',
              source: 'startup',
              at: made,
            );
            await moves.service.map(moves.chat.id!);
          });

          group(
            'when its agent writes a thousand lines, its map read after each,',
            () {
              late int written;

              setUpAll(() async {
                final lines = [
                  for (var n = 0; n < 1000; n++)
                    claudeReply('r$n', 'Part $n.', at(2), tokens: 40000),
                ];
                written = lines.fold(
                  0,
                  (sum, line) => sum + utf8.encode(line).length + 1,
                );
                await reads.run(() async {
                  for (final line in lines) {
                    await moves.writes('big', [line]);
                    await moves.service.map(moves.chat.id!);
                  }
                });
              });

              test(
                'then it read those lines, once for where each ends and once for what it says, with the marks of the file\'s end alone.',
                () {
                  final marks = 1000 * 2 * FileTail.checked;
                  expect(reads.bytes, lessThanOrEqualTo(2 * written + marks));
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
