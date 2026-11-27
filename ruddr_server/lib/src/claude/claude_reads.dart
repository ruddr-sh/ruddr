import '../transcripts/adapter.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import 'claude_adapter.dart' show toolSummary;

// What Claude Code's transcript tells beside its items (S180): its
// work, its choices and its background tasks, read as before the
// agents' contract.

/// The calls of Claude Code's that write a file, with the key of their
/// input that names it.
const claudeWrites = {
  'Write': 'file_path',
  'Edit': 'file_path',
  'MultiEdit': 'file_path',
  'NotebookEdit': 'notebook_path',
};

/// What Claude Code's [line] tells of its work (S130; workOf): the file
/// of each Write, Edit, MultiEdit and NotebookEdit call, and the folder
/// the line was written in, its `cwd`.
LineWork? claudeWork(String line) {
  final worked = <String>[];
  if (cwdField.firstMatch(line) case final match?) {
    if (stringIn(match[1]!) case final cwd? when isFullPath(cwd)) {
      worked.add(cwd);
    }
  }
  final wrote = <String>[];
  if (line.contains('"tool_use"') &&
      claudeWrites.keys.any((name) => line.contains('"$name"'))) {
    final json = jsonObject(line);
    final message = json?['message'];
    final content = message is Map ? message['content'] : null;
    if (json?['type'] == 'assistant' && content is List) {
      for (final block in content.whereType<Map>()) {
        final key = claudeWrites[block['name']];
        final input = block['input'];
        if (block['type'] != 'tool_use' || key == null || input is! Map) {
          continue;
        }
        if (input[key] case final String path when isFullPath(path)) {
          wrote.add(path);
        }
      }
    }
  }
  if (worked.isEmpty && wrote.isEmpty) return null;
  return (wrote: wrote, worked: worked, at: lineTimeOf(line));
}

/// What Claude's reply [line] names of its model and effort, or null for a
/// line that is no reply, or one Claude made up for a line of its own
/// (`<synthetic>`).
({String? model, String? effort})? claudeReply(String line) {
  if (!line.contains('"assistant"')) return null;
  final json = jsonObject(line);
  final message = json?['message'];
  if (json?['type'] != 'assistant' || message is! Map) return null;
  final answered = stringOf(message['model']);
  if (answered == null || answered.isEmpty || answered.startsWith('<')) {
    return null;
  }
  return (
    model: stringOf(json?['requestedModel']) ?? answered,
    effort: stringOf(json?['effort']),
  );
}

/// The permission mode Claude's `permission-mode` [line] names, or null.
String? claudeMode(String line) {
  if (!line.contains('"permission-mode"')) return null;
  final json = jsonObject(line);
  if (json?['type'] != 'permission-mode') return null;
  return stringOf(json?['permissionMode']);
}

/// What Claude's transcript names of its choices, from its end (S48's
/// probe on Claude Code 2.1.322; launchNamedIn): its latest reply's model,
/// as asked (`requestedModel`), else as it answered (`message.model`), and
/// that reply's `effort`, then its latest `permission-mode` line's mode.
final class ClaudeChoices implements ChoicesReader {
  ({String? model, String? effort})? _reply;
  String? _mode;

  @override
  LaunchChoices? take(String line) {
    _reply ??= claudeReply(line);
    _mode ??= claudeMode(line);
    return _reply != null && _mode != null ? named : null;
  }

  @override
  LaunchChoices get named =>
      (model: _reply?.model, effort: _reply?.effort, permissionMode: _mode);
}

/// The background tasks a Claude agent started that haven't ended, as its
/// transcript at [path] tells (SPEC §8.6; S39's probe on Claude Code
/// 2.1.319, S39b's on 2.1.321, S58's on 2.1.322): a Bash call run in the
/// background names its task in its result, `toolUseResult.backgroundTaskId`,
/// and the agent takes the task's `<task-notification>`, naming it by
/// `<task-id>`, once it ended, as a user line at rest or a queued command
/// mid-turn. A task the agent stops with TaskStop gets no notification: it
/// ends with that call's result, which names it in `toolUseResult.task_id`.
///
/// Each task's command is its Bash call's summary, as a running call's is
/// (toolSummary), and its time the call's: the call is among the agent's
/// newest Bash calls when its result names the task, at once for one run in
/// the background, and once Ctrl+B sends a running one there.
final class BackgroundTasks extends BackgroundReader {
  BackgroundTasks(String path) : super(path, _TaskScan());
}

