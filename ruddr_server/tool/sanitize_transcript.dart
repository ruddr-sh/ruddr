// Turns a probe session's transcript into a test fixture (AGENTS.md,
// Sensitive content). Each line keeps only the fields the adapters read to
// classify or draw it, and drops every other one: a line the chat draws
// keeps what draws it, and a skipped line only what tells its kind. The
// dropped fields are where the agent puts what the session loaded:
// CLAUDE.md, memory, the prompt snapshot, account ids, Codex's injected
// context, the classifier's context.
//
//   dart run tool/sanitize_transcript.dart <claude|codex|antigravity|grok> <in.jsonl> <out.jsonl>
//
// Run it on probe sessions only, never on the owner's own transcripts.
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';

/// What stands in for a compaction's summary, which can restate what the
/// session loaded.
const summaryRemoved = '[summary removed by the sanitizer]';

/// The fields the Claude adapter reads to draw a line, as paths: `.` between
/// keys, `[]` for a list's elements, `{}` for each key of a map whose keys
/// are values, as a patch's paths, `.*` for anything below.
const claudeDrawn = {
  'type',
  'uuid',
  'timestamp',
  'subtype',
  'operation',
  'isSidechain',
  'isMeta',
  'isCompactSummary',
  'turnCompanion',
  'promptId',
  'aiTitle',
  'durationMs',
  'frameUrl',
  'title',
  'content',
  'message.id',
  'message.model',
  'message.stop_reason',
  'message.usage.input_tokens',
  'message.usage.cache_creation_input_tokens',
  'message.usage.cache_read_input_tokens',
  'message.content',
  'message.content[].type',
  'message.content[].text',
  'message.content[].thinking',
  'message.content[].name',
  'message.content[].id',
  'message.content[].tool_use_id',
  'message.content[].input.*',
  'message.content[].content',
  'message.content[].content[].type',
  'message.content[].content[].text',
  'toolUseResult.url',
  'toolUseResult.title',
  'toolUseResult.success',
  'toolUseResult.message',
  'attachment.type',
  'attachment.commandMode',
  'attachment.delivery_id',
  'attachment.prompt',
  'attachment.prompt[].type',
  'attachment.prompt[].text',
  'attachment.origin.kind',
  'attachment.origin.name',
  'attachment.origin.from',
  'attachment.origin.verifiedPeerPid',
  'attachment.origin.body',
  'compactMetadata.trigger',
  'compactMetadata.preTokens',
  'compactMetadata.postTokens',
  'origin.kind',
  'origin.name',
  'origin.from',
  'origin.verifiedPeerPid',
  'origin.body',
  // A background task's notice Claude only wrote down as it resumed, which
  // starts no turn (S683).
  'queueTranscriptOnly',
};

/// The fields that tell why Claude's turn ended short (S146;
/// claudeFailureOf), on its API error line: that it is one, the error's
/// kind and typed cause, and a usage limit's reset.
const claudeFailures = {
  'isApiErrorMessage',
  'error',
  'apiError',
  'apiErrorParams.rate_limit_info.resetsAt',
};

/// The fields the Claude adapter reads to skip a line.
const claudeClassified = {
  'type',
  'uuid',
  'timestamp',
  'subtype',
  'operation',
  'isSidechain',
  'isMeta',
  'isCompactSummary',
  'attachment.type',
};

/// The fields that tell a Claude agent's background tasks, read whatever
/// the line (BackgroundTasks, SPEC §8.6): a Bash call's task and the file it
/// prints to (S976), a TaskStop call and the task its result names.
const claudeTasks = {
  'message.content[].type',
  'message.content[].name',
  'message.content[].id',
  'message.content[].tool_use_id',
  'toolUseResult.backgroundTaskId',
  'toolUseResult.backgroundOutputPath',
  'toolUseResult.task_id',
};

/// The fields that tell a Claude agent's subagents (S975; BackgroundTasks),
/// kept on their calls' results alone: one sent to the background and the
/// model it got, one its turn waited for, with its kind, its tokens and its
/// time (S976), and one a message started again.
const claudeSubagentResults = {
  'toolUseResult.isAsync',
  'toolUseResult.status',
  'toolUseResult.agentId',
  'toolUseResult.agentType',
  'toolUseResult.totalTokens',
  'toolUseResult.totalDurationMs',
  'toolUseResult.resolvedModel',
  'toolUseResult.resumedAgentId',
};

