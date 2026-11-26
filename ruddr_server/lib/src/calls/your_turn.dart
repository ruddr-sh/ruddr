import 'dart:io';

import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/file_tail.dart';
import '../transcripts/pager.dart';

/// Whether the turn that ended at [end] in [files], newest last, was yours
/// (S51's calls; quiet.md, Whose turn it is): one you started, or wrote
/// into while it worked. Its lines are those after the turn end before it;
/// a message of yours among them, as the agent took it or as its queue took
/// it while it worked, makes it yours. Another agent's message, hc's notes,
/// a job's notification and your notes the server typed in aren't yours.
///
/// Reads backwards from the end, at most [maxScan] bytes, across the
/// transcripts; false when it doesn't find that end.
Future<bool> yourTurnEndingAt(
  List<TranscriptFile> files,
  TranscriptAdapter adapter,
  DateTime end, {
  int maxScan = 4 * 1024 * 1024,
}) async {
  final budget = ReadBudget(maxScan);
  var inTurn = false;
  for (final file in files.reversed) {
    if (budget.spent) break;
    final source = File(file.path);
    if (!await source.exists()) continue;
    final raf = await source.open();
    try {
      final last = await FileTail.wholeToOf(file.path, budget: budget) ?? 0;
      await for (final line in linesBefore(raf, last, budget: budget)) {
        final text = line.text;
        if (text == null) continue;
        switch (adapter.parse(text)) {
          // The end before it starts it; one after it is a newer turn's.
          case TurnFinished(:final at):
            if (inTurn) return false;
            if (!at.isAfter(end)) inTurn = true;
          case ItemEntry(:final item)
              when inTurn && item.kind == ChatItemKind.userText && !item.queued:
            return true;
          case Enqueued(:final fromAgent, :final notice, :final typedNote)
              when inTurn && !fromAgent && !notice && !typedNote:
            return true;
          default:
        }
      }
    } finally {
      await raf.close();
    }
  }
  return false;
}
