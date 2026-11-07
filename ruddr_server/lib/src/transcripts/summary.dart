import 'dart:io';

import '../generated/protocol.dart';
import 'adapter.dart';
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

  /// The call still running at the end, if its turn has not finished.
  ChatItem? runningCall;
}

/// Reads [files], newest last, backwards from their end until it has a
/// title and a message and knows what runs, or has read [maxScan] bytes.
///
/// The running call is the newest call with no result since the turn's
/// last end, whatever ended after it. Every byte read counts against
/// [maxScan], growing windows included: a line that doesn't fit in what's
/// left reads as too large, without its text.
Future<TranscriptSummary> summarize(
  List<TranscriptFile> files,
  TranscriptAdapter adapter, {
  int maxScan = 4 * 1024 * 1024,
}) async {
  final summary = TranscriptSummary();
  final ended = <String>{};
  final budget = ReadBudget(maxScan);
  var turnEnded = false;
  bool known() =>
      summary.title != null &&
      summary.latestMessage != null &&
      (summary.runningCall != null || turnEnded);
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
        switch (adapter.parse(text)) {
          case TitleEntry(:final title):
            summary.title ??= title;
          case TurnFinished():
            turnEnded = true;
          case CallEnded(:final callId):
            ended.add(callId);
          case ItemEntry(:final item):
            switch (item.kind) {
              case ChatItemKind.userText || ChatItemKind.assistantText
                  when !item.queued:
                summary.latestMessage ??= item;
              case ChatItemKind.toolResult when item.toolCallId != null:
                ended.add(item.toolCallId!);
              case ChatItemKind.toolCall
                  when item.running &&
                      !turnEnded &&
                      summary.runningCall == null &&
                      !ended.contains(item.toolCallId):
                summary.runningCall = item;
              default:
            }
          default:
        }
        if (known()) return summary;
      }
    } finally {
      await raf.close();
    }
    // Only the newest transcript can still be running a call.
    turnEnded = true;
  }
  return summary;
}
