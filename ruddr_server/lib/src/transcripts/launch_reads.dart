import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'claude_adapter.dart' show toolSummary;
import 'codex_adapter.dart';
import 'pager.dart';

/// The model, effort and permission mode an agent ran with, as its
/// transcript names them; null for one it names none of.
typedef LaunchChoices = ({
  String? model,
  String? effort,
  String? permissionMode,
});

/// The choices the transcript at [path], of a [kind] agent, names its agent
/// last ran with, read back from its end (SPEC §8.5; S48's probe on Claude
/// Code 2.1.322 and Codex 0.167): for Claude, its latest reply's model, as
/// asked (`requestedModel`), else as it answered (`message.model`), and
/// that reply's `effort`, then its latest `permission-mode` line's mode;
/// for Codex, its latest turn context's model, effort and approval policy.
/// Nones for a file that names none.
Future<LaunchChoices> launchNamedIn(AgentKind kind, String path) async {
  const none = (model: null, effort: null, permissionMode: null);
  final file = File(path);
  if (kind == AgentKind.unknown || !await file.exists()) return none;
  final raf = await file.open();
  try {
    ({String? model, String? effort})? reply;
    String? mode;
    await for (final (offset: _, :text) in linesBefore(
      raf,
      await raf.length(),
    )) {
      if (text == null) continue;
      if (kind == AgentKind.codex) {
        if (_codexTurn(text) case final turn?) return turn;
        continue;
      }
      reply ??= _claudeReply(text);
      mode ??= _claudeMode(text);
      if (reply != null && mode != null) break;
    }
    return (model: reply?.model, effort: reply?.effort, permissionMode: mode);
  } finally {
    await raf.close();
  }
}

