import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_tokens.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:ruddr_server/src/transcripts/goal_reader.dart';
import 'package:ruddr_server/src/transcripts/kept_words.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';

import '../../antigravity/support/antigravity_steps.dart';

/// Writes what this version of the server keeps of the agents' made-up
/// transcripts, by its own code, to the file at `args[1]`, their kits at
/// `args[0]`, as the version at `args[2]`: what `kept_before.json` holds, which
/// the version after reads (S990; kept_by_version_before_test.dart).
///
/// Made again on the last version out, once that one keeps something else, by
/// `dart run` from the package's folder.
Future<void> main(List<String> args) async {
  final [kits, out, version] = args;
  final folder = await Directory.systemTemp.createTemp('kept.');
  final kept = <Map<String, Object?>>[];
  try {
    for (final (what, agent, transcript, lines) in _all) {
      final path = '${folder.path}/$transcript';
      final all = transcriptLines(agent, transcript, kits: kits);
      await File(path).writeAsString(
        [
          for (final line in all.take(lines ?? all.length - 2)) '$line\n',
        ].join(),
      );
      final text = await _keep(what, agent, path, '${folder.path}/$what');
      kept.add({
        'what': what,
        'agent': agent.name,
        'transcript': transcript,
        'lines': lines ?? all.length - 2,
        'kept': jsonDecode(text.replaceAll(folder.path, '@folder')),
      });
      await Directory('${folder.path}/$what').delete(recursive: true);
    }
  } finally {
    await folder.delete(recursive: true);
  }
  await File(out).writeAsString(
    '${const JsonEncoder.withIndent('  ').convert({'version': version, 'kept': kept})}\n',
  );
}

/// The lines of [agent]'s made-up [transcript], its kit's in [kits]; and of
/// Antigravity's `left_running.jsonl`, a command it left running and that one's
/// end, as its kit has none.
List<String> transcriptLines(
  AgentKind agent,
  String transcript, {
  String kits = 'test/contract/kits',
}) => transcript == 'left_running.jsonl'
    ? [
        antigravityGoesOn(
          1,
          'sleep 25; echo done',
          DateTime.utc(2026, 12, 26, 5, 38),
          task: 'c1/task-1',
        ),
        antigravityTaskTold(
          2,
          DateTime.utc(2026, 12, 26, 5, 39),
          task: 'c1/task-1',
          ended: 'finished',
        ),
      ]
    : File('$kits/${agent.name}/transcripts/$transcript').readAsLinesSync();

/// What's kept, of which transcript, and up to which of its lines; null for all
/// but its last two.
const _all = <(String, AgentKind, String, int?)>[
  // Two left running, and a call its turn waits for.
  ('scan', AgentKind.claude, 'subagents.jsonl', 53),
  // A call whose result, which names its subagent, hasn't come.
  ('scan', AgentKind.claude, 'subagents.jsonl', 102),
  // count_txt at work, and a command left running.
  ('scan', AgentKind.codex, 'subagents.jsonl', 32),
  // "Sleep then echo delta" left running.
  ('scan', AgentKind.grok, 'background.jsonl', 36),
  ('scan', AgentKind.antigravity, 'left_running.jsonl', 1),
  ('links', AgentKind.claude, 'subagents.jsonl', null),
  ('links', AgentKind.codex, 'subagents.jsonl', null),
  ('links', AgentKind.grok, 'background.jsonl', null),
  ('links', AgentKind.antigravity, 'probe.jsonl', null),
  ('work', AgentKind.claude, 'subagents.jsonl', null),
  ('work', AgentKind.codex, 'subagents.jsonl', null),
  ('work', AgentKind.grok, 'background.jsonl', null),
  ('work', AgentKind.antigravity, 'probe.jsonl', null),
  ('tokens', AgentKind.claude, 'subagents.jsonl', null),
  ('tokens', AgentKind.codex, 'subagents.jsonl', null),
  ('tokens', AgentKind.grok, 'background.jsonl', null),
  ('tokens', AgentKind.antigravity, 'probe.jsonl', null),
  ('goals', AgentKind.claude, 'goal.jsonl', null),
  ('goals', AgentKind.codex, 'goal.jsonl', null),
  ('goals', AgentKind.grok, 'goal.jsonl', null),
  ('goals', AgentKind.antigravity, 'probe.jsonl', null),
  ('words', AgentKind.claude, 'subagents.jsonl', null),
  ('words', AgentKind.codex, 'subagents.jsonl', null),
  ('words', AgentKind.grok, 'background.jsonl', null),
  ('words', AgentKind.antigravity, 'probe.jsonl', null),
];

/// [what] is kept of [agent]'s transcript at [path], chat 1's, as JSON, in
/// [folder] where it's kept in files.
Future<String> _keep(
  String what,
  AgentKind agent,
  String path,
  String folder,
) async {
  await Directory(folder).create();
  if (what == 'scan') {
    final reader = BackgroundReader.of(agent, path)!..keepIn(_Nowhere(), 1);
    await reader.left();
    return jsonEncode(
      reader.kept()!.copyWith(at: DateTime.utc(2026, 12, 29)).toJson(),
    );
  }
  await readKept(what, agent, path, folder);
  final state = await File('$folder/1.json').readAsString();
  return what == 'words'
      ? jsonEncode({
          'state': jsonDecode(state),
          'words': await File('$folder/1.words').readAsString(),
        })
      : state;
}

/// Reads [what] is kept of [agent]'s transcript at [path], chat 1's, on from
/// what [folder] holds of it, as the server does, and keeps it there.
Future<void> readKept(
  String what,
  AgentKind agent,
  String path,
  String folder,
) async {
  switch (what) {
    case 'links':
      final reader = ChatLinkReader(directory: folder);
      await reader.read(1, agent, [path]);
      await reader.close();
    case 'work':
      final reader = ChatWorkReader(directory: folder);
      await reader.read(1, agent, [path]);
      await reader.close();
    case 'tokens':
      final reader = ChatTokensReader(directory: folder);
      await reader.read(1, agent, [path]);
      await reader.close();
    case 'goals':
      final reader = ChatGoalReader(directory: folder);
      await reader.read(1, agent, [path]);
      await reader.close();
    case 'words':
      final state = File('$folder/1.json');
      final kept = await state.exists()
          ? KeptState.parse(await state.readAsString())
          : null;
      await keepWords(
        KeepAsk(
          words: '$folder/1.words',
          state: state.path,
          kept: kept ?? const KeptState(),
          files: [
            TranscriptFile(
              key: 's-1',
              path: path,
              to: await File(path).length(),
              agent: agent,
            ),
          ],
          own: const [],
          folders: const {},
          images: const {},
          part: 8 * 1024 * 1024,
        ),
      );
    default:
      throw ArgumentError.value(what, 'what');
  }
}

/// Keeps nothing, and has nothing kept.
final class _Nowhere implements ScanKeeper {
  @override
  Future<KeptScan?> keptAt(String path) async => null;

  @override
  void moved(BackgroundReader reader) {}

  @override
  void log(String message) {}
}
