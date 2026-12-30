import 'dart:convert';

import 'package:ruddr_client/cli_answer.dart';

import '../generated/protocol.dart';
import '../one_line.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart'
    show CommandRecord, VersionNamed, jsonTimeOf;
import '../transcripts/state_calls.dart';
import '../transcripts/team_calls.dart';
import 'codex_failures.dart';
import 'codex_goals.dart';
import 'codex_subagents.dart';

/// A Codex call's kind, by its call's name or its item's type, as Codex's
/// cell of the contract's row names it (S424; other-agents.md, *A call's
/// kind*): Run `CommandExecution`, `exec_command`, `exec`, `shell`, and
/// the polls `write_stdin`, of a command, and `wait`, of an `exec` cell
/// (S360); Read `ImageView`; Edit `FileChange` and `apply_patch`;
/// Web `web_search`, its item `WebSearch`, or an extension's `web.search`
/// (Codex 0.169's `TurnItem`, `ExtensionItem`); Agent `spawn_agent`,
/// `followup_task`, `send_message` and `interrupt_agent` (S975, Codex
/// 0.180.0); Plan `update_plan`. Any other is Other, by its name, an MCP
/// server's `McpToolCall` among them.
/// It searches through its shell, a Run.
ToolKind codexToolKind(String? name) => switch (name) {
  'CommandExecution' ||
  'exec_command' ||
  'exec' ||
  'shell' ||
  'write_stdin' ||
  'wait' => ToolKind.run,
  'ImageView' => ToolKind.read,
  'FileChange' || 'apply_patch' => ToolKind.edit,
  'web_search' || 'WebSearch' || 'web.search' => ToolKind.web,
  'spawn_agent' ||
  'followup_task' ||
  'send_message' ||
  'interrupt_agent' => ToolKind.agent,
  'update_plan' => ToolKind.plan,
  _ => ToolKind.other,
};

/// Whether a Codex call's words are code, by its call's name or its item's
/// type (S426; other-agents.md, *A call's name*): a command, as
/// `CommandExecution` ran it and `exec_command`, `exec` and `shell` give
/// it, an `exec` script's own when it names none; a patch, `apply_patch`'s.
/// Any other's are words: a poll's arguments, `write_stdin`'s and
/// `wait`'s, a search's query, a plan, and those of a tool it doesn't know,
/// an MCP server's among them. A patch's item, `FileChange`, draws its
/// file's line (L272).
bool codexWordsAreCode(String? name) => switch (name) {
  'CommandExecution' ||
  'exec_command' ||
  'exec' ||
  'shell' ||
  'apply_patch' => true,
  _ => false,
};

/// Codex's rollout lines (SPEC §9.5), as Codex 0.167 writes them. The chat
/// comes from the typed items of `event_msg/item_completed`; `response_item`
/// lines only mark a call running until its output, since their user
/// messages carry injected context such as AGENTS.md, but for its goal's
/// steps, which nothing else tells (S534; codex_goals.dart).
final class CodexAdapter implements TranscriptAdapter {
  const CodexAdapter({
    this.toolLimit = toolTextLimit,
    this.home,
    this.logins,
    this.unread,
    this.ofSubagent = false,
    this.ownFrom,
  });

  /// Whether what it reads is a subagent's own rollout (S976;
  /// [AgentProgram.adapter]): what it was asked is a message of its agent's.
  final bool ofSubagent;

  /// The ordinal of that rollout's first line of its own, whoever reads it: what
  /// comes before is a copy of its agent's history, and draws nothing. Null for
  /// one that begins with none.
  final int? ownFrom;

  /// Hears the names its lines hold that it doesn't know (S848).
  final OnUnread? unread;

  /// The lines it leaves out, whatever their payload's type, and why.
  static const _linesLeftOut = {
    'compacted': "the compaction's summary; its item draws the line",
    'inter_agent_communication_metadata':
        'its own mark ahead of what an agent and its subagents write each other',
    'session_meta': "its session's start, whose version [versionOf] reads",
    'token_usage_record': 'its own count; token_count tells it',
    'turn_context': 'what its turn runs on, read by codex_reads.dart',
    'world_state': "the model's context",
  };

  /// The events it leaves out, and why.
  static const _eventsLeftOut = {
    'task_started': "a turn's start, told by its message",
  };