/// The fields of what Claude keeps of a subagent beside its transcript,
/// `agent-<id>.meta.json` (S975; ClaudeSubagents): what it is, the call that
/// started it, whose it is, and whether it finished.
const claudeSubagents = {
  'agentType',
  'description',
  'toolUseId',
  'parentAgentId',
  'spawnDepth',
  'model',
  'finished',
};

/// The fields that tell whether a Claude agent's call ran (S189, S246;
/// commandsHeld in tool/recordings_hold.dart), read whatever the line: its
/// result's error flag, which a command you denied carries, never words.
const claudeCommands = {'message.content[].is_error'};

/// The fields that tell a Claude agent's goal (L182), kept on its
/// `goal_status` attachments alone: those `/goal` writes as it sets or
/// clears one (`sentinel`), and its Stop hook's as it checks the condition,
/// met or not, with why (`reason`), and once met, how long it took.
const claudeGoals = {
  'attachment.met',
  'attachment.sentinel',
  'attachment.condition',
  'attachment.reason',
  'attachment.iterations',
  'attachment.durationMs',
  'attachment.tokens',
};

/// The fields that tell a Claude agent's loop (L461), kept on its loop's
/// lines alone: a scheduled task's firing, which names its task, its cron
/// and, for a self-paced `/loop`'s wakeup, its kind; the turn that firing
/// starts, which names its task and what woke it; and a `CronCreate`,
/// `CronList` or `ScheduleWakeup` result, which names each task, its
/// schedule and its next firing, or that the loop stopped. Never a task's
/// prompt, whose words its queued line keeps.
const claudeLoops = {
  'taskId',
  'cron',
  'taskKind',
  'cronKind',
  'scheduledTaskId',
  'wakeupSource',
  'turnOrigin',
  'toolUseResult.id',
  'toolUseResult.humanSchedule',
  'toolUseResult.recurring',
  'toolUseResult.nextFireAt',
  'toolUseResult.maxAgeMs',
  'toolUseResult.jobs[].id',
  'toolUseResult.jobs[].cron',
  'toolUseResult.jobs[].recurring',
  'toolUseResult.jobs[].nextFireAt',
  'toolUseResult.scheduledFor',
  'toolUseResult.clampedDelaySeconds',
  'toolUseResult.wasClamped',
  'toolUseResult.stopped',
};

/// The fields the Codex adapter reads to draw a line.
const codexDrawn = {
  'timestamp',
  'type',
  'payload.type',
  'payload.duration_ms',
  'payload.call_id',
  'payload.name',
  'payload.input',
  'payload.arguments',
  'payload.item.type',
  'payload.item.id',
  'payload.item.content',
  'payload.item.content[]',
  'payload.item.content[].type',
  'payload.item.content[].text',
  'payload.item.content[].path',
  'payload.item.summary_text',
  'payload.item.summary_text[]',
  'payload.item.summary_text[].text',
  'payload.item.raw_content',
  'payload.item.raw_content[]',
  'payload.item.raw_content[].text',
  'payload.item.command',
  'payload.item.command[]',
  'payload.item.aggregated_output',
  // Its words' label, a progress note's `commentary` (L220).
  'payload.item.phase',
  // An MCP call's app, server, tool and arguments (L220).
  'payload.item.appName',
  'payload.item.server',
  'payload.item.tool',
  'payload.item.arguments.*',
  // The files a patch changes, each with its kind of change, never what
  // it wrote (L220).
  'payload.item.changes{}.type',
  // Where a patch moved a file, and whether it went in, which its
  // line and the chat's work read (S369; codexWork).
  'payload.item.changes{}.move_path',
  'payload.item.status',
  'payload.info.last_token_usage.input_tokens',
  'payload.info.model_context_window',
};

/// The fields that tell a Codex agent's commands left running past their
/// exec call, read whatever the line (CodexCommands, S58): the call's
/// output, which names the session its script printed, and the
/// CommandExecution's process, that session, and its exit code.
const codexCommands = {
  'payload.output',
  'payload.output[]',
  'payload.output[].type',
  'payload.output[].text',
  'payload.item.process_id',
  'payload.item.exit_code',
};