/// What Claude's reply [line] names of its model and effort, or null for a
/// line that is no reply, or one Claude made up for a line of its own
/// (`<synthetic>`).
({String? model, String? effort})? _claudeReply(String line) {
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
String? _claudeMode(String line) {
  if (!line.contains('"permission-mode"')) return null;
  final json = jsonObject(line);
  if (json?['type'] != 'permission-mode') return null;
  return stringOf(json?['permissionMode']);
}

/// What Codex's turn context [line] names, or null for another line.
LaunchChoices? _codexTurn(String line) {
  if (!line.contains('"turn_context"')) return null;
  final json = jsonObject(line);
  final payload = json?['payload'];
  if (json?['type'] != 'turn_context' || payload is! Map) return null;
  return (
    model: stringOf(payload['model']),
    effort: stringOf(payload['effort']),
    permissionMode: stringOf(payload['approval_policy']),
  );
}

/// A command an agent left running in the background that hasn't reported
/// back (S58): its call's summary, as a running call shows it, and when the
/// call was made.
typedef BackgroundCommand = ({String command, DateTime since});

/// The commands an agent left running in the background, as its transcript
/// at [path] tells: [BackgroundTasks] for Claude, [CodexCommands] for Codex.
/// Read as the file grows, each read going on from where the last stopped,
/// a line still being written read whole the next time; reads run one at a
/// time.
sealed class BackgroundReader {
  BackgroundReader(this.path);

  /// The reader of a [kind] agent's transcript at [path]; null for an
  /// unknown kind.
  static BackgroundReader? of(AgentKind kind, String path) => switch (kind) {
    AgentKind.claude => BackgroundTasks(path),
    AgentKind.codex => CodexCommands(path),
    AgentKind.unknown => null,
  };

  final String path;
  var _offset = 0;
  Future<void> _reading = Future.value();

  /// The ones running now, oldest first, by the transcript as it is now.
  Future<List<BackgroundCommand>> running() {
    final read = _reading.then((_) => _readOn());
    _reading = read.then<void>((_) {}, onError: (Object _) {});
    return read.then((_) => List.unmodifiable(_commands));
  }

  /// Whether one still runs, by the transcript as it is now.
  Future<bool> anyRunning() async => (await running()).isNotEmpty;

  /// The ones running, oldest first.
  Iterable<BackgroundCommand> get _commands;

  /// Reads one whole [line] of the transcript.
  void _read(String line);

  Future<void> _readOn() async {
    final file = File(path);
    if (!await file.exists()) return;
    final raf = await file.open();
    try {
      final end = await raf.length();
      await raf.setPosition(_offset);
      final pending = <int>[];
      var lineStart = _offset;
      while (lineStart + pending.length < end) {
        final chunk = await raf.read(1024 * 1024);
        if (chunk.isEmpty) break;
        var from = 0;
        for (var i = 0; i < chunk.length; i++) {
          if (chunk[i] != 0x0a) continue;
          pending.addAll(chunk.sublist(from, i));
          _read(utf8.decode(pending, allowMalformed: true));
          lineStart += pending.length + 1;
          pending.clear();
          from = i + 1;
        }
        pending.addAll(chunk.sublist(from));
      }
      // A partial line is read again, whole, next time.
      _offset = lineStart;
    } finally {
      await raf.close();
    }
  }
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
  BackgroundTasks(super.path);

  /// The tasks that haven't ended, by task id, oldest first.
  final _running = <String, BackgroundCommand>{};

  /// The agent's newest Bash calls, by call id, at most [_keptCalls].
  final _calls = <String, BackgroundCommand>{};
  static const _keptCalls = 64;

  /// The ids of the agent's TaskStop calls whose result hasn't come yet.
  final _stops = <String>{};

  static final _taskId = RegExp(r'<task-id>([^<]+)</task-id>');

  @override
  Iterable<BackgroundCommand> get _commands => _running.values;

  @override
  void _read(String line) {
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

/// The commands a Codex agent left running past their exec call, as its
/// rollout at [path] tells (S58's probes on Codex 0.167): its `exec`
/// script's exec_command, given a short yield, returns a session while the
/// command runs, its call's output comes at once, naming that session when
/// the script prints it, and its turn can end. The command ends with its
/// CommandExecution item, written once its process ends, whose
/// `process_id` is that session.
///
/// A call counts only when its output names a session, from the call until
/// the CommandExecution of that session. One whose output names none never
/// counts: one waited on inside its turn, and one whose command was
/// refused, its script failed or caught it (S58's review probes). Nor does
/// one naming a session that already ended: a script that waits on its
/// command with write_stdin prints its session after the command's
/// CommandExecution. A call that only polls a session
/// (CodexAdapter.pollsOnly) starts nothing.
final class CodexCommands extends BackgroundReader {
  CodexCommands(super.path);

  /// The agent's newest calls whose output hasn't come, by call id, at most
  /// [_keptCalls].
  final _calls = <String, BackgroundCommand>{};
  static const _keptCalls = 64;

  /// The commands running, by the session their call's output named,
  /// oldest first.
  final _sessions = <String, BackgroundCommand>{};

  /// The sessions whose CommandExecution came, the newest [_keptEnds].
  final _ended = <String>{};
  static const _keptEnds = 1024;

  static final _session = RegExp(r'"session_id"\s*:\s*"?(\d+)');

  @override
  Iterable<BackgroundCommand> get _commands => [
    for (final command in _sessions.values)
      (command: oneLine(command.command), since: command.since),
  ];

  @override
  void _read(String line) {
    if (!line.contains('_tool_call') &&
        !line.contains('function_call') &&
        !line.contains('CommandExecution')) {
      return;
    }
    final json = jsonObject(line);
    final payload = json?['payload'];
    if (json == null || payload is! Map) return;
    switch ((json['type'], payload['type'])) {
      case ('response_item', 'custom_tool_call' || 'function_call'):
        final id = payload['call_id'];
        if (id is! String || CodexAdapter.pollsOnly(payload)) return;
        _calls[id] = (
          command: CodexAdapter.callSummary(payload),
          since: entryTime(json['timestamp']),
        );
        if (_calls.length > _keptCalls) _calls.remove(_calls.keys.first);
      case (
        'response_item',
        'custom_tool_call_output' || 'function_call_output',
      ):
        final call = _calls.remove(payload['call_id']);
        final session = _session.firstMatch('${payload['output']}')?[1];
        if (call != null && session != null && !_ended.contains(session)) {
          _sessions[session] ??= call;
        }
      case ('event_msg', 'item_completed'):
        final item = payload['item'];
        if (item is! Map || item['type'] != 'CommandExecution') return;
        final session = '${item['process_id']}';
        _sessions.remove(session);
        _ended.add(session);
        if (_ended.length > _keptEnds) _ended.remove(_ended.first);
    }
  }
}
