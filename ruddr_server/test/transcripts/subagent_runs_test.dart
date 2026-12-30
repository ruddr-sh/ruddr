import 'dart:io';

import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/claude/claude_subagents.dart';
import 'package:ruddr_server/src/codex/codex_reads.dart' show CodexCommands;
import 'package:ruddr_server/src/codex/codex_subagents.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/subagent_runs.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// All that runs under an agent (S975; chat.md, *What runs under its agent*):
/// what its own transcript tells, and what its subagents' add, by the records
/// their program keeps of them: who each is, what each started, theirs in
/// turn, and an end their agent's doesn't tell. On S974's and S975's probes of
/// Claude Code 2.1.358 and Codex 0.180.0 (test/contract/kits/README.md).
void main() {
  /// Claude's session [name] of its kit to its line [count], in a scratch
  /// folder, with the records of its subagents beside it, each whole but those
  /// [cut] to so many lines (mechanics only).
  Future<String> claudeSession(
    String name,
    int count, {
    Map<String, int> cut = const {},
  }) async {
    final path = '${(await scratchFolder()).path}/session.jsonl';
    await writeLines(path, fixtureLines('claude/$name.jsonl').take(count));
    final folder = await Directory(
      '${path.substring(0, path.length - '.jsonl'.length)}/subagents',
    ).create(recursive: true);
    final kit = Kit.named('claude');
    final kept = 'transcripts/$name/subagents/';
    for (final recording in kit.recordings.keys) {
      if (!recording.startsWith(kept)) continue;
      final file = recording.substring(kept.length);
      final id = file.substring('agent-'.length).split('.').first;
      final lines = kit.lines(recording);
      await writeLines('${folder.path}/$file', lines.take(cut[id] ?? 1000));
    }
    return path;
  }

  /// The rollout of [thread], a subagent's of Codex's kit, among its
  /// recordings.
  String recordingOf(String thread) => Kit.named(
    'codex',
  ).recordings.keys.singleWhere((each) => each.endsWith('-$thread.jsonl'));

  /// Codex's session `subagents.jsonl` of its kit to its line [count], in a
  /// scratch folder kept as Codex keeps its sessions, by the day each began
  /// here, with the rollout of each of its subagents to its line in [lines],
  /// by their threads (mechanics only).
  Future<String> codexSession(
    int count, {
    required Map<String, int> lines,
  }) async {
    final began = DateTime.utc(2026, 12, 29, 18, 7).toLocal();
    String two(int number) => '$number'.padLeft(2, '0');
    final folder = await Directory(
      '${(await scratchFolder()).path}/sessions/'
      '${began.year}/${two(began.month)}/${two(began.day)}',
    ).create(recursive: true);
    final kit = Kit.named('codex');
    for (final MapEntry(key: thread, value: count) in lines.entries) {
      final recording = recordingOf(thread);
      await writeLines(
        '${folder.path}/${recording.split('/').last}',
        kit.lines(recording).take(count),
      );
    }
    final path = '${folder.path}/rollout-2026-12-29T18-07-08-session.jsonl';
    await writeLines(path, fixtureLines('codex/subagents.jsonl').take(count));
    return path;
  }

  /// All that runs under the agent whose transcript is at [path], followed
  /// until the test ends (mechanics only).
  Future<SubagentRuns> followed(
    String path, {
    required SubagentRecords records,
    required BackgroundReader Function(String path) readerOf,
    DateTime? since,
    Duration looksFor = hangAfter,
  }) async {
    final runs = SubagentRuns(
      records: records,
      readerOf: readerOf,
      since: since ?? DateTime.utc(2026, 12, 29),
      looksFor: looksFor,
      changed: () {},
    );
    addTearDown(runs.close);
    runs.take((await readerOf(path).left()).runs);
    return runs;
  }

  Future<SubagentRuns> claude(
    String path, {
    DateTime? since,
    Duration looksFor = hangAfter,
  }) => followed(
    path,
    records: ClaudeSubagents(path),
    readerOf: BackgroundTasks.new,
    since: since,
    looksFor: looksFor,
  );

  Future<SubagentRuns> codex(String path, {DateTime? since}) => followed(
    path,
    records: CodexSubagents(path),
    readerOf: CodexCommands.new,
    since: since,
  );

  /// Each run of [runs], by its words and whose it is.
  List<(String?, String?)> ownersIn(SubagentRuns runs) => [
    for (final run in runs.all) (run.words, run.startedBy),
  ];

  const counts = 'aa6c4256a683a5907';
  const lists = 'a92726c14af24843d';
  const reads = 'a05810039ea15bd36';
  const countTxt = '01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3';
  const lsCount = '01a2c2fc-338e-7282-baaa-33de9c1387d4';

  group(
    'Given Claude\'s session with its subagent "Count the notes" and a command in the background, and its turn waiting for "Read one note", as "Count the notes" waits for "List the notes", which it started,',
    () {
      group('when what runs is followed,', () {
        late SubagentRuns runs;

        setUpAll(() async {
          final path = await claudeSession(
            'subagents',
            53,
            cut: {counts: 17, lists: 17, reads: 16},
          );
          runs = await claude(path);
          await until(
            () => runs.all.length == 4,
            what: 'all four to be told',
          );
        });

        test('then "List the notes" is in it, under "Count the notes".', () {
          expect(ownersIn(runs), [
            ('Count the notes', null),
            ('Tick three times', null),
            ('Read one note', null),
            ('List the notes', counts),
          ]);
        });

        test(
          'then the one its turn waits for goes by the id its own record names, on the model it got.',
          () {
            final run = runs.all.singleWhere(
              (run) => run.words == 'Read one note',
            );
            expect((run.id, run.model), (reads, 'claude-haiku-5-5'));
          },
        );

        test('then "List the notes" is of the kind Explore.', () {
          final run = runs.all.singleWhere(
            (run) => run.words == 'List the notes',
          );
          expect((run.id, run.agentType), (lists, 'Explore'));
        });
      });
    },
  );

  test(
    'Given what runs under Claude\'s agent, "Count the notes" waiting for "List the notes", which it started, '
    'when the result of "List the notes" lands in the transcript of "Count the notes", '
    'then "List the notes" is out of it, and "Count the notes" in it still.',
    () async {
      final path = await claudeSession(
        'subagents',
        35,
        cut: {counts: 17, lists: 17},
      );
      final runs = await claude(path);
      await until(
        () => runs.all.length == 2,
        what: '"List the notes" to be told',
      );

      await appendLines(
        '${path.substring(0, path.length - '.jsonl'.length)}/subagents/agent-$counts.jsonl',
        Kit.named('claude')
            .lines('transcripts/subagents/subagents/agent-$counts.jsonl')
            .skip(17)
            .take(1),
      );
      await until(
        () => runs.all.length == 1,
        what: 'the end of "List the notes"',
      );

      expect(ownersIn(runs), [('Count the notes', null)]);
    },
  );

  test(
    'Given what runs under Claude\'s agent, "Read one note" started again by a message, '
    'when it\'s followed, '
    'then its own record says its words and its kind, which the message doesn\'t.',
    () async {
      final path = await claudeSession('subagent_again', 83);
      final runs = await claude(path);
      await until(
        () => runs.all.singleOrNull?.words != null,
        what: 'its record to be read',
      );

      final run = runs.all.single;
      expect(
        (run.id, run.words, run.agentType),
        ('aa56a5110ce0cde86', 'Read one note', 'general-purpose'),
      );
    },
  );

  test(
    'Given Claude\'s session whose turn waits for "Read one note", of a version that keeps no record of it, '
    'when it\'s followed, '
    'then it\'s told by its call.',
    () async {
      final path = '${(await scratchFolder()).path}/session.jsonl';
      await writeLines(path, fixtureLines('claude/subagents.jsonl').take(53));
      final runs = await claude(path, looksFor: Duration.zero);

      await until(
        () => runs.all.any((run) => run.words == 'Read one note'),
        what: 'the subagent to be told',
      );

      expect(
        runs.all.singleWhere((run) => run.words == 'Read one note').id,
        'toolu_01T5zEGQTwAr1ST1Y9zgTXwh',
      );
    },
  );

  test(
    'Given Claude\'s session with "Count the notes" at work, its process started since, as after a restart, '
    'when what runs is followed, '
    'then nothing runs: what an ended process ran ended with it.',
    () async {
      final path = await claudeSession('subagents', 35, cut: {counts: 17});

      final runs = await claude(path, since: DateTime.utc(2026, 12, 30));

      expect(runs.all, isEmpty);
    },
  );

  group(
    'Given Codex\'s session with its subagent count_txt at work, which started ls_count,',
    () {
      late SubagentRuns runs;
      late String path;

      setUp(() async {
        path = await codexSession(21, lines: {countTxt: 30, lsCount: 36});
        runs = await codex(path);
        await until(
          () => runs.all.length == 2,
          what: 'ls_count to be told',
        );
      });

      test(
        'when what runs is followed, '
        'then ls_count is in it, under count_txt, once each.',
        () {
          expect(ownersIn(runs), [
            ('count_txt', null),
            ('ls_count', countTxt),
          ]);
        },
      );

      test(
        'when ls_count\'s turn is over in its own rollout, its agent\'s telling no end, as one that failed, '
        'then it\'s out of it.',
        () async {
          final rollout = recordingOf(lsCount);
          await appendLines(
            '${File(path).parent.path}/${rollout.split('/').last}',
            Kit.named('codex').lines(rollout).skip(36),
          );
          await until(
            () => runs.all.length == 1,
            what: 'ls_count\'s end',
          );

          expect(ownersIn(runs), [('count_txt', null)]);
        },
      );
    },
  );

  group(
    'Given Codex\'s session whose subagent count_txt failed, its own rollout alone telling that its turn is over,',
    () {
      late SubagentRuns runs;
      late String path;

      setUp(() async {
        path = await codexSession(21, lines: {countTxt: 1000, lsCount: 1000});
        runs = await codex(path);
        await until(
          () => runs.all.isEmpty,
          what: 'its end to be read',
        );
      });

      test(
        'when what runs is followed, '
        'then its rollout is followed no more.',
        () {
          expect(runs.followed, 0);
        },
      );

      test(
        'when its agent gives it another task (subagent_again.jsonl, lines 31 and 33), '
        'then it\'s at work again, since that task.',
        () async {
          final again = fixtureLines('codex/subagent_again.jsonl');
          await appendLines(path, [
            again[30],
            swapped(again[32], {
              '01a2c310-d9b3-7cb0-917d-ab21cac536d9': countTxt,
            }),
          ]);
          runs.take((await CodexCommands(path).left()).runs);
          await until(
            () => runs.all.isNotEmpty,
            what: 'its new task to be told',
          );

          final run = runs.all.single;
          expect(
            (run.id, run.words, run.since),
            (
              countTxt,
              'count_txt',
              DateTime.utc(2026, 12, 29, 18, 29, 56, 672),
            ),
          );
        },
      );
    },
  );

  test(
    'Given Codex\'s session whose count_txt was at work as its process went, and a process of its since that gave it another task (subagent_again.jsonl, lines 31 and 33), '
    'when what runs is followed, '
    'then count_txt is at work, since that task.',
    () async {
      final path = await codexSession(21, lines: {countTxt: 30});
      final again = fixtureLines('codex/subagent_again.jsonl');
      await appendLines(path, [
        again[30],
        swapped(again[32], {
          '01a2c310-d9b3-7cb0-917d-ab21cac536d9': countTxt,
        }),
      ]);

      final runs = await codex(path, since: DateTime.utc(2026, 12, 29, 18, 20));

      expect(
        [for (final run in runs.all) (run.words, run.since)],
        [('count_txt', DateTime.utc(2026, 12, 29, 18, 29, 56, 672))],
      );
    },
  );

  test(
    'Given a file outside the folder Claude keeps a session\'s subagents in, '
    'when the record of a subagent whose id climbs to it is asked for, '
    'then there\'s none.',
    () async {
      final path = await claudeSession('subagents', 53);
      final folder = File(path).parent.path;
      // By the folder that the path to it goes through.
      await Directory('$folder/session/subagents/agent-x').create();
      await writeLines('$folder/other.jsonl', ['{}']);

      final record = await ClaudeSubagents(path).of(
        LeftRun(
          id: 'x/../../../other',
          kind: BackgroundRunKind.subagent,
          since: DateTime.utc(2026, 12, 29),
        ),
      );

      expect(record, null);
    },
  );
}