  /// The parts of a message, yours or its own.
  static const _parts = {
    'Text': 'read',
    'local_image': 'read',
    'skill': 'a skill you named, which your words name too',
    'text': 'read',
  };

  /// How it labels its words: a step's, or its reply's.
  static const _phases = {'commentary': 'read', 'final_answer': 'its reply'};

  /// The response items it leaves out, and why.
  static const _responsesLeftOut = {
    'additional_tools': "the model's context",
    'agent_message':
        'what an agent and its subagents write each other, told by their '
        'activity',
    'configuration_update': "the model's context",
    'reasoning': 'its thought, drawn by its item',
  };

  /// The most of a command's output its items carry, in UTF-8 bytes; null
  /// for all of it ([adapterFor]).
  final int? toolLimit;

  /// Main's home and the folder its subscriptions' own are in, one of which
  /// holds the words of a long goal (S786; codex_goals.dart); null where the
  /// reader knows none: such a goal reads as its line has it.
  final String? home, logins;

  /// Codex takes a message into the running turn: no queue to rebuild.
  @override
  List<String> get queueHints => const [];

  /// A message that went in, your goal and a turn toward it among them, the
  /// agent's words, a turn's end, or one
  /// stopped short; and a call it makes, which ends the words of its
  /// progress note before it (S321; ChatTail.words), never a call's
  /// output.
  @override
  bool mayTellAnswer(String line) =>
      line.contains('"task_complete"') ||
      line.contains('"turn_aborted"') ||
      line.contains('"UserMessage"') ||
      line.contains('"thread_goal_updated"') ||
      line.contains('codex_internal_context') ||
      line.contains('"AgentMessage"') ||
      line.contains('"custom_tool_call"') ||
      line.contains('"function_call"');

  /// A message that went in, your goal among them (S534), the agent's words,
  /// or a command that writes to another agent ([mayWrite]).
  @override
  bool maySay(String line) =>
      line.contains('"UserMessage"') ||
      line.contains('"thread_goal_updated"') ||
      line.contains('"AgentMessage"') ||
      mayWrite(line);

  /// Its id, as its line writes it, or the time of a goal's line that
  /// carries none ([_idOf]), or of a call to a subagent ([_toSubagent]).
  @override
  String lineMarkOf(String itemId) {
    for (final prefix in const [_goalAt, _agentAt]) {
      if (itemId.startsWith(prefix)) return itemId.substring(prefix.length);
    }
    return itemId;
  }

  /// The id of the item a line of its goal's, [json], draws: its [payload]'s
  /// own, or for one with none, as Codex's events, its line's time.
  static String _idOf(
    Map<String, Object?> json,
    Map<dynamic, dynamic> payload,
  ) => stringOf(payload['id']) ?? '$_goalAt${json['timestamp']}';

  static const _goalAt = 'goal@';
  static const _agentAt = 'agent@';