/// The fields that tell a Codex agent's subagents (S975;
/// codexSubagentActivity), kept on their items alone: what each came to, its
/// thread, its path and its model.
const codexSubagents = {
  'payload.item.kind',
  'payload.item.agent_thread_id',
  'payload.item.agent_path',
  'payload.item.model',
};

/// The fields of a subagent's own rollout: each line's place, by which the
/// first ones are the copy of its agent's history; and in its first line, its
/// thread, whose it is, its role and where its own lines begin.
const codexSubagentPlaces = {'ordinal'};
const codexSubagentStarts = {
  'payload.id',
  'payload.parent_thread_id',
  'payload.thread_source',
  'payload.agent_path',
  'payload.agent_role',
  'payload.subagent_history_start_ordinal',
};

/// The fields of what a subagent's agent asks of it, in its own rollout (S976;
/// CodexAdapter): its header, its words where they're plain, and that the rest
/// is encrypted, never what is.
const codexAsked = {
  'payload.id',
  'payload.content',
  'payload.content[]',
  'payload.content[].type',
  'payload.content[].text',
};

/// The fields that tell a Codex agent's goal (L182), read whatever the
/// line: a `thread_goal_updated` event's goal, which the user's `/goal`
/// writes as it sets, pauses, resumes or edits one, and what started a
/// turn, `goal` for one the goal started by itself.
const codexGoals = {
  'payload.goal.objective',
  'payload.goal.status',
  'payload.goal.tokenBudget',
  'payload.goal.tokensUsed',
  'payload.goal.timeUsedSeconds',
  'payload.goal.createdAt',
  'payload.goal.updatedAt',
  'payload.turn_attribution.turn_trigger',
};

/// The fields of a note Codex writes of its goal (S534; codexGoalNote), a user
/// message whose whole text is that note, and of the output that met it: any
/// other message's words are what the session loaded.
const codexGoalNotes = {
  'payload.id',
  'payload.role',
  'payload.content',
  'payload.content[]',
  'payload.content[].type',
  'payload.content[].text',
};

/// The fields that tell why Codex's turn ended short (S146;
/// codexFailureOf), on its `task_complete`: the error's kind, never its
/// message, which names the request.
const codexFailures = {'payload.error.codex_error_info.*'};

/// The fields that tell what Codex's session runs on from here (S85;
/// RunsOnEntry), on its `thread_settings_applied`: its model and its
/// reasoning effort, and none of its other settings (S179).
const codexRunsOn = {
  'payload.thread_settings.model',
  'payload.thread_settings.reasoning_effort',
};

/// The fields the Antigravity adapter reads to draw a step (S259;
/// AntigravityAdapter): its words, its calls, what its request read, and
/// its own failed tries' words (S359).
const antigravityDrawn = {
  'step_index',
  'source',
  'type',
  'status',
  'created_at',
  'model',
  'input_tokens',
  'cache_read_tokens',
  'output_tokens',
  'tool_calls[].name',
  'tool_calls[].args.*',
  'content',
  'error',
};

/// The fields the Antigravity adapter reads of a step it draws nothing
/// of, whose call it ends, or that compacts: none of a call's result,
/// which is what a command printed, nor of what agy tells its model, nor
/// a compaction's summary.
const antigravityClassified = {
  'step_index',
  'source',
  'type',
  'status',
  'created_at',
};

/// The fields the Grok adapter reads of its reader's line to draw it
/// (S317; GrokAdapter, `grok/transcript_lines.mjs`): its words, a call's
/// tool and arguments, its title; a notice's task's title, its call's
/// line and what it is: what ended, a match of a command's output, or the
/// reason its task or its store gives (S429); the whole text of a
/// message Grok wrote itself that a transcript written before S429 holds
/// as a `userText` line, which tells its notice (S432); and the ids of the
/// tasks a call's result left running or saw end, which its row reads of
/// what it left running (S453; GrokCommands); a loop's firing's mark and
/// the loop's words, its own of its command, and its goal's step, paused
/// or resumed, and who took it (S531); and the mark of an await that ends
/// a loop standing, its stop (S541).
const grokDrawn = {
  'type',
  'id',
  'at',
  'title',
  'text',
  'note',
  'tool',
  'args.*',
  'ended.*',
  'event',
  'taskReason',
  'reason',
  'call',
  'background',
  'ends[]',
  'loop',
  'prompt',
  'step',
  'by',
  'stopsLoop',
};

