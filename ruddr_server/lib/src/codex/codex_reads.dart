import 'dart:typed_data';

import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/entry.dart' show RunsOnEntry;
import '../transcripts/launch_reads.dart';
import '../transcripts/line_machine.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/run_ledger.dart';
import 'codex_adapter.dart';

// What Codex's transcript tells beside its items (S180): its work, its
// choices and the commands it left running, read as before the agents'
// contract.

/// A `workdir` given in a script, its value a JavaScript string.
final _workdir = RegExp(
  r'''\bworkdir\s*:\s*("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')''',
);

/// What Codex's [line] tells of its work (S130; workOf): each file a
/// patch of its own wrote, removed or moved, and where it stands since
/// (S741), as its line names it, the folder each turn runs in, and the
/// `workdir` its `exec` gives a command, or a command's `cwd`.
LineWork? codexWork(String line) {
  final hints =
      line.contains('"FileChange"') ||
      line.contains('"turn_context"') ||
      (line.contains('"custom_tool_call"') && line.contains('workdir')) ||
      (line.contains('"CommandExecution"') && line.contains('"cwd"'));
  if (!hints) return null;
  final json = jsonObject(line);
  final payload = json?['payload'];
  if (json == null || payload is! Map) return null;
  final wrote = <String>[];
  final touched = <String>[];
  final worked = <String>[];
  switch ((json['type'], payload['type'])) {
    case ('turn_context', _):
      if (payload['cwd'] case final String cwd when isFullPath(cwd)) {
        worked.add(cwd);
      }
    case ('event_msg', 'item_completed'):
      final item = payload['item'];
      if (item is! Map) break;
      if (item['type'] == 'FileChange' && item['status'] == 'completed') {
        for (final (:path, :movedTo) in CodexAdapter.fileChangesOf(item)) {
          if (isFullPath(path)) wrote.add(path);
          if (movedTo != null && isFullPath(movedTo)) wrote.add(movedTo);
          if (movedTo ?? path case final file when isFullPath(file)) {
            touched.add(file);
          }
        }
      }
      if (item['type'] == 'CommandExecution') {
        if (item['cwd'] case final String cwd when isFullPath(cwd)) {
          worked.add(cwd);
        }
      }
    case ('response_item', 'custom_tool_call'):
      if (payload['name'] != 'exec' || payload['input'] is! String) break;
      for (final match in _workdir.allMatches(payload['input'] as String)) {
        final literal = match[1]!;
        final folder = literal.startsWith('"')
            ? stringIn(literal)
            : literal.contains(r'\')
            ? null
            : literal.substring(1, literal.length - 1);
        if (isFullPath(folder)) worked.add(folder!);
      }
  }
  if (worked.isEmpty && wrote.isEmpty) return null;
  return (
    wrote: wrote,
    touched: touched,
    worked: worked,
    ownFolder: false,
    at: entryTime(json['timestamp']),
  );
}

/// What Codex's turn context [line] names, or null for another line.
LaunchChoices? codexTurn(String line) {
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
({String? model, String? effort})? codexSettings(String line) {
  if (!line.contains('"thread_settings_applied"')) return null;
  return switch (const CodexAdapter().parse(line)) {
    RunsOnEntry(:final model, :final effort) => (model: model, effort: effort),
    _ => null,
  };
}

/// What Codex's transcript names of its choices, from its end (S48's
/// probe on Codex 0.167; launchNamedIn): its latest turn context's model,
/// effort and approval policy, the model and effort of thread settings
/// applied after it, as `/model` writes them (S85), in their place.
final class CodexChoices implements ChoicesReader {
  ({String? model, String? effort})? _settings;

  @override
  DateTime? at;

  @override
  LaunchChoices? take(String line) {
    if (_settings == null) {
      if (codexSettings(line) case final settings?) {
        _settings = settings;
        at = jsonTimeOf(jsonObject(line));
      }
    }
    if (codexTurn(line) case final turn?) {
      at ??= jsonTimeOf(jsonObject(line));
      return (
        model: _settings?.model ?? turn.model,
        effort: _settings?.effort ?? turn.effort,
        permissionMode: turn.permissionMode,
      );
    }
    return null;
  }

  @override
  LaunchChoices get named => switch (_settings) {
    final settings? => (
      model: settings.model,
      effort: settings.effort,
      permissionMode: null,
    ),
    null => (model: null, effort: null, permissionMode: null),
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
/// one naming a session whose record landed after the call: a script that
/// waits on its command with write_stdin prints its session after the
/// command's CommandExecution, and one may print it again in its summary
/// (S360's probes on Codex 0.169). A call that only polls a session
/// (CodexAdapter.pollsOnly) starts nothing, nor do the waits on the cell
/// its script runs as past its yield; a `wait` on an exec call's cell
/// starts nothing of its own, its output that call's (S360).
///
/// What it reads is the chat's one record of those commands (S336;
/// [CommandLedger]): each link, from call to session to record, its
/// polls, and whether its record landed late, read in order from the
/// rollout's start, with the steps between them, which its live line, its
/// pages and its row each ask.
///
/// Beside them, its subagents at work (S975; S974's and S975's probes, on
/// Codex 0.180.0), each by its thread and its short name, from its start, as
/// its agent's `SubAgentActivity` tells it, to its completion or its
/// interrupt, whether a `wait_agent` waits for it or not. One at rest that its
/// agent gives a task again (`followup_task`) runs anew from there; a message
/// alone (`send_message`) starts no turn of its. Codex tells no end of one
/// that failed, nor of one its process's end cut: the first its own rollout
/// tells ([TranscriptScan.overAt]; SubagentRuns), the second is its agent's
/// process's to end (AgentService.readBackground).
///
/// A subagent's own rollout is read so too, from its own first line: it may
/// begin with a copy of its agent's history, up to the line its first one
/// names (`subagent_history_start_ordinal`), whose commands and subagents are
/// its agent's.
final class CodexCommands extends BackgroundReader {
  CodexCommands(String path) : super(path, _CommandScan());
}

/// What [CodexCommands] has read: its rollout's lines, those that may tell
/// a command left running or a step of its agent's, read as its adapter
/// reads them, into its ledger.
final class _CommandScan extends TranscriptScan {
  var _ledger = CommandLedger();

  /// The ordinal of its first line of its own, while the copy of its agent's
  /// history before it is read; null past it, and with none.
  int? _ownFrom;

  static const _adapter = CodexAdapter();

  static final _needles = ScanNeedles([
    '"item_completed"',
    '_tool_call',
    'function_call',
    '"task_complete"',
    '"turn_aborted"',
    '"sub_agent_activity"',
    '"subagent_history_start_ordinal"',
  ]);

  /// One kept before S975 holds none of the subagents at work then: each shows
  /// from the next line that tells of it (S990).
  @override
  String get reading => 'codex 1';

  /// Its ledger's, which its tail moves as it feeds it (S354).
  @override
  ScanPlace get place => _ledger.place;

  @override
  KeptScan kept(KeptScan row) => _ledger.kept(row);

  @override
  bool marksKept(KeptScan row) => CommandLedger.marksKept(row);

  @override
  void restore(KeptScan row) => _ledger.restore(row);

  @override
  Iterable<LeftRun> get runs => _ledger.runs;

  @override
  DateTime? get overAt => _ledger.overAt;

  @override
  CommandLedger get ledger => _ledger;

  @override
  RunLedger get ran => _ledger.ran;

  @override
  ScanNeedles get needles => _needles;

  @override
  void take(Uint8List bytes) {
    super.take(bytes);
    if (offset > _ledger.readTo) _ledger.readTo = offset;
  }

  @override
  void read(String line) {
    if (_isCopied(line)) return;
    _ledger.take(_adapter.parse(line), at: lineAt);
  }

  /// Whether [line] is of the copy of its agent's history a subagent's
  /// rollout may begin with ([CodexCommands]), or its first, which tells
  /// where its own begin.
  bool _isCopied(String line) {
    if (lineAt == 0 && line.contains('"subagent_history_start_ordinal"')) {
      if (jsonObject(line)?['payload'] case {
        'subagent_history_start_ordinal': final int from,
      }) {
        _ownFrom = from;
      }
      return true;
    }
    final from = _ownFrom;
    if (from == null) return false;
    if (jsonObject(line)?['ordinal'] case final int at when at < from) {
      return true;
    }
    _ownFrom = null;
    return false;
  }

  /// The ledger [before] held stays the one its tail feeds, holding what
  /// this read apart: first the lines its tail took into it meanwhile, past
  /// those, read here too, in order, as the tail took them.
  @override
  void tookOver(TranscriptScan before, String path) {
    final kept = (before as _CommandScan)._ledger;
    if (kept.readTo > _ledger.readTo) {
      readTo(path, transcriptAt(path).lengthSync());
    }
    kept.adopt(_ledger);
    _ledger = kept;
  }
}

/// What Codex's `token_count` [line] tells of its last request (S357): its
/// input tokens, its cached ones among them, and its output tokens,
/// together, keyed by the session's total so far, which a `token_count`
/// that tells no new request repeats; null for any other line, or one that
/// counts none, as the one after a compaction.
LineTokens? codexTokens(String line) {
  if (!line.contains('"token_count"')) return null;
  final json = jsonObject(line);
  final payload = json?['payload'];
  if (json?['type'] != 'event_msg' ||
      payload is! Map ||
      payload['type'] != 'token_count') {
    return null;
  }
  final info = payload['info'];
  final usage = CodexAdapter.usageOf(info);
  if (info is! Map || usage == null) return null;
  final tokens = usage.input + usage.output;
  if (tokens <= 0) return null;
  final total = info['total_token_usage'];
  return RequestRead(
    key: total is Map && total['total_tokens'] is int
        ? 'total:${total['total_tokens']}'
        : null,
    at: lineTimeOf(line),
    tokens: tokens,
  );
}

/// What a line of Codex's record says of the shell commands it ran (S1027;
/// ShellSaid). A command's own record is written as it ends, whole, with what it
/// printed, and names its session alone, never the call that began it. That call's
/// answer names the session of one that runs on past it ([CodexAdapter.sessionOf]),
/// which so is known from its start to its end; any other is known by its turn's
/// start ([codexTurnStart]).
List<ShellSaid> codexShellSaid(String line) {
  final payload = jsonObject(line)?['payload'];
  if (payload is! Map) return const [];
  if (CodexAdapter.commandRecordOf(line) case (
    :final command,
    :final printed,
    end: _,
  )) {
    final session = (payload['item'] as Map)['process_id'];
    return [
      (
        call: session == null ? null : '$session',
        command: command,
        printed: printed,
        goesOnAs: null,
      ),
    ];
  }
  return switch (payload) {
    {
      'type': 'function_call' || 'custom_tool_call',
      'call_id': final String call,
    } =>
      [
        (
          call: call,
          // As its script or its arguments write it, a new line among it.
          command: '${payload['input'] ?? payload['arguments']}'.replaceAll(
            r'\n',
            '\n',
          ),
          printed: null,
          goesOnAs: null,
        ),
      ],
    {
      'type': 'function_call_output' || 'custom_tool_call_output',
      'call_id': final String call,
    } =>
      [
        (
          call: call,
          command: null,
          printed: null,
          goesOnAs: CodexAdapter.sessionOf(payload['output']),
        ),
      ],
    _ => const [],
  };
}

/// When the turn that [line] of Codex's record starts began; null for any other
/// line.
DateTime? codexTurnStart(String line) {
  if (!line.contains('"task_started"')) return null;
  final json = jsonObject(line);
  return switch (json?['payload']) {
    {'type': 'task_started'} => entryTime(json!['timestamp']),
    _ => null,
  };
}
