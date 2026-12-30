import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../agents/outside_sessions.dart' show OutsideSessions;
import '../transcripts/adapter.dart' show jsonObject, stringOf;
import '../transcripts/entry.dart' show SubagentActivity, SubagentStep;
import '../transcripts/launch_reads.dart' show LeftRun, readApart;
import '../transcripts/packed_transcript.dart';
import '../transcripts/subagent_runs.dart';

/// What [payload], a rollout's `event_msg`, tells of a subagent: an
/// `item_completed` of a `SubAgentActivity`, or the event of its own that a
/// session of Codex's older history mode writes in its place (Codex's
/// `rollout/policy.rs`), its line written [at]: its name is its path's last,
/// `count_txt` of `/root/count_txt` (S974's and S975's probes, on Codex
/// 0.180.0). Null for any other.
SubagentActivity? codexSubagentActivity(
  Map<dynamic, dynamic> payload,
  DateTime at,
) {
  final (told, id) = switch (payload) {
    {
      'type': 'item_completed',
      'item':
          {'type': 'SubAgentActivity', 'id': final Object? id} &&
          final Map<dynamic, dynamic> item,
    } =>
      (item, id),
    {'type': 'sub_agent_activity', 'event_id': final Object? id} => (
      payload,
      id,
    ),
    _ => (const <String, Object?>{}, null),
  };
  final step = SubagentStep.values.asNameMap()[told['kind']];
  if (told case {
    'agent_thread_id': final String thread,
    'agent_path': final String path,
  } when id is String && step != null) {
    return (
      id: id,
      step: step,
      thread: thread,
      name: codexTaskName(path),
      model: stringOf(told['model']),
      at: at,
    );
  }
  return null;
}

/// The short name of the subagent at [path], as its agent named its task:
/// the last of `/root/count_txt`, or of `count_txt`, as a call names it.
String codexTaskName(String path) => path.split('/').last;

/// The rollouts of a Codex session's subagents (S975), beside its own,
/// [transcript], under the same `sessions` folder: each is a thread of its
/// own, whose rollout is named by it and kept by the day it began, which its
/// id tells.
final class CodexSubagents implements SubagentRecords {
  CodexSubagents(this.transcript);

  final String transcript;

  @override
  Future<SubagentRecord?> of(LeftRun run) async {
    final thread = run.id;
    if (thread == null) return null;
    final file = await _rolloutOf(thread);
    if (file == null) return null;
    await for (final line in OutsideSessions.headOf(file)) {
      return switch (jsonObject(line)?['payload']) {
        {'id': final String id, 'parent_thread_id': final String parent} &&
                final Map<dynamic, dynamic> meta
            when id == thread =>
          (
            id: thread,
            path: file.path,
            words: null,
            agentType: stringOf(meta['agent_role']),
            model: null,
            startedBy: parent,
            ownFrom: switch (meta['subagent_history_start_ordinal']) {
              final int from => from,
              _ => null,
            },
            isOver: false,
          ),
        _ => null,
      };
    }
    return null;
  }

  @override
  Future<Map<String, SubagentRecord>> startedBy(Set<String> calls) async =>
      const {};

  @override
  Future<int> startOf(SubagentRecord record) async {
    final path = record.path;
    if (_starts[path] case final start?) return start;
    final start = await readApart(() => _ownStartIn(path), of: path);
    // One still being written may not hold it yet.
    if (start == null) return transcriptAt(path).length();
    return _starts[path] = start;
  }

  /// Where the own lines of each rollout asked start: they stay there.
  static final _starts = <String, int>{};

  /// Where the first line of its own starts in the rollout at [path], as its
  /// first line names it; null while none is there.
  static int? _ownStartIn(String path) {
    final raf = transcriptAt(path).openSync();
    try {
      int? from;
      var at = 0;
      final pending = BytesBuilder(copy: false);
      while (true) {
        final chunk = raf.readSync(1024 * 1024);
        if (chunk.isEmpty) return null;
        pending.add(chunk);
        if (chunk.lastIndexOf(0x0a) < 0) continue;
        final bytes = pending.takeBytes();
        var start = 0;
        for (
          var end = bytes.indexOf(0x0a);
          end >= 0;
          end = bytes.indexOf(0x0a, start)
        ) {
          final json = jsonObject(
            utf8.decode(
              Uint8List.sublistView(bytes, start, end),
              allowMalformed: true,
            ),
          );
          if (from == null) {
            from = switch (json?['payload']) {
              {'subagent_history_start_ordinal': final int from} => from,
              _ => null,
            };
            // It begins with no copy.
            if (from == null) return 0;
          } else if (json?['ordinal'] case final int own when own >= from) {
            return at + start;
          }
          start = end + 1;
        }
        at += start;
        pending.add(Uint8List.sublistView(bytes, start));
      }
    } finally {
      raf.closeSync();
    }
  }

  /// The rollout of [thread], packed away or not; null while there's none.
  Future<File?> _rolloutOf(String thread) async {
    final sessions = _sessions;
    final began = _beganAt(thread);
    if (sessions == null || began == null) return null;
    // Its day where Codex runs, here; the one before for a clock's step as it
    // began.
    for (final day in {
      _folderOf(began),
      _folderOf(began.subtract(const Duration(minutes: 1))),
    }) {
      final folder = Directory('$sessions/$day');
      if (!await folder.exists()) continue;
      await for (final entry in folder.list(followLinks: false)) {
        final path = entry is File ? transcriptNamed(entry.path) : null;
        if (path != null && path.endsWith('-$thread.jsonl')) {
          return transcriptAt(path);
        }
      }
    }
    return null;
  }

  /// The folder [transcript]'s day is under, `…/sessions`; null for one
  /// that isn't kept as Codex keeps it.
  String? get _sessions {
    final parts = transcript.split('/');
    return parts.length < 5
        ? null
        : parts.sublist(0, parts.length - 4).join('/');
  }

  static String _folderOf(DateTime at) {
    String two(int number) => '$number'.padLeft(2, '0');
    final day = at.toLocal();
    return '${day.year}/${two(day.month)}/${two(day.day)}';
  }

  /// When [thread] began, as its id, a UUID of version 7, starts with; null
  /// for any other id.
  static DateTime? _beganAt(String thread) {
    final digits = thread.replaceAll('-', '');
    if (digits.length != 32 || digits[12] != '7') return null;
    final ms = int.tryParse(digits.substring(0, 12), radix: 16);
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }
}
