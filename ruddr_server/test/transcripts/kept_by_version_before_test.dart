import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart' show FileTail;
import 'package:ruddr_server/src/transcripts/kept_scans.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/run_ledger.dart';
import 'package:test/test.dart';

import 'support/counted_reads.dart';
import 'support/fixtures.dart';
import 'support/keep_everything.dart' show readKept, transcriptLines;

/// Why one of these fails: a change to what's kept that can't take up what the
/// last version out kept.
const _wholeReads =
    'What the last version out kept of this transcript is refused, so as the '
    "update goes in the server reads every one of its agent's whole again: "
    '45 GB of them on one PC, at some 15 MB a second, while what asks for one '
    'waits. Take up what was kept as it stands, and leave untold what it does '
    "not tell; its number moves only for what would be wrong (S990).";

/// One thing kept of a transcript, as `kept_before.json` holds it: [what] it is,
/// the [agent] whose transcript it's of, that one's [name] in its kit, how many
/// of its lines were read, and what was kept.
typedef _Kept = ({
  String what,
  AgentKind agent,
  String name,
  int lines,
  Map<String, Object?> kept,
});

/// What [file], one of support/'s, holds.
List<_Kept> _keptIn(String file) => [
  for (final each
      in (jsonDecode(
                File('test/transcripts/support/$file').readAsStringSync(),
              )
              as Map<String, Object?>)['kept']!
          as List<Object?>)
    if (each case {
      'what': final String what,
      'agent': final String agent,
      'transcript': final String name,
      'lines': final int lines,
      'kept': final Map<String, Object?> kept,
    })
      (
        what: what,
        agent: AgentKind.values.byName(agent),
        name: name,
        lines: lines,
        kept: kept,
      ),
];

/// [kept], as a version whose rule nobody knows would have kept it.
Map<String, Object?> _byNoRule(Map<String, Object?> kept) => switch (kept) {
  {'transcripts': final Map<String, Object?> transcripts} => {
    'transcripts': {
      for (final MapEntry(key: path, :value) in transcripts.entries)
        path: {...value! as Map<String, Object?>, 'rule': 999},
    },
  },
  {'state': final Map<String, Object?> state} => {
    ...kept,
    'state': {...state, 'v': 999},
  },
  _ => {...kept, 'reading': 'none 999'},
};

/// What was read of a transcript: where its keeping [stopped], where it ends now,
/// [length], and each of the [reads], from where to where.
typedef _Read = ({
  int stopped,
  int length,
  List<({int start, int end})> reads,
});

