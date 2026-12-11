import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart' show VersionNamed;
import '../transcripts/state_calls.dart';
import '../transcripts/team_calls.dart';
import 'grok_reads.dart' show grokWrites;

/// Grok's transcript (S317; SPEC §9.4), the one the server writes as it
/// follows its session's store ([GrokMirror]; grok/p2 B), a line each, by
/// its id, a step that grew given again by its id, as it is now:
///
/// - the reader's lines (`grok/transcript_lines.mjs`), each by its `type`:
///   `title`, its session's title; `userText`, what went in, as any
///   agent's message; `notice`, a message Grok wrote itself, never yours
///   (S429), a notice worded by its kind, each beginning its own turn;
///   `assistantText`, its words, a progress note
///   when a later call of its turn follows them (`note`), a line of the run
///   (other-agents.md, part 3), else its turn's reply; `thinking`, its
///   thought, when it says one; `toolCall`, a call of a tool's, its
///   shell's by its command, Ruddr's own calls as their lines, any other
///   by its tool and what it names, the file it names, its `path`,
///   leading its line (L277). Its store writes a call once it ended, so a
///   call is drawn ended as it comes; its result the reader leaves out, as
///   the contract asks for words, notes and calls. What its session runs
///   on, `runsOn`, tells the context window it runs with from there, its
///   model's `context` setting, `272k` for 272,000 tokens, none where it
///   names none (S348; [WindowEntry]); its turns' ends read as none;
/// - the server's own lines (`grok`), from its session's files at each
///   rest: `turn`, its turn's end; `context`, its context at a turn's end
///   where its `usage.json` tells it, with the model it ran on;
///   `compaction`, a compaction its session lists, which marks no
///   trigger; `runs_on`, what its session runs on from there, a pick's
///   too; `stop`, its turn stopped by what its `cause` names, `login`, its
///   login refused, as hc's sign-in block tells it.
///
/// Nothing names its version: its terminal's label does (S147).
final class GrokAdapter implements TranscriptAdapter {
  const GrokAdapter();

  /// It takes a message into the running turn: no queue to rebuild.
  @override
  List<String> get queueHints => const [];

  /// What went in, yours or Grok's own, its words, or its turn's end.
  @override
  bool mayTellAnswer(String line) =>
      line.contains('"userText"') ||
      line.contains('"notice"') ||
      line.contains('"assistantText"') ||
      line.contains('"grok":"turn"');

  /// Its id, as its line writes it.
  @override
  String lineMarkOf(String itemId) => itemId;