/// The fields of the reader's `goal` line, Grok's goal as its store's root
/// holds it (S531; grokGoalFacts), which draws nothing: its id, objective
/// and status, its rounds with no call, its time active, its goal turns
/// and its tokens.
const grokGoals = {
  'type',
  'id',
  'goalId',
  'objective',
  'status',
  'idleRounds',
  'activeMs',
  'continuations',
  'tokens',
};

/// The fields the Grok adapter reads of its reader's line it draws nothing
/// of, as what its session runs on: its kind and its place; and the context
/// window it runs with, which the adapter reads of it (S348; WindowEntry).
const grokClassified = {'type', 'id', 'at', 'context'};

/// The fields the Codex adapter reads to skip a line.
const codexClassified = {
  'timestamp',
  'type',
  'payload.type',
  'payload.item.type',
  'payload.item.id',
};

Future<void> main(List<String> args) async {
  if (args.length != 3) {
    stderr.writeln(
      'usage: dart run tool/sanitize_transcript.dart '
      '<claude|codex|antigravity|grok> <in.jsonl> <out.jsonl>',
    );
    exit(64);
  }
  final kind = AgentKind.fromJson(args[0]);
  final lines = await File(args[1]).readAsLines();
  final subagents = _startsSubagent(lines.first);
  final out = [
    for (final line in lines)
      if (line.isNotEmpty) sanitizeLine(kind, line, ofSubagent: subagents),
  ];
  await File(args[2]).writeAsString('${out.join('\n')}\n');
  stdout.writeln('${args[2]}: ${out.length} lines from ${lines.length}');
}

/// Whether [first], a transcript's first line, is a subagent's own: a Codex
/// rollout's names what started its thread, and each line of Claude's says so.
bool _startsSubagent(String first) => switch (jsonObject(first)) {
  {'payload': {'thread_source': 'subagent'}} || {'isSidechain': true} => true,
  _ => false,
};

/// [line] as a fixture keeps it: the fields that draw it when the chat
/// draws it, else the fields that tell its kind. One [ofSubagent], of a
/// subagent's own transcript, is kept as its run draws it (S976), and Codex's
/// keeps its place.
String sanitizeLine(AgentKind kind, String line, {bool ofSubagent = false}) {
  final json = jsonObject(line);
  if (json == null) return '{}';
  if (kind == AgentKind.grok) {
    // The server's own lines (GrokMirror) hold only what draws them.
    if (json.containsKey('grok')) return jsonEncode(json);
    return jsonEncode(
      project(json, switch (adapterFor(kind).parse(line)) {
        // Its goal draws nothing, and tells it whole (S531).
        Skipped() when json['type'] == 'goal' => grokGoals,
        // What its session runs on draws nothing, and tells its window.
        Skipped() || WindowEntry() => grokClassified,
        _ => grokDrawn,
      }),
    );
  }
  if (kind == AgentKind.antigravity) {
    return jsonEncode(
      project(json, switch (adapterFor(kind).parse(line)) {
        Skipped() || CallEnded() => antigravityClassified,
        // A compaction's summary can restate what the session loaded.
        ItemEntry(:final item) when item.kind == ChatItemKind.compaction =>
          antigravityClassified,
        _ => antigravityDrawn,
      }),
    );
  }
  final codex = kind == AgentKind.codex;
  if (!codex && json['isCompactSummary'] == true) {
    return jsonEncode({
      ...project(json, claudeClassified)! as Map,
      'message': {'content': summaryRemoved},
    });
  }
  // A line the chat draws, or one the tail's queue reads, as the server's
  // typed note, whose words take its queued message (S220).
  final entry = adapterFor(kind, ofSubagent: ofSubagent).parse(line);
  final drawn = entry is! Skipped || entry.sentAs != null;
  final goal = switch (json['attachment']) {
    {'type': 'goal_status'} => claudeGoals,
    _ => const <String>{},
  };
  final note = switch (json['payload']) {
    {
      'type': 'message',
      'role': 'user',
      'content': [{'text': final String text}],
    } =>
      text.startsWith('<codex_internal_context source="user_goal">') ||
          text.startsWith('<codex_internal_context source="goal">'),
    _ => entry is ItemEntry && entry.item.goalLine != null,
  };
  final loop = switch (json) {
    {'subtype': 'scheduled_task_fire'} ||
    {'scheduledTaskId': String()} ||
    {'toolUseResult': {'nextFireAt': _}} ||
    {'toolUseResult': {'jobs': _}} ||
    {'toolUseResult': {'scheduledFor': _}} => claudeLoops,
    _ => const <String>{},
  };
  final subagent = switch (json) {
    {'type': 'session_meta', 'payload': {'thread_source': 'subagent'}} =>
      codexSubagentStarts,
    {'payload': {'item': {'type': 'SubAgentActivity'}}} => codexSubagents,
    {'payload': {'type': 'agent_message'}} when drawn => codexAsked,
    {'toolUseResult': {'agentId': _}} ||
    {'toolUseResult': {'resumedAgentId': _}} => claudeSubagentResults,
    _ => const <String>{},
  };
  if (codex) _withoutMessage(json);
  return jsonEncode(
    project(
      json,
      switch ((codex, drawn)) {
        (true, true) => {
          ...codexDrawn,
          ...codexCommands,
          ...subagent,
          if (ofSubagent) ...codexSubagentPlaces,
          ...codexGoals,
          ...codexFailures,
          ...codexRunsOn,
          if (note) ...codexGoalNotes,
        },
        (true, false) => {
          ...codexClassified,
          ...codexCommands,
          ...subagent,
          if (ofSubagent) ...codexSubagentPlaces,
          ...codexGoals,
          if (note) ...codexGoalNotes,
        },
        (false, true) => {
          ...claudeDrawn,
          ...claudeTasks,
          ...claudeCommands,
          ...subagent,
          ...goal,
          ...loop,
          ...claudeFailures,
        },
        (false, false) => {
          ...claudeClassified,
          ...claudeTasks,
          ...claudeCommands,
          ...subagent,
          ...goal,
          ...loop,
        },
      },
    ),
  );
}

