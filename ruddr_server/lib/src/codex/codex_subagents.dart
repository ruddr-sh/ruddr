import 'dart:io';

import '../agents/outside_sessions.dart' show OutsideSessions;
import '../transcripts/adapter.dart' show jsonObject, stringOf;
import '../transcripts/entry.dart' show SubagentActivity, SubagentStep;
import '../transcripts/launch_reads.dart' show LeftRun;
import '../transcripts/packed_transcript.dart';
import '../transcripts/pager.dart' show linesFrom;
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

  /// The end of one still being written that may not hold it yet.
  @override
  Future<int> startOf(SubagentRecord record) async =>
      await ownStartOf(record.path) ?? await transcriptAt(record.path).length();

  /// Where the lines of its own start in the rollout at [path], a session's or
  /// a subagent's: 0 for one that begins with no copy of its agent's history,
  /// null while none is there.
  static Future<int?> ownStartOf(String path) async {
    if (_starts[path] case final start?) return start;
    final raf = await transcriptAt(path).open();
    try {
      final start = await _ownStartIn(raf);
      if (start != null) _starts[path] = start;
      return start;
    } finally {
      await raf.close();
    }
  }

  /// Where the own lines of each rollout asked start: they stay there.
  static final _starts = <String, int>{};

  /// Where the first line of its own starts in [raf], a rollout, as its first
  /// line names it; null while none is there. Its lines are numbered in their
  /// order, so it's found by halves: the copy before it may be gigabytes (S1016).
  static Future<int?> _ownStartIn(RandomAccessFile raf) async {
    int? from;
    await for (final (offset: _, :text) in _linesIn(raf, 0)) {
      from = switch (text == null ? null : jsonObject(text)?['payload']) {
        {'subagent_history_start_ordinal': final int from} => from,
        _ => null,
      };
      if (from == null) return 0;
      break;
    }
    if (from == null) return null;
    // It starts past [low], a copied line's start, and before [high], unless
    // it's at [own], the first of its own found so far.
    var (low, high) = (0, await raf.length());
    int? own;
    while (high - low > _piece) {
      final middle = low + (high - low) ~/ 2;
      final found = await _numberedAfter(raf, middle);
      if (found != null && found.ordinal < from) {
        low = found.offset;
      } else {
        own = found?.offset ?? own;
        high = middle + 1;
      }
    }
    await for (final (:offset, :text) in _linesIn(raf, low)) {
      if (offset >= high) break;
      if (_ordinalOf(text) case final at? when at >= from) return offset;
    }
    return own;
  }

  /// The first line of [raf] with its number that starts past [offset]; null for
  /// none.
  static Future<({int offset, int ordinal})?> _numberedAfter(
    RandomAccessFile raf,
    int offset,
  ) async {
    await for (final (offset: at, :text) in _linesIn(raf, offset)) {
      // The rest of the line it's in, or that one whole.
      if (at == offset) continue;
      if (_ordinalOf(text) case final ordinal?) {
        return (offset: at, ordinal: ordinal);
      }
    }
    return null;
  }

  static int? _ordinalOf(String? line) =>
      switch (line == null ? null : jsonObject(line)?['ordinal']) {
        final int ordinal => ordinal,
        _ => null,
      };

  static Stream<({int offset, String? text})> _linesIn(
    RandomAccessFile raf,
    int start,
  ) => linesFrom(raf, start, window: _piece);

  /// How much of one is read at a time.
  static const _piece = 16 * 1024;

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