/// What the last version out kept of the agents' transcripts (S990), by its own
/// code (support/keep_everything.dart): this version takes up each as it stands,
/// and reads its transcript on from where it stopped. A chat's map is held to
/// the same in chat_map_test.dart.
void main() {
  final all = _keptIn('kept_before.json');

  /// Scans kept before a version kept what ran (S976), as that version left
  /// them. A scan is kept again only once its transcript grows, so most of a
  /// PC's stay these for good.
  final beforeRuns = _keptIn('kept_before_runs.json');

  /// Lines that tell no reader anything, more of them than a reader takes from a
  /// transcript's end to find where its last line ends (FileTail.linesOf): with
  /// them past where a keeping stopped, that look is no read before it.
  final quiet = [
    for (var each = 0; each < 128; each++)
      jsonEncode({'type': 'quiet', 'text': 'quiet ' * 170}),
  ];

  /// [each]'s transcript in a scratch folder, all of its lines or its first
  /// [lines], and what was kept of it, of that transcript.
  Future<({String path, Map<String, Object?> kept})> laid(
    _Kept each, {
    int? lines,
  }) async {
    final folder = (await scratchFolder()).path;
    final path = '$folder/${each.name}';
    final whole = transcriptLines(each.agent, each.name);
    await writeLines(path, whole.take(lines ?? whole.length).toList());
    return (
      path: path,
      kept:
          jsonDecode(jsonEncode(each.kept).replaceAll('@folder', folder))
              as Map<String, Object?>,
    );
  }

  /// What this version reads of [each]'s transcript, [quiet] lines at its end,
  /// from what was kept of it.
  Future<_Read> readsOf(_Kept each) async {
    final (:path, :kept) = await laid(each);
    await appendLines(path, quiet);
    final folder = await Directory(
      '${File(path).parent.path}/${each.what}',
    ).create();
    final state = File('${folder.path}/1.json');
    final int stopped;
    switch (kept) {
      case {'readTo': final int readTo}:
        stopped = readTo;
      case {'transcripts': final Map<String, Object?> transcripts}:
        stopped = (transcripts[path]! as Map)['readTo'] as int;
        await state.writeAsString(jsonEncode(kept));
      case {'state': final Map<String, Object?> words}:
        stopped = ((words['sources']! as List).single as Map)['to'] as int;
        await state.writeAsString(jsonEncode(words));
        await File(
          '${folder.path}/1.words',
        ).writeAsString(kept['words']! as String);
      default:
        throw StateError('nothing says where ${each.what} stopped');
    }
    final reads = CountedReads(only: (at) => at == path);
    await reads.run(
      () => each.what == 'scan'
          ? (BackgroundReader.of(
              each.agent,
              path,
            )!..keepIn(_Keeps(KeptScan.fromJson(kept)), 1)).left()
          : readKept(each.what, each.agent, path, folder.path),
    );
    return (
      stopped: stopped,
      length: await File(path).length(),
      reads: [
        for (final (path: _, :start, :end) in reads.ranges)
          (start: start, end: end),
      ],
    );
  }

  /// Whether [reads] hold every byte between [from] and [to].
  bool isEachRead(
    List<({int start, int end})> reads, {
    required int from,
    required int to,
  }) {
    var read = from;
    for (final (:start, :end) in [
      ...reads,
    ]..sort((a, b) => a.start.compareTo(b.start))) {
      if (start > read) break;
      read = max(read, end);
    }
    return read >= to;
  }

  /// Whether a transcript [read] so was read on: all of it from where its keeping
  /// stopped, and nothing before that but the bytes it's known by.
  bool isReadOn(_Read read) =>
      isEachRead(read.reads, from: read.stopped, to: read.length) &&
      read.reads.every((it) => it.start >= read.stopped - FileTail.checked);

  /// Whether a transcript [read] so was read whole: every byte of it, more before
  /// where its keeping stopped than those it's known by, so that neither a look
  /// at those nor one at its end is all of them.
  bool isReadWhole(_Read read) =>
      read.stopped > FileTail.checked &&
      isEachRead(read.reads, from: 0, to: read.length);

  /// The agents of whose transcripts, their [what] kept as [keepings] have it,
  /// what this version reads [isSo].
  Future<String> agentsRead(
    String what, {
    required List<_Kept> keepings,
    required bool Function(_Read read) isSo,
  }) async {
    final agents = <String>{};
    for (final each in keepings.where((each) => each.what == what)) {
      if (isSo(await readsOf(each))) agents.add(each.agent.name);
    }
    return agents.join(', ');
  }

  /// Those whose [what], as the last version out kept it, isn't read on.
  Future<String> notReadOn(String what) => agentsRead(
    what,
    keepings: all,
    isSo: (read) => !isReadOn(read),
  );

  group(
    "Given what the last version out kept of each agent's transcripts, and lines written in each since,",
    () {
      test(
        "when this version reads their scans, "
        "then it reads each agent's on from where its scan stopped (S990).",
        () async {
          expect(await notReadOn('scan'), '', reason: _wholeReads);
        },
      );

      test(
        'when this version reads their links, '
        "then it reads each agent's on from where they stopped (S990).",
        () async {
          expect(await notReadOn('links'), '', reason: _wholeReads);
        },
      );

      test(
        'when this version reads their work, '
        "then it reads each agent's on from where it stopped (S990).",
        () async {
          expect(await notReadOn('work'), '', reason: _wholeReads);
        },
      );

      test(
        'when this version reads their tokens, '
        "then it reads each agent's on from where they stopped (S990).",
        () async {
          expect(await notReadOn('tokens'), '', reason: _wholeReads);
        },
      );

      test(
        'when this version reads their goals, '
        "then it reads each agent's on from where they stopped (S990).",
        () async {
          expect(await notReadOn('goals'), '', reason: _wholeReads);
        },
      );

      test(
        'when this version keeps the words said in them for Find, '
        "then it reads each agent's on from where they stopped (S990).",
        () async {
          expect(await notReadOn('words'), '', reason: _wholeReads);
        },
      );
    },
  );

  test(
    "Given scans of each agent's transcripts kept before a version kept what ran, and lines written in each since, "
    'when this version reads them, '
    "then it reads each agent's on from where its scan stopped (S990).",
    () async {
      expect(
        await agentsRead(
          'scan',
          keepings: beforeRuns,
          isSo: (read) => !isReadOn(read),
        ),
        '',
        reason: _wholeReads,
      );
    },
  );

  test(
    "Given what was kept of each agent's transcripts by a rule this version doesn't know, and lines written in each since, "
    'when this version reads all of it, '
    'then it reads every byte of each again (S990).',
    () async {
      final keepings = [
        for (final each in all)
          (
            what: each.what,
            agent: each.agent,
            name: each.name,
            lines: each.lines,
            kept: _byNoRule(each.kept),
          ),
      ];

      final whole = {
        for (final what in {for (final each in all) each.what})
          what: await agentsRead(what, keepings: keepings, isSo: isReadWhole),
      };

      const everyAgent = 'claude, codex, grok, antigravity';
      expect(whole, {
        // Antigravity's stopped within the bytes a transcript is known by, so
        // its reads don't tell; what it read does, below.
        'scan': 'claude, codex, grok',
        'links': everyAgent,
        'work': everyAgent,
        'tokens': everyAgent,
        'goals': everyAgent,
        'words': everyAgent,
      });
    },
  );

  /// The scan of a session of [agent]'s in [keepings], kept at its line [at].
  _Kept scanAt(List<_Kept> keepings, AgentKind agent, int at) =>
      keepings.singleWhere(
        (each) =>
            each.what == 'scan' && each.agent == agent && each.lines == at,
      );

  /// Reads the session [scan] is of to its line [to], [scan] kept of it.
  Future<BackgroundReader> readFrom(_Kept scan, {required int to}) async {
    final (:path, :kept) = await laid(scan, lines: to);
    return BackgroundReader.of(scan.agent, path)!
      ..keepIn(_Keeps(KeptScan.fromJson(kept)), 1);
  }

  /// Reads [agent]'s session to its line [to], its scan kept by the last version
  /// out at its line [from].
  Future<BackgroundReader> readLastOutTo(
    AgentKind agent, {
    required int from,
    required int to,
  }) => readFrom(scanAt(all, agent, from), to: to);

  /// Reads [agent]'s session to its line [to], its scan kept at its line [from]
  /// before a version kept what ran.
  Future<BackgroundReader> readTo(
    AgentKind agent, {
    required int from,
    required int to,
  }) => readFrom(scanAt(beforeRuns, agent, from), to: to);

  group(
    'Given Claude\'s session with "Count the notes" and "Tick three times" left running and "Read one note" waited for (claude/subagents.jsonl, lines 1 to 53), its scan kept there by the last version out,',
    () {
      test(
        'when this version reads what runs, '
        'then the two left running still count (S990).',
        () async {
          final reader = await readLastOutTo(
            AgentKind.claude,
            from: 53,
            to: 53,
          );

          final left = await reader.left();

          expect(
            [for (final command in left.commands) command.command],
            ['Count the notes', 'Tick three times'],
          );
        },
      );

      test(
        'when the lines that end all three are written (to line 83), and it reads what they ran, '
        'then "Count the notes" is told done, with the time it took (S990).',
        () async {
          final reader = await readLastOutTo(
            AgentKind.claude,
            from: 53,
            to: 83,
          );

          final RanRun? ran = (await reader.ran())!.latest('aa6c4256a683a5907');

          expect(
            (ran?.end?.how, ran?.took),
            (RunEnding.done, const Duration(milliseconds: 22742)),
          );
        },
      );
    },
  );

  group(
    "Given Codex's session with count_txt at work and a command left running (codex/subagents.jsonl, lines 1 to 32), its scan kept there by the last version out,",
    () {
      /// count_txt, by its thread.
      const countTxt = '01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3';

      test(
        'when this version reads what runs, '
        'then the command and count_txt do (S990).',
        () async {
          final reader = await readLastOutTo(AgentKind.codex, from: 32, to: 32);

          expect(
            {for (final run in (await reader.left()).runs) run.id},
            {'45693', countTxt},
          );
        },
      );

      test(
        "when count_txt's end is written (line 33), and this version reads what they ran, "
        'then count_txt is told done, with the time it took (S990).',
        () async {
          final reader = await readLastOutTo(AgentKind.codex, from: 32, to: 33);

          final RanRun? ran = (await reader.ran())!.latest(countTxt);

          expect(
            (ran?.run.words, ran?.end?.how, ran?.took),
            (
              'count_txt',
              RunEnding.done,
              const Duration(milliseconds: 20443),
            ),
          );
        },
      );
    },
  );

  group(
    'Given Claude\'s session with "Count the notes" and "Tick three times" left running and "Read one note" waited for (claude/subagents.jsonl, lines 1 to 53), its scan kept there before a version kept what ran,',
    () {
      test(
        'when this version reads what runs, '
        'then the two left running still count (S990).',
        () async {
          final reader = await readTo(AgentKind.claude, from: 53, to: 53);

          final left = await reader.left();

          expect(
            [for (final command in left.commands) command.command],
            ['Count the notes', 'Tick three times'],
          );
        },
      );

      test(
        'when the lines that end all three are written (to line 83), and it reads what runs, '
        'then nothing does (S990).',
        () async {
          final reader = await readTo(AgentKind.claude, from: 53, to: 83);

          expect((await reader.left()).runs, isEmpty);
        },
      );

      test(
        'when the lines that end all three are written (to line 83), and it reads what they ran, '
        'then "Count the notes" is told done (S990).',
        () async {
          final reader = await readTo(AgentKind.claude, from: 53, to: 83);

          expect(
            (await reader.ran())!.latest('aa6c4256a683a5907')?.end?.how,
            RunEnding.done,
          );
        },
      );
    },
  );

  group(
    'Given Claude\'s session whose agent just called for "Stop me" to run beside it (claude/subagents.jsonl, lines 1 to 102), its scan kept there before a version kept what ran,',
    () {
      /// "Stop me", by the id its call's result names.
      const stopMe = 'a6478093ba821ae13';

      test(
        "when its call's result is written (line 103), and this version reads what runs, "
        'then "Stop me" is a subagent at work (S990).',
        () async {
          final reader = await readTo(AgentKind.claude, from: 102, to: 103);

          final run = (await reader.left()).runs.singleWhere(
            (run) => run.id == stopMe,
          );

          expect(
            (run.kind, run.words),
            (BackgroundRunKind.subagent, 'Stop me'),
          );
        },
      );

      test(
        'when its agent stopped it (to line 121), and this version reads what they ran, '
        'then "Stop me" is told stopped (S990).',
        () async {
          final reader = await readTo(AgentKind.claude, from: 102, to: 121);

          expect(
            (await reader.ran())!.latest(stopMe)?.end?.how,
            RunEnding.stopped,
          );
        },
      );
    },
  );

  /// Claude's session of subagents to its line 102, its scan kept there by a
  /// version that keeps no record of what ran, with the one that this version had
  /// kept at line [ranAt]: as someone who went back to that version, and came
  /// forward again, has it.
  Future<BackgroundReader> cameBack({required int ranAt}) async {
    final kept = scanAt(beforeRuns, AgentKind.claude, 102);
    final (:path, kept: row) = await laid(kept, lines: ranAt);
    final here = BackgroundReader.of(AgentKind.claude, path)!
      ..keepIn(_Keeps(null), 1);
    await here.left();
    await writeLines(
      path,
      transcriptLines(kept.agent, kept.name).take(102).toList(),
    );
    return BackgroundReader.of(AgentKind.claude, path)!..keepIn(
      _Keeps(KeptScan.fromJson(row).copyWith(ran: here.kept()!.ran)),
      1,
    );
  }

  group(
    'Given Claude\'s session (claude/subagents.jsonl), what ran in it kept by this version, and its scan kept further on, at line 102, by a version gone back to since, which keeps no record of what ran,',
    () {
      test(
        'when this version had kept "Count the notes" as at work, its end written since (line 71), and reads what ran, '
        "then it's told as at work no more (S990).",
        () async {
          final reader = await cameBack(ranAt: 53);

          expect((await reader.ran())!.latest('aa6c4256a683a5907'), isNull);
        },
      );

      test(
        'when this version had kept "Count the notes" as done (line 71), and reads what ran, '
        'then it is still told done (S990).',
        () async {
          final reader = await cameBack(ranAt: 83);

          expect(
            (await reader.ran())!.latest('aa6c4256a683a5907')?.end?.how,
            RunEnding.done,
          );
        },
      );

      test(
        'when "Wait a long while" started since this version kept what ran (line 97), and it reads what ran, '
        'then that one is told as at work (S990).',
        () async {
          final reader = await cameBack(ranAt: 53);

          final ran = (await reader.ran())!.latest('a6b6ba63772297b88');

          expect((ran?.run.words, ran?.end), ('Wait a long while', null));
        },
      );
    },
  );

  group(
    "Given Codex's session with count_txt at work and a command left running (codex/subagents.jsonl, lines 1 to 32), its scan kept there before a version kept what ran, which told no subagents,",
    () {
      /// count_txt, by its thread.
      const countTxt = '01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3';

      test(
        'when this version reads what runs, '
        "then the command does, and count_txt isn't told (S990).",
        () async {
          final reader = await readTo(AgentKind.codex, from: 32, to: 32);

          expect(
            [for (final run in (await reader.left()).runs) run.id],
            ['45693'],
          );
        },
      );

      test(
        "when count_txt's end is written (line 33), and this version reads what they ran, "
        'then count_txt is told done, with no time it took (S990).',
        () async {
          final reader = await readTo(AgentKind.codex, from: 32, to: 33);

          final RanRun? ran = (await reader.ran())!.latest(countTxt);

          expect(
            (ran?.run.words, ran?.end?.how, ran?.took),
            ('count_txt', RunEnding.done, null),
          );
        },
      );

      test(
        "when the command's end is written (to line 39), and this version reads what runs, "
        'then nothing does (S990).',
        () async {
          final reader = await readTo(AgentKind.codex, from: 32, to: 39);

          expect((await reader.left()).runs, isEmpty);
        },
      );
    },
  );

  test(
    'Given Antigravity\'s session with "sleep 25; echo done" left running, its scan kept there before a version kept what ran, which told no ends, '
    'when its end is written, and this version reads what they ran, '
    'then it is told done (S990).',
    () async {
      final reader = await readTo(AgentKind.antigravity, from: 1, to: 2);

      expect(
        (await reader.ran())!.latest('c1/task-1')?.end?.how,
        RunEnding.done,
      );
    },
  );

  test(
    'Given 801 scans kept by "codex 1", 198 by "claude 2" and 3 by "claude 1", which this version no longer reads, '
    'when the server starts, '
    'then its log says in one line how many are of a reading it takes up, and how many of one it reads whole again (S990).',
    () async {
      final logs = <String>[];

      await KeptScans(
        _Counted({'codex 1': 801, 'claude 2': 198, 'claude 1': 3}),
        log: logs.add,
      ).tellKept();

      expect(logs, [
        'scans kept by a reading this version takes up: 801 by codex 1, 198 by claude 2; '
            'by one it reads whole again: 3 by claude 1',
      ]);
    },
  );
}

/// Has [kept] kept of each transcript, null for nothing, and keeps nothing.
final class _Keeps implements ScanKeeper {
  _Keeps(this.kept);

  final KeptScan? kept;

  @override
  Future<KeptScan?> keptAt(String path) async => kept;

  @override
  void moved(BackgroundReader reader) {}

  @override
  void log(String message) {}
}

/// Has as many scans kept by each reading as [byReading] says.
final class _Counted implements ScanKeeps {
  _Counted(this.byReading);

  final Map<String, int> byReading;

  @override
  Future<KeptScan?> load(String path) async => null;

  @override
  Future<void> keep(List<KeptScan> scans) async {}

  @override
  Future<Map<String, int>> counts() async => byReading;
}