/// Takes out of [json], a line of Codex's, the message a call of its sends a
/// subagent, which it encrypts: its arguments keep whom it names.
void _withoutMessage(Map<String, Object?> json) {
  if (json['payload']
      case {
            'type': 'function_call',
            'arguments': final String arguments,
          } &&
          final Map<String, Object?> payload) {
    if (jsonObject(arguments) case final sent?
        when sent.containsKey('message')) {
      payload['arguments'] = jsonEncode({...sent}..remove('message'));
    }
  }
}

/// [value] with only the fields [allowed] names, from [path] down: a
/// scalar or an empty list at a named path, the elements of a list at
/// `path[]`, each key of a map at `path{}`, and everything below a path
/// named with `.*`.
Object? project(Object? value, Set<String> allowed, [String path = '']) {
  final kept = _project(value, allowed, path);
  return identical(kept, _absent) ? <String, Object?>{} : kept;
}

const _absent = Object();

Object? _project(Object? value, Set<String> allowed, String path) {
  final whole = allowed.any(
    (pattern) =>
        pattern.endsWith('.*') &&
        (path == pattern.substring(0, pattern.length - 2) ||
            path.startsWith(pattern.substring(0, pattern.length - 1))),
  );
  if (path.isNotEmpty && whole) return value;
  switch (value) {
    case final Map<String, Object?> map:
      final kept = <String, Object?>{};
      final keyed = allowed.any((pattern) => pattern.startsWith('$path{}'));
      for (final MapEntry(:key, value: child) in map.entries) {
        final projected = _project(
          child,
          allowed,
          keyed
              ? '$path{}'
              : path.isEmpty
              ? key
              : '$path.$key',
        );
        if (!identical(projected, _absent)) kept[key] = projected;
      }
      return kept.isEmpty && path.isNotEmpty ? _absent : kept;
    case final List<Object?> list:
      final kept = [
        for (final element in list)
          if (_project(element, allowed, '$path[]') case final projected
              when !identical(projected, _absent))
            projected,
      ];
      return kept.isEmpty && !allowed.contains(path) ? _absent : kept;
    default:
      return allowed.contains(path) ? value : _absent;
  }
}