  /// Its session's `session_meta` `cli_version`, the only line that names
  /// it, which a resume doesn't write again (S147's probe).
  @override
  VersionNamed? versionOf(String line) {
    if (!line.contains('"session_meta"')) return null;
    final json = jsonObject(line);
    final payload = json?['payload'];
    if (json?['type'] != 'session_meta' || payload is! Map) return null;
    final version = stringOf(payload['cli_version']);
    return version == null ? null : (version: version, at: jsonTimeOf(json));
  }

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    final payload = json?['payload'];
    if (json == null) return const Skipped();
    if ((ownFrom, json['ordinal']) case (
      final from?,
      final int at,
    ) when at < from) {
      return const Skipped();
    }
    if (payload is! Map) {
      return switch (json['type']) {
        'event_msg' || 'response_item' => passedOver(
          unread,
          UnreadIn.lineWithout,
          'payload',
        ),
        final type => passedOver(unread, UnreadIn.line, type, _linesLeftOut),
      };
    }
    final at = entryTime(json['timestamp']);
    return switch ((json['type'], payload['type'])) {
      ('event_msg', 'item_completed') => switch (payload['item']) {
        {'type': 'SubAgentActivity'} => _subagent(payload, at),
        final Map<dynamic, dynamic> item => _item(item, at),
        _ => passedOver(unread, UnreadIn.lineWithout, 'item'),
      },
      ('event_msg', 'sub_agent_activity') => _subagent(payload, at),
      ('event_msg', 'token_count') => _context(payload['info'], at),
      ('event_msg', 'turn_aborted') => TurnAborted(at: at),
      ('event_msg', 'thread_goal_updated') =>
        codexGoalSet(
              payload,
              id: _idOf(json, payload),
              at: at,
              home: home,
              logins: logins,
            ) ??
            const Skipped(),
      ('response_item', 'message') =>
        codexGoalNote(payload, id: _idOf(json, payload), at: at) ??
            const Skipped(),
      ('event_msg', 'thread_settings_applied') =>
        switch (payload['thread_settings']) {
          {
            'model': final String model,
            'reasoning_effort': final String effort,
          } =>
            RunsOnEntry(model: model, effort: effort),
          _ => const Skipped(),
        },
      ('event_msg', 'task_complete') => TurnFinished(
        at: at,
        duration: switch (payload['duration_ms']) {
          final int ms => Duration(milliseconds: ms),
          _ => null,
        },
        // A turn that failed ends so too (S146), why in its error.
        failure: codexFailureOf(payload['error'], at),
      ),
      ('response_item', 'custom_tool_call' || 'function_call') =>
        _toSubagent(payload, stamp: json['timestamp'], at: at) ??
            _call(payload, at),
      (
        'response_item',
        'custom_tool_call_output' || 'function_call_output',
      ) =>
        switch (payload['call_id']) {
          final String id => _outputOf(
            CallEnded(
              id,
              session: sessionOf(payload['output']),
              cell: runningCellOf(payload['output']),
              at: at,
            ),
            codexGoalMet(
              payload['output'],
              id: _idOf(json, payload),
              at: at,
            ),
          ),
          _ => const Skipped(),
        },
      ('response_item', 'agent_message') when ofSubagent => _asked(
        payload,
        id: _idOf(json, payload),
        at: at,
      ),
      ('event_msg', final type) => passedOver(
        unread,
        UnreadIn.event,
        type,
        _eventsLeftOut,
      ),
      ('response_item', final type) => passedOver(
        unread,
        UnreadIn.responseItem,
        type,
        _responsesLeftOut,
      ),
      (final type, _) => passedOver(unread, UnreadIn.line, type, _linesLeftOut),
    };
  }

  /// What [payload], in a subagent's own rollout, says its agent asked of it
  /// (S976; S975's probe, on Codex 0.180.0): a task, which starts its turn, or a
  /// message. Its header is plain, `Message Type: NEW_TASK`, and its words
  /// encrypted, which its line says; in plain text they're drawn. Nothing for
  /// what its own subagents answer.
  static TranscriptEntry _asked(
    Map<dynamic, dynamic> payload, {
    required String id,
    required DateTime at,
  }) {
    final parts = switch (payload['content']) {
      final List<Object?> parts => parts.whereType<Map>(),
      _ => const <Map>[],
    };
    final words = [
      for (final part in parts) ?stringOf(part['text']),
    ].join('\n');
    final header = _askedHeader.matchAsPrefix(words);
    if (header == null) return const Skipped();
    final text = words.substring(header.end).trim();
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.fromAgent,
        at: at,
        text: text,
        encrypted:
            text.isEmpty &&
                parts.any((part) => part['type'] == 'encrypted_content')
            ? true
            : null,
      ),
      typedIn: header[1] == 'NEW_TASK',
    );
  }

  static final _askedHeader = RegExp(
    r'Message Type: (NEW_TASK|MESSAGE)\n(?:.*\n)*?Payload:\n?',
  );

  /// A call's output, which ends it as [ended] says, and draws the goal it
  /// [met], if any.
  static TranscriptEntry _outputOf(CallEnded ended, ChatItem? met) =>
      met == null ? ended : ItemEntry(met, endsCall: ended);

  /// The context a `token_count` tells (SPEC §22): its last request's
  /// input tokens, cached ones included, against the model's window. The
  /// one after a compaction counts none, and tells nothing.
  static TranscriptEntry _context(Object? info, DateTime at) {
    final usage = usageOf(info);
    if (info is! Map || usage == null || usage.input <= 0) {
      return const Skipped();
    }
    final window = info['model_context_window'];
    return ContextEntry(
      ContextReading(
        tokens: usage.input,
        at: at,
        window: window is int && window > 0 ? window : null,
      ),
    );
  }

  /// What a `token_count`'s [info] tells of its last request's tokens
  /// (S357): its `last_token_usage`'s input, cached ones included, and its
  /// output; null for one that tells none.
  static RequestUsage? usageOf(Object? info) {
    if (info is! Map) return null;
    final usage = info['last_token_usage'];
    if (usage is! Map) return null;
    int count(String field) => switch (usage[field]) {
      final int count => count,
      _ => 0,
    };
    return (input: count('input_tokens'), output: count('output_tokens'));
  }

  TranscriptEntry _item(Map<dynamic, dynamic> item, DateTime at) {
    final id = item['id'];
    if (id is! String) {
      return passedOver(unread, UnreadIn.lineWithout, 'item.id');
    }
    if (item case {
      'type': 'UserMessage' || 'AgentMessage',
      'content': final List<Object?> parts,
    } when unread != null) {
      for (final part in parts) {
        if (part case {'type': final type?}) {
          passedOver(unread, UnreadIn.messagePart, type, _parts);
        }
      }
    }
    if (item['phase'] case final phase?) {
      passedOver(unread, UnreadIn.messagePhase, phase, _phases);
    }
    ChatItem drawn(ChatItemKind kind, {String? text, String? messageId}) =>
        chatItem(id: id, kind: kind, at: at, text: text, messageId: messageId);
    return switch (item['type']) {
      'UserMessage' => _userMessage(id, item['content'], at),
      // Its words between its steps, as Codex labels them, a progress note:
      // a line of the run, never its reply (L220; other-agents.md, part 3).
      // The final answer, and words with no label, are its reply.
      'AgentMessage' => switch (agentWords(_texts(item['content']))) {
        null => ItemEntry(drawn(ChatItemKind.quietEnd)),
        final text when item['phase'] == 'commentary' => ItemEntry(
          drawn(ChatItemKind.progressNote, text: text),
        ),
        final text => ItemEntry(
          drawn(ChatItemKind.assistantText, text: text, messageId: id),
        ),
      },
      // Empty when encrypted, which was every case so far.
      'Reasoning' => ItemEntry(
        drawn(
          ChatItemKind.thinking,
          text: [
            _texts(item['summary_text']),
            _texts(item['raw_content']),
          ].where((part) => part.isNotEmpty).join('\n'),
        ),
      ),
      'CommandExecution' => _commandExecution(id, item, at),
      'ContextCompaction' => ItemEntry(drawn(ChatItemKind.compaction)),
      'McpToolCall' => _mcpCall(id, item, at),
      'FileChange' => _fileChange(id, item, at),
      final String type => ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.toolCall,
          at: at,
          toolName: _calledOf(type, item),
          toolKind: codexToolKind(_calledOf(type, item)),
          toolAsCalled: _calledOf(type, item),
          toolCallId: id,
          toolSummary: _wordsOf(_calledOf(type, item), item),
        ),
      ),
      _ => const Skipped(),
    };
  }

  /// The tool an item of [type] stands for, as Codex's rollout names it
  /// (S424): an extension's item by its `kind`, as `web.search` (Codex
  /// 0.169's `ExtensionItem`, `<namespace>.<item kind>`), any other by its
  /// type, as `WebSearch`. Its line names it so too, as an `McpToolCall`'s
  /// names its tool (L396; other-agents.md, *A call's kind*).
  static String _calledOf(String type, Map<dynamic, dynamic> item) =>
      switch ((type, item['kind'])) {
        ('Extension', final String kind) => kind,
        _ => type,
      };

  /// The words of an item [called], as [_calledOf] names it, of a tool's
  /// whose words Codex's record holds (S424; shell.md, *A call leads with
  /// its kind's icon*): a web search's `query`, in its `WebSearch` item
  /// and an extension's `web.search` alike (Codex 0.169's `WebSearchItem`);
  /// none for any other.
  static String? _wordsOf(String called, Map<dynamic, dynamic> item) =>
      switch (called) {
        'WebSearch' || 'web.search' => switch (stringOf(item['query'])) {
          final query? when query.trim().isNotEmpty => oneLine(query),
          _ => null,
        },
        _ => null,
      };

  /// A message that went in, its parts [content]. Images Codex attached
  /// itself, as from a path pasted alone (S72, probe 17), are its
  /// `local_image` parts, each with its path, and a placeholder,
  /// `[Image #1]`, among its words: each image is drawn `[image]` after the
  /// words until the server finds it, its placeholder gone. Either went in,
  /// and starts its turn as a message does (S211; [ItemEntry.typedIn]).
  static TranscriptEntry _userMessage(String id, Object? content, DateTime at) {
    final paths = [
      if (content is List)
        for (final part in content.whereType<Map>())
          if (part['type'] == 'local_image') stringOf(part['path']),
    ];
    if (paths.isEmpty) {
      return messageEntry(id: id, at: at, text: _texts(content));
    }
    // Without what the server put ahead of it, never yours: the note of a
    // move (S650), or what its agent was owed, which draws its own line
    // (S782).
    final text = _texts(content).replaceAll(_placeholder, '');
    final words = sentWords(text, withImages: true).trim();
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.userText,
        at: at,
        text: withImageMarks(words, paths.length),
      ),
      after: [
        if (owedAheadIn(text, withImages: true).ahead case final ahead?)
          messageItem(id: '$id:joined', at: at, text: ahead),
      ],
      images: MessageImages(words: words, paths: paths),
      typedIn: true,
    );
  }

  /// Codex's placeholder for an image it attached, where it stood.
  static final _placeholder = RegExp(r'\[Image #\d+\] ?');

  TranscriptEntry _commandExecution(
    String id,
    Map<dynamic, dynamic> item,
    DateTime at,
  ) {
    final printed = '${item['aggregated_output'] ?? ''}';
    final output = toolText(printed, limit: toolLimit);
    final script = _command(item['command']);
    final wakes = wakesSetIn(printed);
    // The session of a command left running, which this record ends.
    final session = switch (item['process_id']) {
      null => null,
      final id => '$id',
    };
    // What the CLI printed, or of one cut, the lines the app reads of it,
    // wherever they stand (S615).
    final result = output.truncated
        ? cliAnswerOf(printed) ?? ''
        : output.text.trim();
    if (teamCallOf(script) case final call?) {
      // One line holds the call and what the CLI printed.
      return ItemEntry(
        chatItem(
          id: id,
          kind: call.kind,
          at: at,
          toolName: 'command',
          toolCallId: id,
          text: call.text,
          toName: call.toName,
          result: result,
          truncated: output.truncated,
          wholeLength: output.whole,
        ),
        endsSession: session,
        leaves: wakes,
      );
    }
    if (stateCallOf(script) case final call?) {
      // One line holds the call and what the CLI printed, as a team call's.
      return ItemEntry(
        chatItem(
          id: id,
          kind: call.kind,
          at: at,
          toolName: 'command',
          toolCallId: id,
          text: call.line,
          stateBlock: call.block,
          result: result,
          truncated: output.truncated,
          wholeLength: output.whole,
        ),
        endsSession: session,
        leaves: wakes,
      );
    }
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: 'command',
        toolKind: codexToolKind('CommandExecution'),
        toolAsCalled: 'CommandExecution',
        toolCallId: id,
        toolSummary: oneLine(script),
        toolSummaryCode: codexWordsAreCode('CommandExecution'),
        text: output.text,
        truncated: output.truncated,
        wholeLength: output.whole,
      ),
      endsSession: session,
      leaves: wakes,
    );
  }

  /// A call of an MCP server's tool (L220): named by its app, else its
  /// server, then the tool, as `probe · echo`, and what it works on, its
  /// first string argument, as Claude's MCP lines read theirs. One that
  /// names no tool reads as its item's type.
  static TranscriptEntry _mcpCall(
    String id,
    Map<dynamic, dynamic> item,
    DateTime at,
  ) {
    final tool = stringOf(item['tool']);
    final from = stringOf(item['appName']) ?? stringOf(item['server']);
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: switch ((from, tool)) {
          (final from?, final tool?) => '$from · $tool',
          (null, final tool?) => tool,
          _ => 'McpToolCall',
        },
        toolKind: codexToolKind('McpToolCall'),
        toolAsCalled: tool ?? 'McpToolCall',
        toolCallId: id,
        toolSummary: switch (item['arguments']) {
          final Map<dynamic, dynamic> arguments => firstStringOf(arguments),
          _ => null,
        },
      ),
    );
  }

  /// A patch Codex applied (L220): each file it changes a line of its own,
  /// as Claude's Edit draws one, by its path, its file marked as one
  /// (`toolFiles`; L272), in the order Codex names them; the first under
  /// the item's id, each after it under the id and its place, `<id>:2`.
  /// A file it moved names where it went (S369): its line reads "Moved
  /// a.txt to", its file the one its change's `move_path` names. What it
  /// wrote is never read. One that names no file reads as its item's type.
  /// Codex writes the item of a patch that went in alone: one whose lines
  /// it didn't find, or that you declined, writes none
  /// (docs/probes/s369-probe.md).
  static TranscriptEntry _fileChange(
    String id,
    Map<dynamic, dynamic> item,
    DateTime at,
  ) {
    ChatItem edit(String lineId, ({String path, String? movedTo})? change) {
      final file = change?.movedTo ?? change?.path;
      return chatItem(
        id: lineId,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: switch (change) {
          null => 'FileChange',
          (:final path, movedTo: _?) => 'Moved ${path.split('/').last} to',
          (path: _, movedTo: null) => 'Edit',
        },
        toolKind: codexToolKind('FileChange'),
        toolAsCalled: 'FileChange',
        toolCallId: lineId,
        toolSummary: file,
        toolFiles: file == null ? null : [file],
      );
    }

    final changes = fileChangesOf(item);
    if (changes.isEmpty) return ItemEntry(edit(id, null));
    return ItemEntry(
      edit(id, changes.first),
      after: [
        for (final (index, change) in changes.indexed.skip(1))
          edit('$id:${index + 1}', change),
      ],
    );
  }

  /// What came to a subagent, as [payload] tells it (S975;
  /// [codexSubagentActivity]): its start, the call that started it, by its
  /// thread, as that call's own line goes with its output; and its turn's
  /// end, no call of its agent's, a notice in the words of Grok's. A message
  /// it was sent, or its interrupt, is its agent's own call, which draws it
  /// ([_toSubagent]).
  TranscriptEntry _subagent(Map<dynamic, dynamic> payload, DateTime at) {
    final told = codexSubagentActivity(payload, at);
    if (told == null) {
      return passedOver(unread, UnreadIn.lineWithout, 'subagent activity');
    }
    return switch (told.step) {
      SubagentStep.started => ItemEntry(
        _subagentCall(
          id: told.thread,
          callId: told.id,
          tool: 'spawn_agent',
          name: told.name,
          at: at,
          ran: CallRun(id: told.thread),
        ),
        subagent: told,
      ),
      SubagentStep.completed => ItemEntry(
        chatItem(
          id: told.id,
          kind: ChatItemKind.notice,
          at: at,
          text: 'Background agent "${told.name}" completed',
        ),
        subagent: told,
      ),
      SubagentStep.interacted ||
      SubagentStep.interrupted => Skipped(subagent: told),
    };
  }

  /// The call [payload] makes to a subagent it started (S975): a task or a
  /// message it sends it, or its interrupt, by its short name, never the
  /// message, which is encrypted. Its line stands, drawn ended: its output
  /// comes at once and says nothing, and what it came to
  /// (`SubAgentActivity`) doesn't tell a task from a message. Null for any
  /// other call.
  static TranscriptEntry? _toSubagent(
    Map<dynamic, dynamic> payload, {
    required Object? stamp,
    required DateTime at,
  }) {
    final tool = stringOf(payload['name']);
    final callId = stringOf(payload['call_id']);
    if (callId == null ||
        tool == null ||
        !const {
          'followup_task',
          'send_message',
          'interrupt_agent',
        }.contains(tool)) {
      return null;
    }
    final name = _taskNameOf(payload);
    return name == null
        ? null
        : ItemEntry(
            _subagentCall(
              id: '$_agentAt$stamp',
              callId: callId,
              tool: tool,
              name: name,
              at: at,
            ),
          );
  }

  static ChatItem _subagentCall({
    required String id,
    required String callId,
    required String tool,
    required String name,
    required DateTime at,
    CallRun? ran,
  }) => chatItem(
    id: id,
    kind: ChatItemKind.toolCall,
    at: at,
    toolName: tool,
    toolKind: codexToolKind(tool),
    toolAsCalled: tool,
    toolCallId: callId,
    toolSummary: name,
    ran: ran,
  );

  /// The subagent [payload], a call of the agent's, starts or names, by its
  /// short name; null for a call that names none.
  static String? _taskNameOf(Map<dynamic, dynamic> payload) {
    final arguments = payload['arguments'];
    if (arguments is! String) return null;
    try {
      return switch (jsonDecode(arguments)) {
        {'task_name': final String name} when name.isNotEmpty => codexTaskName(
          name,
        ),
        {'target': final String name} when name.isNotEmpty => codexTaskName(
          name,
        ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// What [line], the record of a command it left running, tells of it (S976):
  /// the command itself, all it printed, and its end; null for any other line.
  static CommandRecord? commandRecordOf(String line) {
    final json = jsonObject(line);
    final payload = json?['payload'];
    if (payload is! Map) return null;
    final item = payload['item'];
    if (item is! Map || item['type'] != 'CommandExecution') return null;
    final exitCode = switch (item['exit_code']) {
      final int code => code,
      _ => null,
    };
    return (
      command: _command(item['command']),
      printed: '${item['aggregated_output'] ?? ''}',
      end: RunEnd(
        how: switch (item['status']) {
          'completed' || null when (exitCode ?? 0) == 0 => RunEnding.done,
          _ => RunEnding.failed,
        },
        at: entryTime(json?['timestamp']),
        exitCode: exitCode,
      ),
    );
  }

  /// The files a FileChange [item] changes, in the order Codex names
  /// them (L220, S130, S369): each by its path, its `changes` map's key,
  /// and where it moved it, its change's `move_path`, for one it moved.
  /// The patch's line and the chat's work both read them so (codexWork).
  static List<({String path, String? movedTo})> fileChangesOf(
    Map<dynamic, dynamic> item,
  ) => switch (item['changes']) {
    final Map<dynamic, dynamic> changes => [
      for (final MapEntry(:key, :value) in changes.entries)
        if (key case final String path)
          (
            path: path,
            movedTo: switch (value) {
              {'move_path': final String to} when to.isNotEmpty => to,
              _ => null,
            },
          ),
    ],
    _ => const [],
  };

  /// A call the model made: drawn running until its output line, while its
  /// CommandExecution item, which lands in between, carries the result; one
  /// whose output names a command it left running stands ended until that
  /// command's item lands (CallEnded.session; S321). A poll is no step
  /// ([ChatItem.noStep]; S58), and names the session it polls
  /// ([ItemEntry.pollsSession]), or, a `wait`, the cell
  /// ([ItemEntry.pollsCell]; S360); nor is a script that runs no command
  /// of its own, whose item, a file or a tool's argument, names the step
  /// once it lands (S336; chat.md, *One machine decides it*, 5).
  TranscriptEntry _call(Map<dynamic, dynamic> payload, DateTime at) {
    final callId = payload['call_id'];
    if (callId is! String) return const Skipped();
    final polls = pollsOnly(payload);
    final noStep = polls || namesNoCommand(payload);
    return ItemEntry(
      chatItem(
        id: callId,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: stringOf(payload['name']),
        toolKind: codexToolKind(stringOf(payload['name'])),
        toolAsCalled: stringOf(payload['name']),
        toolCallId: callId,
        toolSummary: oneLine(callSummary(payload)),
        toolSummaryCode: codexWordsAreCode(stringOf(payload['name'])),
        running: true,
        noStep: noStep ? true : null,
      ),
      transient: true,
      pollsSession: polls ? polledSession(payload) : null,
      pollsCell: payload['name'] == 'wait' ? polledCell(payload) : null,
    );
  }

  /// The cell [payload], a `wait`, polls: its `cell_id` (S360's probes on
  /// Codex 0.169); null when it names none.
  static String? polledCell(Map<dynamic, dynamic> payload) {
    final arguments = payload['arguments'] ?? payload['input'];
    if (arguments is! String) return null;
    try {
      return switch (jsonDecode(arguments)) {
        {'cell_id': final String cell} => cell,
        {'cell_id': final int cell} => '$cell',
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// The cell a call's [output] says still runs, as Codex's code mode
  /// starts an `exec` or a `wait` output whose script runs on past its
  /// yield, `Script running with cell ID <n>`, read from its first part
  /// alone, never from what the script printed after it (S360's probes on
  /// Codex 0.169); null for one that says its script ended, as `Script
  /// completed`, and any other.
  static String? runningCellOf(Object? output) {
    final first = switch (output) {
      final String text => text,
      [final String text, ...] => text,
      [{'text': final String text}, ...] => text,
      _ => null,
    };
    return first == null ? null : _cellRunning.matchAsPrefix(first)?[1];
  }

  static final _cellRunning = RegExp(r'Script running with cell ID (\S+)');

  /// The session [payload], a poll ([pollsOnly]), writes to: its
  /// `session_id`, as write_stdin's arguments give it, or as an `exec`
  /// script passes it, `{session_id: 9292, …}`; null when it names none.
  static String? polledSession(Map<dynamic, dynamic> payload) =>
      _polled.firstMatch('${payload['input'] ?? payload['arguments']}')?[1];
  static final _polled = RegExp(r'''session_id["']?\s*:\s*["']?(\d+)''');

  /// What [payload], a call, shows: the command it runs ([_execCommand]),
  /// the short name of the subagent it starts (S975), else its input.
  static String callSummary(Map<dynamic, dynamic> payload) =>
      _execCommand(payload) ??
      (payload['name'] == 'spawn_agent' ? _taskNameOf(payload) : null) ??
      switch (payload['input'] ?? payload['arguments']) {
        final String input => input,
        _ => '',
      };

  /// The session a call's [output] names, as `exec` prints the one a
  /// command given a short yield runs on (S58's probes): left running, or
  /// waited on with write_stdin, which prints it after the command's
  /// CommandExecution; null when it names none.
  static String? sessionOf(Object? output) =>
      _session.firstMatch('$output')?[1];

  static final _session = RegExp(r'"session_id"\s*:\s*"?(\d+)');

  /// Whether [payload], a call, is an `exec` script that names no command
  /// of its own (S336; chat.md, *One machine decides it*, 5): one that
  /// searches its tools or calls one, or applies a patch, or builds its
  /// command, whose source the line never shows. A poll is one of its own
  /// ([pollsOnly]).
  static bool namesNoCommand(Map<dynamic, dynamic> payload) =>
      payload['name'] == 'exec' &&
      !pollsOnly(payload) &&
      _execCommand(payload) == null;

  /// Whether [payload], a call, only polls a command already running (S58):
  /// a write_stdin call, or an `exec` script that calls write_stdin and no
  /// exec_command; or a cell still running, a `wait` (S360), whose output
  /// is its exec call's.
  static bool pollsOnly(Map<dynamic, dynamic> payload) {
    final input = payload['input'] ?? payload['arguments'];
    return switch (payload['name']) {
      'write_stdin' || 'wait' => true,
      'exec' =>
        input is String &&
            input.contains('write_stdin') &&
            !input.contains('exec_command'),
      _ => false,
    };
  }

  /// The command [payload], an exec call, runs: its script's first `cmd`,
  /// in double or single quotes or backticks (Codex 0.167's `exec` tool
  /// takes a script that calls exec_command), else its arguments' command;
  /// null for a call that runs none, or whose command the script builds,
  /// as through a variable.
  static String? _execCommand(Map<dynamic, dynamic> payload) {
    final input = payload['input'] ?? payload['arguments'];
    if (input is! String) return null;
    if (_cmd.firstMatch(input) case final cmd?) {
      final text = cmd[1] ?? cmd[2] ?? cmd[3]!;
      // A template that fills itself in names no command of its own.
      if (cmd[3] != null && text.contains(r'${')) return null;
      return _unescaped(text);
    }
    try {
      final arguments = jsonDecode(input);
      if (arguments is Map) {
        final command = arguments['cmd'] ?? arguments['command'];
        if (command != null) return _command(command);
      }
    } on FormatException {
      // Not JSON: a script whose command, if any, it builds.
    }
    return null;
  }

  static final _cmd = RegExp(
    r"""cmd:\s*(?:"((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)'|`((?:[^`\\]|\\.)*)`)""",
    dotAll: true,
  );

  /// [text], a script's string, with its escapes read.
  static String _unescaped(String text) => text.replaceAllMapped(
    RegExp(r'\\(u[0-9a-fA-F]{4}|.)', dotAll: true),
    (escape) => switch (escape[1]!) {
      'n' => '\n',
      't' => '\t',
      'r' => '\r',
      final unicode when unicode.length == 5 => String.fromCharCode(
        int.parse(unicode.substring(1), radix: 16),
      ),
      final other => other,
    },
  );

  /// A command line from Codex's argv, without its `bash -lc` wrapper.
  static String _command(Object? command) => switch (command) {
    final String text => text,
    [_, '-lc' || '-c', final String script] => script,
    final List<Object?> argv => argv.join(' '),
    _ => '',
  };

  static String _texts(Object? content) => switch (content) {
    final String text => text,
    final List<Object?> parts => [
      for (final part in parts)
        if (part is String) part else if (part is Map) ?stringOf(part['text']),
    ].where((part) => part.isNotEmpty).join('\n'),
    _ => '',
  };
}
