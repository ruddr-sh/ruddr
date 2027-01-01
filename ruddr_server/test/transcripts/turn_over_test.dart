import 'dart:io';
import 'dart:math';

import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/subagent_runs.dart';
import 'package:ruddr_server/src/transcripts/turn_over.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart';
import 'support/subagent_sessions.dart';

/// Whether a subagent's newest turn is over, as its own transcript tells it
/// (S1016; chat.md, *What runs under its agent*): back from its file's end, as
/// far as the line that tells it. One of Codex's begins with a copy of its
/// agent's history, so it may be gigabytes. Counted in the bytes read, on S975's
/// probe of Codex 0.180.0 (test/contract/kits/README.md).
void main() {
  /// The lines of [thread]'s rollout from [from] to [to], counting from 1.
  List<String> rollout(String thread, int from, int to) => Kit.named(
    'codex',
  ).lines(codexRecordingOf(thread)).sublist(from - 1, to);

  /// What Codex keeps of the subagent whose rollout is at [path], its own lines
  /// numbered from [ownFrom].
  SubagentRecord recordOf(String path, {required int ownFrom}) => (
    id: 'made-up',
    path: path,
    words: null,
    agentType: null,
    model: null,
    startedBy: null,
    ownFrom: ownFrom,
    isOver: false,
  );

  Future<TurnOver?> readOf(SubagentRecord record, {TurnOver? told}) =>
      turnOverOf(
        record,
        CodexAdapter(ofSubagent: true, ownFrom: record.ownFrom),
        told: told,
      );

  /// A rollout of [bytes] and [newest], its newest lines: what's before them is
  /// a hole in its file, which holds no line that tells anything.
  Future<String> longRollout(int bytes, List<String> newest) async {
    final path = '${(await scratchFolder()).path}/rollout.jsonl';
    final file = await File(path).open(mode: FileMode.write);
    await file.truncate(bytes - 1);
    await file.setPosition(bytes - 1);
    await file.writeString('\n');
    await file.close();
    await appendLines(path, newest);
    return path;
  }

  /// Where the first byte that [reads] read is.
  int firstRead(CountedReads reads) =>
      reads.ranges.map((range) => range.start).reduce(min);

  group(
    'Given the rollout of Codex\'s subagent count_txt, 200 MB long, its turn over in its newest line (line 51),',
    () {
      group('when whether its turn is over is read,', () {
        late String path;
        late CountedReads reads;
        late TurnOver? read;

        setUpAll(() async {
          path = await longRollout(
            200 * 1024 * 1024,
            rollout(codexCounts, 47, 51),
          );
          reads = CountedReads();
          read = await reads.run(() => readOf(recordOf(path, ownFrom: 19)));
        });

        test('then it says when.', () {
          expect(read?.at, DateTime.utc(2026, 12, 29, 18, 7, 35, 244));
        });

        test(
          'then it reads none of it before its last 64 KB, but the byte that says whether a line starts there.',
          () {
            expect(
              File(path).lengthSync() - firstRead(reads),
              lessThanOrEqualTo(64 * 1024 + 1),
            );
          },
        );
      });
    },
  );

  group(
    'Given the rollout of Codex\'s subagent count_txt, 200 MB long, count_txt at work in it, its newest line its call of a command (line 42),',
    () {
      late SubagentRecord record;

      setUp(() async {
        record = recordOf(
          await longRollout(200 * 1024 * 1024, rollout(codexCounts, 34, 42)),
          ownFrom: 19,
        );
      });

      group('when whether its turn is over is read,', () {
        late CountedReads reads;
        late TurnOver? read;

        setUp(() async {
          reads = CountedReads();
          read = await reads.run(() => readOf(record));
        });

        test('then it isn\'t.', () {
          expect((read != null, read?.at), (true, null));
        });

        test(
          'then it reads none of it before its last 64 KB, but the byte that says whether a line starts there.',
          () {
            expect(
              File(record.path).lengthSync() - firstRead(reads),
              lessThanOrEqualTo(64 * 1024 + 1),
            );
          },
        );
      });

      group(
        'when its turn ends after that was read (lines 43 to 51), and it is read again,',
        () {
          late int before;
          late CountedReads reads;
          late TurnOver? read;

          setUp(() async {
            final told = await readOf(record);
            before = File(record.path).lengthSync();
            await appendLines(record.path, rollout(codexCounts, 43, 51));
            reads = CountedReads();
            read = await reads.run(() => readOf(record, told: told));
          });

          test('then it says when.', () {
            expect(read?.at, DateTime.utc(2026, 12, 29, 18, 7, 35, 244));
          });

          test(
            'then it reads what came since alone, and the bytes that say it\'s the same file.',
            () {
              expect(
                firstRead(reads),
                greaterThanOrEqualTo(before - FileTail.checked),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the rollout of Codex\'s subagent count_txt whose agent interrupted its turn (line 84),',
    () {
      late SubagentRecord record;
      final interrupted = DateTime.utc(2026, 12, 29, 18, 31, 24, 821);

      setUp(() async {
        final path = '${(await scratchFolder()).path}/rollout.jsonl';
        await writeLines(path, rollout(codexCountsAgain, 1, 84));
        record = recordOf(path, ownFrom: 18);
      });

      test(
        'when the command it had left running ends after that (line 85), and whether its turn is over is read, '
        'then it was as it was interrupted: a command\'s end is no turn\'s.',
        () async {
          await appendLines(record.path, rollout(codexCountsAgain, 85, 85));
          final read = await readOf(record);

          expect(read?.at, interrupted);
        },
      );

      test(
        'when that\'s read, the command it had left running ends (line 85), and it is read again, '
        'then it was over as it was interrupted still.',
        () async {
          final told = await readOf(record);
          await appendLines(record.path, rollout(codexCountsAgain, 85, 85));
          final read = await readOf(record, told: told);

          expect(read?.at, interrupted);
        },
      );
    },
  );

  test(
    'Given the rollout of Codex\'s subagent count_txt whose first turn is over (line 38), and which another task began a turn of since (line 42), '
    'when whether its newest turn is over is read, '
    'then it isn\'t.',
    () async {
      final path = '${(await scratchFolder()).path}/rollout.jsonl';
      await writeLines(path, rollout(codexCountsAgain, 1, 42));

      final read = await readOf(recordOf(path, ownFrom: 18));

      expect((read != null, read?.at), (true, null));
    },
  );

  test(
    'Given the rollout of Codex\'s subagent count_txt that holds the copy of its agent\'s history alone (line 19), whose own turn is cut short there, '
    'when whether its turn is over is read, '
    'then none is.',
    () async {
      final path = '${(await scratchFolder()).path}/rollout.jsonl';
      await writeLines(path, rollout(codexCounts, 1, 19));

      final read = await readOf(recordOf(path, ownFrom: 19));

      expect((read != null, read?.at), (true, null));
    },
  );
}
