import 'dart:io';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'answered.dart';
import 'entry.dart';
import 'pager.dart';

/// What the rail shows of a chat, read from its transcripts' end (SPEC
/// §12.3).
final class TranscriptSummary {
  /// The agent's latest title.
  String? title;

  /// The latest message, yours or the agent's.
  ChatItem? latestMessage;

  /// When the newest transcript was last written.
  DateTime? latestLineAt;

  /// When the newest item was written, whatever it draws (S152): a turn
  /// under way, after the newest turn's end.
  DateTime? latestItemAt;

  /// The call still running at the end, if its turn has not finished.
  ChatItem? runningCall;

  /// The agent's context at the end (SPEC §22): the newest reading's, or
  /// what a compaction after it left, none when it doesn't tell; and when.
  int? contextTokens;
  DateTime? contextAt;

  /// Whether the newest reading or compaction was read.
  bool contextRead = false;

  /// The model the newest reading names (Claude's), and the window it
  /// gives (Codex's).
  String? contextModel;
  int? contextWindow;

  /// When the newest turn ended.
  DateTime? lastTurnEndedAt;

  /// When the agent last answered you (S82; AnsweredReader): the end of
  /// the latest turn that holds a message of yours with its words after
  /// it, of those that ended after the turns read before.
  DateTime? answeredAt;

  /// The end of the newest turn, once every turn after the turns read
  /// before was read for whether it answered you (S82): the answer found,
  /// those turns reached, or the files read to their start. Null while
  /// the bytes it reads ran out first, or for no turn end.
  DateTime? answersReadTo;

  void _read(ContextReading reading) {
    if (!contextRead) {
      contextTokens = reading.tokens;
      contextAt = reading.at;
      contextRead = true;
    }
    contextModel ??= reading.model;
    contextWindow ??= reading.window;
  }
}

/// Reads [files], newest last, backwards from their end until it has a
/// title and a message, knows what runs, the context, the newest turn's
/// end and when the agent last answered you, or has read [maxScan] bytes.
/// The answer is sought in the turns that ended after [answersReadTo], the
/// end of the latest turn read before, as the chat's row keeps it (S82).
///
/// The running call is the newest call with no result since the turn's
/// last end, whatever ended after it, but one that runs no command (S58).
/// Every byte read counts against [maxScan], growing windows included: a
/// line that doesn't fit in what's left reads as too large, without its
/// text.
Future<TranscriptSummary> summarize(
  List<TranscriptFile> files,
  TranscriptAdapter adapter, {
  int maxScan = 4 * 1024 * 1024,
  DateTime? answersReadTo,
}) async {
  final summary = TranscriptSummary();
  final ended = <String>{};
  final budget = ReadBudget(maxScan);
  final answered = AnsweredReader(readTo: answersReadTo);
  var turnEnded = false;
  bool known() =>
      summary.title != null &&
      summary.latestMessage != null &&
      (summary.runningCall != null || turnEnded) &&
      summary.contextRead &&
      (summary.contextModel != null || summary.contextWindow != null) &&
      summary.lastTurnEndedAt != null &&
      answered.done;
  // Every turn after those read before was read: the newest's end marks
  // them.
  TranscriptSummary read() {
    if (answered.done || !budget.spent) {
      summary.answersReadTo = summary.lastTurnEndedAt;
    }
    return summary;
  }

  for (final file in files.reversed) {
    if (budget.spent) break;
    final source = File(file.path);
    if (!await source.exists()) continue;
    summary.latestLineAt ??= (await source.lastModified()).toUtc();
    final raf = await source.open();
    try {
      final end = await lastLineEnd(raf, await raf.length(), budget: budget);
      await for (final line in linesBefore(raf, end, budget: budget)) {
        final text = line.text;
        if (text == null) continue;
        final entry = adapter.parse(text);
        answered.take(entry);
        summary.answeredAt = answered.answeredAt;
        switch (entry) {
          case TitleEntry(:final title):
            summary.title ??= title;
          case TurnFinished(:final at):
            turnEnded = true;
            summary.lastTurnEndedAt ??= at;
          case ContextEntry(:final reading):
            summary._read(reading);
          case CallEnded(:final callId):
            ended.add(callId);
          case ItemEntry(:final item, :final context, :final runsNoCommand):
            summary.latestItemAt ??= item.at;
            if (item.kind == ChatItemKind.compaction && !summary.contextRead) {
              summary.contextTokens = item.contextAfter;
              summary.contextAt = item.at;
              summary.contextRead = true;
            }
            if (context != null) summary._read(context);
            switch (item.kind) {
              // A thread's message is its thread's (S94).
              case ChatItemKind.userText || ChatItemKind.assistantText
                  when !item.queued && file.takes(line.offset, entry):
                summary.latestMessage ??= item;
              case ChatItemKind.toolResult when item.toolCallId != null:
                ended.add(item.toolCallId!);
              case ChatItemKind.toolCall
                  when item.running &&
                      !runsNoCommand &&
                      !turnEnded &&
                      summary.runningCall == null &&
                      !ended.contains(item.toolCallId):
                summary.runningCall = item;
              default:
            }
          default:
        }
        if (known()) return read();
      }
    } finally {
      await raf.close();
    }
    // Only the newest transcript can still be running a call.
    turnEnded = true;
    answered.transcriptStart();
  }
  return read();
}

/// When the session of [files], newest last, began (S95): the first time
/// the newest tells, the `timestamp` Claude's and Codex's lines both carry,
/// a line the chat doesn't show included, as Codex's session metadata;
/// read from its start, no more than [maxScan] bytes; null for none.
Future<DateTime?> sessionStart(
  List<TranscriptFile> files, {
  int maxScan = 256 * 1024,
}) async {
  if (files.isEmpty) return null;
  final source = File(files.last.path);
  if (!await source.exists()) return null;
  final raf = await source.open();
  try {
    await for (final line in linesFrom(
      raf,
      0,
      budget: ReadBudget(maxScan),
    )) {
      final text = line.text;
      if (text == null) continue;
      if (jsonObject(text)?['timestamp'] case final String timestamp) {
        if (DateTime.tryParse(timestamp) case final at?) return at.toUtc();
      }
    }
  } finally {
    await raf.close();
  }
  return null;
}
