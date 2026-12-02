import '../agents/effort_slugs.dart';
import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart' show VersionNamed;
import '../transcripts/state_calls.dart';
import '../transcripts/team_calls.dart';

/// Cursor's transcript lines (S187; SPEC §9.4): the lines its reader
/// follows its store into (`cursor/transcript_lines.mjs`), each one JSON
/// object by its id, a step that grew given again by its id, as it is
/// now.
///
/// - `title` is the chat's title, and `runsOn` the model it last ran on,
///   when its slug names its effort too ([EffortSlugs.split]).
/// - `userText` is what went in, and starts its turn.
/// - `assistantText` is the agent's words, and `thinking` its thought,
///   when it says one.
/// - `toolCall` is a tool it called, its shell's by the command it ran, as
///   Codex's commands read, Ruddr's own calls as their lines, running
///   until the `toolResult` that follows, its result, which ends it as
///   Claude's results end theirs (S255).
/// - `turnEnded` is a turn's end; its `failure`, `login`, a launch's that
///   found Cursor logged out. Its stop's names its `model` and its
///   `tokens`, summed over its model's calls (S187's probe, 2026-11-27),
///   which tell no context: none reads them as one.
/// - `compacted` is a summary, as its hook tells it starting.
///
/// Its launch and its hooks write lines of their own (`hooks/cursor/
/// launch.sh`, `on-event.sh`): the model a launch runs on, before Cursor
/// starts; and, which its reader puts in where their times fall among the
/// store's, each turn's `runsOn` and its `turnEnded` at its stop, which
/// the store tells only once a later turn follows, and each summary.
///
/// A command you ran in Cursor's own shell reads as none.
final class CursorAdapter implements TranscriptAdapter {
  const CursorAdapter();

  /// Cursor takes a message into the running turn: no queue to rebuild.
  @override
  List<String> get queueHints => const [];

  /// A message that went in, the agent's words, or a turn's end.
  @override
  bool mayTellAnswer(String line) =>
      line.contains('"userText"') ||
      line.contains('"assistantText"') ||
      line.contains('"turnEnded"');

  /// Its id, as its line writes it.
  @override
  String lineMarkOf(String itemId) => itemId;

  /// No line names Cursor's version: its terminal's label does (S147).
  @override
  VersionNamed? versionOf(String line) => null;

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    final id = stringOf(json?['id']);
    if (json == null || id == null) return const Skipped();
    final at = entryTime(json['at']);
    return switch (json['type']) {
      'title' => switch (stringOf(json['title'])?.trim()) {
        final title? when title.isNotEmpty => TitleEntry(title),
        _ => const Skipped(),
      },
      // Its store names the model alone, its effort none (S186's probe):
      // only a slug that names both tells what it runs on.
      'runsOn' => switch (EffortSlugs.split(stringOf(json['model']) ?? '')) {
        (:final model, effort: final effort?) => RunsOnEntry(
          model: model,
          effort: effort,
        ),
        _ => const Skipped(),
      },
      'userText' => messageEntry(
        id: id,
        at: at,
        text: stringOf(json['text']) ?? '',
      ),
      'assistantText' => switch (stringOf(json['text']) ?? '') {
        final text when text.trim().isEmpty || isQuietEnd(text) =>
          const Skipped(),
        final text => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.assistantText,
            at: at,
            text: text,
            messageId: id,
          ),
        ),
      },
      'thinking' => switch (stringOf(json['text']) ?? '') {
        final text when text.trim().isEmpty => const Skipped(),
        final text => ItemEntry(
          chatItem(id: id, kind: ChatItemKind.thinking, at: at, text: text),
        ),
      },
      'toolCall' => _call(id, json, at),
      'toolResult' => switch (stringOf(json['callId'])) {
        final callId? => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.toolResult,
            at: at,
            toolCallId: callId,
          ),
        ),
        _ => const Skipped(),
      },
      // A summary, as its hook tells it starting (`preCompact`): its chat's
      // store keeps nothing of it.
      'compacted' => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.compaction, at: at),
      ),
      // A launch that found Cursor logged out ends its turn on the login
      // (`hooks/cursor/launch.sh`), as Claude's and Codex's transcripts
      // tell theirs (S146).
      'turnEnded' => TurnFinished(
        at: at,
        failure: json['failure'] == 'login'
            ? TurnFailure(at: at, cause: InterruptionCause.login)
            : null,
      ),
      _ => const Skipped(),
    };
  }

  /// A tool it called: its shell's as the command it ran, Ruddr's own
  /// calls as their lines, as Codex's commands read (CodexAdapter); any
  /// other by its tool, `readToolCall` as `read`, and the first text its
  /// arguments hold. A call runs until its result.
  static TranscriptEntry _call(
    String id,
    Map<String, Object?> json,
    DateTime at,
  ) {
    final callId = stringOf(json['callId']) ?? id;
    final tool = stringOf(json['tool']) ?? 'tool';
    final args = switch (json['args']) {
      final Map<dynamic, dynamic> args => args,
      _ => const <dynamic, dynamic>{},
    };
    if (tool == 'shellToolCall') {
      final script = stringOf(args['command']) ?? '';
      if (teamCallOf(script) case final call?) {
        return ItemEntry(
          chatItem(
            id: id,
            kind: call.kind,
            at: at,
            toolName: 'command',
            toolCallId: callId,
            text: call.text,
            toName: call.toName,
          ),
        );
      }
      if (stateCallOf(script) case final call?) {
        return ItemEntry(
          chatItem(
            id: id,
            kind: call.kind,
            at: at,
            toolName: 'command',
            toolCallId: callId,
            text: call.line,
            stateBlock: call.block,
          ),
        );
      }
      return ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.toolCall,
          at: at,
          toolName: 'command',
          toolCallId: callId,
          toolSummary: oneLine(script),
          running: true,
        ),
      );
    }
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: tool.endsWith('ToolCall')
            ? tool.substring(0, tool.length - 'ToolCall'.length)
            : tool,
        toolCallId: callId,
        toolSummary: firstStringOf(args),
        running: true,
      ),
    );
  }
}