  @override
  VersionNamed? versionOf(String line) => null;

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    if (json == null) return const Skipped();
    return switch (json['grok']) {
      final String kind => _rested(kind, json),
      _ => _read(json),
    };
  }

  /// A line of its reader's, from its session's store.
  static TranscriptEntry _read(Map<String, Object?> json) {
    final id = stringOf(json['id']);
    if (id == null) return const Skipped();
    final at = entryTime(json['at']);
    final text = stringOf(json['text']) ?? '';
    return switch (json['type']) {
      'title' => switch (stringOf(json['title'])?.trim()) {
        final title? when title.isNotEmpty => TitleEntry(title),
        _ => const Skipped(),
      },
      'userText' => messageEntry(id: id, at: at, text: text),
      'notice' => _notice(id, at, json),
      'assistantText' when text.trim().isEmpty || isQuietEnd(text) =>
        const Skipped(),
      'assistantText' when json['note'] == true => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.progressNote, at: at, text: text),
      ),
      'assistantText' => ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.assistantText,
          at: at,
          text: text,
          messageId: id,
        ),
      ),
      'thinking' when text.trim().isNotEmpty => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.thinking, at: at, text: text),
      ),
      'toolCall' => ItemEntry(_call(id, json, at)),
      'runsOn' => WindowEntry(_windowOf(json['context'])),
      _ => const Skipped(),
    };
  }

  /// A message Grok wrote itself (S429), never yours: a notice, which
  /// begins a turn of its own, as Claude's notice does, tied to its task's
  /// call where its reader names one, and worded by its kind
  /// ([_noticeText]).
  static TranscriptEntry _notice(
    String id,
    DateTime at,
    Map<String, Object?> json,
  ) => ItemEntry(
    chatItem(
      id: id,
      kind: ChatItemKind.notice,
      at: at,
      text: _noticeText(json),
      toolCallId: stringOf(json['call']),
    ),
    startsTurn: true,
  );

  /// What a message Grok wrote itself reads, as its reader's line, [json],
  /// tells its kind, named by its task's title where it gives one: a
  /// background task's end as Claude's line for the same end reads
  /// ([_endedText]); a match of a command's output as Claude's monitor
  /// event, `Monitor event: "…"`; a worker's message, or one that needs
  /// you, and another agent's of its project, by the reason its task
  /// gives; its goal's and its plan's own next steps by theirs; and any
  /// other as Claude's plain notice reads, `A background task ended`.
  static String _noticeText(Map<String, Object?> json) {
    final title = switch (stringOf(json['title'])?.trim()) {
      final title? when title.isNotEmpty => title,
      _ => null,
    };
    String named(String what, String how) =>
        title == null ? '$what $how' : '$what "$title" $how';
    return switch (json) {
      {'ended': final Map<String, Object?> ended} => _endedText(ended, title),
      {'event': true} =>
        title == null ? 'Monitor event' : 'Monitor event: "$title"',
      {'taskReason': 'worker_message'} => named(
        'Background agent',
        'sent a message',
      ),
      {'taskReason': 'worker_needs_attention'} => named(
        'Background agent',
        'needs you',
      ),
      {'taskReason': 'project_session_message'} =>
        'Another agent of the project sent a message',
      {'reason': 'GOAL_CONTINUATION'} => 'Grok goes on toward its goal',
      {'reason': 'PLAN_EXECUTION'} => 'Grok carries out its plan',
      _ => 'A background task ended',
    };
  }

  /// What a background task's end reads, its task [title]'s, as [ended],
  /// its reader's line's, tells it: a command's as Claude's reads,
  /// `Background command "…" completed (exit code 0)` or `… failed with
  /// exit code 1`, `completed` or `failed` alone by its status where no
  /// exit code is told, and `was stopped`; a subagent's `Background agent
  /// "…" completed` or `failed`.
  static String _endedText(Map<String, Object?> ended, String? title) {
    final status = stringOf(ended['status']);
    final code = ended['exitCode'];
    final (what, how) = switch (stringOf(ended['kind'])) {
      'subagent' => (
        'Background agent',
        status == 'success' ? 'completed' : 'failed',
      ),
      final kind => (
        kind == 'shell' ? 'Background command' : 'Background task',
        switch ((code, status)) {
          (0, _) => 'completed (exit code 0)',
          (final int code, _) => 'failed with exit code $code',
          (_, 'success' || 'completed') => 'completed',
          (_, 'aborted') => 'was stopped',
          (_, 'error') => 'failed',
          _ => 'ended',
        },
      ),
    };
    return title == null || title.trim().isEmpty
        ? '$what $how'
        : '$what "${title.trim()}" $how';
  }

  /// The window, in tokens, [context] names, as Grok's `context` setting
  /// writes it: thousands, `272k`, or millions, `1m`, of them (S348's
  /// probe: `gpt-6-luna[context=272k]`, whose model cache gives 272,000);
  /// null for none, or one past what any model takes.
  static int? _windowOf(Object? context) => switch (_window.firstMatch(
    '${context ?? ''}',
  )) {
    final match? => int.parse(match[1]!) * (match[2] == 'k' ? 1000 : 1000000),
    null => null,
  };

  /// A window as Grok's `context` setting writes it, of nine digits at
  /// most.
  static final _window = RegExp(r'^([1-9][0-9]{0,8})([km])$');

  /// A line of the server's own, from its session's files at a rest.
  static TranscriptEntry _rested(String kind, Map<String, Object?> json) {
    final at = switch (stringOf(json['at'])) {
      final at? => DateTime.tryParse(at)?.toUtc(),
      null => null,
    };
    if (at == null) return const Skipped();
    return switch ((kind, stringOf(json['id']))) {
      ('turn', _) => TurnFinished(at: at),
      ('context', _) => switch (json['tokens']) {
        final int tokens when tokens > 0 => ContextEntry(
          ContextReading(
            tokens: tokens,
            at: at,
            model: stringOf(json['model']),
          ),
        ),
        _ => const Skipped(),
      },
      ('compaction', final id?) => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.compaction, at: at),
      ),
      ('stop', _?) => switch (json['cause']) {
        'login' => TurnFinished(
          at: at,
          failure: TurnFailure(at: at, cause: InterruptionCause.login),
        ),
        _ => const Skipped(),
      },
      ('runs_on', _) => switch ((json['model'], json['effort'])) {
        (final String model, final String effort) => RunsOnEntry(
          model: model,
          effort: effort,
        ),
        _ => const Skipped(),
      },
      _ => const Skipped(),
    };
  }

  /// A call's line, [json]: its tool, as Grok names it, its arguments, and
  /// the file its `path` names, trimmed, null for none (L277; S387's work
  /// reads them too). A search's `path` is where it looked, never its file
  /// (L388): a search has none.
  static ({String tool, Map<dynamic, dynamic> args, String? file}) callOf(
    Map<String, Object?> json,
  ) {
    final args = switch (json['args']) {
      final Map<dynamic, dynamic> args => args,
      _ => const <dynamic, dynamic>{},
    };
    final tool = stringOf(json['tool']) ?? 'tool';
    return (
      tool: tool,
      args: args,
      file: switch (stringOf(args['path'])?.trim()) {
        final path? when path.isNotEmpty && !_searches(tool) => path,
        _ => null,
      },
    );
  }

  /// Whether [tool] is a search's ([grokToolKind]), whose `path` names the
  /// folder it looked in.
  static bool _searches(String tool) => grokToolKind(tool) == ToolKind.search;

  /// A tool it called: its shell's (`shellToolCall`) by the command it
  /// ran, Ruddr's own calls as their lines, as Codex's commands read; any
  /// other by its tool, `readToolCall` as `read`, and its words: a search's
  /// query, `grepToolCall`'s `pattern` and `globToolCall`'s `globPattern`,
  /// as Claude's Grep and Glob read (L388); else the file its `path` names
  /// (L277), or the first text its arguments hold.
  /// Drawn ended: its store writes a call once it ended.
  static ChatItem _call(String id, Map<String, Object?> json, DateTime at) {
    final (:tool, :args, :file) = callOf(json);
    if (tool == 'shellToolCall') {
      final command = stringOf(args['command']) ?? '';
      if (teamCallOf(command) case final team?) {
        return chatItem(
          id: id,
          kind: team.kind,
          at: at,
          toolName: 'command',
          toolCallId: id,
          text: team.text,
          toName: team.toName,
        );
      }
      if (stateCallOf(command) case final state?) {
        return chatItem(
          id: id,
          kind: state.kind,
          at: at,
          toolName: 'command',
          toolCallId: id,
          text: state.line,
          stateBlock: state.block,
        );
      }
      return chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: 'command',
        toolKind: grokToolKind(tool),
        toolAsCalled: tool,
        toolCallId: id,
        toolSummary: oneLine(command),
      );
    }
    return chatItem(
      id: id,
      kind: ChatItemKind.toolCall,
      at: at,
      toolName: tool.endsWith('ToolCall')
          ? tool.substring(0, tool.length - 'ToolCall'.length)
          : tool,
      toolKind: grokToolKind(tool),
      toolAsCalled: tool,
      toolCallId: id,
      toolSummary: switch (tool) {
        'grepToolCall' => stringOf(args['pattern']),
        'globToolCall' => stringOf(args['globPattern']),
        _ => file ?? firstStringOf(args),
      },
      toolFiles: file == null ? null : [file],
    );
  }
}

/// A Grok call's kind, by its tool as its reader's line names it, as
/// Grok's cell of the contract's row names it (S424; other-agents.md, *A
/// call's kind*): Run `shellToolCall`; Read `readToolCall`; Edit each call
/// that writes a file ([grokWrites]), `editToolCall` and `deleteToolCall`;
/// Search `grepToolCall`, for words in files, and `globToolCall`, for
/// files by name (S424's probe on Grok 2.0.15). Any other is Other, by its
/// name, `McpToolCall` and `getMcpToolsToolCall` among them.
ToolKind grokToolKind(String tool) => switch (tool) {
  'shellToolCall' => ToolKind.run,
  'readToolCall' => ToolKind.read,
  _ when grokWrites.contains(tool) => ToolKind.edit,
  'grepToolCall' || 'globToolCall' => ToolKind.search,
  _ => ToolKind.other,
};
