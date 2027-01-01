import 'dart:convert';
import 'dart:io';

import '../../contract/support/kit.dart';
import 'fixtures.dart';

// The sessions of S974's and S975's probes with subagents of theirs, on Claude
// Code 2.1.358 and Codex 0.180.0 (test/contract/kits/README.md), each in a
// scratch folder kept as its program keeps it (mechanics only).

/// Claude's subagents in `claude/subagents.jsonl`: "Count the notes"; "List the
/// notes", which that one starts; "Read one note"; "Stop me"; and "Wait a long
/// while".
const claudeCounts = 'aa6c4256a683a5907';
const claudeLists = 'a92726c14af24843d';
const claudeReads = 'a05810039ea15bd36';
const claudeStops = 'a6478093ba821ae13';
const claudeWaits = 'a6b6ba63772297b88';

/// Codex's in `codex/subagents.jsonl`: count_txt, and ls_count, which that one
/// starts; and count_txt in `codex/subagent_again.jsonl`.
const codexCounts = '01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3';
const codexLists = '01a2c2fc-338e-7282-baaa-33de9c1387d4';
const codexCountsAgain = '01a2c310-d9b3-7cb0-917d-ab21cac536d9';

/// The session in `codex/subagents.jsonl`, whose subagent count_txt is.
const codexParent = '01a2c2fc-0e4d-7c43-aca6-3197417aa62d';

/// Claude's session [name] of its kit to its line [count], with the records of
/// its subagents beside it, each whole but those [cut] to so many lines. Returns
/// its transcript's path.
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

/// The transcript of Claude's subagent [id], beside its session's at [path].
String claudeSubagentPath(String path, String id) =>
    '${path.substring(0, path.length - '.jsonl'.length)}'
    '/subagents/agent-$id.jsonl';

/// The rollout of [thread], a subagent's of Codex's kit, among its recordings.
String codexRecordingOf(String thread) => Kit.named(
  'codex',
).recordings.keys.singleWhere((each) => each.endsWith('-$thread.jsonl'));

/// The rollout of [thread], a subagent's of Codex's kit, to its line [count],
/// the copy of its agent's history it begins with longer by [quiet] lines of
/// some [bytes] each, which tell nothing; and how many of its lines come before
/// the first of its [own].
({List<String> lines, int own}) withLongCopy(
  String thread,
  int count, {
  required int quiet,
  required int bytes,
}) {
  final lines = [
    for (final line in Kit.named(
      'codex',
    ).lines(codexRecordingOf(thread)).take(count))
      jsonDecode(line) as Map<String, Object?>,
  ];
  const ownFrom = 'subagent_history_start_ordinal';
  final meta = lines.first['payload']! as Map<String, Object?>;
  final own = meta[ownFrom]! as int;
  return (
    lines: [
      jsonEncode({
        ...lines.first,
        'payload': {...meta, ownFrom: own + quiet},
      }),
      ...quietCodexLines(quiet, from: 1, bytes: bytes),
      for (final line in lines.skip(1))
        jsonEncode({...line, 'ordinal': (line['ordinal']! as int) + quiet}),
    ],
    own: own + quiet,
  );
}

/// [count] lines of a rollout, numbered [from] on, of some [bytes] each, which
/// tell nothing: its agent's encrypted thoughts.
List<String> quietCodexLines(
  int count, {
  required int from,
  required int bytes,
}) => [
  for (var at = from; at < from + count; at++)
    jsonEncode({
      'timestamp': '2026-12-29T18:07:14.700Z',
      'ordinal': at,
      'type': 'response_item',
      'payload': {'type': 'reasoning', 'encrypted_content': 'x' * bytes},
    }),
];

/// Codex's session [name] of its kit to its line [count], kept by the day it
/// began here, with the rollout of each of its subagents to its line in [lines],
/// by their threads. Returns its rollout's path.
Future<String> codexSession(
  int count, {
  required Map<String, int> lines,
  String name = 'subagents',
}) async {
  final began = DateTime.utc(2026, 12, 29, 18, 7).toLocal();
  String two(int number) => '$number'.padLeft(2, '0');
  final folder = await Directory(
    '${(await scratchFolder()).path}/sessions/'
    '${began.year}/${two(began.month)}/${two(began.day)}',
  ).create(recursive: true);
  final kit = Kit.named('codex');
  for (final MapEntry(key: thread, value: count) in lines.entries) {
    final recording = codexRecordingOf(thread);
    await writeLines(
      '${folder.path}/${recording.split('/').last}',
      kit.lines(recording).take(count),
    );
  }
  final path = '${folder.path}/rollout-2026-12-29T18-07-08-session.jsonl';
  await writeLines(path, fixtureLines('codex/$name.jsonl').take(count));
  return path;
}
