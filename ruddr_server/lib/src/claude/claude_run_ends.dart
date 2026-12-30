import 'dart:convert';

import '../generated/protocol.dart' show CallRun, RunEnd, RunEnding;
import '../transcripts/adapter.dart' show stringOf;

/// What Claude tells of the end of one of its background tasks, a command, a
/// Monitor or a subagent: its [task]'s id, its [end], and a subagent's [tokens]
/// and how long it [took].
typedef ClaudeTaskEnd = ({
  String task,
  RunEnd end,
  int? tokens,
  Duration? took,
});

/// The ends that [line], a transcript's with its `<task-notification>`s, tells,
/// written at [at] (S452's and S974's probes, on Claude Code 2.1.346 and
/// 2.1.358). Each names its task, then says its `<status>`, which a Monitor's
/// event never has; then its summary, a command's with its exit code; then, a
/// subagent's, its answer, and its tokens and time after that.
Iterable<ClaudeTaskEnd> claudeTaskEnds(String line, DateTime at) sync* {
  final notices = _taskId.allMatches(line).toList();
  for (final (index, notice) in notices.indexed) {
    final status = _status.firstMatch(notice[2]!)?[1];
    if (status == null) continue;
    final rest = line.substring(
      notice.end,
      index + 1 < notices.length ? notices[index + 1].start : line.length,
    );
    final summary = _summary.matchAsPrefix(rest)?[1] ?? '';
    // Past its answer, which may hold anything.
    final usage = rest.lastIndexOf('<usage>');
    final counts = usage < 0 ? '' : rest.substring(usage);
    final tookMs = int.tryParse(_tookMs.firstMatch(counts)?[1] ?? '');
    final how = switch (status) {
      'completed' => RunEnding.done,
      'failed' => RunEnding.failed,
      'killed' => RunEnding.stopped,
      // What its process's end cut, told as its session is resumed.
      'stopped' => RunEnding.restart,
      _ => RunEnding.unknown,
    };
    yield (
      task: notice[1]!,
      end: RunEnd(
        how: how,
        // It was over before its session came back to say so.
        at: how == RunEnding.restart ? null : at,
        why: how == RunEnding.failed
            ? _unescaped(_failure.firstMatch(summary)?[1])
            : null,
        exitCode: int.tryParse(_exitCode.firstMatch(summary)?[1] ?? ''),
      ),
      tokens: int.tryParse(_tokens.firstMatch(counts)?[1] ?? ''),
      took: tookMs == null ? null : Duration(milliseconds: tookMs),
    );
  }
}

/// A notice's task, and what it says before its summary.
final _taskId = RegExp(
  r'<task-id>([^<]+)</task-id>((?:(?!<summary>|</task-notification>).)*)',
);
final _status = RegExp('<status>([^<]*)</status>');
final _summary = RegExp(r'<summary>((?:(?!</summary>).)*)</summary>');
final _exitCode = RegExp(r'exit code (-?\d+)');
final _failure = RegExp(r'" failed: (.+)$');
final _tokens = RegExp(r'<subagent_tokens>(\d+)<');
final _tookMs = RegExp(r'<duration_ms>(\d+)<');

/// [text], cut out of a line's JSON, as it was written.
String? _unescaped(String? text) {
  if (text == null) return null;
  try {
    return stringOf(jsonDecode('"$text"')) ?? text;
  } on FormatException {
    return text;
  }
}

/// The subagent a call's [result], its `toolUseResult`, names (S976; S974's and
/// S975's probes, on Claude Code 2.1.358): one it started in the background, one
/// its turn waited for, with its end, [at] that result's time, its tokens and
/// its time, or one a message started again. Null for any other's.
CallRun? claudeCallRun(Object? result, DateTime at) => switch (result) {
  {'resumedAgentId': final String id} when id.isNotEmpty => CallRun(id: id),
  {'isAsync': true, 'agentId': final String id} => CallRun(id: id),
  {'agentId': final String id, 'status': final String status} => CallRun(
    id: id,
    agentType: stringOf(result['agentType']),
    end: RunEnd(
      how: status == 'completed' ? RunEnding.done : RunEnding.unknown,
      at: at,
    ),
    tokens: _countOf(result['totalTokens']),
    took: switch (_countOf(result['totalDurationMs'])) {
      final ms? => Duration(milliseconds: ms),
      null => null,
    },
  ),
  _ => null,
};

int? _countOf(Object? value) => value is num ? value.toInt() : null;
