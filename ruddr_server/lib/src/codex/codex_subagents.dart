import 'dart:io';

import '../agents/outside_sessions.dart' show OutsideSessions;
import '../transcripts/adapter.dart' show jsonObject, stringOf;
import '../transcripts/entry.dart' show SubagentActivity, SubagentStep;
import '../transcripts/launch_reads.dart' show LeftRun;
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
        {'id': final String id} && final Map<dynamic, dynamic> meta
            when id == thread =>
          (
            id: thread,
            path: file.path,
            words: null,
            agentType: stringOf(meta['agent_role']),
            model: null,
          ),
        _ => null,
      };
    }
    return null;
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
