import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import '../chats/support/link_lines.dart' show claudeToolUse;
import 'support/counted_reads.dart';
import 'support/fixtures.dart';

/// One reading of a transcript (S194): what reads it, as a chat's work
/// (S130) does, asks where its whole lines end, and the file is read again
/// only once it changed: on from where it was read when it grew, from its
/// start when it was written anew. The records are made up.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 11, 20, 9, minute);

  group(
    'Given a Claude record whose agent wrote lib/picker.dart and lib/sled.dart, 300 lines each, its work read once,',
    () {
      late String path;
      late ChatWorkReader reader;
      late int readTo;

      setUp(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, [
          claudeToolUse('toolu_1', 'Write', {
            'file_path': '/work/app/lib/picker.dart',
            'content': '// The picker.\n' * 300,
          }, at(1)),
          claudeToolUse('toolu_2', 'Write', {
            'file_path': '/work/app/lib/sled.dart',
            'content': '// The sled...\n' * 300,
          }, at(2)),
        ]);
        reader = ChatWorkReader();
        await reader.read(1, AgentKind.claude, [path]);
        readTo = await File(path).length();
      });

      group('when its work is read again with nothing added,', () {
        late ChatWork work;
        late CountedReads reads;

        setUp(() async {
          reads = CountedReads();
          work = await reads.run(
            () => reader.read(1, AgentKind.claude, [path]),
          );
        });

        test('then it holds the same two writes.', () {
          expect(work.wrote, {
            '/work/app/lib/picker.dart': at(1),
            '/work/app/lib/sled.dart': at(2),
          });
        });

        test('then no byte of the record is read.', () {
          expect(reads.ranges, isEmpty);
        });
      });

      group(
        'when a Write of lib/menu.dart is added and its work is read again,',
        () {
          late ChatWork work;
          late CountedReads reads;

          setUp(() async {
            await appendLines(path, [
              claudeToolUse('toolu_3', 'Write', {
                'file_path': '/work/app/lib/menu.dart',
              }, at(3)),
            ]);
            reads = CountedReads();
            work = await reads.run(
              () => reader.read(1, AgentKind.claude, [path]),
            );
          });

          test('then it holds the three writes.', () {
            expect(work.wrote, {
              '/work/app/lib/picker.dart': at(1),
              '/work/app/lib/sled.dart': at(2),
              '/work/app/lib/menu.dart': at(3),
            });
          });

          test(
            'then the record is read on from where it was read, less of it read than it held before.',
            () {
              expect(reads.bytes, lessThan(readTo));
            },
          );
        },
      );

      group(
        'when a Write of lib/menu.dart is being added, the record\'s time moved and its length not yet, as its work is read, '
        'and its work is read again once it landed,',
        () {
          late ChatWork work;
          late CountedReads reads;

          setUp(() async {
            reads = CountedReads();
            await _beginAppend(path);
            await reads.run(
              () => reader.read(1, AgentKind.claude, [path]),
            );
            await appendLines(path, [
              claudeToolUse('toolu_3', 'Write', {
                'file_path': '/work/app/lib/menu.dart',
              }, at(3)),
            ]);
            work = await reads.run(
              () => reader.read(1, AgentKind.claude, [path]),
            );
          });

          test('then it holds the three writes.', () {
            expect(work.wrote, {
              '/work/app/lib/picker.dart': at(1),
              '/work/app/lib/sled.dart': at(2),
              '/work/app/lib/menu.dart': at(3),
            });
          });

          test(
            'then nothing before the bytes that mark where it was read is read again.',
            () {
              expect(_firstRead(reads), readTo - FileTail.checked);
            },
          );
        },
      );

      group(
        'when the record is written anew, shorter, with a Write of lib/new.dart alone, '
        'and its work is read again,',
        () {
          late ChatWork work;
          late CountedReads reads;

          setUp(() async {
            await writeLines(path, [
              claudeToolUse('toolu_9', 'Write', {
                'file_path': '/work/app/lib/new.dart',
              }, at(9)),
            ]);
            reads = CountedReads();
            work = await reads.run(
              () => reader.read(1, AgentKind.claude, [path]),
            );
          });

          test('then it holds lib/new.dart\'s write alone.', () {
            expect(work.wrote, {'/work/app/lib/new.dart': at(9)});
          });

          test('then the record is read from its start.', () {
            final starts = [for (final range in reads.ranges) range.start];
            expect((starts..sort()).firstOrNull, 0);
          });
        },
      );

      test(
        'when another record as long, whose agent wrote lib/packer.dart and lib/slid.dart, its last bytes others, is put in its place, '
        'and its work is read again, '
        'then it holds lib/packer.dart\'s and lib/slid.dart\'s writes alone.',
        () async {
          final other = await writeLines('$path.new', [
            claudeToolUse('toolu_1', 'Write', {
              'file_path': '/work/app/lib/packer.dart',
              'content': '// The picker.\n' * 300,
            }, at(1)),
            claudeToolUse('toolu_2', 'Write', {
              'file_path': '/work/app/lib/slid.dart',
              'content': '// The slid...\n' * 300,
            }, at(2)),
          ]);
          await other.setLastModified(
            (await File(path).lastModified()).add(const Duration(minutes: 1)),
          );
          await other.rename(path);

          final work = await reader.read(1, AgentKind.claude, [path]);

          expect(
            [await File(path).length(), work.wrote],
            [
              readTo,
              {
                '/work/app/lib/packer.dart': at(1),
                '/work/app/lib/slid.dart': at(2),
              },
            ],
          );
        },
      );

      test(
        'when a longer record, whose agent wrote lib/menu.dart, lib/sail.dart and lib/rope.dart, 300 lines each, is put in its place, '
        'and its work is read again, '
        'then it holds those three writes alone.',
        () async {
          final other = await writeLines('$path.new', [
            claudeToolUse('toolu_4', 'Write', {
              'file_path': '/work/app/lib/menu.dart',
              'content': '// The menu...\n' * 300,
            }, at(4)),
            claudeToolUse('toolu_5', 'Write', {
              'file_path': '/work/app/lib/sail.dart',
              'content': '// The sail...\n' * 300,
            }, at(5)),
            claudeToolUse('toolu_6', 'Write', {
              'file_path': '/work/app/lib/rope.dart',
              'content': '// The rope...\n' * 300,
            }, at(6)),
          ]);
          await other.rename(path);

          final work = await reader.read(1, AgentKind.claude, [path]);

          expect(work.wrote, {
            '/work/app/lib/menu.dart': at(4),
            '/work/app/lib/sail.dart': at(5),
            '/work/app/lib/rope.dart': at(6),
          });
        },
      );
    },
  );

  group(
    'Given a Claude record whose turn ended with a link to https://drift.dev/docs and 300 lines more, its links read once,',
    () {
      late String path;
      late ChatLinkReader reader;
      late int readTo;

      setUp(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, [
          claudeReply(
            'r1',
            'https://drift.dev/docs\n${'The tide rises.\n' * 300}',
            at(1),
            tokens: 1000,
          ),
          claudeTurnEnd('e1', at(1)),
        ]);
        reader = ChatLinkReader();
        await reader.read(1, AgentKind.claude, [path]);
        readTo = await File(path).length();
      });

      group(
        'when a turn that ends with a link to https://dart.dev/guides is being added, the record\'s time moved and its length not yet, as its links are read, '
        'and its links are read again once it landed,',
        () {
          late ChatLinks links;
          late CountedReads reads;

          setUp(() async {
            reads = CountedReads();
            await _beginAppend(path);
            await reads.run(
              () => reader.read(1, AgentKind.claude, [path]),
            );
            await appendLines(path, [
              claudeReply(
                'r2',
                'https://dart.dev/guides',
                at(2),
                tokens: 1000,
              ),
              claudeTurnEnd('e2', at(2)),
            ]);
            links = await reads.run(
              () => reader.read(1, AgentKind.claude, [path]),
            );
          });

          test('then it holds both links, the newest first.', () {
            expect(
              [for (final link in links.links) link.url],
              ['https://dart.dev/guides', 'https://drift.dev/docs'],
            );
          });

          test(
            'then nothing before the bytes that mark where it was read is read again.',
            () {
              expect(_firstRead(reads), readTo - FileTail.checked);
            },
          );
        },
      );
    },
  );

  group(
    'Given a Claude record of two lines, 19 bytes, where its whole lines end asked once,',
    () {
      late String path;
      late int writing;

      setUp(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, ['{"a":11}', '{"b":222}']);
        writing = (await FileTail.linesOf(path))!.writing;
      });

      test(
        'when it\'s asked again with a line being added, the record\'s time moved and its length not yet, '
        'then its lines end at its 19th byte, in the same writing.',
        () async {
          await _beginAppend(path);
          final lines = await FileTail.linesOf(path);

          expect(lines, (to: 19, writing: writing));
        },
      );

      test(
        'when it\'s asked twice with a line being added, the record\'s time moved and its length not yet, '
        'then the second ask reads nothing.',
        () async {
          await _beginAppend(path);
          await FileTail.linesOf(path);
          final reads = CountedReads();
          await reads.run(() => FileTail.linesOf(path));

          expect(reads.ranges, isEmpty);
        },
      );

      test(
        'when it\'s written anew with its first line alone and asked again, '
        'then its lines end at its 9th byte, in another writing.',
        () async {
          await writeLines(path, ['{"a":11}']);
          final lines = (await FileTail.linesOf(path))!;

          expect([lines.to, lines.writing == writing], [9, false]);
        },
      );

      test(
        'when it\'s written anew as long, its second line another, and asked again, '
        'then its lines end at its 19th byte, in another writing.',
        () async {
          await writeLines(path, ['{"a":11}', '{"c":333}']);
          await _beginAppend(path);
          final lines = (await FileTail.linesOf(path))!;

          expect([lines.to, lines.writing == writing], [19, false]);
        },
      );
    },
  );

  group(
    'Given chat 4\'s Claude record of a Write of lib/picker.dart, its work read once, the readings\' log kept,',
    () {
      late String path;
      late List<String> log;
      late ChatWorkReader reader;
      late int readTo;

      setUp(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, [
          claudeToolUse('toolu_1', 'Write', {
            'file_path': '/work/app/lib/picker.dart',
          }, at(1)),
        ]);
        log = [];
        reader = ChatWorkReader(log: log.add);
        await reader.read(4, AgentKind.claude, [path]);
        readTo = await File(path).length();
      });

      test(
        'when a Write of lib/menu.dart is added and its work is read again, '
        'then the log says nothing.',
        () async {
          await appendLines(path, [
            claudeToolUse('toolu_2', 'Write', {
              'file_path': '/work/app/lib/menu.dart',
            }, at(2)),
          ]);
          await reader.read(4, AgentKind.claude, [path]);

          expect(log, isEmpty);
        },
      );

      test(
        'when the record is written anew, shorter, and its work is read again, '
        'then the log says chat 4\'s work is read again from its first byte, how many bytes, and that it is shorter.',
        () async {
          await writeLines(path, ['{"type":"summary"}']);
          await reader.read(4, AgentKind.claude, [path]);

          expect(log, [
            'chat 4\'s work: reading a transcript again from its first byte, '
                '19 bytes: it is shorter than where it was read, $readTo',
          ]);
        },
      );

      test(
        'when another record, longer, is put in its place and its work is read again, '
        'then the log says chat 4\'s work is read again from its first byte, how many bytes, and that its bytes are others.',
        () async {
          await writeLines(path, [
            claudeToolUse('toolu_9', 'Write', {
              'file_path': '/work/app/lib/another_picker.dart',
            }, at(9)),
          ]);
          final bytes = await File(path).length();
          await reader.read(4, AgentKind.claude, [path]);

          expect(log, [
            'chat 4\'s work: reading a transcript again from its first byte, '
                '$bytes bytes: its bytes before where it was read are others',
          ]);
        },
      );
    },
  );

  group('Given a Claude record of two lines, 19 bytes, never read,', () {
    late String path;

    setUp(() async {
      path = '${(await scratchFolder()).path}/claude.jsonl';
      await writeLines(path, ['{"a":11}', '{"b":222}']);
    });

    group('when two readers ask where its whole lines end at once,', () {
      late List<WholeLines?> told;
      late CountedReads reads;

      setUp(() async {
        reads = CountedReads();
        told = await reads.run(
          () => Future.wait([FileTail.linesOf(path), FileTail.linesOf(path)]),
        );
      });

      test('then both are told they end at its 19th byte.', () {
        expect([for (final lines in told) lines?.to], [19, 19]);
      });

      test('then its 19 bytes are read once.', () {
        expect(reads.bytes, 19);
      });
    });
  });

  test(
    'Given a folder where a Claude record would be, '
    'when its work is read, '
    'then it holds no writes.',
    () async {
      final path = '${(await scratchFolder()).path}/claude.jsonl';
      await Directory(path).create();

      final work = await ChatWorkReader().read(1, AgentKind.claude, [path]);

      expect(work.wrote, isEmpty);
    },
  );
}

/// The file at [path] as an append leaves it before its bytes count: its
/// time moved, its length as it was (mechanics only).
Future<void> _beginAppend(String path) async {
  final file = File(path);
  await file.setLastModified(
    (await file.lastModified()).add(const Duration(minutes: 1)),
  );
}

/// The first byte [reads] read of any file.
int? _firstRead(CountedReads reads) =>
    ([for (final range in reads.ranges) range.start]..sort()).firstOrNull;