/// What [BackgroundTasks] has read.
final class _TaskScan extends TranscriptScan {
  /// The tasks that haven't ended, by task id, oldest first.
  final _running = <String, BackgroundCommand>{};

  /// The agent's newest Bash calls, by call id, at most [_keptCalls].
  final _calls = <String, BackgroundCommand>{};
  static const _keptCalls = 64;

  /// The ids of the agent's TaskStop calls whose result hasn't come yet.
  final _stops = <String>{};

  static final _taskId = RegExp(r'<task-id>([^<]+)</task-id>');

  static final _needles = ScanNeedles([
    '"name":"Bash"',
    'backgroundTaskId',
    '<task-notification>',
    '"TaskStop"',
    '"task_id"',
  ]);

  @override
  Iterable<BackgroundCommand> get commands => _running.values;

  @override
  ScanNeedles get needles => _needles;

  @override
  void read(String line) {
    final calls = line.contains('"name":"Bash"');
    final starts = line.contains('backgroundTaskId');
    final ends = line.contains('<task-notification>');
    final stops = line.contains('"TaskStop"');
    final stopped = _stops.isNotEmpty && line.contains('"task_id"');
    if (!calls && !starts && !ends && !stops && !stopped) return;
    final json = jsonObject(line);
    if (json == null) return;
    if ((calls || stops) && json['type'] == 'assistant') {
      for (final block in _blocksOf(json)) {
        switch (block) {
          case {'type': 'tool_use', 'name': 'TaskStop', 'id': final String id}:
            _stops.add(id);
          case {
            'type': 'tool_use',
            'name': 'Bash',
            'id': final String id,
            'input': final Object? input,
          }:
            _calls[id] = (
              command: _summary('Bash', input),
              since: entryTime(json['timestamp']),
            );
            if (_calls.length > _keptCalls) _calls.remove(_calls.keys.first);
        }
      }
    }
    if (json['type'] == 'user') {
      if (starts) {
        if (json['toolUseResult'] case {
          'backgroundTaskId': final String id,
        } when id.isNotEmpty) {
          final call = [
            for (final block in _blocksOf(json))
              if (block case {
                'type': 'tool_result',
                'tool_use_id': final String call,
              })
                call,
          ].firstOrNull;
          _running[id] =
              _calls.remove(call) ??
              (command: 'Bash', since: entryTime(json['timestamp']));
        }
      }
      if (stopped) {
        // A stop that failed has no task in its result: the task runs on.
        for (final block in _blocksOf(json)) {
          if (block case {
            'type': 'tool_result',
            'tool_use_id': final String call,
          } when _stops.remove(call)) {
            if (json['toolUseResult'] case {'task_id': final String id}) {
              _running.remove(id);
            }
          }
        }
      }
    }
    if (!ends) return;
    // Where the agent takes it: not its enqueue, which it may not take yet.
    final taken = switch (json['type']) {
      'user' => true,
      'attachment' => (json['attachment'] as Map?)?['type'] == 'queued_command',
      _ => false,
    };
    if (!taken) return;
    for (final match in _taskId.allMatches(line)) {
      _running.remove(match[1]);
    }
  }

  /// What a running call of [name] shows of its [input]: its summary, else
  /// its name (S58).
  static String _summary(String name, Object? input) => switch (toolSummary(
    name,
    input,
  )) {
    '' => name,
    final summary => summary,
  };

  /// The content blocks of [json]'s message: none when its content is
  /// text.
  static Iterable<Object?> _blocksOf(Map<String, Object?> json) =>
      switch (json['message']) {
        {'content': final List<Object?> blocks} => blocks,
        _ => const [],
      };
}
