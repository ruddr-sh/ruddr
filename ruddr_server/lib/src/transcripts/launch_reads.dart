import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'claude_adapter.dart' show toolSummary;
import 'codex_adapter.dart';
import 'entry.dart' show RunsOnEntry;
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
/// for Codex, its latest turn context's model, effort and approval policy,
/// the model and effort of thread settings applied after it, as `/model`
/// writes them (S85), in their place. Nones for a file that names none.
Future<LaunchChoices> launchNamedIn(AgentKind kind, String path) async {
  const none = (model: null, effort: null, permissionMode: null);
  final file = File(path);
  if (kind == AgentKind.unknown || !await file.exists()) return none;
  final raf = await file.open();
  try {
    ({String? model, String? effort})? reply;
    String? mode;
    ({String? model, String? effort})? settings;
    await for (final (offset: _, :text) in linesBefore(
      raf,
      await raf.length(),
    )) {
      if (text == null) continue;
      if (kind == AgentKind.codex) {
        settings ??= _codexSettings(text);
        if (_codexTurn(text) case final turn?) {
          return (
            model: settings?.model ?? turn.model,
            effort: settings?.effort ?? turn.effort,
            permissionMode: turn.permissionMode,
          );
        }
        continue;
      }
      reply ??= _claudeReply(text);
      mode ??= _claudeMode(text);
      if (reply != null && mode != null) break;
    }
    if (settings != null) {
      return (
        model: settings.model,
        effort: settings.effort,
        permissionMode: null,
      );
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

/// What Codex's thread settings [line] names of its model and effort, as
/// `/model <id> --reasoning=<level>` applies them for its session (S85's
/// second probe), read as its adapter reads them, or null for another line.
({String? model, String? effort})? _codexSettings(String line) {
  if (!line.contains('"thread_settings_applied"')) return null;
  return switch (const CodexAdapter().parse(line)) {
    RunsOnEntry(:final model, :final effort) => (model: model, effort: effort),
    _ => null,
  };
}

/// The version of its program an agent's transcript names, and the time
/// of the line that names it (S147).
typedef VersionNamed = ({String version, DateTime? at});

/// The version of Claude Code or Codex the transcript at [path], of a
/// [kind] agent, names its agent ran on last (S147; SPEC §25's notes on
/// transcripts), and when that line was written: for Claude, its newest
/// line's `version`, read back from its end, as nearly every line carries
/// one; for Codex, its session's `session_meta`, read from its start, the
/// only line that names it, which a resume doesn't write again (S147's
/// probe). Either within [scan] bytes, so a transcript that names none
/// isn't read whole. Null for a file that names none there.
Future<VersionNamed?> versionNamedIn(
  AgentKind kind,
  String path, {
  int scan = 1024 * 1024,
}) async {
  final file = File(path);
  if (kind == AgentKind.unknown || !await file.exists()) return null;
  final raf = await file.open();
  try {
    final lines = kind == AgentKind.codex
        ? linesFrom(raf, 0, budget: ReadBudget(scan))
        : linesBefore(raf, await raf.length(), budget: ReadBudget(scan));
    await for (final (offset: _, :text) in lines) {
      if (text == null) continue;
      if (versionOfLine(text) case final named?) return named;
    }
    return null;
  } finally {
    await raf.close();
  }
}

/// The version of its program [text], one transcript line, names, and when
/// it was written (S147): Claude's `version`, on nearly every line, or
/// Codex's `session_meta` `cli_version`; null for a line that names none.
VersionNamed? versionOfLine(String text) {
  final codex = text.contains('"session_meta"');
  if (!codex && !text.contains('"version"')) return null;
  final json = jsonObject(text);
  final payload = json?['payload'];
  final version = codex && json?['type'] == 'session_meta' && payload is Map
      ? stringOf(payload['cli_version'])
      : stringOf(json?['version']);
  return version == null ? null : (version: version, at: _timeOf(json));
}

/// The `timestamp` Claude's and Codex's lines carry, in UTC; null for none.
DateTime? _timeOf(Map<String, Object?>? json) => switch (json?['timestamp']) {
  final String stamp => DateTime.tryParse(stamp)?.toUtc(),
  _ => null,
};

/// A command an agent left running in the background that hasn't reported
/// back (S58): its call's summary, as a running call shows it, and when the
/// call was made.
typedef BackgroundCommand = ({String command, DateTime since});

/// The commands an agent left running in the background, as its transcript
/// at [path] tells: [BackgroundTasks] for Claude, [CodexCommands] for Codex.
/// Read as the file grows, each read going on from where the last stopped,
/// a line still being written read whole the next time; reads run one at a
/// time.
///
/// The first read of a chat's transcript reads it whole, which the owner's
/// hold up to 1.3 GiB of (S91): a stretch longer than [inlineBytes] is read
/// apart ([readApart]), so the server's loop answers meanwhile, and only
/// the lines whose bytes hold what the reader looks for are decoded.
sealed class BackgroundReader {
  BackgroundReader(this.path, this._scan);

  /// The reader of a [kind] agent's transcript at [path]; null for an
  /// unknown kind.
  static BackgroundReader? of(AgentKind kind, String path) => switch (kind) {
    AgentKind.claude => BackgroundTasks(path),
    AgentKind.codex => CodexCommands(path),
    AgentKind.unknown => null,
  };

  final String path;

  /// What the lines read so far told, and where the next read starts.
  _Scan _scan;
  Future<void> _reading = Future.value();

  /// The ones running now, oldest first, by the transcript as it is now.
  Future<List<BackgroundCommand>> running() {
    final read = _reading.then((_) => _readOn());
    _reading = read.then<void>((_) {}, onError: (Object _) {});
    return read.then((_) => List.unmodifiable(_scan.commands));
  }

  /// Whether one still runs, by the transcript as it is now.
  Future<bool> anyRunning() async => (await running()).isNotEmpty;

  Future<void> _readOn() async {
    final file = File(path);
    if (!await file.exists()) return;
    final end = await file.length();
    final scan = _scan;
    if (end <= scan.offset) return;
    if (end - scan.offset > inlineBytes) {
      _scan = await _readApart(scan, path, end);
      return;
    }
    final raf = await file.open();
    try {
      await raf.setPosition(scan.offset);
      scan.take(await raf.read(end - scan.offset));
    } finally {
      await raf.close();
    }
  }

  /// [scan] once it has read [path] up to [end], apart: a copy goes there,
  /// and comes back.
  static Future<_Scan> _readApart(_Scan scan, String path, int end) =>
      readApart(() => scan.readTo(path, end));
}

/// The longest stretch of a transcript read on the server's own loop
/// (S91): about 6 ms of it. A longer one is read apart ([readApart]).
const inlineBytes = 1024 * 1024;

/// The reads [readApart] makes at once, at most, whoever reads: each holds
/// a core while it lasts, and more would take those the server's loop and
/// the agents need (S91's probe: twelve at once on four cores held a page
/// 2.4 s).
const readsApart = 2;
var _apart = 0;
final _waiting = Queue<Completer<void>>();

/// What [read] gives, run in an isolate of its own after the reads apart
/// before it, [readsApart] at once at most (S91): what it reads with goes
/// there as a copy, and what it gives comes back. A transcript's background
/// commands read so (S58), and its links and artifacts (S103, S113).
Future<T> readApart<T>(FutureOr<T> Function() read) async {
  if (_apart < readsApart) {
    _apart++;
  } else {
    final turn = Completer<void>();
    _waiting.add(turn);
    await turn.future;
  }
  try {
    return await Isolate.run(read);
  } finally {
    if (_waiting.isEmpty) {
      _apart--;
    } else {
      _waiting.removeFirst().complete();
    }
  }
}

/// What a [BackgroundReader] has read of its transcript: where its next
/// read starts, the start of a line, and what the lines before told. Plain
/// data, so that an isolate can read on with a copy and hand it back.
sealed class _Scan {
  /// Where the next read starts: a line's start, as a line still being
  /// written is read again, whole, the next time.
  var offset = 0;

  /// The ones running, oldest first.
  Iterable<BackgroundCommand> get commands;

  /// What a line holds when it may tell [read] anything: none of the
  /// others is read.
  _Needles get needles;

  /// Reads one whole [line] of the transcript.
  void read(String line);

  /// Reads the whole lines of [bytes], which start at [offset], and moves
  /// [offset] past the last of them.
  void take(Uint8List bytes) {
    final needles = this.needles;
    var start = 0;
    while (true) {
      final end = bytes.indexOf(0x0a, start);
      if (end < 0) break;
      if (needles.inBytes(bytes, start, end)) {
        read(
          utf8.decode(
            Uint8List.sublistView(bytes, start, end),
            allowMalformed: true,
          ),
        );
      }
      start = end + 1;
    }
    offset += start;
  }

  /// This scan once it has read the transcript at [path] from [offset] up
  /// to [end], a megabyte at a time.
  _Scan readTo(String path, int end) {
    final raf = File(path).openSync();
    try {
      raf.setPositionSync(offset);
      // The bytes read past [offset]: a line not ended yet.
      final pending = BytesBuilder(copy: false);
      var position = offset;
      while (position < end) {
        final chunk = raf.readSync(min(1024 * 1024, end - position));
        if (chunk.isEmpty) break;
        position += chunk.length;
        pending.add(chunk);
        // A line longer than a chunk waits for its end.
        if (chunk.lastIndexOf(0x0a) < 0) continue;
        final bytes = pending.takeBytes();
        final from = offset;
        take(bytes);
        pending.add(Uint8List.sublistView(bytes, offset - from));
      }
      return this;
    } finally {
      raf.closeSync();
    }
  }
}

/// The ASCII texts a reader looks for in a line, as bytes: a line's UTF-8
/// holds one exactly when its text does.
final class _Needles {
  _Needles(List<String> texts)
    : _needles = [for (final text in texts) ascii.encode(text)] {
    for (final needle in _needles) {
      _first[needle.first] = 1;
    }
  }

  final List<Uint8List> _needles;

  /// Whether a byte is one of the needles' first.
  final _first = Uint8List(256);

  /// Whether `bytes[from, to)` holds one of the needles.
  bool inBytes(Uint8List bytes, int from, int to) {
    for (var i = from; i < to; i++) {
      final byte = bytes[i];
      if (_first[byte] == 0) continue;
      for (final needle in _needles) {
        if (needle[0] != byte || i + needle.length > to) continue;
        var j = 1;
        while (j < needle.length && bytes[i + j] == needle[j]) {
          j++;
        }
        if (j == needle.length) return true;
      }
    }
    return false;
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
  BackgroundTasks(String path) : super(path, _TaskScan());
}

/// What [BackgroundTasks] has read.
final class _TaskScan extends _Scan {
  /// The tasks that haven't ended, by task id, oldest first.
  final _running = <String, BackgroundCommand>{};

  /// The agent's newest Bash calls, by call id, at most [_keptCalls].
  final _calls = <String, BackgroundCommand>{};
  static const _keptCalls = 64;

  /// The ids of the agent's TaskStop calls whose result hasn't come yet.
  final _stops = <String>{};

  static final _taskId = RegExp(r'<task-id>([^<]+)</task-id>');

  static final _needles = _Needles([
    '"name":"Bash"',
    'backgroundTaskId',
    '<task-notification>',
    '"TaskStop"',
    '"task_id"',
  ]);

  @override
  Iterable<BackgroundCommand> get commands => _running.values;

  @override
  _Needles get needles => _needles;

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
  CodexCommands(String path) : super(path, _CommandScan());
}

/// What [CodexCommands] has read.
final class _CommandScan extends _Scan {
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

  static final _needles = _Needles([
    '_tool_call',
    'function_call',
    'CommandExecution',
  ]);

  @override
  Iterable<BackgroundCommand> get commands => [
    for (final command in _sessions.values)
      (command: oneLine(command.command), since: command.since),
  ];

  @override
  _Needles get needles => _needles;

  @override
  void read(String line) {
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
